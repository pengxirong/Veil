package core

import (
	"net/netip"
	"os"
	"path/filepath"
	"testing"

	"github.com/metacubex/mihomo/config"
	"github.com/metacubex/mihomo/constant"
	LC "github.com/metacubex/mihomo/listener/config"
)

func TestApplyTunAddressOverrideDefaultsAndPreservesFields(t *testing.T) {
	cfg := &config.Config{
		General: &config.General{
			Tun: LC.Tun{
				Enable:       true,
				Stack:        constant.TunMixed,
				Device:       "FlClashMod",
				Inet4Address: []netip.Prefix{netip.MustParsePrefix("198.18.0.1/30")},
			},
		},
		DNS: &config.DNS{
			FakeIPRange: netip.MustParsePrefix("198.18.0.1/16"),
		},
	}

	applyTunAddressOverride(cfg)

	want := netip.MustParsePrefix("172.19.0.1/30")
	if len(cfg.General.Tun.Inet4Address) != 1 || cfg.General.Tun.Inet4Address[0] != want {
		t.Fatalf("Inet4Address = %v, want [%v]", cfg.General.Tun.Inet4Address, want)
	}
	if !cfg.General.Tun.Enable || cfg.General.Tun.Stack != constant.TunMixed || cfg.General.Tun.Device != "FlClashMod" {
		t.Errorf("TUN fields mutated: %+v", cfg.General.Tun)
	}
	if cfg.General.Tun.Inet4Address[0].Masked().Overlaps(netip.MustParsePrefix("198.18.0.0/16")) {
		t.Errorf("Inet4Address %v overlaps 198.18.0.0/16", cfg.General.Tun.Inet4Address[0])
	}
}

func TestApplyTunAddressOverrideAvoidsFakeIPConflicts(t *testing.T) {
	cases := []struct {
		name        string
		fakeIPRange string
		want        string
	}{
		{
			name:        "direct conflict with 172.19",
			fakeIPRange: "172.19.0.1/16",
			want:        "172.20.0.1/30",
		},
		{
			name:        "wide 172.16/12 conflict",
			fakeIPRange: "172.19.0.0/12",
			want:        "198.19.0.1/30",
		},
		{
			name:        "172/8 covers 172 and 198.18/15",
			fakeIPRange: "198.18.0.0/15",
			want:        "172.19.0.1/30",
		},
		{
			name:        "invalid fake-ip range uses default",
			fakeIPRange: "",
			want:        "172.19.0.1/30",
		},
		{
			name:        "ipv4-mapped ipv6 conflict",
			fakeIPRange: "::ffff:172.19.0.0/112",
			want:        "172.20.0.1/30",
		},
	}

	fake198 := netip.MustParsePrefix("198.18.0.0/16")
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			var fake netip.Prefix
			if tc.fakeIPRange != "" {
				fake = netip.MustParsePrefix(tc.fakeIPRange)
			}
			cfg := &config.Config{
				General: &config.General{Tun: LC.Tun{Enable: false, Stack: constant.TunMixed}},
				DNS:     &config.DNS{FakeIPRange: fake},
			}

			applyTunAddressOverride(cfg)

			got := cfg.General.Tun.Inet4Address[0]
			if got != netip.MustParsePrefix(tc.want) {
				t.Errorf("Inet4Address = %v, want %s", got, tc.want)
			}
			if got.Masked().Overlaps(fake198) {
				t.Errorf("Inet4Address %v overlaps 198.18.0.0/16", got)
			}
			if cfg.General.Tun.Enable {
				t.Error("Enable changed unexpectedly")
			}
		})
	}
}

