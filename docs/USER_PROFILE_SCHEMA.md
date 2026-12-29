# User Profile Schema (`users/{uid}`)

Each authenticated user has a single profile document at `users/{uid}` in Cloud Firestore.

## Document Fields
| Field | Type | Constraints / Notes |
| --- | --- | --- |
| `uid` | `string` | Must equal document ID and `request.auth.uid` |
| `displayName` | `string` | 1–100 characters |
| `email` | `string` | User email address |
| `profileImage` | `string \| null` | Optional photo URL |
| `timezone` | `string` | Device/user timezone string |
| `coupleId` | `string \| null` | `null` on creation; managed by Phase 3+ |
| `createdAt` | `timestamp` | `FieldValue.serverTimestamp()` |
| `updatedAt` | `timestamp` | `FieldValue.serverTimestamp()` |
| `accountStatus` | `string` | `"active"` on creation |

**Security note:** Passwords and authentication secrets are never stored in Firestore.
