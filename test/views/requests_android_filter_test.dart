import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/features/connection/connection_filter_bubble.dart';
import 'package:fl_clash/features/features.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/connection/requests.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fed_connection_book.dart';
import '../helpers/glyph_finders.dart';
import '../helpers/test_app.dart';
import '../helpers/test_profiles.dart';

const _phoneSize = Size(392, 852);

TrackerInfo _tracker({
  required int id,
  required String host,
  required List<String> chains,
  String process = 'Chrome',
  String network = 'tcp',
}) {
  return TrackerInfo(
    id: id,
    start: DateTime.utc(2026, 12, 7),
    metadata: Metadata(
      network: network,
      host: host,
      destinationIP: '1.1.1.1',
      destinationPort: '443',
      process: process,
    ),
    chains: chains,
    rule: 'DOMAIN',
    rulePayload: host,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ProviderContainer container;
  late FedConnectionBook book;

  setUp(() {
    book = FedConnectionBook();
    container = ProviderContainer(
      overrides: [
        profilesProvider.overrideWith(TestProfiles.new),
        connectionBookProvider.overrideWithValue(book),
      ],
    );
    globalState.container = container;
    container.read(viewSizeProvider.notifier).update((_) => _phoneSize);
  });

  tearDown(() => container.dispose());

  void seedRequests(List<TrackerInfo> requests) {
    final notifier = container.read(requestsProvider.notifier);
    notifier.value = ConnectionLog(500);
    notifier.addRequests(requests);
  }

  Future<void> pumpAndroidRequests(
    WidgetTester tester, {
    LiquidGlassQuality? liquidGlass = LiquidGlassQuality.ultra,
  }) async {
    container.read(viewSizeProvider.notifier).update((_) => _phoneSize);
    tester.view.physicalSize = _phoneSize;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TestApp(
          liquidGlass: liquidGlass,
          child: const RequestsView(useAndroidStyle: true),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  Future<void> teardownView(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
  }

  Finder inFilterRow(Finder finder) => find.descendant(
    of: find.byType(ConditionFilterRow<TrackerInfo, ConnectionStatus>),
    matching: finder,
  );

  Finder targetOf(String host) => find.descendant(
    of: find.byType(TrackerInfoItem),
    matching: find.textContaining(host),
  );

  testWidgets(
    'uses transparent GlassSegmentedSlider header, keeps sort picker, and '
    'switches between Connections and DNS',
    (tester) async {
      seedRequests([
        _tracker(id: 1, host: 'alpha.test', chains: const ['HK-01', 'Proxy']),
      ]);
      await pumpAndroidRequests(tester);

      expect(
        find.byType(GlassSegmentedSlider<RequestsSegment>),
        findsOneWidget,
      );
      expect(find.byType(SegmentedControl<RequestsSegment>), findsNothing);
      expect(inFilterRow(find.byGlyph(AppGlyphs.filter)), findsOneWidget);
      expect(inFilterRow(find.byGlyph(AppGlyphs.search)), findsOneWidget);
      expect(inFilterRow(find.byGlyph(AppGlyphs.add)), findsNothing);
      expect(
        inFilterRow(find.text(currentAppLocalizations.time)),
        findsOneWidget,
      );

      await tester.tap(find.text('DNS'));
      await tester.pumpAndSettle();

      expect(find.byType(DnsQueryList), findsOneWidget);
      await teardownView(tester);
    },
  );

  testWidgets(
    'filter funnel opens inline operator bubble, excludes quick chips, adds '
    'inline conditions without dialog, and resets',
    (tester) async {
      seedRequests([
        _tracker(
          id: 1,
          host: 'direct.test',
          chains: const ['DIRECT'],
          process: 'WeChat',
        ),
        _tracker(
          id: 2,
          host: 'proxy.test',
          chains: const ['HK-01', 'Proxy'],
          process: 'Chrome',
        ),
      ]);
      await pumpAndroidRequests(tester);

      await tester.tap(inFilterRow(find.byGlyph(AppGlyphs.filter)));
      await tester.pumpAndSettle();

      expect(find.text(currentAppLocalizations.addCondition), findsNothing);
      expect(
        find.descendant(
          of: find.byType(FilterBubbleShell),
          matching: find.byWidgetPredicate(
            (widget) => widget is GlassSegmentedSlider,
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.text(currentAppLocalizations.conditionContains),
        findsOneWidget,
      );
      expect(
        find.text(currentAppLocalizations.conditionNotContains),
        findsOneWidget,
      );
      expect(
        find.text(currentAppLocalizations.conditionEquals),
        findsOneWidget,
      );
      expect(
        find.text(currentAppLocalizations.conditionNotEquals),
        findsOneWidget,
      );
      expect(find.text(ConnectionRoute.direct.label), findsOneWidget);
      expect(find.text(ConnectionRoute.proxy.label), findsOneWidget);
      expect(find.text(ConnectionRoute.reject.label), findsNothing);

      await tester.tap(find.text(currentAppLocalizations.done));
      await tester.pumpAndSettle();

      seedRequests([
        _tracker(
          id: 1,
          host: 'direct.test',
          chains: const ['DIRECT'],
          process: 'WeChat',
        ),
        _tracker(
          id: 2,
          host: 'ads.test',
          chains: const ['REJECT-DROP', 'AdBlock'],
          process: 'Browser',
        ),
        _tracker(
          id: 3,
          host: 'proxy.test',
          chains: const ['HK-01', 'Proxy'],
          process: 'Chrome',
        ),
      ]);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();

      await tester.tap(inFilterRow(find.byGlyph(AppGlyphs.filter)));
      await tester.pumpAndSettle();

      expect(find.text(ConnectionRoute.reject.label), findsOneWidget);
      await tester.tap(find.text(ConnectionRoute.reject.label));
      await tester.pumpAndSettle();

      expect(targetOf('ads.test'), findsOneWidget);
      expect(targetOf('direct.test'), findsNothing);
      expect(targetOf('proxy.test'), findsNothing);
      expect(find.byType(ConditionBlock<TrackerInfo>), findsOneWidget);

      await tester.tap(find.text(currentAppLocalizations.reset));
      await tester.pumpAndSettle();

      expect(targetOf('direct.test'), findsOneWidget);
      expect(targetOf('ads.test'), findsOneWidget);
      expect(targetOf('proxy.test'), findsOneWidget);
      expect(find.byType(ConditionBlock<TrackerInfo>), findsNothing);

      // Switch to not-equals and exclude WeChat from the quick chips.
      await tester.tap(find.text(currentAppLocalizations.conditionNotEquals));
      await tester.pumpAndSettle();
      await tester.tap(find.text('WeChat'));
      await tester.pumpAndSettle();

      expect(targetOf('direct.test'), findsNothing);
      expect(targetOf('ads.test'), findsOneWidget);
      expect(targetOf('proxy.test'), findsOneWidget);

      await tester.tap(find.text(currentAppLocalizations.reset));
      await tester.pumpAndSettle();

      // Switch to contains and add an inline custom condition without a dialog.
      await tester.tap(find.text(currentAppLocalizations.conditionContains));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText), 'proxy');
      await tester.pump();
      await tester.tap(find.byGlyph(AppGlyphs.add));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(targetOf('proxy.test'), findsOneWidget);
      expect(targetOf('direct.test'), findsNothing);
      expect(targetOf('ads.test'), findsNothing);
      await teardownView(tester);
    },
  );

  testWidgets(
    'inline search expands beside filter funnel, filters rows, and collapses '
    'on close',
    (tester) async {
      seedRequests([
        _tracker(id: 1, host: 'github.com', chains: const ['HK-01', 'Proxy']),
        _tracker(id: 2, host: 'example.org', chains: const ['DIRECT']),
      ]);
      await pumpAndroidRequests(tester, liquidGlass: null);

      await tester.tap(inFilterRow(find.byGlyph(AppGlyphs.search)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expect(inFilterRow(find.byType(EditableText)), findsOneWidget);
      await tester.pumpAndSettle();

      final field = inFilterRow(find.byType(EditableText));
      expect(field, findsOneWidget);
      expect(inFilterRow(find.byGlyph(AppGlyphs.filter)), findsOneWidget);

      await tester.enterText(field, 'github');
      await tester.pump();

      expect(targetOf('github.com'), findsOneWidget);
      expect(targetOf('example.org'), findsNothing);

      await tester.tap(inFilterRow(find.byGlyph(AppGlyphs.close)));
      await tester.pumpAndSettle();

      expect(inFilterRow(find.byType(EditableText)), findsNothing);
      expect(targetOf('github.com'), findsOneWidget);
      expect(targetOf('example.org'), findsOneWidget);
      await teardownView(tester);
    },
  );
}