func TestApplyTunAddressOverrideFallsBackTo10064When19819Covered(t *testing.T) {
	fake := netip.MustParsePrefix("198.19.0.0/16")
	for _, candidate := range tunInet4Candidates {
		if candidate == netip.MustParsePrefix("198.19.0.1/30") && !candidate.Masked().Overlaps(fake) {
			t.Fatal("198.19.0.1/30 should overlap 198.19.0.0/16")
		}
	}
	cfg := &config.Config{
		General: &config.General{},
		DNS:     &config.DNS{FakeIPRange: netip.MustParsePrefix("172.16.0.0/12")},
	}
	applyTunAddressOverride(cfg)
	if got := cfg.General.Tun.Inet4Address[0]; got != netip.MustParsePrefix("198.19.0.1/30") {
		t.Fatalf("got %v, want 198.19.0.1/30", got)
	}
	if got := selectTunInet4Prefix(netip.MustParsePrefix("128.0.0.0/1")); got != netip.MustParsePrefix("100.64.0.1/30") {
		t.Fatalf("got %v, want 100.64.0.1/30 when 128.0.0.0/1 covers 172 and 198", got)
	}
	if got := selectTunInet4Prefix(netip.MustParsePrefix("0.0.0.0/0")); got != defaultTunInet4Prefix {
		t.Fatalf("got %v, want fallback %v", got, defaultTunInet4Prefix)
	}
}

func TestApplyTunAddressOverrideSubtractsFromExcludeAddresses(t *testing.T) {
	cfg := &config.Config{
		General: &config.General{
			Tun: LC.Tun{
				Enable: false,
				RouteExcludeAddress: []netip.Prefix{
					netip.MustParsePrefix("10.0.0.0/8"),
					netip.MustParsePrefix("172.16.0.0/12"),
					netip.MustParsePrefix("192.168.0.0/16"),
					netip.MustParsePrefix("fd00::/8"),
				},
				Inet4RouteExcludeAddress: []netip.Prefix{
					netip.MustParsePrefix("172.19.0.0/30"),
					netip.MustParsePrefix("172.16.0.0/12"),
				},
			},
		},
		DNS: &config.DNS{
			FakeIPRange: netip.MustParsePrefix("198.18.0.1/16"),
		},
	}

	applyTunAddressOverride(cfg)
	applyTunAddressOverride(cfg)

	cut := netip.MustParsePrefix("172.19.0.0/30")
	assertExcludedCoversExactDifference(t, cfg.General.Tun.RouteExcludeAddress, cut)
	assertExcludedCoversExactDifference(t, cfg.General.Tun.Inet4RouteExcludeAddress, cut)

	for _, kept := range []string{"10.1.2.3", "192.168.1.1", "fd00::1"} {
		addr := netip.MustParseAddr(kept)
		if !containsAddr(cfg.General.Tun.RouteExcludeAddress, addr) {
			t.Errorf("RouteExcludeAddress dropped unrelated address %s", kept)
		}
	}
}

func TestApplyTunAddressOverrideHandlesEmptyAndNilConfig(t *testing.T) {
	applyTunAddressOverride(nil)
	applyTunAddressOverride(&config.Config{})
	cfg := &config.Config{General: &config.General{}}
	applyTunAddressOverride(cfg)
	if len(cfg.General.Tun.Inet4Address) != 1 || cfg.General.Tun.Inet4Address[0] != netip.MustParsePrefix("172.19.0.1/30") {
		t.Fatalf("got %v, want [172.19.0.1/30]", cfg.General.Tun.Inet4Address)
	}
}

func TestApplyTunAddressOverrideRunsOnLoadAndFallback(t *testing.T) {
	profile := "tun:\n  enable: false\n  stack: mixed\n  device: test-tun\n  route-exclude-address:\n    - 172.16.0.0/12\ndns:\n  fake-ip-range: 198.18.0.1/16\n"
	path := filepath.Join(t.TempDir(), "config.yaml")
	if err := os.WriteFile(path, []byte(profile), 0o600); err != nil {
		t.Fatal(err)
	}

	cfg, err := loadConfig(path)
	if err != nil {
		t.Fatalf("loadConfig = %v", err)
	}
	if cfg.General.Tun.Enable {
		t.Error("TUN enable should remain false")
	}
	if cfg.General.Tun.Stack != constant.TunMixed || cfg.General.Tun.Device != "test-tun" {
		t.Errorf("TUN stack/device = %v/%q, want mixed/test-tun", cfg.General.Tun.Stack, cfg.General.Tun.Device)
	}
	if got := cfg.General.Tun.Inet4Address; len(got) != 1 || got[0] != netip.MustParsePrefix("172.19.0.1/30") {
		t.Fatalf("loadConfig Inet4Address = %v, want [172.19.0.1/30]", got)
	}
	assertExcludedCoversExactDifference(t, cfg.General.Tun.RouteExcludeAddress, netip.MustParsePrefix("172.19.0.0/30"))

	home, err := os.MkdirTemp("", "flclash-tun-override-*")
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _ = os.RemoveAll(home) })
	previous := constant.Path.HomeDir()
	constant.SetHomeDir(home)
	t.Cleanup(func() { constant.SetHomeDir(previous) })
	withCurrentConfig(t, nil)
	keepTunnel(t)
	if err := os.WriteFile(filepath.Join(home, "config.yaml"), []byte("proxies: [broken\n"), 0o600); err != nil {
		t.Fatal(err)
	}
	_ = applyConfig(&SetupParams{})
	settleMessageBatcher()
	if currentConfig == nil {
		t.Fatal("fallback config was not applied")
	}
	if got := currentConfig.General.Tun.Inet4Address; len(got) != 1 || got[0] != netip.MustParsePrefix("172.19.0.1/30") {
		t.Fatalf("fallback Inet4Address = %v, want [172.19.0.1/30]", got)
	}
}

