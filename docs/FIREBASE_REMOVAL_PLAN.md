# Firebase Dependency Audit & Removal Plan — Togetherly

**Status:** Audit complete. **No Firebase files, dependencies, or configurations have been removed or modified yet.**

---

## 1. Every Firebase Package Currently Used

From [pubspec.yaml](../pubspec.yaml):

| Package | Version | Purpose |
| --- | --- | --- |
| `firebase_core` | `^5.3.0` | Core Firebase app initialization (`Firebase.initializeApp`, `FirebaseOptions`, `FirebaseException`) |
| `firebase_auth` | `^7.2.0` | Email/password auth, password reset, email verification, OAuth credential exchange, `User` / `userChanges()` |
| `cloud_firestore` | `^7.3.0` | User profiles (`users/{uid}`), partner invitations (`partnerInvitations`), couple docs (`couples`), `Timestamp`, `FieldValue` |
| `firebase_app_check` | `^0.5.3` | App attestation (`AndroidDebugProvider`, `AndroidPlayIntegrityProvider`, `AppleDebugProvider`, `AppleAppAttestWithDeviceCheckFallbackProvider`) |
| `cloud_functions` | `^7.2.0` | Callable backend functions (`FirebaseFunctions.instance.httpsCallable`) for partner invitations and connection management |

**Related Non-Firebase Packages (Keep for Supabase):**
- `google_sign_in: ^7.2.0` (ID token can be passed to `supabase.auth.signInWithIdToken`)
- `sign_in_with_apple: ^8.2.0` and `crypto: ^3.0.8` (Apple identity token + raw nonce can be passed to `supabase.auth.signInWithIdToken`)

**Backend Node/TypeScript Packages (`functions/package.json`):**
- `firebase-admin: ^13.0.0`
- `firebase-functions: ^6.0.0`

---

## 2. Every File Importing Firebase Packages

### Application (`lib/`)
1. [lib/firebase_options.dart](../lib/firebase_options.dart) — `package:firebase_core/firebase_core.dart`
2. [lib/core/services/firebase_service.dart](../lib/core/services/firebase_service.dart) — `package:firebase_core/firebase_core.dart`, `package:firebase_app_check/firebase_app_check.dart`
3. [lib/core/errors/firebase_error_mapper.dart](../lib/core/errors/firebase_error_mapper.dart) — `package:firebase_auth/firebase_auth.dart`
4. [lib/features/authentication/domain/user_profile.dart](../lib/features/authentication/domain/user_profile.dart) — `package:cloud_firestore/cloud_firestore.dart` (`Timestamp`, `FieldValue`, `DocumentSnapshot`)
5. [lib/features/authentication/data/user_profile_repository.dart](../lib/features/authentication/data/user_profile_repository.dart) — `package:cloud_firestore/cloud_firestore.dart`
6. [lib/features/authentication/data/auth_repository.dart](../lib/features/authentication/data/auth_repository.dart) — `package:firebase_auth/firebase_auth.dart`
7. [lib/features/authentication/presentation/auth_controller.dart](../lib/features/authentication/presentation/auth_controller.dart) — `package:cloud_firestore/cloud_firestore.dart`, `package:firebase_auth/firebase_auth.dart`
8. [lib/features/partner_connection/domain/partner_invitation.dart](../lib/features/partner_connection/domain/partner_invitation.dart) — `package:cloud_firestore/cloud_firestore.dart`
9. [lib/features/partner_connection/domain/couple_connection.dart](../lib/features/partner_connection/domain/couple_connection.dart) — `package:cloud_firestore/cloud_firestore.dart`
10. [lib/features/partner_connection/data/partner_connection_repository.dart](../lib/features/partner_connection/data/partner_connection_repository.dart) — `package:cloud_firestore/cloud_firestore.dart`, `package:cloud_functions/cloud_functions.dart`
11. [lib/features/partner_connection/presentation/partner_connection_controller.dart](../lib/features/partner_connection/presentation/partner_connection_controller.dart) — `package:cloud_functions/cloud_functions.dart`

### Tests (`test/`)
1. [test/widget_test.dart](../test/widget_test.dart) — `package:firebase_auth/firebase_auth.dart` (`MockUser`)
2. [test/auth_phase2_test.dart](../test/auth_phase2_test.dart) — `package:firebase_auth/firebase_auth.dart` (`MockUser`, `MockUserCredential`, `FirebaseAuthException`)

*(Note: [lib/main.dart](../lib/main.dart) imports `core/services/firebase_service.dart` rather than a `firebase_*` package directly.)*

---

