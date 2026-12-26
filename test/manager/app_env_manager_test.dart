import 'package:fl_clash/manager/app_manager.dart';
import 'package:fl_clash/providers/app.dart';
import 'package:fl_clash/state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    globalState.appEnv = 'stable';
  });

  Future<void> pump(WidgetTester tester, {required bool safeMode}) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [safeModeProvider.overrideWithValue(safeMode)],
        child: const Directionality(
          textDirection: TextDirection.ltr,
          child: AppEnvManager(child: SizedBox(key: Key('child'))),
        ),
      ),
    );
  }

  testWidgets('a stable build carries no banner', (tester) async {
    globalState.appEnv = 'stable';
    await pump(tester, safeMode: false);

    expect(find.byKey(const Key('child')), findsOneWidget);
    expect(find.byType(Banner), findsNothing);
  });

  testWidgets('a pre-release build carries no banner outside safe mode', (
    tester,
  ) async {
    addTearDown(() => globalState.appEnv = 'stable');
    globalState.appEnv = 'pre';
    await pump(tester, safeMode: false);

    expect(find.byKey(const Key('child')), findsOneWidget);
    expect(find.byType(Banner), findsNothing);
  });

  testWidgets('a safe mode build is bannered on any channel', (tester) async {
    addTearDown(() => globalState.appEnv = 'stable');
    for (final env in ['stable', 'pre']) {
      globalState.appEnv = env;
      await pump(tester, safeMode: true);

      final banner = tester.widget<Banner>(find.byType(Banner));
      expect(banner.message, 'SAFE MODE');
      expect(find.byKey(const Key('child')), findsOneWidget);
    }
  });
}
