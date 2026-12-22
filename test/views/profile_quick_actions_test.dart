import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/views/profiles/edit.dart';
import 'package:fl_clash/views/profiles/profiles.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart';

import '../helpers/host_scaffold.dart';
import '../helpers/test_app.dart';

void main() {
  const remoteProfile = Profile(
    id: 1,
    type: ProfileType.url,
    label: 'Remote Sub',
    url: 'https://example.com/sub.yaml',
    autoUpdateDuration: Duration.zero,
  );

  Future<ProviderContainer> mountCard(
    WidgetTester tester, {
    Profile profile = remoteProfile,
    bool disableAnimations = false,
    bool isUpdating = false,
    LiquidGlassQuality? liquidGlass,
  }) async {
    setTestView(tester, const Size(390, 844));
    if (disableAnimations) {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
    }
    final container = ProviderContainer(
      overrides: [
        if (isUpdating)
          isUpdatingProvider(profile.updatingKey).overrideWithValue(true),
      ],
    );
    addTearDown(container.dispose);
    globalState.container = container;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TestApp(
          liquidGlass: liquidGlass,
          child: HostScaffold(
            body: Center(
              child: SizedBox(
                width: 350,
                height: 96,
                child: ProfileItem(
                  profile: profile,
                  groupValue: profile.id,
                  onChanged: (_) {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    return container;
  }

  testWidgets('touch long press opens quick-action capsule and dismisses', (
    tester,
  ) async {
    await mountCard(tester);

    await tester.longPress(find.byType(ProfileItem));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Edit'), findsOneWidget);
    expect(find.byTooltip('Extend'), findsOneWidget);
    expect(find.byTooltip('Sync'), findsOneWidget);
    expect(find.byTooltip('More'), findsOneWidget);
    expect(find.byTooltip('Delete'), findsOneWidget);

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Edit'), findsNothing);
    expect(find.byTooltip('Delete'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('quick-action capsule opens More submenu and runs Edit', (
    tester,
  ) async {
    await mountCard(tester);

    await tester.longPress(find.byType(ProfileItem));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();

    expect(find.text('Runtime config'), findsOneWidget);
    expect(find.text('Copy link'), findsOneWidget);
    expect(find.text('QR code'), findsOneWidget);
    expect(find.text('Export file'), findsOneWidget);

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();

    expect(find.byType(EditProfileView), findsOneWidget);
  });

  testWidgets('quick-action popover is disabled while profile is updating', (
    tester,
  ) async {
    await mountCard(tester, isUpdating: true);

    await tester.longPress(find.byType(ProfileItem));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byTooltip('Edit'), findsNothing);
    expect(find.byTooltip('Delete'), findsNothing);
  });

  testWidgets('quick-action popover respects reduced motion', (tester) async {
    await mountCard(tester, disableAnimations: true);

    await tester.longPress(find.byType(ProfileItem));
    await tester.pump();

    expect(find.byTooltip('Edit'), findsOneWidget);
    expect(find.byTooltip('Delete'), findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isFalse);

    await tester.tapAt(const Offset(10, 10));
    await tester.pump();
    await tester.pump();

    expect(find.byTooltip('Edit'), findsNothing);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets(
    'quick-action capsule renders LiquidGlass when glass is enabled',
    (tester) async {
      await mountCard(tester, liquidGlass: LiquidGlassQuality.ultra);

      await tester.longPress(find.byType(ProfileItem));
      await tester.pumpAndSettle();

      expect(find.byType(LiquidGlass), findsOneWidget);
      expect(find.byTooltip('Edit'), findsOneWidget);
      expect(find.byTooltip('Delete'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
