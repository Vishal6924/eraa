# Partner Connection Security — Togetherly

## Server-Side Enforcement (Cloud Functions)
- All sensitive mutations (`createPartnerInvitation`, `submitInvitationCode`, `acceptPartnerInvitation`, `rejectPartnerInvitation`, `cancelPartnerInvitation`, `disconnectPartner`) run in authenticated `onCall` Cloud Functions using Firestore transactions.
- Raw invitation codes are never stored in Firestore; only `invitationCodeHash` (SHA-256) is persisted.
- Transactions verify both users have `accountStatus == 'active'` and `coupleId == null` before creating `couples/{coupleId}`, preventing race conditions and double connections.

## Firestore Security Rules (`firestore.rules`)
- `partnerInvitations/{invitationId}`: Readable only by `senderId` or `recipientId`. Client writes are completely denied (`allow write: if false`).
- `couples/{coupleId}`: Readable only when `request.auth.uid in resource.data.memberIds`, `memberIds.size() <= 2`, and `connectionStatus == 'connected'`. Client writes are completely denied (`allow write: if false`).
- `users/{userId}`: Readable by the owner or an actively connected partner (`isConnectedPartner(userId)`). Clients cannot modify `coupleId` directly.
- Once disconnected (`connectionStatus != 'connected'` and `coupleId == null`), partner read access is immediately revoked.
