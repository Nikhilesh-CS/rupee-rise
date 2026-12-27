import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// Writes a rendered streak banner PNG into `cacheDir/shares/` and opens
/// Android's native Sharesheet with the image and website link.
abstract interface class BannerSharer {
  Future<bool> sharePng({required Uint8List bytes, required String caption});
}

class MethodChannelBannerSharer implements BannerSharer {
  const MethodChannelBannerSharer();

  static const MethodChannel _channel = MethodChannel(
    'com.rupeerise.app/share',
  );

  @override
  Future<bool> sharePng({
    required Uint8List bytes,
    required String caption,
  }) async {
    try {
      final tempDir = await getTemporaryDirectory();
      final sharesDir = Directory('${tempDir.path}/shares');
      if (!sharesDir.existsSync()) {
        sharesDir.createSync(recursive: true);
      }
      final file = File('${sharesDir.path}/rupeerise-streak.png');
      await file.writeAsBytes(bytes, flush: true);

      final opened = await _channel.invokeMethod<bool>('shareImage', {
        'path': file.path,
        'text': caption,
      });
      return opened ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }
}
