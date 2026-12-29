import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../firebase_options.dart';

/// Handles Firebase Core and Firebase App Check initialization.
abstract final class FirebaseService {
  static Future<void> initialize() async {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    await _activateAppCheck();
  }

  static Future<void> _activateAppCheck() async {
    try {
      await FirebaseAppCheck.instance.activate(
        providerAndroid: kDebugMode
            ? const AndroidDebugProvider()
            : const AndroidPlayIntegrityProvider(),
        providerApple: kDebugMode
            ? const AppleDebugProvider()
            : const AppleAppAttestWithDeviceCheckFallbackProvider(),
      );
    } catch (error, stackTrace) {
      // App Check activation should not block app launch in local/emulator dev
      // before console registration is completed, but is logged in debug mode.
      if (kDebugMode) {
        debugPrint('Firebase App Check activation skipped: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    }
  }
}
