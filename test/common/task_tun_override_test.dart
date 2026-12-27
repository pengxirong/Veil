import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

const _overrides = ProfileOverrides(
  tun: ProfileTun(
    mtu: 1400,
    disableIcmpForwarding: true,
    excludeInterface: ['docker0'],
  ),
  tunOverrideKeys: {
    TunOverrideKey.mtu,
    TunOverrideKey.disableIcmpForwarding,
    TunOverrideKey.excludeInterface,
  },
);

Future<YamlMap> _tunOf({
  required Map<String, dynamic> rawConfig,
  ProfileOverrides overrides = _overrides,
  bool bypassPrivateRoute = false,
  String? defaultTunDnsMode,
}) async {
  final result = await makeRealProfileTask(
    MakeRealProfileState(
      profilesPath: '/profiles',
      profileId: 1,
      rawConfig: rawConfig,
      realPatchConfig: const PatchClashConfig(),
      overrides: overrides,
      bypassPrivateRoute: bypassPrivateRoute,
      appendSystemDns: false,
      defaultTunDnsMode: defaultTunDnsMode,
      proxyGroups: const [],
      rules: const [],
      addedRules: const [],
      defaultUA: 'FlClash-Test',
    ),
  );
  final config = loadYaml(result.yaml) as YamlMap;
  return config['tun'] as YamlMap;
}

void main() {
  test('fills the default DNS mode only where the profile leaves it', () async {
    final filled = await _tunOf(rawConfig: {}, defaultTunDnsMode: 'native');
    final blank = await _tunOf(
      rawConfig: {
        'tun': {'dns-mode': ''},
      },
      defaultTunDnsMode: 'native',
    );
    final picked = await _tunOf(
      rawConfig: {
        'tun': {'dns-mode': 'disabled'},
      },
      defaultTunDnsMode: 'native',
    );
    final untouched = await _tunOf(rawConfig: {});

    expect(filled['dns-mode'], 'native');
    expect(blank['dns-mode'], 'native');
    expect(picked['dns-mode'], 'disabled');
    expect(untouched.containsKey('dns-mode'), isFalse);
  });

  test('writes the selected keys beside the network settings', () async {
    final tun = await _tunOf(rawConfig: {});

    expect(tun['disable-icmp-forwarding'], true);
    expect(tun['exclude-interface'], ['docker0']);
    expect(tun['mtu'], 1400);
  });

  test('replaces the same keys of the profile and keeps the rest', () async {
    final tun = await _tunOf(
      rawConfig: {
        'tun': {
          'exclude-interface': ['eth1'],
          'include-uid': [1000],
        },
      },
    );

    expect(tun['exclude-interface'], ['docker0']);
    expect(tun['include-uid'], [1000]);
  });

  test('hijacks every port 53 query over the profile unless a key is '
      'picked', () async {
    const profileHijack = {
      'tun': {
        'dns-hijack': ['198.18.0.2:53'],
      },
    };
    final tun = await _tunOf(
      rawConfig: profileHijack,
      overrides: const ProfileOverrides(),
    );
    final picked = await _tunOf(
      rawConfig: profileHijack,
      overrides: const ProfileOverrides(
        tun: ProfileTun(dnsHijack: ['tcp://any:53']),
        tunOverrideKeys: {TunOverrideKey.dnsHijack},
      ),
    );

    expect(tun['dns-hijack'], defaultDnsHijack);
    expect(picked['dns-hijack'], ['tcp://any:53']);
  });

  test(
    'excludes private ranges after the routes the profile excludes',
    () async {
      final tun = await _tunOf(
        rawConfig: {
          'tun': {
            'route-exclude-address': ['100.64.0.0/10'],
          },
        },
        overrides: const ProfileOverrides(),
        bypassPrivateRoute: true,
      );

      expect(tun['route-exclude-address'], [
        '100.64.0.0/10',
        ...privateRouteAddress,
      ]);
    },
  );

  test(
    'default bypassPrivateRoute keeps private ranges out of route-exclude-address',
    () async {
      final tun = await _tunOf(
        rawConfig: {
          'tun': {
            'route-exclude-address': ['100.64.0.0/10'],
          },
        },
        overrides: const ProfileOverrides(),
        bypassPrivateRoute: const NetworkProps().bypassPrivateRoute,
      );

      expect(tun['route-exclude-address'], ['100.64.0.0/10']);
    },
  );

  test('leaves the profile alone without picked keys', () async {
    final tun = await _tunOf(
      rawConfig: {
        'tun': {
          'mtu': 9000,
          'exclude-interface': ['eth1'],
        },
      },
      overrides: const ProfileOverrides(
        tun: ProfileTun(disableIcmpForwarding: true),
      ),
    );

    expect(tun['mtu'], 9000);
    expect(tun['exclude-interface'], ['eth1']);
    expect(tun.containsKey('disable-icmp-forwarding'), isFalse);
  });

  test('legacy tun override keeps explicit mtu 9000 and skips default 1500', () async {
    final legacy = PatchClashConfig.fromJson({
      'tun': {'mtu': 9000},
    });
    final fromLegacy = await _tunOf(
      rawConfig: {
        'tun': {'mtu': 1400},
      },
      overrides: ProfileOverrides(
        tun: legacy.tunOverride,
        tunOverrideKeys: legacy.tunOverrideKeys,
      ),
    );
    expect(fromLegacy['mtu'], 9000);

    final withDefault = PatchClashConfig.fromJson({
      'tun': {'mtu': defaultTunMtu},
    });
    final fromDefault = await _tunOf(
      rawConfig: {
        'tun': {'mtu': 1400},
      },
      overrides: ProfileOverrides(
        tun: withDefault.tunOverride,
        tunOverrideKeys: withDefault.tunOverrideKeys,
      ),
    );
    expect(fromDefault['mtu'], 1400);
  });

  test('Windows factory defaults emit all 8 anti-leak TUN override keys', () async {
    final winPatch = defaultClashConfigFor(
      isAndroid: false,
      isDesktop: true,
      isWindows: true,
      isLinux: false,
    );
    final result = await makeRealProfileTask(
      MakeRealProfileState(
        profilesPath: '/profiles',
        profileId: 1,
        rawConfig: const {
          'tun': {
            'mtu': 1400,
            'strict-route': false,
            'dns-hijack': ['198.18.0.2:53'],
            'route-exclude-address': ['100.64.0.0/10'],
          },
        },
        realPatchConfig: winPatch,
        overrides: ProfileOverrides(
          tun: winPatch.tunOverride,
          tunOverrideKeys: winPatch.tunOverrideKeys,
        ),
        bypassPrivateRoute: false,
        appendSystemDns: false,
        proxyGroups: const [],
        rules: const [],
        addedRules: const [],
        defaultUA: 'FlClash-Test',
      ),
    );
    final tun = (loadYaml(result.yaml) as YamlMap)['tun'] as YamlMap;
    expect(tun['enable'], true);
    expect(tun['stack'], 'mixed');
    expect(tun['mtu'], 1500);
    expect(tun['congestion-controller'], 'cubic');
    expect(tun['strict-route'], true);
    expect(tun['route-address'], isEmpty);
    expect(tun['route-exclude-address'], isEmpty);
    expect(tun['dns-hijack'], ['any:53', 'tcp://any:53']);
    expect(tun['udp-timeout'], 300);
    expect(tun['disable-icmp-forwarding'], false);
  });
}
