import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/config/dns.dart';
import 'package:fl_clash/views/tools.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/glyph_finders.dart';
import '../helpers/mitm_fakes.dart';
import '../helpers/test_app.dart';
import '../helpers/test_profiles.dart';

const _phoneSize = Size(392, 852);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ProviderContainer container;

  setUp(() {
    container = ProviderContainer(
      overrides: [
        noMitmCertificate,
        profilesProvider.overrideWith(TestProfiles.new),
      ],
    );
    globalState.container = container;
    container.read(viewSizeProvider.notifier).update((_) => _phoneSize);
  });

  tearDown(() => container.dispose());

  Future<void> pumpTools(WidgetTester tester) async {
    tester.view.physicalSize = _phoneSize;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const TestApp(child: ToolsView()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'top-right search button filters tools and sub-settings, opens target '
    'page, and restores full list on exit',
    (tester) async {
      await pumpTools(tester);

      final searchButton = find.descendant(
        of: find.byType(AppBar),
        matching: find.byGlyph(AppGlyphs.search),
      );
      expect(searchButton, findsOneWidget);

      await tester.tap(searchButton);
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(EditableText), 'DNS');
      await tester.pumpAndSettle();

      final dnsRow = find.descendant(
        of: find.byType(PrismListView),
        matching: find.text('DNS'),
      );
      expect(dnsRow, findsOneWidget);
      expect(find.text(currentAppLocalizations.coreGroup), findsWidgets);
      expect(find.text(currentAppLocalizations.disclaimer), findsNothing);

      await tester.tap(dnsRow);
      await tester.pumpAndSettle();

      expect(find.byType(DnsView), findsOneWidget);

      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.pop();
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(EditableText), 'zzz_no_match_zzz');
      await tester.pumpAndSettle();
      expect(find.byType(NullStatus), findsOneWidget);

      final closeButton = find.byTooltip(
        UiLocalizations.of(tester.element(find.byType(ToolsView))).cancel,
      );
      await tester.tap(closeButton);
      await tester.pumpAndSettle();

      expect(find.text(currentAppLocalizations.coreGroup), findsOneWidget);
      expect(find.text(currentAppLocalizations.mitm), findsOneWidget);
    },
  );
}
