import 'package:flutter/widgets.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:fl_clash/widgets/local_country_flag.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart' show SvgStringLoader, svg;
import 'package:vector_graphics/vector_graphics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart';

class _FlagBundle extends CachingAssetBundle {
  _FlagBundle({this.fail = false, this.corrupt = false});

  final bool fail;
  final bool corrupt;
  final requested = <String>[];

  @override
  Future<ByteData> load(String key) async {
    requested.add(key);
    if (key == 'AssetManifest.bin') {
      return const StandardMessageCodec().encodeMessage(<String, Object?>{})!;
    }
    if (fail) throw FlutterError('Missing flag asset');
    if (corrupt) return ByteData.sublistView(Uint8List.fromList([1, 2, 3]));
    return ByteData.sublistView(File(key).readAsBytesSync());
  }
}

class _DelayedFlagBundle extends _FlagBundle {
  _DelayedFlagBundle({this.raster = false});

  final bool raster;
  final pending = Completer<ByteData>();

  @override
  Future<ByteData> load(String key) {
    if (!key.endsWith(raster ? '.png' : '.vec')) return super.load(key);
    requested.add(key);
    return pending.future;
  }
}

Future<Uint8List> _pixels(PictureInfo picture) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.scale(120 / picture.size.width, 80 / picture.size.height);
  canvas.drawPicture(picture.picture);
  final scaled = recorder.endRecording();
  final image = await scaled.toImage(120, 80);
  final bytes = await image.toByteData();
  image.dispose();
  scaled.dispose();
  return bytes!.buffer.asUint8List();
}

Widget _app(
  String? code,
  _FlagBundle bundle, {
  bool refreshing = false,
  bool disableAnimations = false,
}) => PrismApp(
  home: DefaultAssetBundle(
    bundle: bundle,
    child: MediaQuery(
      data: MediaQueryData(disableAnimations: disableAnimations),
      child: Center(
        child: LocalCountryFlag(
          countryCode: code,
          size: 40,
          refreshing: refreshing,
          fallback: Text(code ?? 'original empty state'),
        ),
      ),
    ),
  ),
);

