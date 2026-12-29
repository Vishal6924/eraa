# Authentication Architecture — Togetherly

## Providers & Repositories
- `AuthRepository` (`FirebaseAuthRepository`) in `lib/features/authentication/data/auth_repository.dart`
- `UserProfileRepository` (`FirestoreUserProfileRepository`) in `lib/features/authentication/data/user_profile_repository.dart`
- `authStateProvider` (`StreamProvider<User?>` backed by `FirebaseAuth.userChanges()`)
- `currentUserProfileProvider` (`StreamProvider<UserProfile?>` watching `users/{uid}`)
- `authControllerProvider` (`AuthController` managing loading, error, and success states)

## Supported Flows
1. **Email & Password Registration:** Creates Firebase Auth user, updates `displayName`, creates `users/{uid}` in Firestore via transaction, and sends email verification.
2. **Email & Password Login:** Authenticates with Firebase Auth and ensures `users/{uid}` exists.
3. **Email Verification Gate:** Unverified users are routed to `/verify-email` (`EmailVerificationScreen`) where they can reload verification status or resend the verification email.
4. **Forgot Password:** Sends a Firebase password reset email via `sendPasswordResetEmail`.
5. **Google Sign-In:** Uses `google_sign_in` (`GoogleSignIn.instance.initialize()` + `authenticate()`), handles user cancellation cleanly, and signs in with `GoogleAuthProvider.credential`.
6. **Apple Sign-In (iOS/macOS):** Generates a cryptographic 32-char random nonce + SHA-256 digest via `crypto`, exchanges `SignInWithApple.getAppleIDCredential` with `OAuthProvider('apple.com')`.
7. **Account Deletion:** Prompts for confirmation (and password reauthentication for email/password accounts), deletes `users/{uid}`, and deletes the Firebase Auth user.
8. **GoRouter Guards:** `computeAuthRedirect` in `lib/app/router.dart` enforces unauthenticated, unverified, and verified routing without redirect loops.
