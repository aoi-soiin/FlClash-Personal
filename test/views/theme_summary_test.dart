import 'package:fl_clash/providers/app.dart';
import 'package:fl_clash/providers/database.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/views/theme.dart';
import 'package:fl_clash/views/theme_preview.dart';
import 'package:fl_clash/views/theme_summary.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app.dart';
import '../helpers/test_profiles.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ProviderContainer container;

  setUp(() {
    container = ProviderContainer(
      overrides: [profilesProvider.overrideWith(TestProfiles.new)],
    );
    globalState.container = container;
  });

  tearDown(() => container.dispose());

  Finder settingText(String text) =>
      find.descendant(of: find.byType(ListView), matching: find.text(text));

  Finder summaryText(String text) =>
      find.descendant(of: find.byType(ThemeSummary), matching: find.text(text));

  Future<void> pumpTheme(WidgetTester tester, Size size) async {
    container.read(viewSizeProvider.notifier).value = size;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const TestApp(child: ThemeView()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('pins top preview header while settings scroll underneath', (
    tester,
  ) async {
    await pumpTheme(tester, const Size(400, 860));

    final before = tester.getRect(find.byType(ThemeLivePreview));
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pumpAndSettle();
    final after = tester.getRect(find.byType(ThemeLivePreview));

    expect(after, before);
    final mini = tester.widget<MiniScreen>(
      find.descendant(
        of: find.byType(ThemeLivePreview),
        matching: find.byType(MiniScreen),
      ),
    );
    expect(mini.dashboardWidgets, isNotEmpty);
  });

  testWidgets(
    'summary reflects theme mode, pure black, capsule side, glass, animation and icons',
    (tester) async {
      await pumpTheme(tester, const Size(1400, 2400));

      expect(summaryText('Auto'), findsOneWidget);
      expect(summaryText('Floating'), findsOneWidget);
      expect(summaryText('None'), findsOneWidget);
      expect(summaryText('Fade'), findsOneWidget);
      expect(summaryText('Filled icons'), findsNothing);

      await tester.tap(settingText('Dark'));
      await tester.pumpAndSettle();
      await tester.tap(settingText('Pure black'));
      await tester.pumpAndSettle();
      expect(summaryText('Dark · Pure black'), findsOneWidget);

      await tester.tap(settingText('Capsule'));
      await tester.pumpAndSettle();
      expect(summaryText('Capsule · Right'), findsOneWidget);
      final mini = tester.widget<MiniScreen>(
        find.descendant(
          of: find.byType(ThemeLivePreview),
          matching: find.byType(MiniScreen),
        ),
      );
      expect(mini.compactBar, isTrue);
      expect(mini.compactBarOnRight, isTrue);

      await tester.tap(settingText('Filled icons'));
      await tester.pumpAndSettle();
      expect(summaryText('Filled icons'), findsOneWidget);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}
