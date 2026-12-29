# Authentication Testing — Togetherly

## Automated Unit & Widget Tests
Located in [test/widget_test.dart](../test/widget_test.dart) and [test/auth_phase2_test.dart](../test/auth_phase2_test.dart):
- `computeAuthRedirect` guard logic (unauthenticated, unverified, verified, no redirect loops)
- `FirebaseErrorMapper` error translation for Auth & Firestore codes
- `UserProfile` serialization (`coupleId: null`, `accountStatus: 'active'`, no password field)
- `LoginScreen` validation & error display
- `RegisterScreen` full name, email, password, confirm password validation & repository call
- `ForgotPasswordScreen` reset email dispatch & feedback
- `EmailVerificationScreen` verification reload & resend email
- `ProfileScreen` profile display & sign out
- Protected `/home` redirect when unauthenticated

## Local Firebase Emulator Suite
`firebase.json` is preconfigured for Auth (`9099`) and Firestore (`8080`):
```powershell
firebase emulators:start --only auth,firestore
```
*(Requires Java JDK installed on the machine for Firestore Emulator.)*