Future<void> _load(WidgetTester tester, String code, _FlagBundle bundle) async {
  if (localCountryFlags[code]!.path.endsWith('.svg.vec')) {
    for (var attempt = 0; attempt < 80; attempt++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 25));
      });
      await tester.pump();
      if (find.byType(LocalCountryFlagPlaceholder).evaluate().isEmpty &&
          find.byType(ClipRSuperellipse).evaluate().isNotEmpty) {
        await tester.pumpAndSettle();
        return;
      }
    }
    fail('SVG did not finish rendering: $code');
  }
  await tester.runAsync(() async {
    await precacheImage(
      AssetImage(localCountryFlags[code]!.path, bundle: bundle),
      tester.element(find.byType(LocalCountryFlag)),
      onError: (_, _) {},
    );
  });
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    svg.cache.clear();
  });

  for (final code in ['US', 'CA']) {
    testWidgets(
      'loading $code uses neutral placeholder then fades the flag in',
      (tester) async {
        final bundle = _DelayedFlagBundle(raster: code == 'US');
        await tester.pumpWidget(
          PrismApp(
            home: DefaultAssetBundle(
              bundle: bundle,
              child: Center(
                child: LocalCountryFlag(
                  countryCode: code,
                  size: 40,
                  fallback: Text('error $code'),
                  placeholder: const LocalCountryFlagPlaceholder(size: 40),
                ),
              ),
            ),
          ),
        );
        expect(find.byType(LocalCountryFlagPlaceholder), findsOneWidget);
        expect(find.text('error $code'), findsNothing);
        bundle.pending.complete(
          ByteData.sublistView(
            File(localCountryFlags[code]!.path).readAsBytesSync(),
          ),
        );
        await _load(tester, code, bundle);
        expect(find.byType(LocalCountryFlagPlaceholder), findsNothing);
        expect(find.text('error $code'), findsNothing);
        expect(tester.hasRunningAnimations, isFalse);
        expect(tester.takeException(), isNull);
      },
    );
  }

  test('explicit mappings keep distinct regions and source aspect ratios', () {
    for (final code in ['US', 'JP', 'SG', 'GB', 'HK', 'MO', 'TW']) {
      expect(localCountryFlags[code], isNotNull);
    }
    expect(
      localCountryFlags['US']!.width / localCountryFlags['US']!.height,
      108 / 75,
    );
    expect(localCountryFlags['MY']!.width / localCountryFlags['MY']!.height, 2);
    expect(localCountryFlags['HK']!.path, isNot(localCountryFlags['TW']!.path));
    expect(localCountryFlags['MO']!.path, isNot(localCountryFlags['TW']!.path));
    expect(
      localCountryFlags['CN']!.width / localCountryFlags['CN']!.height,
      1.5,
    );
    expect(localCountryFlags['UK'], isNull);
    expect(localCountryFlags, hasLength(255));
    for (final code in ['CA', 'FR', 'IT', 'CH', 'NZ', 'AE', 'XK', 'GB-ENG']) {
      expect(localCountryFlags[code]!.path, endsWith('.svg.vec'));
    }
    for (final flag in localCountryFlags.values) {
      expect(File(flag.path).existsSync(), isTrue, reason: flag.path);
      expect(flag.left + flag.width, lessThanOrEqualTo(flag.canvasWidth));
      expect(flag.top + flag.height, lessThanOrEqualTo(flag.canvasHeight));
    }
  });

  for (final code in <String?>[null, '', '  ', 'ZZ']) {
    testWidgets('keeps original fallback for $code', (tester) async {
      final bundle = _FlagBundle();
      await tester.pumpWidget(_app(code, bundle));
      expect(find.text(code ?? 'original empty state'), findsOneWidget);
      expect(find.byType(Image), findsNothing);
      expect(bundle.requested, isEmpty);
    });
  }

  test('all precompiled flag assets decode without SVG parsing', () async {
    for (final flag in localCountryFlags.values) {
      if (!flag.path.endsWith('.svg.vec')) continue;
      final picture = await vg.loadPicture(
        AssetBytesLoader(flag.path, assetBundle: _FlagBundle()),
        null,
      );
      expect(
        picture.size.width / picture.size.height,
        closeTo(flag.width / flag.height, 1e-4),
        reason: flag.path,
      );
      picture.picture.dispose();
    }
  });

  testWidgets('UK lookup uses GB without changing the input label', (
    tester,
  ) async {
    final bundle = _FlagBundle();
    await tester.pumpWidget(_app(' uk ', bundle));
    await _load(tester, 'GB', bundle);
    expect(find.text(' uk '), findsNothing);
    expect(bundle.requested, contains('assets/images/flags/gb.png'));
    expect(tester.takeException(), isNull);
  });

  test('precompiled pictures preserve the SVG artwork', () async {
    final manifest =
        jsonDecode(File('assets_source/flags/sources.json').readAsStringSync())
            as Map<String, dynamic>;
    for (final code in ['CA', 'FR', 'NP', 'GU', 'MX', 'FJ', 'CH', 'XK']) {
      final flag = (manifest['flags'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .singleWhere((flag) => flag['countryCode'] == code);
      final original = await vg.loadPicture(
        SvgStringLoader(File(flag['sourceAsset'] as String).readAsStringSync()),
        null,
      );
      final compiled = await vg.loadPicture(
        AssetBytesLoader(flag['asset'] as String, assetBundle: _FlagBundle()),
        null,
      );
      expect(await _pixels(compiled), await _pixels(original), reason: code);
      original.picture.dispose();
      compiled.picture.dispose();
    }
  });

  testWidgets('refresh reuses one picture, leaving the page disposes it', (
    tester,
  ) async {
    final bundle = _FlagBundle();
    final disposed = <ui.Picture>[];
    final previous = ui.Picture.onDispose;
    ui.Picture.onDispose = (picture) {
      disposed.add(picture);
      previous?.call(picture);
    };
    addTearDown(() => ui.Picture.onDispose = previous);
    final painter = find.descendant(
      of: find.byType(LocalCountryFlag),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is CustomPaint &&
            widget.painter.runtimeType.toString() == '_FlagPicturePainter',
      ),
    );
    await tester.pumpWidget(_app('CA', bundle));
    await _load(tester, 'CA', bundle);
    final picture =
        (tester.widget<CustomPaint>(painter).painter as dynamic).picture
            as PictureInfo;
    for (var cycle = 0; cycle < 5; cycle++) {
      await tester.pumpWidget(_app('CA', bundle, refreshing: true));
      await tester.pump(const Duration(milliseconds: 1500));
      expect(
        (tester.widget<CustomPaint>(painter).painter as dynamic).picture,
        same(picture),
      );
      await tester.pumpWidget(_app('CA', bundle));
      await tester.pumpAndSettle();
    }
    expect(
      bundle.requested.where((path) => path.endsWith('.vec')),
      hasLength(1),
    );
    expect(bundle.requested.any((path) => path.endsWith('.svg')), isFalse);
    expect(disposed, isNot(contains(picture.picture)));
    await tester.pumpWidget(const SizedBox.shrink());
    expect(disposed, contains(picture.picture));
    expect(tester.takeException(), isNull);
  });

  testWidgets('finishing a load after leaving the flag does not retain it', (
    tester,
  ) async {
    final bundle = _DelayedFlagBundle();
    await tester.pumpWidget(_app('CA', bundle));
    await tester.pumpWidget(_app('ZZ', bundle));
    bundle.pending.complete(
      ByteData.sublistView(
        File(localCountryFlags['CA']!.path).readAsBytesSync(),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
    expect(find.text('ZZ'), findsOneWidget);
    expect(find.byType(ClipRSuperellipse), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'missing countries display local SVG at its native aspect ratio',
    (tester) async {
      final bundle = _FlagBundle();
      await tester.pumpWidget(_app('CA', bundle));
      await _load(tester, 'CA', bundle);
      final bounds = tester.getSize(find.byType(ClipRSuperellipse));
      expect(bounds.width / bounds.height, closeTo(2, 1e-6));
      expect(find.text('CA'), findsNothing);
      expect(bundle.requested, contains('assets/images/flags/ca.svg.vec'));
      expect(bundle.requested.every((path) => !path.contains('://')), isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  for (final corrupt in [false, true]) {
    testWidgets('failed SVG restores original text, corrupt=$corrupt', (
      tester,
    ) async {
      final bundle = _FlagBundle(fail: !corrupt, corrupt: corrupt);
      await tester.pumpWidget(_app('CA', bundle, refreshing: true));
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      expect(find.text('CA'), findsOneWidget);
      expect(find.byType(ClipRSuperellipse), findsNothing);
      expect(tester.hasRunningAnimations, isFalse);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'refresh tilts with gloss while checking, then stops and disposes',
    (tester) async {
      final bundle = _FlagBundle();
      await tester.pumpWidget(_app('US', bundle));
      await _load(tester, 'US', bundle);
      final gloss = find.descendant(
        of: find.byType(LocalCountryFlag),
        matching: find.byWidgetPredicate(
          (widget) => widget is CustomPaint && widget.foregroundPainter != null,
        ),
      );
      expect(gloss, findsNothing);
      await tester.pumpWidget(_app('US', bundle, refreshing: true));
      await tester.pump(const Duration(milliseconds: 120));
      expect(gloss, findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(LocalCountryFlag),
          matching: find.byType(Transform),
        ),
        findsOneWidget,
      );
      await tester.pump(const Duration(milliseconds: 2500));
      expect(gloss, findsOneWidget);
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpWidget(_app('US', bundle));
      await tester.pumpAndSettle();
      expect(gloss, findsNothing);
      expect(tester.hasRunningAnimations, isFalse);
      await tester.pumpWidget(_app('US', bundle, refreshing: true));
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'reduced motion keeps refreshing flag static and stops its ticker',
    (tester) async {
      final bundle = _FlagBundle();
      await tester.pumpWidget(_app('US', bundle));
      await _load(tester, 'US', bundle);
      await tester.pumpWidget(_app('US', bundle, refreshing: true));
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpWidget(
        _app('US', bundle, refreshing: true, disableAnimations: true),
      );
      await tester.pumpAndSettle();
      expect(tester.hasRunningAnimations, isFalse);
      expect(find.text('US'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('normalizes lookup and clips only the visible flag offline', (
    tester,
  ) async {
    final bundle = _FlagBundle();
    await tester.pumpWidget(_app(' us ', bundle));
    await _load(tester, 'US', bundle);

    expect(find.text(' us '), findsNothing);
    final bounds = tester.getSize(find.byType(ClipRSuperellipse));
    expect(bounds.width / bounds.height, closeTo(108 / 75, 1e-9));
    expect(bounds.width, lessThanOrEqualTo(40));
    expect(bounds.height, lessThanOrEqualTo(40 * 0.68));
    expect(bundle.requested, contains('assets/images/flags/us.png'));
    expect(bundle.requested.every((path) => !path.contains('://')), isTrue);
    expect(tester.takeException(), isNull);
  });

  for (final corrupt in [false, true]) {
    testWidgets('falls back for ${corrupt ? 'corrupt' : 'missing'} PNG', (
      tester,
    ) async {
      final bundle = _FlagBundle(fail: !corrupt, corrupt: corrupt);
      await tester.pumpWidget(_app('US', bundle));
      await _load(tester, 'US', bundle);
      expect(find.text('US'), findsOneWidget);
      expect(find.byType(ClipRSuperellipse), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'country changes drop old image and unknown values restore text',
    (tester) async {
      final bundle = _FlagBundle();
      await tester.pumpWidget(_app('US', bundle));
      await _load(tester, 'US', bundle);
      await tester.pumpWidget(_app('MY', bundle));
      expect(
        find.byKey(const ValueKey('assets/images/flags/us.png')),
        findsNothing,
      );
      await _load(tester, 'MY', bundle);
      final bounds = tester.getSize(find.byType(ClipRSuperellipse));
      expect(bounds.width / bounds.height, closeTo(2, 1e-9));
      await tester.pumpWidget(_app('ZZ', bundle));
      expect(find.text('ZZ'), findsOneWidget);
      expect(find.byType(Image), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  for (final brightness in Brightness.values) {
    testWidgets('keeps its slot under $brightness and large text', (
      tester,
    ) async {
      final bundle = _FlagBundle();
      await tester.pumpWidget(
        PrismApp(
          theme: ThemeData(brightness: brightness),
          home: DefaultAssetBundle(
            bundle: bundle,
            child: const MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(2)),
              child: Center(
                child: LocalCountryFlag(
                  countryCode: 'CN',
                  size: 40,
                  fallback: Text('CN'),
                ),
              ),
            ),
          ),
        ),
      );
      await _load(tester, 'CN', bundle);
      final bounds = tester.getSize(find.byType(ClipRSuperellipse));
      expect(bounds.width / bounds.height, closeTo(1.5, 1e-9));
      expect(tester.getSize(find.byType(LocalCountryFlag)), const Size(40, 40));
      expect(find.text('CN'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
