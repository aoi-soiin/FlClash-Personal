import 'package:fl_clash/widgets/rolling_figure.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart';

import '../helpers/test_app.dart';

Future<void> _pumpFigure(
  WidgetTester tester, {
  required int value,
  required String label,
  bool disableAnimations = false,
  bool wrapIntrinsicHeight = false,
}) async {
  Widget body = Builder(
    builder: (context) => RollingFigure(
      value: value,
      label: label,
      style: AppTextStyle.title1.of(context, emphasized: true).toTabular,
      unitStyle: AppTextStyle.footnote.of(context),
    ),
  );
  if (wrapIntrinsicHeight) {
    body = IntrinsicHeight(child: Center(child: body));
  } else {
    body = Center(child: body);
  }
  await tester.pumpWidget(
    TestApp(
      child: MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: body,
      ),
    ),
  );
}

bool _isRolling(WidgetTester tester, Finder textFinder) {
  final rollingAncestors = find.ancestor(
    of: textFinder,
    matching: find.byType(FractionalTranslation),
  );
  return rollingAncestors.evaluate().isNotEmpty;
}

FractionalTranslation _translationOf(WidgetTester tester, String glyph) {
  return tester.widget<FractionalTranslation>(
    find
        .ancestor(
          of: find.text(glyph).first,
          matching: find.byType(FractionalTranslation),
        )
        .first,
  );
}

ImageFiltered _blurOf(WidgetTester tester, String glyph) {
  return tester.widget<ImageFiltered>(
    find
        .ancestor(
          of: find.text(glyph).first,
          matching: find.byType(ImageFiltered),
        )
        .first,
  );
}

void main() {
  testWidgets('anchors decimal point and shared unit suffix without clipping', (
    tester,
  ) async {
    await _pumpFigure(tester, value: 41400, label: '41.4 MB');
    await tester.pumpAndSettle();

    await _pumpFigure(tester, value: 15310000, label: '15.31 GB');
    await tester.pump(const Duration(milliseconds: 120));

    expect(
      find.descendant(
        of: find.byType(RollingFigure),
        matching: find.byType(ClipRect),
      ),
      findsNothing,
    );
    expect(_isRolling(tester, find.text('.')), isFalse);
    expect(_isRolling(tester, find.text('B')), isFalse);
    expect(
      find.descendant(
        of: find.byType(RollingFigure),
        matching: find.byType(ImageFiltered),
      ),
      findsWidgets,
    );

    await tester.pumpAndSettle();
    expect(find.text('15.31 GB'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(RollingFigure),
        matching: find.byType(ImageFiltered),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byType(RollingFigure),
        matching: find.byType(FractionalTranslation),
      ),
      findsNothing,
    );
  });

  testWidgets('staggers rolling wave from left to right', (tester) async {
    await _pumpFigure(tester, value: 41400, label: '41.4 MB');
    await tester.pumpAndSettle();

    await _pumpFigure(tester, value: 15310000, label: '15.31 GB');
    await tester.pump(const Duration(milliseconds: 50));

    expect(_translationOf(tester, '4').translation.dy, greaterThan(0));
    expect(_blurOf(tester, '4').enabled, isTrue);
    expect(_translationOf(tester, 'M').translation.dy, 0);
    expect(_blurOf(tester, 'M').enabled, isFalse);

    await tester.pump(const Duration(milliseconds: 180));
    expect(_translationOf(tester, 'G').translation.dy, lessThan(0));
    expect(_blurOf(tester, 'G').enabled, isTrue);

    await tester.pumpAndSettle();
    expect(find.text('15.31 GB'), findsOneWidget);
  });

  testWidgets('rolls uniformly top-down for both increases and decreases', (
    tester,
  ) async {
    await _pumpFigure(tester, value: 41400, label: '41.4 MB');
    await tester.pumpAndSettle();

    await _pumpFigure(tester, value: 15310000, label: '15.31 GB');
    await tester.pump(const Duration(milliseconds: 80));
    expect(_translationOf(tester, '4').translation.dy, greaterThan(0));
    expect(_translationOf(tester, '1').translation.dy, lessThan(0));
    await tester.pumpAndSettle();

    await _pumpFigure(tester, value: 41400, label: '41.4 MB');
    await tester.pump(const Duration(milliseconds: 80));
    expect(_translationOf(tester, '1').translation.dy, greaterThan(0));
    expect(_translationOf(tester, '4').translation.dy, lessThan(0));
    await tester.pumpAndSettle();
  });

  testWidgets('keeps unchanged digits stationary and smoothly glides width', (
    tester,
  ) async {
    await _pumpFigure(tester, value: 24900, label: '24.9 MB');
    await tester.pumpAndSettle();

    await _pumpFigure(tester, value: 13920000, label: '13.92 GB');
    await tester.pump(const Duration(milliseconds: 100));
    expect(_isRolling(tester, find.text('.')), isFalse);
    expect(_isRolling(tester, find.text('9')), isFalse);
    expect(_isRolling(tester, find.text('B')), isFalse);
    await tester.pumpAndSettle();

    await _pumpFigure(tester, value: 0, label: '0 B');
    await tester.pumpAndSettle();
    final compactWidth = tester.getSize(find.byType(RollingFigure)).width;

    await _pumpFigure(tester, value: 41400, label: '41.4 MB');
    await tester.pump(const Duration(milliseconds: 130));
    final midWidth = tester.getSize(find.byType(RollingFigure)).width;
    await tester.pumpAndSettle();
    final fullWidth = tester.getSize(find.byType(RollingFigure)).width;

    expect(midWidth, greaterThan(compactWidth));
    expect(midWidth, lessThan(fullWidth));
  });

  testWidgets(
    'supports IntrinsicHeight, rapid updates and disabled animations',
    (tester) async {
      await _pumpFigure(
        tester,
        value: 1024,
        label: '1 KB',
        wrapIntrinsicHeight: true,
      );
      await tester.pumpAndSettle();

      await _pumpFigure(
        tester,
        value: 1048576,
        label: '1 MB',
        wrapIntrinsicHeight: true,
      );
      await tester.pump(const Duration(milliseconds: 30));
      await _pumpFigure(
        tester,
        value: 1024,
        label: '1 KB',
        wrapIntrinsicHeight: true,
      );
      await tester.pump();
      expect(find.text('1 KB'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(RollingFigure),
          matching: find.byType(FractionalTranslation),
        ),
        findsNothing,
      );

      await _pumpFigure(
        tester,
        value: 4096,
        label: '4 KB',
        disableAnimations: true,
      );
      expect(find.text('4 KB'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(RollingFigure),
          matching: find.byType(FractionalTranslation),
        ),
        findsNothing,
      );
    },
  );
}
