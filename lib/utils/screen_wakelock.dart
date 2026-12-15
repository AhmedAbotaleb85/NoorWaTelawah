import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Controls keeping the device screen awake while reading the Mushaf.
class ScreenWakelock {
  ScreenWakelock._();

  static const _channel = MethodChannel('com.gdary.quran.noor/screen_wakelock');

  /// Enables or disables keeping the screen on.
  ///
  /// Safely ignores unsupported platforms or test bindings without a handler.
  static Future<void> setEnabled(bool enabled) async {
    try {
      await _channel.invokeMethod<void>('setKeepScreenOn', {
        'enabled': enabled,
      });
    } on MissingPluginException {
      // Ignored in widget tests or platforms without native implementation.
    } on PlatformException catch (error) {
      debugPrint('Could not update screen wakelock: $error');
    }
  }
}
