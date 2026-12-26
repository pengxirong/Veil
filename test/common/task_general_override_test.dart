import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

const _profile = <String, dynamic>{
  'unified-delay': false,
  'tcp-concurrent': false,
  'ipv6': true,
  'geodata-loader': 'standard',
};

Future<YamlMap> _configOf(PatchClashConfig patchConfig) async {
  final result = await makeRealProfileTask(
    MakeRealProfileState(
      profilesPath: '/profiles',
      profileId: 1,
      rawConfig: _profile,
      realPatchConfig: patchConfig,
      overrides: const ProfileOverrides(),
      appendSystemDns: false,
      proxyGroups: const [],
      rules: const [],
      addedRules: const [],
      defaultUA: 'FlClash-Test',
    ),
  );
  return loadYaml(result.yaml) as YamlMap;
}

void main() {
  test('leaves the profile alone without picked keys', () async {
    final config = await _configOf(
      const PatchClashConfig(generalOverrideKeys: {}),
    );

    for (final MapEntry(:key, :value) in _profile.entries) {
      expect(config[key], value, reason: key);
    }
  });

  test('applies the default general overrides without test-url', () async {
    // Every key starts opposite to the factory default so dropping any key
    // from defaultGeneralOverrideKeys breaks this test.
    final result = await makeRealProfileTask(
      const MakeRealProfileState(
        profilesPath: '/profiles',
        profileId: 1,
        rawConfig: {
          'unified-delay': false,
          'tcp-concurrent': true,
          'ipv6': true,
          'geodata-loader': 'memconservative',
        },
        realPatchConfig: PatchClashConfig(),
        overrides: ProfileOverrides(),
        appendSystemDns: false,
        proxyGroups: [],
        rules: [],
        addedRules: [],
        defaultUA: 'FlClash-Test',
      ),
    );
    final config = loadYaml(result.yaml) as YamlMap;

    expect(config['unified-delay'], true);
    expect(config['tcp-concurrent'], false);
    expect(config['ipv6'], false);
    expect(config['geodata-loader'], 'standard');
    expect(config.containsKey('test-url'), isFalse);
  });

  test('replaces only the picked keys', () async {
    final config = await _configOf(
      const PatchClashConfig(
        tcpConcurrent: true,
        geodataLoader: GeodataLoader.memconservative,
        generalOverrideKeys: {
          GeneralOverrideKey.tcpConcurrent,
          GeneralOverrideKey.geodataLoader,
        },
      ),
    );

    expect(config['tcp-concurrent'], true);
    expect(config['geodata-loader'], 'memconservative');
    expect(config['unified-delay'], false);
    expect(config['ipv6'], true);
  });

  test('keeps the test URL out of the profile', () async {
    final config = await _configOf(
      const PatchClashConfig(
        testUrl: 'https://probe.test/204',
        generalOverrideKeys: {GeneralOverrideKey.testUrl},
      ),
    );

    expect(config.containsKey('test-url'), isFalse);
  });
}
