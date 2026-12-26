import 'package:url_launcher/url_launcher.dart';

enum ExternalLaunchOutcome { launched, unavailable }

/// Launches `upi://pay` deep links and HTTPS release links outside the app.
/// Never inspects or trusts any payment result returned by a UPI app.
abstract interface class ExternalLauncher {
  Future<ExternalLaunchOutcome> launchUpiUri(Uri uri);
  Future<ExternalLaunchOutcome> launchHttpsUri(Uri uri);
}

class UrlLauncherExternalLauncher implements ExternalLauncher {
  const UrlLauncherExternalLauncher();

  @override
  Future<ExternalLaunchOutcome> launchUpiUri(Uri uri) async {
    if (uri.scheme != 'upi' || uri.host != 'pay') {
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
