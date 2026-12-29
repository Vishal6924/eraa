# Supabase Schema & Deployment Plan (Stage 1)

This document summarizes the PostgreSQL schema, Row Level Security (RLS), and RPC design prepared for review prior to production deployment.

## 1. Local Credentials Configuration
- Template: [.env.example](../.env.example)
- `.gitignore` excludes `.env`, `.env.local`, `.env.*.json`, and `supabase/.temp/`.
- Runtime loader: `SupabaseConfig.fromEnvironment()` in [supabase_config.dart](../lib/core/config/supabase_config.dart) reads `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` from `--dart-define` / `--dart-define-from-file`.
- SDK initializer: `SupabaseService.initialize()` in [supabase_service.dart](../lib/core/services/supabase_service.dart) uses PKCE auth flow.

## 2. Database Tables & Relationships
1. `public.couples`
   - `id` (`uuid`, PK), `member_ids` (`uuid[2]`, distinct), `connection_status` (`connected` | `disconnected`), `created_at`, `updated_at`.
2. `public.profiles`
   - `id` (`uuid`, PK -> `auth.users.id` ON DELETE CASCADE), `display_name`, `email`, `profile_image`, `timezone`, `couple_id` (`uuid` -> `public.couples.id` ON DELETE SET NULL), `account_status` (`active` | `disabled` | `deleted`), `created_at`, `updated_at`.
   - Trigger `on_auth_user_created` auto-provisions a `profiles` row for every new `auth.users` signup.
   - Trigger `trg_profiles_protect_privileged` blocks direct client modification of `id`, `email`, `couple_id`, `account_status`, and `created_at`.
3. `public.partner_invitations`
   - `id` (`uuid`, PK), `sender_id`, `recipient_id` (`recipient_id <> sender_id`), `invitation_code_hash` (`unique`), `status` (`pending` | `accepted` | `rejected` | `expired` | `cancelled`), `expires_at`, `created_at`, `accepted_at`.
   - Partial unique index `idx_invitations_sender_pending_unique` enforces at most one active `pending` invitation per sender.

## 3. Row Level Security (RLS)
- `profiles`: Readable by owner (`auth.uid() = id`) or an actively connected partner (`is_connected_partner(id)`). Insert/update/delete restricted to owner.
- `couples`: Readable only by active members (`auth.uid() = ANY(member_ids) AND connection_status = 'connected'`). Direct client writes denied.
- `partner_invitations`: Readable only by `sender_id` or `recipient_id`. Direct client writes denied.

## 4. Transactional RPCs (`202612290002_partner_connection_rpcs.sql`)
- `create_partner_invitation()`
- `submit_invitation_code(p_code)`
- `accept_partner_invitation(p_invitation_id)` (uses deterministic UUID row-locking order to prevent deadlocks and double-connection races)
- `reject_partner_invitation(p_invitation_id)`
- `cancel_partner_invitation(p_invitation_id)`
- `disconnect_partner()`
- `expire_pending_invitations()`

## 5. Pending Production Deployment (Awaiting Separate Approval)
No migrations have been pushed to production. Once approved, apply via Supabase CLI (`supabase db push`) or Supabase SQL Editor, and optionally schedule `expire_pending_invitations()` with `pg_cron`.
