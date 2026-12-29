# Firestore Security Rules — Togetherly

Rules are defined in [firestore.rules](../firestore.rules) and indexed via [firestore.indexes.json](../firestore.indexes.json).

## Phase 2 Rules Summary
- **Authentication required:** All `users/{userId}` access requires `request.auth != null && request.auth.uid == userId`.
- **Create validation:** Requires `uid == userId`, `coupleId == null`, `accountStatus == 'active'`, valid `displayName` (1–100 chars), `email`, `timezone`, and rejects unknown fields.
- **Update restrictions:** Only `displayName`, `profileImage`, `timezone`, and `updatedAt` may be modified by the user. `uid`, `email`, `coupleId`, `createdAt`, and `accountStatus` cannot be changed by client writes.
- **Default deny:** All other collections (`/{document=**}`) deny read/write until Phase 3+ rules are introduced.

## Deploying Rules
```powershell
firebase deploy --only firestore:rules --project togetherly-60a63
```
