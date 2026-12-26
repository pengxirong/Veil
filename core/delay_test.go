package core

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"math"
	"net"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync/atomic"
	"testing"
	"time"

	"github.com/metacubex/mihomo/constant"
	"github.com/metacubex/tls"
)

func withQualityTestHooks(
	t *testing.T,
	lookup func(string) constant.Proxy,
	dial func(context.Context, constant.Proxy, *constant.Metadata) (net.Conn, error),
	tlsCfg func() (*tls.Config, error),
) {
	t.Helper()
	prevLookup, prevDial, prevTLS := qualityTestLookupProxy, qualityTestDial, qualityTestTLSConfig
	if lookup != nil {
		qualityTestLookupProxy = lookup
	}
	if dial != nil {
		qualityTestDial = dial
	}
	if tlsCfg != nil {
		qualityTestTLSConfig = tlsCfg
	}
	t.Cleanup(func() {
		qualityTestLookupProxy = prevLookup
		qualityTestDial = prevDial
		qualityTestTLSConfig = prevTLS
	})
}

func newInsecureTLSConfig() (*tls.Config, error) {
	return &tls.Config{InsecureSkipVerify: true}, nil
}

func TestHandleQualityTestFreshConnectionPerProbe(t *testing.T) {
	server := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		time.Sleep(5 * time.Millisecond)
		w.WriteHeader(http.StatusNoContent)
	}))
	t.Cleanup(server.Close)

	var dials atomic.Int32
	withQualityTestHooks(
		t,
		func(name string) constant.Proxy { return namedProxy(name) },
		func(ctx context.Context, _ constant.Proxy, metadata *constant.Metadata) (net.Conn, error) {
			dials.Add(1)
			var d net.Dialer
			return d.DialContext(ctx, "tcp", metadata.RemoteAddress())
		},
		newInsecureTLSConfig,
	)

	res, err := handleQualityTest(&QualityTestParams{
		ProxyName: "node-a",
		TestUrl:   server.URL + "/generate_204",
		Timeout:   2000,
		Count:     3,
	})
	if err != nil {
		t.Fatalf("handleQualityTest error: %v", err)
	}
	if got := dials.Load(); got != 3 {
		t.Fatalf("dial count = %d, want 3 (no connection reuse)", got)
	}
	if res.SuccessCount != 3 || res.TotalCount != 3 {
		t.Errorf("counts = %d/%d, want 3/3", res.SuccessCount, res.TotalCount)
	}
	if res.FirstHandshakeMs <= 0 || res.AvgRttMs <= 0 {
		t.Errorf("timings = first:%d avg:%d, want > 0", res.FirstHandshakeMs, res.AvgRttMs)
	}
	if res.Error != "" {
		t.Errorf("error = %q, want empty", res.Error)
	}
}

func TestHandleQualityTestDefaultCountIsThree(t *testing.T) {
	server := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		w.WriteHeader(http.StatusNoContent)
	}))
	t.Cleanup(server.Close)

	var dials atomic.Int32
	withQualityTestHooks(
		t,
		func(name string) constant.Proxy { return namedProxy(name) },
		func(ctx context.Context, _ constant.Proxy, metadata *constant.Metadata) (net.Conn, error) {
			dials.Add(1)
			var d net.Dialer
			return d.DialContext(ctx, "tcp", metadata.RemoteAddress())
		},
		newInsecureTLSConfig,
	)

	res, err := handleQualityTest(&QualityTestParams{
		ProxyName: "node-a",
		TestUrl:   server.URL,
		Timeout:   2000,
		Count:     0,
	})
	if err != nil {
		t.Fatalf("handleQualityTest error: %v", err)
	}
	if res.TotalCount != 3 || res.SuccessCount != 3 || dials.Load() != 3 {
		t.Errorf("res=%+v dials=%d, want 3/3 with 3 dials", res, dials.Load())
	}
}

