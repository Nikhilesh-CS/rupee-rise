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
          releaseUri.host != 'github.com') {
        return null;
      }

      final currentVersion = await _currentVersionProvider();
      if (!isNewerSemver(currentVersion, tagName)) {
        return null;
      }

      return UpdateInfo(latestVersion: tagName, releaseUrl: releaseUri);
    } catch (_) {
      return null;
    } finally {
      if (_ownsClient) {
        _client.close();
      }
    }
  }
}
