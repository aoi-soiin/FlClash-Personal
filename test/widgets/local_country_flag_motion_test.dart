import 'dart:async';

import 'package:fl_clash/widgets/local_country_flag.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app.dart';

const _loadWait = Duration(milliseconds: 250);

class _HoldableFlagBundle extends CachingAssetBundle {
  Completer<void>? holdNext;

  @override
  Future<ByteData> load(String key) async {
    final gate = holdNext;
    if (gate != null && key.startsWith('assets/images/flags/')) {
      await gate.future;
    }
    return rootBundle.load(key);
  }
}

Widget _flagHarness({
  String? countryCode,
  bool refreshing = false,
  CountryFlagSignalState signalState = CountryFlagSignalState.none,
  AssetBundle? bundle,
}) {
  final child = TestApp(
    child: Center(
      child: LocalCountryFlag(
        countryCode: countryCode,
        size: 40,
        refreshing: refreshing,
        signalState: signalState,
        fallback: const SizedBox(key: ValueKey('fallback')),
        placeholder: const LocalCountryFlagPlaceholder(size: 40),
      ),
    ),
  );
  if (bundle == null) return child;
  return DefaultAssetBundle(bundle: bundle, child: child);
}

void main() {
  testWidgets('keeps previous flag visible while next flag loads and flips', (
    tester,
  ) async {
    final bundle = _HoldableFlagBundle();
    await tester.pumpWidget(_flagHarness(countryCode: 'GB', bundle: bundle));
    await tester.runAsync(() => Future<void>.delayed(_loadWait));
    await tester.pumpAndSettle();

    expect(find.byType(LocalCountryFlagPlaceholder), findsNothing);
    expect(find.bySemanticsLabel('GB'), findsOneWidget);

    final gate = Completer<void>();
    bundle.holdNext = gate;
    await tester.pumpWidget(
      _flagHarness(countryCode: 'CA', refreshing: true, bundle: bundle),
    );
    await tester.pump(const Duration(milliseconds: 80));

    expect(find.byType(LocalCountryFlagPlaceholder), findsNothing);
    expect(tester.binding.hasScheduledFrame, isTrue);

    gate.complete();
    bundle.holdNext = null;
    await tester.runAsync(() => Future<void>.delayed(_loadWait));
    await tester.pump();
    await tester.pumpWidget(
      _flagHarness(countryCode: 'CA', refreshing: false, bundle: bundle),
    );
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('CA'), findsOneWidget);
    expect(find.byType(LocalCountryFlagPlaceholder), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('magnetic hover tilts while refreshing and settles cleanly', (
    tester,
  ) async {
    await tester.pumpWidget(_flagHarness(countryCode: 'JP', refreshing: false));
    await tester.runAsync(() => Future<void>.delayed(_loadWait));
    await tester.pumpAndSettle();

    await tester.pumpWidget(_flagHarness(countryCode: 'JP', refreshing: true));
    await tester.pump(const Duration(milliseconds: 180));
    expect(tester.binding.hasScheduledFrame, isTrue);

    await tester.pumpWidget(_flagHarness(countryCode: 'JP', refreshing: false));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('JP'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduced motion snaps country change without scheduled frames', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    await tester.pumpWidget(_flagHarness(countryCode: 'GB'));
    await tester.runAsync(() => Future<void>.delayed(_loadWait));
    await tester.pump();
    expect(find.bySemanticsLabel('GB'), findsOneWidget);

    await tester.pumpWidget(_flagHarness(countryCode: 'JP', refreshing: true));
    await tester.runAsync(() => Future<void>.delayed(_loadWait));
    await tester.pump();

    expect(find.bySemanticsLabel('JP'), findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'signal failed retries, shakes on repeat failure, then flips to flag',
    (tester) async {
      await tester.pumpWidget(
        _flagHarness(signalState: CountryFlagSignalState.failed),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ClipRSuperellipse), findsOneWidget);
      expect(tester.binding.hasScheduledFrame, isFalse);

      await tester.pumpWidget(
        _flagHarness(
          signalState: CountryFlagSignalState.probing,
          refreshing: true,
        ),
      );
      await tester.pump(const Duration(milliseconds: 120));
      expect(tester.binding.hasScheduledFrame, isTrue);

      await tester.pumpWidget(
        _flagHarness(signalState: CountryFlagSignalState.failed),
      );
      await tester.pump(const Duration(milliseconds: 60));
      expect(tester.binding.hasScheduledFrame, isTrue);
      await tester.pumpAndSettle();
      expect(tester.binding.hasScheduledFrame, isFalse);

      await tester.pumpWidget(
        _flagHarness(
          signalState: CountryFlagSignalState.probing,
          refreshing: true,
        ),
      );
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pumpWidget(_flagHarness(countryCode: 'JP'));
      await tester.runAsync(() => Future<void>.delayed(_loadWait));
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel('JP'), findsOneWidget);
      expect(tester.binding.hasScheduledFrame, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'reduced motion keeps signal probing and failure transitions static',
    (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );

      await tester.pumpWidget(
        _flagHarness(
          signalState: CountryFlagSignalState.probing,
          refreshing: true,
        ),
      );
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isFalse);

      await tester.pumpWidget(
        _flagHarness(signalState: CountryFlagSignalState.failed),
      );
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isFalse);
      expect(tester.takeException(), isNull);
    },
  );
}
