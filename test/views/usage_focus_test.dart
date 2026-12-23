import 'package:drift/native.dart';
import 'package:fl_clash/database/usage.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/views/usage/usage.dart';
import 'package:fl_clash/views/usage/usage_all.dart';
import 'package:fl_clash/widgets/record.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app.dart';

final _noon = () {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day, 12);
}();

UsageSample _sample(
  String app, {
  required bool direct,
  required int up,
  int down = 1024,
  String node = 'HK',
}) => UsageSample(
  slot: _noon.toUtc(),
  app: app,
  domain: '$app.example',
  host: '',
  node: direct ? 'DIRECT' : node,
  direct: direct,
  up: up,
  down: down,
);

Future<void> _until(WidgetTester tester, bool Function() holds) async {
  for (var turn = 0; !holds(); turn++) {
    if (turn == 100) {
      fail('the expected state never came');
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}

bool _shows(Finder finder) => finder.evaluate().isNotEmpty;

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.runAsync(usageDatabase.close);
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  setUp(() {
    usageDatabase = UsageDatabase(NativeDatabase.memory());
  });

  testWidgets(
    'focusing proxy or direct filters rankings at DB level and forwards to all',
    (tester) async {
      tester.view.physicalSize = const Size(400, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.runAsync(
        () => usageDatabase.ingest(1, [
          for (var i = 0; i < 6; i++)
            _sample('directApp$i', direct: true, up: (10 + i) * 1024),
          for (var i = 0; i < 6; i++)
            _sample('proxyApp$i', direct: false, up: (1 + i) * 1024),
        ]),
      );

      await tester.pumpWidget(
        TestApp(
          overrides: [packageIconSourceProvider.overrideWithValue(null)],
          child: const UsageView(),
        ),
      );
      await _until(tester, () => _shows(find.text('directApp5')));

      expect(find.text('proxyApp5'), findsNothing);
      expect(find.text('All apps'), findsOneWidget);
      expect(find.text('12'), findsWidgets);

      final cards = find.byType(FigureCard);
      await tester.tap(cards.first);
      await _until(tester, () => _shows(find.text('proxyApp5')));
      await tester.pumpAndSettle();

      expect(find.text('Proxy only'), findsOneWidget);
      expect(find.text('directApp5'), findsNothing);
      expect(find.text('proxyApp5'), findsOneWidget);
      expect(find.text('proxyApp1'), findsOneWidget);
      expect(find.text('proxyApp0'), findsNothing);
      expect(find.text('6'), findsWidgets);

      await tester.tap(find.text('All apps'));
      await _until(
        tester,
        () => _shows(
          find.descendant(
            of: find.byType(UsageAllView),
            matching: find.text('proxyApp0'),
          ),
        ),
      );
      expect(find.text('Today · Proxy only'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(UsageAllView),
          matching: find.text('directApp5'),
        ),
        findsNothing,
      );

      Navigator.of(tester.element(find.byType(UsageAllView))).pop();
      await _until(tester, () => !_shows(find.byType(UsageAllView)));

      await tester.tap(cards.last);
      await _until(tester, () => _shows(find.text('directApp5')));
      await tester.pumpAndSettle();

      expect(find.text('Direct only'), findsOneWidget);
      expect(find.text('proxyApp5'), findsNothing);
      expect(find.text('directApp5'), findsOneWidget);

      await tester.tap(cards.last);
      await _until(tester, () => _shows(find.text('12')));
      await tester.pumpAndSettle();

      expect(find.text('Direct only'), findsNothing);
      expect(find.text('directApp5'), findsOneWidget);

      await _close(tester);
    },
  );
}
