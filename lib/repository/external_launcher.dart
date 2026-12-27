import 'package:url_launcher/url_launcher.dart';

enum ExternalLaunchOutcome { launched, unavailable }

/// Launches HTTPS release links outside the app.
abstract interface class ExternalLauncher {
  Future<ExternalLaunchOutcome> launchHttpsUri(Uri uri);
}

class UrlLauncherExternalLauncher implements ExternalLauncher {
  const UrlLauncherExternalLauncher();

  @override
  Future<ExternalLaunchOutcome> launchHttpsUri(Uri uri) async {
    if (uri.scheme != 'https') {
      return ExternalLaunchOutcome.unavailable;
    }
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      return opened
          ? ExternalLaunchOutcome.launched
          : ExternalLaunchOutcome.unavailable;
    } catch (_) {
      return ExternalLaunchOutcome.unavailable;
    }
  }
}
