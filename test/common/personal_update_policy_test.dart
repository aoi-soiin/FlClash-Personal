import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/mitm.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/views/about.dart';
import 'package:fl_clash/views/dashboard/widgets/live_status.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../helpers/test_app.dart';

class _NoNetwork implements HttpClientAdapter {
  int calls = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls++;
    throw StateError('An app update must not make a network request');
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test(
    'disabled application updates never check, download, or dispatch installation',
    () async {
      final adapter = _NoNetwork();
      final client = Request();
      client.dio.httpClientAdapter = adapter;
      client.releaseDio.httpClientAdapter = adapter;
      final container = ProviderContainer();
      try {
        expect(await client.checkForUpdate(UpdateChannel.stable), isNull);
        expect(await client.checkForUpdate(UpdateChannel.pre), isNull);
        expect(await openReleasePage('v99.0.0'), isFalse);
        await expectLater(
          client.downloadVerifiedRelease(
            tag: 'v99.0.0',
            name: 'test.apk',
            directory: 'unused',
          ),
          throwsStateError,
        );
        final action = container.read(commonActionProvider.notifier);
        expect(await action.autoCheckUpdate(), isFalse);
        await action.testUpdateDownload();
        await action.checkUpdateResultHandle(
          data: {'tag_name': 'v99.0.0'},
          isUser: true,
        );
        await action.installUpdate();
        expect(container.read(updateDownloadStateProvider), isNull);
        expect(adapter.calls, 0);
      } finally {
        client.dio.close(force: true);
        client.releaseDio.close(force: true);
        container.dispose();
      }
    },
    skip: appUpdatesEnabled,
  );

  testWidgets('personal build removes the about-page update entry', (
    tester,
  ) async {
    final container = ProviderContainer();
    globalState.container = container;
    globalState.appEnv = 'stable';
    globalState.packageInfo = PackageInfo(
      appName: 'FlClash',
      packageName: 'com.follow.clash.flagtest',
      version: '0.9.5',
      buildNumber: '2026112701',
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const TestApp(child: AboutView()),
      ),
    );
    await tester.pump();
    expect(find.text('Check for updates'), findsNothing);
    expect(find.text('FlClash'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
    expect(tester.takeException(), isNull);
  }, skip: appUpdatesEnabled);

  testWidgets(
    'personal status deck keeps core status but excludes app updates',
    (tester) async {
      final container = ProviderContainer(
        overrides: [mitmModulesToAgreeProvider.overrideWith((ref) => [])],
      );
      container.read(coreStatusProvider.notifier).value =
          CoreStatus.disconnected;
      container.read(updateDownloadStateProvider.notifier).value =
          const UpdateReady('v99.0.0', 'unused.apk');
      var statuses = <LiveStatus>[];
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: Consumer(
            builder: (context, ref, child) {
              statuses = watchLiveStatuses(ref, separateCore: true);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(statuses.whereType<UpdateStatus>(), isEmpty);
      expect(statuses.whereType<CoreLiveStatus>(), hasLength(1));
      expect(
        statuses.whereType<CoreLiveStatus>().single.phase,
        CoreStatus.disconnected,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
      expect(tester.takeException(), isNull);
    },
    skip: appUpdatesEnabled,
  );
}