func TestSubtractPrefixEdgeCases(t *testing.T) {
	if got := subtractPrefix(netip.MustParsePrefix("172.19.0.0/30"), netip.MustParsePrefix("172.19.0.0/30")); len(got) != 0 {
		t.Errorf("equal subtract = %v, want empty", got)
	}
	if got := subtractPrefix(netip.MustParsePrefix("172.19.0.1/32"), netip.MustParsePrefix("172.19.0.0/30")); len(got) != 0 {
		t.Errorf("narrower subtract = %v, want empty", got)
	}
	if got := subtractPrefix(netip.MustParsePrefix("10.0.0.0/8"), netip.MustParsePrefix("172.19.0.0/30")); len(got) != 1 || got[0] != netip.MustParsePrefix("10.0.0.0/8") {
		t.Errorf("disjoint subtract = %v, want [10.0.0.0/8]", got)
	}
	if got := subtractPrefixFromList([]netip.Prefix{netip.MustParsePrefix("172.19.0.0/30")}, netip.MustParsePrefix("172.19.0.0/30")); got != nil {
		t.Errorf("fully removed list = %v, want nil", got)
	}
}

func assertExcludedCoversExactDifference(t *testing.T, prefixes []netip.Prefix, cut netip.Prefix) {
	t.Helper()
	base := netip.MustParsePrefix("172.16.0.0/12")
	for i, a := range prefixes {
		if !a.IsValid() || !base.Overlaps(a) {
			continue
		}
		if a.Overlaps(cut) {
			t.Errorf("excluded prefix %v still overlaps %v", a, cut)
		}
		for j := i + 1; j < len(prefixes); j++ {
			if prefixes[j].IsValid() && base.Overlaps(prefixes[j]) && a.Overlaps(prefixes[j]) {
				t.Errorf("excluded prefixes %v and %v overlap", a, prefixes[j])
			}
		}
	}
	for _, blocked := range []string{"172.19.0.0", "172.19.0.1", "172.19.0.2", "172.19.0.3"} {
		if containsAddr(prefixes, netip.MustParseAddr(blocked)) {
			t.Errorf("TUN address %s remained excluded", blocked)
		}
	}
	for _, allowed := range []string{"172.16.0.0", "172.16.0.1", "172.18.255.255", "172.19.0.4", "172.19.0.5", "172.20.0.1", "172.31.255.255"} {
		if !containsAddr(prefixes, netip.MustParseAddr(allowed)) {
			t.Errorf("private address %s was lost from exclusions", allowed)
		}
	}
	var total uint64
	for _, p := range prefixes {
		if p.IsValid() && p.Addr().Is4() && base.Overlaps(p) {
			total += uint64(1) << (32 - p.Bits())
		}
	}
	wantTotal := (uint64(1) << (32 - 12)) - 4
	if total != wantTotal {
		t.Errorf("remaining 172.16/12 host count = %d, want %d", total, wantTotal)
	}
}

func containsAddr(prefixes []netip.Prefix, addr netip.Addr) bool {
	for _, p := range prefixes {
		if p.IsValid() && p.Contains(addr) {
			return true
		}
	}
	return false
}