## 3. Every Firebase Initialization Reference

- [lib/main.dart](../lib/main.dart):
  - Calls `await FirebaseService.initialize();` inside `_bootstrapAndRun()` before `SharedPreferences.getInstance()` and `ProviderScope`.
  - Renders `FirebaseInitErrorApp` on initialization failure.
- [lib/core/services/firebase_service.dart](../lib/core/services/firebase_service.dart):
  - Calls `Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)`
  - Calls `FirebaseAppCheck.instance.activate(...)`
- [lib/firebase_options.dart](../lib/firebase_options.dart):
  - Provides `DefaultFirebaseOptions.android` and `DefaultFirebaseOptions.ios` for project `togetherly-60a63` (`com.example.togetherly`).
- **Android Native:**
  - [android/settings.gradle.kts](../android/settings.gradle.kts): `id("com.google.gms.google-services") version("4.4.4") apply false`
  - [android/app/build.gradle.kts](../android/app/build.gradle.kts): `id("com.google.gms.google-services")`
  - `android/app/google-services.json`
- **iOS Native:**
  - `ios/Runner/GoogleService-Info.plist` is **not present** on disk; `ios/Podfile` does not exist yet.

---

## 4. Every Feature Dependent on Firebase

1. **App Startup & App Check:** `FirebaseService.initialize()` in `main.dart`.
2. **Authentication & Session Management (`features/authentication` + `app/router.dart`):**
   - Email/password registration, login, password reset, email verification (`/verify-email`), Google Sign-In, Apple Sign-In, reauthentication, account deletion, sign-out.
   - GoRouter auth & email-verification guards watching `authStateProvider`.
3. **User Profiles (`users/{uid}`):**
   - `UserProfile`, `FirestoreUserProfileRepository`, `currentUserProfileProvider`, `ProfileScreen`, `DashboardScreen`.
4. **Partner Invitation & Couple Connection (`features/partner_connection` + `functions/`):**
   - `PartnerInvitation`, `CoupleConnection`, `FirebasePartnerConnectionRepository`, `partnerConnectionControllerProvider`.
   - 7 connection screens, `DashboardScreen` connection card, `ProfileScreen` partner status.
   - Server-side Cloud Functions (`createPartnerInvitation`, `submitInvitationCode`, `acceptPartnerInvitation`, `rejectPartnerInvitation`, `cancelPartnerInvitation`, `disconnectPartner`, `expirePendingInvitations`).

---

## 5. Replaced by Supabase vs. Temporarily Retained (FCM)

### Replaced by Supabase + PostgreSQL
| Firebase Capability | Supabase + PostgreSQL Replacement |
| --- | --- |
| `firebase_core` / `FirebaseService` | `supabase_flutter` (`Supabase.initialize(url, anonKey)`) via `SupabaseService` |
| `firebase_auth` | `supabase.auth` (Email/Password, Verification, Password Reset, Google/Apple `signInWithIdToken`, `onAuthStateChange`) |
| `cloud_firestore` (`users`, `partnerInvitations`, `couples`) | PostgreSQL tables (`profiles`, `partner_invitations`, `couples`) + Supabase Realtime `.stream()` + PostgREST |
| `firestore.rules` | PostgreSQL **Row Level Security (RLS)** policies |
| `cloud_functions` (connection mutations & delete account) | PostgreSQL transactional `SECURITY DEFINER` RPCs + Supabase Edge Functions (`delete-account`, scheduled expiration via `pg_cron`) |

### Temporarily Retained (Especially FCM)
- **Firebase Cloud Messaging (`firebase_messaging`) for Push Notifications:**
  - Supabase does not provide a native mobile push delivery transport (APNs/FCM) out of the box.
  - When push notifications are implemented (Phase 6+), **FCM** (`firebase_core` + `firebase_messaging` + `google-services.json` / `GoogleService-Info.plist`) or OneSignal/APNs-via-Edge-Function is still required for Android/iOS push delivery.
  - **Recommendation:** Keep `android/app/google-services.json` and the `google-services` Gradle plugin (or re-add `firebase_core` + `firebase_messaging` cleanly in the notification phase) if you plan to use FCM with Supabase Edge Functions; remove `firebase_auth`, `cloud_firestore`, `cloud_functions`, and `firebase_app_check` completely.

---

## 6. Exact Files That Can Eventually Be Deleted

Once Supabase replacements are implemented and verified:

- **Dart files:**
  - `lib/firebase_options.dart` (delete unless retained strictly for FCM)
  - `lib/core/services/firebase_service.dart` (replaced by `supabase_service.dart`)
  - `lib/core/errors/firebase_error_mapper.dart` (replaced by `supabase_error_mapper.dart`)
