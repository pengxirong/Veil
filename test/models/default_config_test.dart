import 'dart:convert';
import 'dart:io';

import 'package:fl_clash/common/constant.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:test/test.dart';

void main() {
  group('factory default configuration', () {
    test('Config.realFromJson(null) matches all factory defaults', () {
      final config = Config.realFromJson(null);
      final app = config.appSettingProps;
      final network = config.networkProps;
      final vpn = config.vpnProps;
      final patch = config.patchClashConfig;
      final tun = patch.tun;

      // Changed factory defaults.
      expect(defaultDashboardWidgets, const [
        DashboardWidget.currentOutbound,
        DashboardWidget.outboundMode,
        DashboardWidget.vpnButton,
        DashboardWidget.networkTakeover,
        DashboardWidget.serviceStatus,
        DashboardWidget.memoryInfo,
      ]);
      expect(platformDefaultDashboardWidgets, defaultDashboardWidgets);
      expect(app.dashboardWidgets, defaultDashboardWidgets);
      expect(defaultDelayTestTimeout, 2000);
      expect(delayTestTimeoutOptions, contains(defaultDelayTestTimeout));
      expect(app.delayTestTimeout, 2000);
      expect(defaultGeneralOverrideKeys, {
        GeneralOverrideKey.testUrl,
        GeneralOverrideKey.unifiedDelay,
        GeneralOverrideKey.tcpConcurrent,
        GeneralOverrideKey.ipv6,
        GeneralOverrideKey.geodataLoader,
      });
      expect(patch.generalOverrideKeys, defaultGeneralOverrideKeys);
      expect(patch.testUrl, 'https://www.gstatic.com/generate_204');
      expect(patch.unifiedDelay, true);
      expect(patch.tcpConcurrent, false);
      expect(patch.ipv6, false);
      expect(patch.geodataLoader, GeodataLoader.standard);
      expect(network.bypassPrivateRoute, false);
      expect(vpn.systemProxy, false);
      expect(vpn.allowBypass, false);
      expect(vpn.dnsHijacking, true);
      expect(tun.enable, !Platform.isAndroid);
      expect(tun.stack, platformDefaultTunStack);
      expect(defaultTunStackFor(isAndroid: true), TunStack.mips);
      expect(defaultTunStackFor(isAndroid: false), TunStack.mixed);
      expect(
        platformDefaultTunStack,
        Platform.isAndroid ? TunStack.mips : TunStack.mixed,
      );
      expect(defaultTunEnableFor(isAndroid: true), false);
      expect(defaultTunEnableFor(isAndroid: false), true);
      expect(defaultTunMtu, 1500);
      expect(tun.mtu, 1500);
      expect(defaultProfileTun.mtu, 1500);
      expect(defaultProfileTun.congestionController, 'cubic');
      expect(defaultProfileTun.strictRoute, true);
      expect(defaultDnsHijack, const ['any:53', 'tcp://any:53']);
      expect(defaultProfileTun.dnsHijack, const ['any:53', 'tcp://any:53']);
      expect(defaultProfileTun.routeAddress, isEmpty);
      expect(defaultProfileTun.routeExcludeAddress, isEmpty);
      expect(defaultProfileTun.udpTimeout, 300);
      expect(defaultProfileTun.disableIcmpForwarding, false);
      const expectedWindowsKeys = {
        TunOverrideKey.mtu,
        TunOverrideKey.congestionController,
        TunOverrideKey.strictRoute,
        TunOverrideKey.routeAddress,
        TunOverrideKey.routeExcludeAddress,
        TunOverrideKey.dnsHijack,
        TunOverrideKey.udpTimeout,
        TunOverrideKey.disableIcmpForwarding,
      };
      expect(
        defaultTunOverrideKeysFor(
          isDesktop: false,
          isWindows: false,
          isLinux: false,
        ),
        isEmpty,
      );
      expect(
        defaultTunOverrideKeysFor(
          isDesktop: true,
          isWindows: true,
          isLinux: false,
        ),
        expectedWindowsKeys,
      );
      expect(
        defaultTunOverrideKeysFor(
          isDesktop: true,
          isWindows: false,
          isLinux: false,
        ),
        expectedWindowsKeys.difference(const {TunOverrideKey.strictRoute}),
      );
      expect(
        defaultTunOverrideKeysFor(
          isDesktop: true,
          isWindows: false,
          isLinux: true,
        ),
        TunOverrideKey.values.toSet(),
      );
      expect(patch.tunOverrideKeys, platformDefaultTunOverrideKeys);
      expect(const ProfileOverrides().tunOverrideKeys, isEmpty);
      expect(ProfileOverrides.fromJson(const {}).tunOverrideKeys, isEmpty);

      // Unchanged General defaults.
      expect(appUserAgentName, 'FlClash');
      expect(app.autoRun, false);
      expect(app.minimizeOnExit, true);
      expect(app.hidden, false);
      expect(app.showNotificationStopAction, true);
      expect(patch.globalUa, isNull);
      expect(app.checkCertificate, true);
      expect(patch.mixedPort, 7890);
      expect(patch.allowLan, false);
      expect(patch.externalController, ExternalControllerStatus.close);
      expect(network.authentication.enable, false);
      expect(patch.findProcessMode, FindProcessMode.strict);
      expect(app.closeConnections, true);
      expect(app.onlyStatisticsProxy, false);
      expect(patch.hosts, isEmpty);
      expect(network.appendSystemDns, false);
      expect(app.openLogs, false);

      // Changed/Unchanged Network defaults.
      expect(vpn.enable, true);
      expect(network.systemProxy, false);
      expect(defaultBypassDomain, hasLength(26));
      expect(
        network.bypassDomain,
        Platform.isWindows
            ? [...defaultBypassDomain, windowsLocalBypass]
            : defaultBypassDomain,
      );
      expect(vpn.ipv6, false);
      expect(tun.congestionController, 'cubic');
      expect(tun.routeAddress, isEmpty);
      expect(tun.routeExcludeAddress, isEmpty);
    });

    test('constructors, fromJson({}), and JSON round-trip agree', () {
      const patchConst = PatchClashConfig();
      final patchFromEmpty = PatchClashConfig.fromJson(const {});
      final patchFromNull = PatchClashConfig.safeFormJson(null);
      expect(patchFromEmpty, platformDefaultClashConfig);
      expect(patchFromNull, platformDefaultClashConfig);
      expect(
        PatchClashConfig.fromJson(
          jsonDecode(jsonEncode(patchConst.toJson())) as Map<String, Object?>,
        ),
        patchConst,
      );

      const networkConst = NetworkProps();
      final networkFromEmpty = NetworkProps.fromJson(const {});
      final networkFromNull = NetworkProps.fromJson(null);
      expect(networkFromEmpty, networkConst);
      expect(networkFromNull, networkConst);
      expect(
        NetworkProps.fromJson(
          jsonDecode(jsonEncode(networkConst.toJson())) as Map<String, Object?>,
        ),
        networkConst,
      );

      const vpnConst = VpnProps();
      final vpnFromEmpty = VpnProps.fromJson(const {});
      final vpnFromNull = VpnProps.fromJson(null);
      expect(vpnFromEmpty, vpnConst);
      expect(vpnFromNull, vpnConst);
      expect(
        VpnProps.fromJson(
          jsonDecode(jsonEncode(vpnConst.toJson())) as Map<String, Object?>,
        ),
        vpnConst,
      );

      const tunConst = Tun();
      final tunFromEmpty = Tun.fromJson(const {});
      final tunFromNull = Tun.safeFormJson(null);
      expect(tunFromEmpty, platformDefaultTun);
      expect(tunFromNull, platformDefaultTun);
      expect(
        Tun.fromJson(
          jsonDecode(jsonEncode(tunConst.toJson())) as Map<String, Object?>,
        ),
        tunConst,
      );

      const appConst = AppSettingProps();
      final appFromEmpty = AppSettingProps.fromJson(const {});
      final appFromNull = AppSettingProps.safeFromJson(null);
      expect(appFromEmpty, appConst);
      expect(appFromNull, appConst);
      expect(
        AppSettingProps.fromJson(
          jsonDecode(jsonEncode(appConst.toJson())) as Map<String, Object?>,
        ),
        appConst,
      );

      final freshConfig = Config.realFromJson(null);
      final restoredConfig = Config.realFromJson(
        jsonDecode(jsonEncode(freshConfig.toJson())) as Map<String, Object?>,
      );
      expect(restoredConfig, freshConfig);
    });

    test('explicitly saved legacy values are preserved untouched', () {
      final config = Config.realFromJson({
        'themeProps': const ThemeProps().toJson(),
        'appSettingProps': {'delayTestTimeout': 8000},
        'networkProps': {'bypassPrivateRoute': true, 'systemProxy': true},
        'vpnProps': {
          'systemProxy': true,
          'allowBypass': true,
          'dnsHijacking': false,
        },
        'patchClashConfig': {
          'general-override-keys': <String>[],
          'tcp-concurrent': true,
          'geodata-loader': 'memconservative',
          'unified-delay': false,
          'ipv6': true,
          'test-url': 'https://legacy.example/generate_204',
          'tun-override-keys': <String>[],
          'tun-override': {'strict-route': false},
          'tun': {'enable': false, 'stack': 'mips', 'mtu': 9000},
        },
      });

      expect(config.appSettingProps.delayTestTimeout, 8000);
      expect(config.networkProps.bypassPrivateRoute, true);
      expect(config.networkProps.systemProxy, true);
      expect(config.vpnProps.systemProxy, true);
      expect(config.vpnProps.allowBypass, true);
      expect(config.vpnProps.dnsHijacking, false);
      expect(config.patchClashConfig.tun.enable, false);
      expect(config.patchClashConfig.tun.stack, TunStack.mips);
      expect(config.patchClashConfig.tun.mtu, 9000);
      expect(config.patchClashConfig.tunOverride.strictRoute, false);
      expect(config.patchClashConfig.tunOverrideKeys, isEmpty);
      expect(config.patchClashConfig.generalOverrideKeys, isEmpty);
      expect(config.patchClashConfig.tcpConcurrent, true);
      expect(
        config.patchClashConfig.geodataLoader,
        GeodataLoader.memconservative,
      );
      expect(config.patchClashConfig.unifiedDelay, false);
      expect(config.patchClashConfig.ipv6, true);
      expect(
        config.patchClashConfig.testUrl,
        'https://legacy.example/generate_204',
      );
      expect(
        PatchClashConfig.fromJson({'general-override-keys': <String>[]})
            .generalOverrideKeys,
        isEmpty,
      );
    });

    test('null general-override-keys falls back to factory defaults', () {
      final config = PatchClashConfig.fromJson({
        'general-override-keys': null,
      });
      expect(config.generalOverrideKeys, defaultGeneralOverrideKeys);
    });

    test('legacy bypassPrivate routeMode migrates when bypassPrivateRoute is null', () {
      final config = Config.realFromJson({
        'themeProps': const ThemeProps().toJson(),
        'networkProps': {
          'routeMode': 'bypassPrivate',
          'bypassPrivateRoute': null,
        },
        'patchClashConfig': {
          'tun': {
            'route-address': ['10.0.0.0/8'],
          },
        },
      });

      expect(config.networkProps.bypassPrivateRoute, true);
      expect(config.patchClashConfig.tun.routeAddress, isEmpty);
    });

    test('legacy tun migration preserves explicit mtu 9000 and omits default 1500', () {
      final legacyCustomMtu = PatchClashConfig.fromJson({
        'tun': {'mtu': 9000},
      });
      expect(legacyCustomMtu.tun.mtu, 9000);
      expect(legacyCustomMtu.tunOverride.mtu, 9000);
      expect(legacyCustomMtu.tunOverrideKeys, {TunOverrideKey.mtu});

      final legacyDefaultMtu = PatchClashConfig.fromJson({
        'tun': {'mtu': 1500},
      });
      expect(legacyDefaultMtu.tun.mtu, 1500);
      expect(legacyDefaultMtu.tunOverride.mtu, 1500);
      expect(legacyDefaultMtu.tunOverrideKeys, isEmpty);
    });

    test('null and non-positive tun fields fall back to factory defaults', () {
      expect(Tun.fromJson({'mtu': -1}).mtu, 1500);
      expect(Tun.fromJson({'mtu': null}).mtu, 1500);
      expect(Tun.fromJson({'stack': null}).stack, platformDefaultTunStack);
      expect(Tun.fromJson({'enable': null}).enable, platformDefaultTunEnable);
      expect(
        () => Tun.fromJson({'enable': 'invalid'}),
        throwsA(anything),
      );
      expect(
        Tun.safeFormJson({'enable': 'invalid'}).enable,
        platformDefaultTunEnable,
      );
    });

    test('salvaging corrupted tun-override-keys preserves existing tun-override', () {
      expect(
        () => PatchClashConfig.fromJson(const {'tun-override-keys': 'bad'}),
        throwsA(anything),
      );
      final salvaged = PatchClashConfig.safeFormJson(const {
        'tun': {'enable': false},
        'tun-override': {'strict-route': false, 'udp-timeout': 60},
        'tun-override-keys': 'invalid',
      });
      expect(salvaged.tun.enable, false);
      expect(salvaged.tunOverride.strictRoute, false);
      expect(salvaged.tunOverride.udpTimeout, 60);
      expect(salvaged.tunOverrideKeys, platformDefaultTunOverrideKeys);

      final legacyOmittedStrict = PatchClashConfig.fromJson(const {
        'tun': {'mtu': 1400},
      });
      expect(legacyOmittedStrict.tunOverrideKeys, {TunOverrideKey.mtu});
      expect(legacyOmittedStrict.tunOverride.strictRoute, true);

      final legacyExplicitStrictFalse = PatchClashConfig.fromJson(const {
        'tun': {'strict-route': false},
      });
      expect(legacyExplicitStrictFalse.tunOverrideKeys, isEmpty);
      expect(legacyExplicitStrictFalse.tunOverride.strictRoute, false);

      expect(
        ProfileOverrides.fromJson(const {'tun-override-keys': null})
            .tunOverrideKeys,
        isEmpty,
      );
    });

    test('platform default TUN stack splits Android and non-Android paths', () {
      addTearDown(() {
        debugDefaultTunIsAndroid = null;
        debugDefaultTunIsDesktop = null;
        debugDefaultTunIsWindows = null;
        debugDefaultTunIsLinux = null;
      });

      for (final (isAndroid, expected, expectedEnable, expectedKeys) in [
        (true, TunStack.mips, false, const <TunOverrideKey>{}),
        (
          false,
          TunStack.mixed,
          true,
          defaultTunOverrideKeysFor(
            isDesktop: true,
            isWindows: Platform.isWindows,
            isLinux: Platform.isLinux,
          ),
        ),
      ]) {
        debugDefaultTunIsAndroid = isAndroid;
        final reason = 'isAndroid=$isAndroid';

        expect(platformDefaultTunStack, expected, reason: reason);
        expect(platformDefaultTunEnable, expectedEnable, reason: reason);
        expect(platformDefaultTunOverrideKeys, expectedKeys, reason: reason);
        expect(defaultTunFor(isAndroid: isAndroid).enable, expectedEnable);
        expect(defaultTunFor(isAndroid: isAndroid).stack, expected);
        expect(
          defaultTunFor(isAndroid: isAndroid).congestionController,
          'cubic',
        );
        expect(
          defaultClashConfigFor(isAndroid: isAndroid).tun.enable,
          expectedEnable,
        );
        expect(
          defaultClashConfigFor(isAndroid: isAndroid).tun.stack,
          expected,
        );
        expect(
          defaultClashConfigFor(isAndroid: isAndroid).tunOverrideKeys,
          expectedKeys,
        );

        final fresh = Config.realFromJson(null);
        expect(
          fresh.patchClashConfig.tun.enable,
          expectedEnable,
          reason: reason,
        );
        expect(fresh.patchClashConfig.tun.stack, expected, reason: reason);
        expect(
          fresh.patchClashConfig.tun.congestionController,
          'cubic',
          reason: reason,
        );
        expect(fresh.patchClashConfig.tun.mtu, 1500, reason: reason);
        expect(
          fresh.patchClashConfig.tunOverrideKeys,
          expectedKeys,
          reason: reason,
        );
        expect(fresh.patchClashConfig.tunOverride.strictRoute, true);
        expect(
          fresh.patchClashConfig.tunOverride.dnsHijack,
          const ['any:53', 'tcp://any:53'],
        );
        expect(fresh.vpnProps.systemProxy, false, reason: reason);
        expect(fresh.vpnProps.allowBypass, false, reason: reason);
        expect(fresh.vpnProps.dnsHijacking, true, reason: reason);
        expect(fresh.networkProps.bypassPrivateRoute, false, reason: reason);
        expect(fresh.networkProps.systemProxy, false, reason: reason);
        expect(fresh.appSettingProps.delayTestTimeout, 2000, reason: reason);
        expect(
          fresh.patchClashConfig.generalOverrideKeys,
          defaultGeneralOverrideKeys,
          reason: reason,
        );
        expect(
          fresh.appSettingProps.dashboardWidgets,
          defaultDashboardWidgets,
          reason: reason,
        );
        expect(defaultTunDevice, 'FlClashMod');
        expect(
          Config.realFromJson(
            jsonDecode(jsonEncode(fresh.toJson())) as Map<String, Object?>,
          ),
          fresh,
          reason: reason,
        );

        final missingConfigs = <Config>[
          Config.fromJson(const {}),
          Config.strictFromJson(const {}),
          Config.realFromJson(const {}),
          Config.fromJson(const {'patchClashConfig': null}),
          Config.fromJson(const {'patchClashConfig': 'invalid'}),
          Config.fromJson(const {
            'patchClashConfig': {'tun': null},
          }),
          Config.fromJson(const {
            'patchClashConfig': {'tun-override-keys': null},
          }),
          Config.fromJson(const {
            'patchClashConfig': {'tun-override-keys': 'invalid'},
          }),
        ];
        for (final config in missingConfigs) {
          expect(
            config.patchClashConfig.tun.enable,
            expectedEnable,
            reason: reason,
          );
          expect(config.patchClashConfig.tun.stack, expected, reason: reason);
          expect(
            config.patchClashConfig.tun.congestionController,
            'cubic',
            reason: reason,
          );
          expect(config.patchClashConfig.tun.mtu, 1500, reason: reason);
          expect(
            config.patchClashConfig.tunOverrideKeys,
            expectedKeys,
            reason: reason,
          );
        }

        final legacyTunConfigs = <Config>[
          Config.fromJson(const {
            'patchClashConfig': {'tun': <String, Object?>{}},
          }),
          Config.fromJson(const {
            'patchClashConfig': {
              'tun': {'stack': null},
            },
          }),
          Config.fromJson(const {
            'patchClashConfig': {
              'tun': {'stack': 'future'},
            },
          }),
          Config.fromJson(const {
            'patchClashConfig': {'tun': 'invalid'},
          }),
          Config.fromJson(const {
            'patchClashConfig': {'mixed-port': 7891, 'tun': 'invalid'},
          }),
          Config.fromJson(const {
            'patchClashConfig': {
              'tun': {'stack': 123},
            },
          }),
        ];
        for (final config in legacyTunConfigs) {
          expect(
            config.patchClashConfig.tun.enable,
            expectedEnable,
            reason: reason,
          );
          expect(config.patchClashConfig.tun.stack, expected, reason: reason);
          expect(
            config.patchClashConfig.tun.congestionController,
            'cubic',
            reason: reason,
          );
          expect(config.patchClashConfig.tun.mtu, 1500, reason: reason);
        }

        expect(
          Config.fromJson(const {
            'patchClashConfig': {'tun-override-keys': <String>[]},
          }).patchClashConfig.tunOverrideKeys,
          isEmpty,
          reason: reason,
        );
        expect(
          Config.fromJson(const {
            'patchClashConfig': {
              'tun': {'enable': false},
            },
          }).patchClashConfig.tun.enable,
          false,
          reason: reason,
        );
        expect(
          Config.fromJson(const {
            'networkProps': {'systemProxy': true},
          }).networkProps.systemProxy,
          true,
          reason: reason,
        );

        final migrated = Config.fromJson(const {
          'overrideDns': false,
          'appSettingProps': {'testUrl': 'https://legacy.example/204'},
          'networkProps': {'routeMode': 'bypassPrivate'},
        });
        expect(migrated.networkProps.bypassPrivateRoute, true, reason: reason);
        expect(migrated.patchClashConfig.dnsOverrideKeys, isEmpty);
        expect(
          migrated.patchClashConfig.testUrl,
          'https://legacy.example/204',
        );
        expect(migrated.patchClashConfig.tun.stack, expected, reason: reason);

        final missingPatches = <PatchClashConfig>[
          PatchClashConfig.fromJson(const {}),
          PatchClashConfig.fromJson(const {'tun': null}),
          PatchClashConfig.fromJson(const {'tun-override-keys': null}),
          PatchClashConfig.safeFormJson(null),
        ];
        for (final patch in missingPatches) {
          expect(patch.tun.enable, expectedEnable, reason: reason);
          expect(patch.tun.stack, expected, reason: reason);
          expect(patch.tun.congestionController, 'cubic', reason: reason);
          expect(patch.tunOverrideKeys, expectedKeys, reason: reason);
        }

        final legacyPatches = <PatchClashConfig>[
          PatchClashConfig.fromJson(const {'tun': <String, Object?>{}}),
          PatchClashConfig.fromJson(const {
            'tun': {'stack': null},
          }),
          PatchClashConfig.safeFormJson(const {'tun': 'invalid'}),
        ];
        for (final patch in legacyPatches) {
          expect(patch.tun.enable, expectedEnable, reason: reason);
          expect(patch.tun.stack, expected, reason: reason);
          expect(patch.tun.congestionController, 'cubic', reason: reason);
        }

        expect(
          PatchClashConfig.fromJson(const {
            'tun': {'stack': 'gvisor'},
          }).setupOnly.tun.stack,
          expected,
          reason: reason,
        );

        final missingTuns = <Tun>[
          Tun.fromJson(const {}),
          Tun.fromJson(const {'stack': null}),
          Tun.safeFormJson(null),
          Tun.safeFormJson(const {'stack': 'future'}),
          Tun.safeFormJson(const {'stack': 123}),
        ];
        for (final tun in missingTuns) {
          expect(tun.enable, expectedEnable, reason: reason);
          expect(tun.stack, expected, reason: reason);
          expect(tun.congestionController, 'cubic', reason: reason);
        }
        expect(
          Tun.fromJson(const {'stack': null, 'mtu': 1400}),
          Tun(enable: expectedEnable, stack: expected, mtu: 1400),
          reason: reason,
        );
        expect(
          Tun.fromJson(const {'congestion-controller': null})
              .congestionController,
          'cubic',
          reason: reason,
        );
        expect(
          Tun.fromJson(const {'congestion-controller': ''})
              .congestionController,
          'cubic',
          reason: reason,
        );
        for (final badStack in const <Object?>['future', 123, '', 'MIPS']) {
          expect(
            () => Tun.fromJson({'stack': badStack}),
            throwsA(anything),
            reason: '$reason badStack=$badStack',
          );
        }
        expect(
          () => PatchClashConfig.fromJson(const {'tun': 'invalid'}),
          throwsA(anything),
          reason: reason,
        );
        expect(
          () => Config.strictFromJson(const {'patchClashConfig': 'invalid'}),
          throwsA(anything),
          reason: reason,
        );

        for (final stack in TunStack.values) {
          expect(
            Tun.fromJson({'stack': stack.name}).stack,
            stack,
            reason: '$reason explicit ${stack.name}',
          );
          expect(
            PatchClashConfig.fromJson({
              'tun': {'stack': stack.name},
            }).tun.stack,
            stack,
            reason: '$reason explicit ${stack.name}',
          );
          expect(
            Config.realFromJson({
              'themeProps': const ThemeProps().toJson(),
              'patchClashConfig': {
                'tun': {'stack': stack.name},
              },
            }).patchClashConfig.tun.stack,
            stack,
            reason: '$reason explicit ${stack.name}',
          );
        }
      }

      // Desktop sub-platforms keep only keys read on that OS.
      for (final (isWindows, isLinux, expectedCount, hasStrictRoute, hasGso)
          in const [
            (true, false, 8, true, false),
            (false, false, 7, false, false),
            (false, true, 15, true, true),
          ]) {
        debugDefaultTunIsAndroid = false;
        debugDefaultTunIsDesktop = true;
        debugDefaultTunIsWindows = isWindows;
        debugDefaultTunIsLinux = isLinux;

        final patch = PatchClashConfig.fromJson(const {});
        expect(patch.tun.enable, isTrue);
        expect(patch.tunOverrideKeys, hasLength(expectedCount));
        expect(
          patch.tunOverrideKeys.contains(TunOverrideKey.strictRoute),
          hasStrictRoute,
        );
        expect(
          patch.tunOverrideKeys.contains(TunOverrideKey.gso),
          hasGso,
        );
        expect(patch, platformDefaultClashConfig);
      }
    });

    test('default dashboard shows the 5 pinned cards per platform and keeps the rest addable', () {
      const hiddenCards = {
        DashboardWidget.networkSpeed,
        DashboardWidget.profiles,
        DashboardWidget.proxyGroups,
        DashboardWidget.connectionStats,
        DashboardWidget.intranetIp,
      };
      final expectedByPlatform = <SupportPlatform, List<DashboardWidget>>{
        SupportPlatform.Android: const [
          DashboardWidget.currentOutbound,
          DashboardWidget.outboundMode,
          DashboardWidget.vpnButton,
          DashboardWidget.serviceStatus,
          DashboardWidget.memoryInfo,
        ],
        for (final platform in desktopPlatforms)
          platform: const [
            DashboardWidget.currentOutbound,
            DashboardWidget.outboundMode,
            DashboardWidget.networkTakeover,
            DashboardWidget.serviceStatus,
            DashboardWidget.memoryInfo,
          ],
      };

      expect(dashboardWidgetsFromJson(null), defaultDashboardWidgets);
      for (final entry in expectedByPlatform.entries) {
        final platform = entry.key;
        final shown = [
          for (final widget in defaultDashboardWidgets)
            if (widget.platforms.contains(platform)) widget,
        ];
        final addable = {
          for (final widget in DashboardWidget.values)
            if (widget.platforms.contains(platform) && !shown.contains(widget))
              widget,
        };
        expect(shown, entry.value, reason: 'shown on $platform');
        expect(addable, hiddenCards, reason: 'addable on $platform');
        expect(shown.toSet().intersection(addable), isEmpty);
      }

      // Manually added hidden cards remain intact when deserialized.
      expect(
        dashboardWidgetsFromJson([
          DashboardWidget.currentOutbound.name,
          for (final card in hiddenCards) card.name,
        ]),
        [DashboardWidget.currentOutbound, ...hiddenCards],
      );
    });

    test('coreGuardFor stays well above the default timeout', () {
      final guard = coreGuardFor(defaultDelayTestTimeout);
      expect(guard, const Duration(seconds: 9));
      expect(
        guard.inMilliseconds,
        greaterThan(defaultDelayTestTimeout * 2),
      );
      expect(delayTestGuardDuration, greaterThan(guard));
    });
  });
}
