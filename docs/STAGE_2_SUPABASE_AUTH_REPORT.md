# Stage 2: Supabase Authentication Migration Report

**Scope:** Local development implementation only. Firebase files/packages are preserved for rollback, partner connection remains on Stage 3 scope, and nothing was deployed to production.

---

## 1. Firebase-to-Supabase Authentication Mapping

| Capability | Firebase (Retained for Rollback) | Supabase (Active in Stage 2) |
| --- | --- | --- |
| App Initialization | `FirebaseService.initialize()` | `SupabaseService.initialize()` in `lib/main.dart` (PKCE flow) |
| Error Mapping | `FirebaseErrorMapper` | `SupabaseErrorMapper` (`AuthException`, `PostgrestException`, `FunctionException`) |
| User Identity Model | `firebase_auth.User` | Backend-agnostic `AuthUser` (`emailVerified = user.emailConfirmedAt != null`) |
| Auth Repository | `FirebaseAuthRepository` | `SupabaseAuthRepository` implementing `AppAuthRepository` |
| Email/Password Sign-Up & Login | `createUserWithEmailAndPassword` / `signInWithEmailAndPassword` | `signUp(emailRedirectTo: com.example.togetherly://login-callback)` / `signInWithPassword` |
| Email Verification | `sendEmailVerification` / `user.reload()` | `resend(type: OtpType.signup)` / `refreshSession()` |
| Forgot & Reset Password | `sendPasswordResetEmail` | `resetPasswordForEmail(redirectTo: com.example.togetherly://reset-callback)` + `ResetPasswordScreen` (`updateUser`) |
| Google & Apple Sign-In | `GoogleAuthProvider` / `OAuthProvider('apple.com')` | `supabase.auth.signInWithIdToken(provider: OAuthProvider.google / apple)` |
| User Profile Storage | `FirestoreUserProfileRepository` (`users/{uid}`) | `SupabaseUserProfileRepository` (`public.profiles`) |
| Account Deletion | Client `user.delete()` | `delete-account` Edge Function (`supabase/functions/delete-account/index.ts`) using server-side `SUPABASE_SERVICE_ROLE_KEY` |
| Deep Links | None | `AndroidManifest.xml` intent-filter + `ios/Runner/Info.plist` `CFBundleURLTypes` (`com.example.togetherly`) + `GoRouter` `/login-callback` & `/reset-callback` |

---

## 2. Remaining Firebase Dependencies (Intentionally Retained)
- `lib/features/partner_connection/` (`FirebasePartnerConnectionRepository`, `CoupleConnection`, `PartnerInvitation`, `partner_connection_controller.dart`) still uses `cloud_firestore` and `cloud_functions` until **Stage 3**.
- `lib/core/services/firebase_service.dart`, `lib/core/errors/firebase_error_mapper.dart`, `lib/firebase_options.dart`, `lib/features/authentication/data/auth_repository.dart`, `lib/features/authentication/data/user_profile_repository.dart`, and `pubspec.yaml` Firebase packages are retained for rollback until **Stage 5**.

---

## 3. Remaining Manual Configuration
1. **Run Locally with `--dart-define` / `.env.json`:**
   ```powershell
   flutter run --dart-define=SUPABASE_URL=http://127.0.0.1:54321 --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_ACJWlzQHlZjBrEguHvfOxg_3BJgxAaH
   ```
   *(On Android Emulator, use `http://10.0.2.2:54321` for local Supabase API.)*
2. **Supabase Dashboard (when deploying to staging/production later):**
   - Add `com.example.togetherly://login-callback`, `com.example.togetherly://login-callback/**`, and `com.example.togetherly://reset-callback` to **Authentication → URL Configuration**.
   - Configure Google & Apple OAuth client IDs in Supabase Dashboard.
   - Deploy `supabase/functions/delete-account` when approved.
3. **Permanent Application ID Check:** Deep links currently use `com.example.togetherly`. If you change the Android `applicationId` / iOS `PRODUCT_BUNDLE_IDENTIFIER` before store release, update `AppConstants.deepLinkScheme`, `AndroidManifest.xml`, `ios/Runner/Info.plist`, and Supabase URL Configuration to match.
