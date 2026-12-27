import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:rupee_rise/app/config.dart';
import 'package:rupee_rise/model/app_settings.dart';

/// Checks the latest public GitHub Release using a single plain HTTPS GET.
/// Sends no user identifiers, cookies, auth headers, or tracker payloads.
abstract interface class UpdateChecker {
  Future<UpdateInfo?> checkForUpdate();
}

class GitHubReleaseUpdateChecker implements UpdateChecker {
  GitHubReleaseUpdateChecker({
    http.Client? client,
    String? githubRepo,
    Future<String> Function()? currentVersionProvider,
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null,
       _githubRepo = githubRepo ?? AppConfig.githubRepo,
       _currentVersionProvider =
           currentVersionProvider ?? _readInstalledVersion;

  static final RegExp _repoPattern = RegExp(
    r'^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$',
  );
  static final RegExp _sha256Pattern = RegExp(r'\b([a-fA-F0-9]{64})\b');
  static const String apkAssetName = 'RupeeRise.apk';

  final http.Client _client;
  final bool _ownsClient;
  final String _githubRepo;
  final Future<String> Function() _currentVersionProvider;

  static Future<String> _readInstalledVersion() async {
    final info = await PackageInfo.fromPlatform();
    return info.version;
  }

  @override
  Future<UpdateInfo?> checkForUpdate() async {
    if (!_repoPattern.hasMatch(_githubRepo)) {
      return null;
    }

    try {
      final apiUri = Uri.https(
        'api.github.com',
        '/repos/$_githubRepo/releases/latest',
      );
      final response = await _client
          .get(apiUri, headers: const {'Accept': 'application/vnd.github+json'})
          .timeout(const Duration(seconds: 6));

      if (response.statusCode != 200) {
        return null;
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, Object?>) {
        return null;
      }
      final tagName = decoded['tag_name'];
      final htmlUrl = decoded['html_url'];
      if (tagName is! String || htmlUrl is! String) {
        return null;
      }

      final releaseUri = Uri.tryParse(htmlUrl);
      if (releaseUri == null ||
          releaseUri.scheme != 'https' ||
          releaseUri.host != 'github.com' ||
          !releaseUri.path.startsWith('/$_githubRepo/releases/')) {
        return null;
      }

      final currentVersion = await _currentVersionProvider();
      if (!isNewerSemver(currentVersion, tagName)) {
        return null;
      }

      final (apkUri, sha256) = _extractVerifiedApk(decoded);

      return UpdateInfo(
        latestVersion: tagName,
        releaseUrl: releaseUri,
        apkDownloadUrl: apkUri,
        sha256: sha256,
      );
    } catch (_) {
      return null;
    } finally {
      if (_ownsClient) {
        _client.close();
      }
    }
  }

  (Uri?, String?) _extractVerifiedApk(Map<String, Object?> releaseJson) {
    final allowedPrefix = 'https://github.com/$_githubRepo/releases/download/';
    final rawAssets = releaseJson['assets'];
    Uri? apkUri;
    String? sha256;

    if (rawAssets is List<Object?>) {
      for (final item in rawAssets) {
        if (item is! Map<String, Object?>) {
          continue;
        }
        if (item['name'] != apkAssetName) {
          continue;
        }
        final url = item['browser_download_url'];
        if (url is String && url.startsWith(allowedPrefix)) {
          final parsed = Uri.tryParse(url);
          if (parsed != null &&
              parsed.scheme == 'https' &&
              parsed.host == 'github.com' &&
              !parsed.path.contains('..')) {
            apkUri = parsed;
          }
        }
        final digest = item['digest'];
        if (digest is String) {
          final stripped = digest.startsWith('sha256:')
              ? digest.substring(7)
              : digest;
          if (_sha256Pattern.hasMatch(stripped) && stripped.length == 64) {
            sha256 = stripped.toLowerCase();
          }
        }
        break;
      }
    }

    if (sha256 == null) {
      final body = releaseJson['body'];
      if (body is String) {
        final match = _sha256Pattern.firstMatch(body);
        if (match != null) {
          sha256 = match.group(1)?.toLowerCase();
        }
      }
    }

    return (apkUri, sha256);
  }
}