- **Firebase backend & rules:**
  - `functions/` directory (`package.json`, `tsconfig.json`, `src/`, `test/`, `lib/`, `node_modules/`)
  - `firestore.rules`
  - `firestore.indexes.json`
  - `firebase.json`
- **Android Firebase config (only if NOT using FCM):**
  - `android/app/google-services.json`
  - FlutterFire `com.google.gms.google-services` lines in `android/app/build.gradle.kts` and `android/settings.gradle.kts`
- **Legacy Firebase docs (replace with Supabase equivalents):**
  - `docs/FIREBASE_SETUP.md`, `docs/FIRESTORE_SECURITY_RULES.md`, `docs/PHASE_2_REPORT.md`, `docs/PHASE_3_REPORT.md` (or archive under `docs/archive/`)

---

## 7. Exact Order of Migration & Removal

1. **Provision Supabase Project & Schema:**
   - Create `profiles`, `partner_invitations`, `couples` tables in PostgreSQL.
   - Add `updated_at` triggers, RLS policies, transactional RPCs (`create_partner_invitation`, `submit_invitation_code`, `accept_partner_invitation`, `reject_partner_invitation`, `cancel_partner_invitation`, `disconnect_partner`), and Edge Function for `delete-account`.
2. **Add `supabase_flutter` & Config:**
   - Add `supabase_flutter` to `pubspec.yaml` while keeping Firebase intact temporarily so the app stays compilable during the switchover.
   - Add `SupabaseConfig` (`--dart-define` / env) and `SupabaseService.initialize()` + `SupabaseErrorMapper`.
3. **Migrate Startup & Auth Layer:**
   - Replace `FirebaseService.initialize()` in `lib/main.dart` with `SupabaseService.initialize()`.
   - Implement `SupabaseAuthRepository` + `SupabaseUserProfileRepository` behind existing `AuthRepository` and `UserProfileRepository` interfaces.
   - Update `authStateProvider` and `GoRouter` (`emailConfirmedAt != null` check).
4. **Migrate Partner Connection Layer:**
   - Update `PartnerInvitation` and `CoupleConnection` to parse ISO-8601 `DateTime` instead of Firestore `Timestamp`.
   - Implement `SupabasePartnerConnectionRepository` using `.stream()` and `.rpc(...)`.
5. **Update Tests & Verify Before Removal:**
   - Update `test/widget_test.dart`, `test/auth_phase2_test.dart`, and `test/partner_connection_phase3_test.dart` to use Supabase types/mocks.
   - Run `flutter analyze` and `flutter test` until 100% green.
6. **Remove Firebase Code, Dependencies & Native Config:**
   - Remove `firebase_auth`, `cloud_firestore`, `cloud_functions`, `firebase_app_check` (and `firebase_core` if not keeping FCM) from `pubspec.yaml`.
   - Delete `firebase_service.dart`, `firebase_error_mapper.dart`, `functions/`, `firestore.rules`, `firestore.indexes.json`, `firebase.json` (and `firebase_options.dart` / `google-services.json` if not keeping FCM).
   - Run `flutter pub get`, `flutter analyze`, `flutter test`, and `flutter build apk --debug`.

---

## 8. Risks & Required Tests

### Key Risks
- **Email Verification Differences:** Firebase `user.reload()` updates `emailVerified` in-place; Supabase relies on `onAuthStateChange` / `refreshSession()` and `user.emailConfirmedAt`.
- **Account Deletion:** Supabase client SDK cannot delete `auth.users` rows; a verified Edge Function using `SUPABASE_SERVICE_ROLE_KEY` is mandatory.
- **Realtime Filtering & RLS:** Supabase Realtime streams respect PostgreSQL RLS; tables must be added to the `supabase_realtime` publication and tested with two separate authenticated users.
- **FCM Decision:** Removing `firebase_core` and `google-services.json` now means re-adding them later if FCM is chosen for Phase 6 push notifications.

### Required Tests After Migration
1. `Supabase.initialize()` startup and `InitErrorApp` fallback on invalid/unreachable config.
2. Email/password registration, login, password reset, email verification gate, Google Sign-In, Apple Sign-In, and account deletion.
3. `profiles` creation on signup, permitted updates, and RLS isolation.
4. Partner invitation generation, duplicate prevention, 24h expiration, self-invite rejection, atomic acceptance, rejection, cancellation, and disconnect.
5. `flutter analyze`, `flutter test`, and `flutter build apk --debug`.
