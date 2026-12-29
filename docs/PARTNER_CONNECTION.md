# Partner Connection System — Togetherly

Phase 3 implements a two-person, mutual-consent couple connection workflow backed by Firebase Cloud Functions and Cloud Firestore.

## Workflow
1. **Generate Invitation (`createPartnerInvitation`):**
   - Generates a cryptographically random 8-character code (`XXXX-XXXX`) using `crypto.randomBytes`.
   - Stores only the SHA-256 hash (`invitationCodeHash`) in `partnerInvitations/{invitationId}` with a 24-hour expiration (`expiresAt`).
   - Prevents duplicate active pending invitations per sender.
2. **Enter Code (`submitInvitationCode`):**
   - Normalizes and hashes the submitted code server-side.
   - Validates existence, `pending` status, non-expiration, `senderId != claimerId`, and that neither user already has a `coupleId`.
   - Links `recipientId` while keeping `status: 'pending'` so the receiver must explicitly approve.
3. **Approval (`acceptPartnerInvitation` / `rejectPartnerInvitation`):**
   - Inside a Firestore transaction, creates `couples/{coupleId}` (`memberIds` of size 2, `connectionStatus: 'connected'`), updates both `users/{uid}.coupleId`, and marks the invitation `accepted`.
   - Rejecting marks the invitation `rejected` without creating a couple document.
4. **Cancel / Expire / Disconnect:**
   - Senders can cancel pending invitations (`cancelPartnerInvitation`).
   - Scheduled function `expirePendingInvitations` runs hourly to mark expired invitations `expired`.
   - Either partner can disconnect (`disconnectPartner`), which sets `connectionStatus: 'disconnected'` and clears `coupleId` on both user documents.

## Screens Implemented
- `CreateConnectionScreen` (`/partner/connect`)
- `InvitationCodeScreen` (`/partner/invite`)
- `EnterInvitationCodeScreen` (`/partner/enter-code`)
- `IncomingRequestScreen` (`/partner/incoming-request`)
- `ConnectionAcceptedScreen` (`/partner/accepted`)
- `PartnerProfileScreen` (`/partner/profile`)
- `DisconnectConfirmationScreen` (`/partner/disconnect`)
