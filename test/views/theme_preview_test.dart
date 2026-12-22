import 'package:fl_clash/providers/app.dart';
import 'package:fl_clash/providers/database.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/views/theme.dart';
import 'package:fl_clash/views/theme_preview.dart';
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

  Future<void> pumpThemeView(WidgetTester tester, [double width = 1400]) async {
    tester.view.physicalSize = Size(width, 2400);
    container.read(viewSizeProvider.notifier).value = tester.view.physicalSize;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const TestApp(child: ThemeView()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the preview switches to the destination tapped', (tester) async {
    await pumpThemeView(tester);
    Finder inPreview(Type type) => find.descendant(
      of: find.byType(ThemeLivePreview),
      matching: find.byType(type),
    );
    int selected() => tester.widget<MiniScreen>(inPreview(MiniScreen)).selected;

    for (final destination in [2, 1]) {
      await tester.tap(inPreview(GestureDetector).at(destination));
      await tester.pumpAndSettle();
      expect(selected(), destination);
    }
  });
}
