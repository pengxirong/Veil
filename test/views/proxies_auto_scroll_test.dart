import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/views/proxies/tab.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/host_scaffold.dart';
import '../helpers/test_app.dart';
import '../helpers/test_profiles.dart';

List<Proxy> _proxies(int count, String prefix) => [
  for (var i = 0; i < count; i++) Proxy(name: '$prefix-$i', type: 'ss'),
];

void main() {
  testWidgets(
    'scrolls to selected proxy on initial entry and on tab switch',
    (tester) async {
      tester.view.physicalSize = const Size(400, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      ProxiesTabView.pageListStoreMap.clear();

      final groupA = Group(
        type: GroupType.Selector,
        name: 'GroupA',
        hidden: false,
        all: _proxies(40, 'A'),
        now: 'A-30',
      );
      final groupB = Group(
        type: GroupType.Selector,
        name: 'GroupB',
        hidden: false,
        all: _proxies(40, 'B'),
        now: 'B-35',
      );
      const profile = Profile(
        id: 1,
        currentGroupName: 'GroupA',
        selectedMap: {'GroupA': 'A-30', 'GroupB': 'B-35'},
        autoUpdateDuration: Duration.zero,
      );

      await tester.pumpWidget(
        TestApp(
          locale: const Locale('en'),
          overrides: [
            groupsProvider.overrideWithBuild((_, _) => [groupA, groupB]),
            profilesProvider.overrideWith(() => TestProfiles([profile])),
            currentProfileIdProvider.overrideWithBuild((_, _) => 1),
          ],
          child: const HostScaffold(body: ProxiesTabView()),
        ),
      );

      await tester.pumpAndSettle();
      final scrollableA = tester.state<ScrollableState>(
        find.descendant(
          of: find.byType(ProxyGroupView),
          matching: find.byType(Scrollable),
        ),
      );
      expect(scrollableA.position.pixels, greaterThan(0));

      await tester.tap(find.text('GroupB'));
      await tester.pumpAndSettle();
      final scrollableB = tester.state<ScrollableState>(
        find.descendant(
          of: find.byType(ProxyGroupView),
          matching: find.byType(Scrollable),
        ),
      );
      expect(scrollableB.position.pixels, greaterThan(0));
    },
  );

  testWidgets('skips auto-scroll when proxy search query is active', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    ProxiesTabView.pageListStoreMap.clear();

    final groupA = Group(
      type: GroupType.Selector,
      name: 'GroupA',
      hidden: false,
      all: _proxies(40, 'A'),
      now: 'A-30',
    );
    const profile = Profile(
      id: 1,
      currentGroupName: 'GroupA',
      selectedMap: {'GroupA': 'A-30'},
      autoUpdateDuration: Duration.zero,
    );

    await tester.pumpWidget(
      TestApp(
        locale: const Locale('en'),
        overrides: [
          groupsProvider.overrideWithBuild((_, _) => [groupA]),
          profilesProvider.overrideWith(() => TestProfiles([profile])),
          currentProfileIdProvider.overrideWithBuild((_, _) => 1),
          queryProvider(QueryTag.proxies).overrideWithBuild((_, _) => 'A-'),
        ],
        child: const HostScaffold(body: ProxiesTabView()),
      ),
    );

    await tester.pumpAndSettle();
    final scrollable = tester.state<ScrollableState>(
      find.descendant(
        of: find.byType(ProxyGroupView),
        matching: find.byType(Scrollable),
      ),
    );
    expect(scrollable.position.pixels, equals(0));
  });
}
