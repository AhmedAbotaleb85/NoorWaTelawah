import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Opens the native platform share sheet (WhatsApp, social apps, etc.).
class AppShare {
  AppShare._();

  static const _channel = MethodChannel('com.gdary.quran.noor/share');

  /// Shares [text] with an optional [subject] using the OS share chooser.
  static Future<void> shareText(String text, {String? subject}) async {
    try {
      await _channel.invokeMethod<void>('shareText', {
        'text': text,
        if (subject != null) 'subject': subject,
      });
    } on MissingPluginException {
      // Ignored in widget tests or platforms without a native handler.
    } on PlatformException catch (error) {
      debugPrint('Could not open share sheet: $error');
    }
  }
}
