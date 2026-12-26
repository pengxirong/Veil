import 'dart:io';

import 'package:fl_clash/common/common.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

void main() {
  group('PackageInfoExtension.ua', () {
    test('uses FlClash/v prefix and clash-verge regardless of app brand', () {
      final info = PackageInfo(
        appName: 'Veil',
        packageName: 'com.flclash.mod',
        version: '1.0.0',
        buildNumber: '2026124601',
      );

      expect(appName, 'Veil');
      expect(appUserAgentName, 'FlClash');
      expect(
        info.ua,
        'FlClash/v1.0.0 clash-verge Platform/${Platform.operatingSystem}',
      );
      expect(info.ua, startsWith('FlClash/v'));
      expect(info.ua, contains('clash-verge'));
      expect(info.ua, isNot(contains('Veil')));
      expect(info.ua, isNot(contains('FlClashMod')));
    });

    test('stays unaffected when PackageInfo.appName changes', () {
      final info = PackageInfo(
        appName: 'AnotherBrand',
        packageName: 'com.example.brand',
        version: '2.3.4',
        buildNumber: '42',
      );

      expect(info.ua, startsWith('FlClash/v2.3.4 '));
      expect(info.ua, contains('clash-verge'));
      expect(info.ua, isNot(contains('AnotherBrand')));
    });
  });
}