func TestHandleQualityTestPartialLoss(t *testing.T) {
	server := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		w.WriteHeader(http.StatusNoContent)
	}))
	t.Cleanup(server.Close)

	var dials atomic.Int32
	withQualityTestHooks(
		t,
		func(name string) constant.Proxy { return namedProxy(name) },
		func(ctx context.Context, _ constant.Proxy, metadata *constant.Metadata) (net.Conn, error) {
			if dials.Add(1) == 2 {
				return nil, errors.New("connection reset")
			}
			var d net.Dialer
			return d.DialContext(ctx, "tcp", metadata.RemoteAddress())
		},
		newInsecureTLSConfig,
	)

	res, err := handleQualityTest(&QualityTestParams{
		ProxyName: "node-a",
		TestUrl:   server.URL,
		Timeout:   2000,
		Count:     3,
	})
	if err != nil {
		t.Fatalf("handleQualityTest error: %v", err)
	}
	if res.SuccessCount != 2 || res.TotalCount != 3 || dials.Load() != 3 {
		t.Fatalf("res=%+v dials=%d, want 2/3 with 3 dials", res, dials.Load())
	}
	if res.FirstHandshakeMs <= 0 || res.AvgRttMs <= 0 {
		t.Errorf("timings = first:%d avg:%d, want > 0", res.FirstHandshakeMs, res.AvgRttMs)
	}
	if !strings.Contains(res.Error, "connection reset") {
		t.Errorf("error = %q, want connection reset", res.Error)
	}
}

func TestHandleQualityTestAllTimeout(t *testing.T) {
	addr := blackHoleServer(t)
	var dials atomic.Int32
	withQualityTestHooks(
		t,
		func(name string) constant.Proxy { return namedProxy(name) },
		func(ctx context.Context, _ constant.Proxy, metadata *constant.Metadata) (net.Conn, error) {
			dials.Add(1)
			var d net.Dialer
			return d.DialContext(ctx, "tcp", metadata.RemoteAddress())
		},
		newInsecureTLSConfig,
	)

	res, err := handleQualityTest(&QualityTestParams{
		ProxyName: "node-a",
		TestUrl:   "http://" + addr.String(),
		Timeout:   100,
		Count:     3,
	})
	if err != nil {
		t.Fatalf("handleQualityTest error: %v", err)
	}
	if res.SuccessCount != 0 || res.TotalCount != 3 || dials.Load() != 3 {
		t.Fatalf("res=%+v dials=%d, want 0/3 with 3 dials", res, dials.Load())
	}
	if res.FirstHandshakeMs != 0 || res.AvgRttMs != 0 {
		t.Errorf("timings = first:%d avg:%d, want 0/0", res.FirstHandshakeMs, res.AvgRttMs)
	}
	if res.Error != probeErrorTimeout {
		t.Errorf("error = %q, want %q", res.Error, probeErrorTimeout)
	}
}

func TestHandleQualityTestRejectsInvalidArguments(t *testing.T) {
	cases := []struct {
		name   string
		params *QualityTestParams
	}{
		{name: "nil params", params: nil},
		{name: "negative count", params: &QualityTestParams{ProxyName: "a", TestUrl: "https://example.test", Count: -1}},
		{name: "count above max", params: &QualityTestParams{ProxyName: "a", TestUrl: "https://example.test", Count: 6}},
		{name: "non-http scheme", params: &QualityTestParams{ProxyName: "a", TestUrl: "ftp://example.test", Count: 1}},
		{name: "missing host", params: &QualityTestParams{ProxyName: "a", TestUrl: "https:///path", Count: 1}},
		{name: "malformed url", params: &QualityTestParams{ProxyName: "a", TestUrl: "://bad", Count: 1}},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			res, err := handleQualityTest(tc.params)
			var methodErr *MethodError
			if !errors.As(err, &methodErr) || methodErr.Code != "invalid_arguments" {
				t.Fatalf("res=%+v err=%v, want invalid_arguments MethodError", res, err)
			}
		})
	}
}

