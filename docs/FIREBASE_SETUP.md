# Firebase Setup — Togetherly

**Firebase Project ID:** `togetherly-60a63`

## 1. CLI Tools Installed
- `firebase-tools` (`npm install -g firebase-tools`)
- `flutterfire_cli` (`dart pub global activate flutterfire_cli`)

## 2. Registered Platforms
- **Android:** `com.example.togetherly` (`1:140873791721:android:fc8f37135a6f4803851878`)
  - `android/app/google-services.json` generated
  - `com.google.gms.google-services` Gradle plugin added in `android/app/build.gradle.kts`
- **iOS:** `com.example.togetherly` (`1:140873791721:ios:59dd63a10bd8f38b851878`)
  - `lib/firebase_options.dart` contains full iOS `FirebaseOptions` (`iosClientId` & `iosBundleId`)
  - **Manual macOS step:** Download `GoogleService-Info.plist` from Firebase Console (or re-run `flutterfire configure --project=togetherly-60a63` on macOS) and add it to `ios/Runner/` in Xcode.

## 3. App Check Configuration
`lib/core/services/firebase_service.dart` activates `FirebaseAppCheck`:
- **Debug builds:** `AndroidDebugProvider()` and `AppleDebugProvider()`
- **Release builds:** `AndroidPlayIntegrityProvider()` and `AppleAppAttestWithDeviceCheckFallbackProvider()`
- Strict enforcement should only be enabled in Firebase Console after registering Play Integrity (SHA-256) and Apple App Attest/DeviceCheck, and registering debug tokens for local testing.

## 4. Firebase Console Checklist
1. Enable **Email/Password** in Firebase Console -> Authentication -> Sign-in method.
2. Enable **Google** sign-in and add Android SHA-1 / SHA-256 fingerprints in Project Settings.
3. Enable **Apple** sign-in and configure Apple Developer Service ID & Sign In with Apple capability in Xcode.
4. Create Cloud Firestore database in production mode and deploy `firestore.rules`.
