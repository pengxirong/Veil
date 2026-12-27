import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

void main() {
  group('Linux packaging teardown', () {
    for (final format in ['deb', 'rpm']) {
      test('$format removes the Helper unit only on a real uninstall', () {
        final config =
            loadYaml(
                  File(
                    'linux/packaging/$format/make_config.yaml',
                  ).readAsStringSync(),
                )
                as YamlMap;
        final scripts = (config['postuninstall_scripts'] as YamlList)
            .cast<String>();

        expect(scripts.first, contains('exit 0'));
        expect(
          scripts,
          contains('rm -f /etc/systemd/system/flclash-helper.service'),
        );
        expect(
          scripts.any((script) => script.contains('systemctl daemon-reload')),
          isTrue,
        );
      });
    }
  });

  test('rpm keeps the Core bytes the Helper was built against', () {
    final config =
        loadYaml(
              File('linux/packaging/rpm/make_config.yaml').readAsStringSync(),
            )
            as YamlMap;
    final macros = (config['spec_macros'] as YamlList).cast<String>();

    expect(macros, contains('%global debug_package %{nil}'));
    expect(macros, contains('%global __os_install_post %{nil}'));
  });

  group('Windows packaging metadata', () {
    test('uses Veil publisher metadata and keeps coexistence identifiers', () {
      final config =
          loadYaml(
                File('windows/packaging/exe/make_config.yaml')
                    .readAsStringSync(),
              )
              as YamlMap;

      expect(config['app_id'], '7C323B89-DF73-4F48-A6DC-82DBC40B4C60');
      expect(config['app_name'], 'FlClashMod');
      expect(config['display_name'], 'Veil');
      expect(config['executable_name'], 'FlClashMod.exe');
      expect(config['publisher'], 'pengxirong');
      expect(config['publisher_url'], 'https://github.com/pengxirong/Veil');
      for (final value in config.values) {
        final lower = value.toString().toLowerCase();
        expect(lower, isNot(contains('chen08209')));
        expect(lower, isNot(contains('github.com/chen08209/flclash')));
      }

      final iss = File('windows/packaging/exe/inno_setup.iss')
          .readAsStringSync();
      expect(iss, contains('AppPublisher={{PUBLISHER_NAME}}'));
      expect(iss, contains('AppPublisherURL={{PUBLISHER_URL}}'));
      expect(iss, contains('AppSupportURL={{PUBLISHER_URL}}'));
      expect(iss, contains('AppUpdatesURL={{PUBLISHER_URL}}'));
    });
  });
}