func TestHandleQualityTestMissingProxy(t *testing.T) {
	withQualityTestHooks(
		t,
		func(string) constant.Proxy { return nil },
		nil,
		newInsecureTLSConfig,
	)

	res, err := handleQualityTest(&QualityTestParams{
		ProxyName: "missing-node",
		TestUrl:   "https://example.test/generate_204",
		Count:     3,
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if res.SuccessCount != 0 || res.TotalCount != 3 || res.Error != "proxy_not_found" {
		t.Fatalf("res = %+v, want 0/3 with proxy_not_found", res)
	}
}

func TestHandleQualityTestRejectsHTTPFailureStatuses(t *testing.T) {
	for _, status := range []int{http.StatusForbidden, http.StatusBadGateway} {
		t.Run(http.StatusText(status), func(t *testing.T) {
			server := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
				w.WriteHeader(status)
			}))
			t.Cleanup(server.Close)

			withQualityTestHooks(
				t,
				func(name string) constant.Proxy { return namedProxy(name) },
				func(ctx context.Context, _ constant.Proxy, metadata *constant.Metadata) (net.Conn, error) {
					var d net.Dialer
					return d.DialContext(ctx, "tcp", metadata.RemoteAddress())
				},
				newInsecureTLSConfig,
			)

			res, err := handleQualityTest(&QualityTestParams{
				ProxyName: "node-a",
				TestUrl:   server.URL,
				Timeout:   2000,
				Count:     2,
			})
			if err != nil {
				t.Fatalf("unexpected error: %v", err)
			}
			wantErr := fmt.Sprintf("http_%d", status)
			if res.SuccessCount != 0 || res.TotalCount != 2 {
				t.Errorf("counts = %d/%d, want 0/2", res.SuccessCount, res.TotalCount)
			}
			if res.Error != wantErr {
				t.Errorf("error = %q, want %q", res.Error, wantErr)
			}
		})
	}
}

func TestHandleQualityTestSlotBusyAndTimeoutClamp(t *testing.T) {
	if got := clampQualityTimeout(math.MaxInt64); got != maxQualityTestTimeout {
		t.Fatalf("clampQualityTimeout(MaxInt64) = %v, want %v", got, maxQualityTestTimeout)
	}
	if got := clampQualityTimeout(0); got != defaultDelayTestTimeout {
		t.Fatalf("clampQualityTimeout(0) = %v, want %v", got, defaultDelayTestTimeout)
	}

	for range qualityTestConcurrency {
		qualityTestSlots <- struct{}{}
	}
	t.Cleanup(func() {
		for range qualityTestConcurrency {
			<-qualityTestSlots
		}
	})

	withQualityTestHooks(
		t,
		func(name string) constant.Proxy { return namedProxy(name) },
		nil,
		newInsecureTLSConfig,
	)

	res, err := handleQualityTest(&QualityTestParams{
		ProxyName: "node-a",
		TestUrl:   "https://example.test",
		Timeout:   20,
		Count:     1,
	})
	var methodErr *MethodError
	if !errors.As(err, &methodErr) || methodErr.Code != "busy" || res != nil {
		t.Fatalf("res=%+v err=%v, want busy MethodError", res, err)
	}
}

func TestHandleQualityTestMethodDispatchContract(t *testing.T) {
	withQualityTestHooks(
		t,
		func(string) constant.Proxy { return nil },
		nil,
		newInsecureTLSConfig,
	)

	frame := handleMethodCall(&MethodCall{
		ID:        "q1",
		Method:    proxyQualityTestMethod,
		Arguments: json.RawMessage(`{"proxy-name":"missing","test-url":"https://example.test","timeout":1000,"count":2}`),
	})
	var raw map[string]any
	if err := json.Unmarshal(frame, &raw); err != nil {
		t.Fatalf("invalid json: %v", err)
	}
	resMap, ok := raw["result"].(map[string]any)
	if !ok {
		t.Fatalf("missing result object: %s", frame)
	}
	for _, key := range []string{"name", "url", "first-handshake-ms", "avg-rtt-ms", "success-count", "total-count", "error"} {
		if _, exists := resMap[key]; !exists {
			t.Errorf("missing key %q in %v", key, resMap)
		}
	}
}
