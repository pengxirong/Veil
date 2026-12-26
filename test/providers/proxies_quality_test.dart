import 'package:fl_clash/common/constant.dart';
import 'package:fl_clash/core/controller.dart';
import 'package:fl_clash/core/interface.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockCore extends Mock implements CoreHandlerInterface {}

void main() {
  setUpAll(() {
    registerFallbackValue(
      const QualityTestParams(
        proxyName: 'DIRECT',
        testUrl: defaultTestUrl,
        timeout: 5000,
      ),
    );
  });

  test('resolves selected node and clamps count within allowed bounds', () async {
    final core = _MockCore();
    when(() => core.testProxyQuality(any())).thenAnswer(
      (_) async => const ProxyQualityResult(
        name: 'HK-01',
        url: defaultTestUrl,
        firstHandshakeMs: 120,
        avgRttMs: 105,
        successCount: 3,
        totalCount: 3,
      ),
    );
    final container = ProviderContainer(
      overrides: [
        coreHandlerProvider.overrideWithValue(CoreController.scoped(core)),
        groupsProvider.overrideWithBuild(
          (_, _) => [
            const Group(
              type: GroupType.Selector,
              name: 'Proxy',
              all: [Proxy(name: 'HK-01', type: 'ss')],
              now: 'HK-01',
            ),
          ],
        ),
        profilesProvider.overrideWithBuild(
          (_, _) => const [
            Profile(
              id: 1,
              selectedMap: {'Proxy': 'HK-01'},
              autoUpdateDuration: Duration.zero,
            ),
          ],
        ),
        currentProfileIdProvider.overrideWithBuild((_, _) => 1),
      ],
    );
    addTearDown(container.dispose);

    final result = await container
        .read(proxiesActionProvider.notifier)
        .testProxyQuality(
          const Proxy(name: 'Proxy', type: 'Selector'),
          count: 99,
        );

    final captured =
        verify(() => core.testProxyQuality(captureAny())).captured.single
            as QualityTestParams;
    expect(captured.proxyName, 'HK-01');
    expect(captured.count, maxQualityTestCount);
    expect(result.firstHandshakeMs, 120);
    expect(result.avgRttMs, 105);
    expect(result.successCount, 3);
    expect(result.totalCount, 3);
  });

  test('clamps count below one to one', () async {
    final core = _MockCore();
    when(() => core.testProxyQuality(any())).thenAnswer(
      (_) async => const ProxyQualityResult(
        name: 'SG-01',
        url: defaultTestUrl,
        successCount: 0,
        totalCount: 1,
        error: 'timeout',
      ),
    );
    final container = ProviderContainer(
      overrides: [
        coreHandlerProvider.overrideWithValue(CoreController.scoped(core)),
        profilesProvider.overrideWithBuild((_, _) => const []),
        currentProfileIdProvider.overrideWithBuild((_, _) => null),
      ],
    );
    addTearDown(container.dispose);

    final result = await container
        .read(proxiesActionProvider.notifier)
        .testProxyQuality(const Proxy(name: 'SG-01', type: 'ss'), count: -2);

    final captured =
        verify(() => core.testProxyQuality(captureAny())).captured.single
            as QualityTestParams;
    expect(captured.count, 1);
    expect(result.error, 'timeout');
  });
}
