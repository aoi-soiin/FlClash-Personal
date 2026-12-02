import 'dart:convert';
import 'dart:ffi' show Abi;
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:fl_clash/common/app_update.dart';
import 'package:fl_clash/common/constant.dart';
import 'package:fl_clash/common/exception.dart';
import 'package:fl_clash/common/release_asset.dart';
import 'package:fl_clash/common/release_version.dart';
import 'package:fl_clash/common/request.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

class _PersonalAdapter implements HttpClientAdapter {
  _PersonalAdapter(this.reply);
  final ResponseBody Function(RequestOptions) reply;
  final requests = <Uri>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options.uri);
    expect(options.uri.path, contains('/$updateRepository/releases/'));
    expect(
      options.headers.keys.map((key) => key.toLowerCase()),
      isNot(contains('authorization')),
    );
    return reply(options);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  group('personal repository updates', () {
    const tag = 'v0.9.5-personal.3';
    late Directory directory;
    late Request client;
    final package = utf8.encode('test package contents');
    final digest = sha256.convert(package).toString();
    final asset = selfUpdateAssetFor(Abi.androidArm64, replaceable: false)!;
    final name = updateAssetName(tag, asset);

    setUp(() async {
      directory = await Directory.systemTemp.createTemp('personal-update-');
      client = Request();
    });
    tearDown(() async {
      client.dio.close(force: true);
      client.releaseDio.close(force: true);
      await directory.delete(recursive: true);
    });

    test(
      'the next revision is offered once with the same visible version',
      () async {
        const builtTag = String.fromEnvironment('RELEASE_TAG');
        globalState.packageInfo = PackageInfo(
          appName: 'FlClash',
          packageName: 'com.follow.clash.flagtest',
          version: '0.9.5',
          buildNumber: '1',
        );
        final adapter = _PersonalAdapter((options) {
          expect(options.uri.path, endsWith('/latest'));
          return ResponseBody.fromString(
            jsonEncode({'tag_name': tag}),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        });
        client.dio.httpClientAdapter = adapter;
        final update = await client.checkForUpdate(UpdateChannel.stable);
        final installed = installedReleaseVersion('0.9.5', builtTag: builtTag);
        expect(
          update?['tag_name'],
          ReleaseVersion.tryParse(tag)! > installed ? tag : null,
        );
        expect(installedVersionLabel('0.9.5', builtTag: builtTag), 'v0.9.5');
      },
    );

    test('legacy prerelease settings still select stable releases', () async {
      final adapter = _PersonalAdapter((options) {
        expect(options.uri.path, endsWith('/latest'));
        return ResponseBody.fromString(
          jsonEncode({'tag_name': tag}),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });
      client.dio.httpClientAdapter = adapter;
      expect((await client.newestRelease(UpdateChannel.pre))['tag_name'], tag);
    });

    test('checks and verified downloads use the personal repository', () async {
      final adapter = _PersonalAdapter((options) {
        if (options.uri.path.endsWith('/latest')) {
          return ResponseBody.fromString(
            jsonEncode({'tag_name': tag}),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        }
        if (options.uri.path.endsWith('-SHA256SUMS')) {
          return ResponseBody.fromString('$digest  $name\n', 200);
        }
        return ResponseBody.fromBytes(
          package,
          200,
          headers: {
            Headers.contentLengthHeader: ['${package.length}'],
            Headers.contentTypeHeader: ['application/octet-stream'],
          },
        );
      });
      client.dio.httpClientAdapter = adapter;
      client.releaseDio.httpClientAdapter = adapter;
      expect(updateRepository, 'boie57/FlClash-Personal');
      expect((await client.latestRelease())['tag_name'], tag);
      final path = await client.downloadVerifiedRelease(
        tag: tag,
        name: name,
        directory: directory.path,
      );
      expect(await File(path).readAsBytes(), package);
      expect(adapter.requests, hasLength(3));
      final installed = installedReleaseVersion('0.9.5', builtTag: tag);
      expect(installed.toString(), tag);
      expect(
        installed >
            installedReleaseVersion('0.9.5', builtTag: 'v0.9.5-personal.2'),
        isTrue,
      );
      expect(ReleaseVersion.tryParse('v0.9.6-personal.1')! > installed, isTrue);
    });

    test('a corrupted personal update is rejected', () async {
      final adapter = _PersonalAdapter((options) {
        if (options.uri.path.endsWith('-SHA256SUMS')) {
          return ResponseBody.fromString('$digest  $name\n', 200);
        }
        return ResponseBody.fromBytes(utf8.encode('corrupted'), 200);
      });
      client.releaseDio.httpClientAdapter = adapter;
      await expectLater(
        client.downloadVerifiedRelease(
          tag: tag,
          name: name,
          directory: directory.path,
        ),
        throwsA(isA<ReleaseNotVerifiedException>()),
      );
      expect(adapter.requests, hasLength(2));
    });

    test(
      'API failure falls back within the same personal repository',
      () async {
        final adapter = _PersonalAdapter((options) {
          if (options.uri.host == 'api.github.com') {
            return ResponseBody.fromString('{}', 403);
          }
          return ResponseBody.fromString(
            '',
            302,
            headers: {
              HttpHeaders.locationHeader: [
                'https://github.com/$updateRepository/releases/tag/$tag',
              ],
            },
          );
        });
        client.dio.httpClientAdapter = adapter;
        expect(await client.latestRelease(), {'tag_name': tag});
        expect(adapter.requests, hasLength(2));
      },
    );
  }, skip: !appUpdatesEnabled || updateRepository == repository);
}
