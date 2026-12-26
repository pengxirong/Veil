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
      expect(tun.stack, TunStack.mixed);
      expect(defaultTunMtu, 1500);
      expect(tun.mtu, 1500);
      expect(defaultProfileTun.mtu, 1500);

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

      // Unchanged Network defaults.
      expect(vpn.enable, true);
      expect(network.systemProxy, true);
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
      expect(patchFromEmpty, patchConst);
      expect(patchFromNull, patchConst);
      expect(patchFromEmpty, defaultClashConfig);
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
      expect(tunFromEmpty, tunConst);
      expect(tunFromNull, tunConst);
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
        'networkProps': {'bypassPrivateRoute': true},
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
          'tun': {'stack': 'mips', 'mtu': 9000},
        },
      });

      expect(config.appSettingProps.delayTestTimeout, 8000);
      expect(config.networkProps.bypassPrivateRoute, true);
      expect(config.vpnProps.systemProxy, true);
      expect(config.vpnProps.allowBypass, true);
      expect(config.vpnProps.dnsHijacking, false);
      expect(config.patchClashConfig.tun.stack, TunStack.mips);
      expect(config.patchClashConfig.tun.mtu, 9000);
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
      expect(Tun.fromJson({'stack': null}).stack, TunStack.mixed);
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
