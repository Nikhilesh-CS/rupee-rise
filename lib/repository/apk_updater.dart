import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:rupee_rise/model/app_settings.dart';

class ApkUpdateException implements Exception {
  const ApkUpdateException(this.message);

  final String message;
}

/// Streams a GitHub Release APK into the app-private cache directory and
/// verifies its SHA-256 digest before returning the local file path.
abstract interface class ApkDownloader {
  Future<String> downloadAndVerify({
    required UpdateInfo update,
    required void Function(double progress) onProgress,
  });
}

class HttpApkDownloader implements ApkDownloader {
  HttpApkDownloader({
    http.Client? client,
    Future<Directory> Function()? cacheDir,
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null,
       _cacheDirProvider = cacheDir ?? getTemporaryDirectory;

  static const int _maxApkBytes = 150 * 1024 * 1024;
  static const String _fileName = 'RupeeRise-update.apk';

  final http.Client _client;
  final bool _ownsClient;
  final Future<Directory> Function() _cacheDirProvider;

  @override
  Future<String> downloadAndVerify({
    required UpdateInfo update,
    required void Function(double progress) onProgress,
  }) async {
    final downloadUrl = update.apkDownloadUrl;
    final expectedHash = update.sha256?.toLowerCase();
    if (downloadUrl == null ||
        downloadUrl.scheme != 'https' ||
        downloadUrl.host != 'github.com' ||
        expectedHash == null ||
        expectedHash.length != 64) {
      throw const ApkUpdateException(
        'Verified download link is not available for this release.',
      );
    }

    final baseDir = await _cacheDirProvider();
    final updatesDir = Directory('${baseDir.path}/updates');
    await updatesDir.create(recursive: true);

    final partFile = File('${updatesDir.path}/$_fileName.part');
    final finalFile = File('${updatesDir.path}/$_fileName');
    if (partFile.existsSync()) {
      await partFile.delete();
    }

    try {
      final request = http.Request('GET', downloadUrl);
      final response = await _client
          .send(request)
          .timeout(const Duration(seconds: 30));

      if (response.statusCode != 200) {
        throw const ApkUpdateException(
          'Could not download the update right now. Try again.',
        );
      }

      final totalBytes = response.contentLength ?? 0;
      if (totalBytes > _maxApkBytes) {
        throw const ApkUpdateException(
          'Update file size is unexpectedly large.',
        );
      }

      final digestSink = _DigestCaptureSink();
      final hashInput = sha256.startChunkedConversion(digestSink);
      final fileSink = partFile.openWrite();
      var received = 0;

      try {
        await for (final chunk in response.stream.timeout(
          const Duration(seconds: 30),
        )) {
          received += chunk.length;
          if (received > _maxApkBytes) {
            throw const ApkUpdateException(
              'Update download exceeded safe size limit.',
            );
          }
          hashInput.add(chunk);
          fileSink.add(chunk);
          if (totalBytes > 0) {
            onProgress((received / totalBytes).clamp(0.0, 1.0));
          }
        }
        await fileSink.flush();
      } finally {
        await fileSink.close();
        hashInput.close();
      }

      final actualHash = digestSink.digest?.toString().toLowerCase();
      if (actualHash != expectedHash) {
        if (partFile.existsSync()) {
          await partFile.delete();
        }
        throw const ApkUpdateException(
          'Checksum verification failed. Download aborted for your safety.',
        );
      }

      if (finalFile.existsSync()) {
        await finalFile.delete();
      }
      await partFile.rename(finalFile.path);
      return finalFile.path;
    } on ApkUpdateException {
      if (partFile.existsSync()) {
        await partFile.delete();
      }
      rethrow;
    } catch (_) {
      if (partFile.existsSync()) {
        await partFile.delete();
      }
      throw const ApkUpdateException(
        'Download failed. Check your connection and try again.',
      );
    } finally {
      if (_ownsClient) {
        _client.close();
      }
    }
  }
}

class _DigestCaptureSink implements Sink<Digest> {
  Digest? digest;

  @override
  void add(Digest data) => digest = data;

  @override
  void close() {}
}

/// Bridges to Android's native `FileProvider` package installer in `MainActivity.kt`.
abstract interface class ApkInstaller {
  Future<bool> canInstallPackages();
  Future<void> openInstallPermissionSettings();
  Future<void> installApk(String filePath);
}

class MethodChannelApkInstaller implements ApkInstaller {
  const MethodChannelApkInstaller();

  static const MethodChannel _channel = MethodChannel(
    'com.rupeerise.app/installer',
  );

  @override
  Future<bool> canInstallPackages() async {
    try {
      return (await _channel.invokeMethod<bool>('canInstallPackages')) ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> openInstallPermissionSettings() async {
    try {
      await _channel.invokeMethod<bool>('openInstallPermissionSettings');
    } catch (_) {
      // Silently ignore if OEM settings screen is unavailable; UI stays on retry.
    }
  }

  @override
  Future<void> installApk(String filePath) async {
    try {
      await _channel.invokeMethod<bool>('installApk', {'path': filePath});
    } on PlatformException {
      throw const ApkUpdateException(
        'Android could not open the installer. Please try again.',
      );
    }
  }
}
