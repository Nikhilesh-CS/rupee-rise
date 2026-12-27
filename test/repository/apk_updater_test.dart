import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rupee_rise/model/app_settings.dart';
import 'package:rupee_rise/repository/apk_updater.dart';
import 'package:rupee_rise/repository/update_checker.dart';

void main() {
  group('GitHubReleaseUpdateChecker', () {
    test('extracts RupeeRise.apk download URL and SHA-256 digest', () async {
      const validHash =
          'bb1f346b4c4bfa079f2822fded06b1c5ee2d90792b743b7144a553fbb1afcb72';
      final client = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'tag_name': 'v1.0.3',
            'html_url':
                'https://github.com/Nikhilesh-CS/rupee-rise/releases/tag/v1.0.3',
            'body': 'Release notes',
            'assets': [
              {
                'name': 'RupeeRise.apk',
                'browser_download_url':
                    'https://github.com/Nikhilesh-CS/rupee-rise/releases/download/v1.0.3/RupeeRise.apk',
                'digest': 'sha256:$validHash',
              },
            ],
          }),
          200,
        );
      });

      final checker = GitHubReleaseUpdateChecker(
        client: client,
        githubRepo: 'Nikhilesh-CS/rupee-rise',
        currentVersionProvider: () async => '1.0.2',
      );
      final info = await checker.checkForUpdate();

      expect(info, isNotNull);
      expect(info!.latestVersion, 'v1.0.3');
      expect(info.sha256, validHash);
      expect(info.canDirectInstall, isTrue);
    });

    test('rejects APK download URL from untrusted host', () async {
      const validHash =
          'bb1f346b4c4bfa079f2822fded06b1c5ee2d90792b743b7144a553fbb1afcb72';
      final client = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'tag_name': 'v1.0.3',
            'html_url':
                'https://github.com/Nikhilesh-CS/rupee-rise/releases/tag/v1.0.3',
            'assets': [
              {
                'name': 'RupeeRise.apk',
                'browser_download_url':
                    'https://evil.example.com/RupeeRise.apk',
                'digest': 'sha256:$validHash',
              },
            ],
          }),
          200,
        );
      });

      final checker = GitHubReleaseUpdateChecker(
        client: client,
        githubRepo: 'Nikhilesh-CS/rupee-rise',
        currentVersionProvider: () async => '1.0.2',
      );
      final info = await checker.checkForUpdate();

      expect(info, isNotNull);
      expect(info!.apkDownloadUrl, isNull);
      expect(info.canDirectInstall, isFalse);
    });
  });

  group('HttpApkDownloader', () {
    test('downloads APK and succeeds only when SHA-256 matches', () async {
      final bytes = utf8.encode('fake-apk-binary-payload');
      final goodHash = sha256.convert(bytes).toString();
      final tempDir = await Directory.systemTemp.createTemp('rupeerise_test_');
      addTearDown(() => tempDir.delete(recursive: true));

      final downloader = HttpApkDownloader(
        client: MockClient.streaming((request, _) async {
          return http.StreamedResponse(
            Stream<List<int>>.value(bytes),
            200,
            contentLength: bytes.length,
          );
        }),
        cacheDir: () async => tempDir,
      );

      final progress = <double>[];
      final path = await downloader.downloadAndVerify(
        update: UpdateInfo(
          latestVersion: 'v1.0.3',
          releaseUrl: Uri.parse(
            'https://github.com/Nikhilesh-CS/rupee-rise/releases/tag/v1.0.3',
          ),
          apkDownloadUrl: Uri.parse(
            'https://github.com/Nikhilesh-CS/rupee-rise/releases/download/v1.0.3/RupeeRise.apk',
          ),
          sha256: goodHash,
        ),
        onProgress: progress.add,
      );

      expect(File(path).existsSync(), isTrue);
      expect(progress, contains(1.0));
    });

    test('aborts and deletes partial file when SHA-256 mismatches', () async {
      final bytes = utf8.encode('tampered-payload');
      final tempDir = await Directory.systemTemp.createTemp('rupeerise_bad_');
      addTearDown(() => tempDir.delete(recursive: true));

      final downloader = HttpApkDownloader(
        client: MockClient.streaming((request, _) async {
          return http.StreamedResponse(
            Stream<List<int>>.value(bytes),
            200,
            contentLength: bytes.length,
          );
        }),
        cacheDir: () async => tempDir,
      );

      await expectLater(
        () => downloader.downloadAndVerify(
          update: UpdateInfo(
            latestVersion: 'v1.0.3',
            releaseUrl: Uri.parse(
              'https://github.com/Nikhilesh-CS/rupee-rise/releases/tag/v1.0.3',
            ),
            apkDownloadUrl: Uri.parse(
              'https://github.com/Nikhilesh-CS/rupee-rise/releases/download/v1.0.3/RupeeRise.apk',
            ),
            sha256: '0' * 64,
          ),
          onProgress: (_) {},
        ),
        throwsA(isA<ApkUpdateException>()),
      );

      final updatesDir = Directory('${tempDir.path}/updates');
      expect(await updatesDir.list().isEmpty, isTrue);
    });
  });
}
