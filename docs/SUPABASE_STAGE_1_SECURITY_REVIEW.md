# Supabase Stage 1 Security Review — Togetherly

**Status:** All Stage 1 security & configuration corrections applied locally and verified via static/unit tests. **Not yet deployed to production Supabase or executed against a live PostgreSQL instance.**

---

## Issues Found & Fixes Applied

| # | Issue | Fix Applied |
| --- | --- | --- |
| 1 | **RPC Execute Privileges:** Newly created PostgreSQL functions grant `EXECUTE` to `PUBLIC` (including `anon`) by default, and `expire_pending_invitations()` lacked a role restriction. | Explicitly revoked `PUBLIC` and `anon` `EXECUTE` privileges on all trigger/helper/RPC functions in both SQL migrations. Granted `EXECUTE` to `authenticated` only for the 6 user-facing RPCs, and restricted `expire_pending_invitations()` to `service_role` (with both `GRANT` and an in-function `service_role` check). Fixed `search_path` on all `SECURITY DEFINER` and trigger functions. |
| 2 | **Invitation Brute-Force / Rate Limiting:** `submit_invitation_code()` had no failed-attempt tracking or cooldown. | Added server-only `public.invitation_attempts` table (RLS enabled, zero client policies). `submit_invitation_code()` locks the caller's row, increments `failed_count` on invalid/missing codes, enforces a 15-minute `locked_until` cooldown at 5 failed attempts, and resets on success. |
| 3 | **Transaction Rollback Bug on Expired Invitations:** `submit_invitation_code()` and `accept_partner_invitation()` previously updated `status = 'expired'` and immediately raised an exception, rolling back the `expired` update. | Replaced the `raise exception` in those branches with structured `jsonb` returns (`{ ok: false, code: 'expired', status: 'expired', message: ... }`) so the `UPDATE` commits cleanly. |
| 4 | **Profile Deletion Orphan Risk (`profiles_delete_own`):** Allowing clients to `DELETE` `public.profiles` directly would leave orphaned `auth.users` rows. | Removed `profiles_delete_own` policy (`drop policy if exists "profiles_delete_own"`). Account deletion will be handled exclusively by a `delete-account` Edge Function in Stage 2. Verified `protect_profile_privileged_columns()` blocks client edits to `id`, `email`, `couple_id`, `account_status`, and `created_at`. |
| 5 | **Database Integrity (Exclusive Couple Membership):** `couples` needed an explicit DB-level guarantee against a user belonging to two active couples simultaneously. | Added `ensure_exclusive_active_couple()` (`BEFORE INSERT OR UPDATE` trigger on `public.couples`) checking `c.connection_status = 'connected' and c.member_ids && new.member_ids`, plus partial GIN index `idx_couples_connected_members`. |
| 6 | **Inconsistent Key Naming (`ANON_KEY` vs `PUBLISHABLE_KEY`):** `SupabaseService` used `publishableKey` while `SupabaseConfig` and `.env.example` used `SUPABASE_ANON_KEY`. | Standardized `.env.example`, `lib/core/config/supabase_config.dart`, `lib/core/services/supabase_service.dart`, `docs/SUPABASE_SCHEMA_PLAN.md`, and `test/supabase_stage1_test.dart` on `SUPABASE_PUBLISHABLE_KEY` and `publishableKey`. |

---

## Test Results

- **`flutter analyze --no-pub`:** Passed (`0` issues).
- **`flutter test --no-pub`:** All tests in `test/widget_test.dart`, `test/auth_phase2_test.dart`, `test/partner_connection_phase3_test.dart`, and `test/supabase_stage1_test.dart` passed (including SQL security & migration structure assertions).
- **Live PostgreSQL / Multi-User RLS Execution:** **Pending** — migrations have not been executed against a live Supabase project or local Supabase Docker instance yet. Full 3-account RLS & RPC runtime verification will be executed once Supabase project deployment is approved.
