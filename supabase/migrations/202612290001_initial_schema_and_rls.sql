-- Togetherly Stage 1 Migration: Core Schema, Indexes, Triggers & RLS Policies
-- Review before applying to production Supabase.

create extension if not exists pgcrypto with schema extensions;

-- ---------------------------------------------------------------------------
-- 1. Tables
-- ---------------------------------------------------------------------------

create table if not exists public.couples (
  id uuid primary key default gen_random_uuid(),
  member_ids uuid[] not null check (
    cardinality(member_ids) = 2
    and member_ids[1] <> member_ids[2]
  ),
  connection_status text not null default 'connected' check (
    connection_status in ('connected', 'disconnected')
  ),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null check (
    char_length(trim(display_name)) between 1 and 100
  ),
  email text not null,
  profile_image text,
  timezone text not null default 'UTC' check (
    char_length(trim(timezone)) >= 1
  ),
  couple_id uuid references public.couples(id) on delete set null,
  account_status text not null default 'active' check (
    account_status in ('active', 'disabled', 'deleted')
  ),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.partner_invitations (
  id uuid primary key default gen_random_uuid(),
  sender_id uuid not null references public.profiles(id) on delete cascade,
  recipient_id uuid references public.profiles(id) on delete set null,
  invitation_code_hash text not null unique,
  status text not null default 'pending' check (
    status in ('pending', 'accepted', 'rejected', 'expired', 'cancelled')
  ),
  expires_at timestamptz not null,
  created_at timestamptz not null default now(),
  accepted_at timestamptz,
  constraint chk_invitation_not_self check (
    recipient_id is null or recipient_id <> sender_id
  )
);

-- Server-only table for brute-force & rate-limit tracking on submit_invitation_code.
create table if not exists public.invitation_attempts (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  failed_count integer not null default 0 check (failed_count >= 0),
  last_attempt_at timestamptz not null default now(),
  locked_until timestamptz
);

-- ---------------------------------------------------------------------------
-- 2. Indexes
-- ---------------------------------------------------------------------------

create index if not exists idx_profiles_couple_id
  on public.profiles(couple_id);

create index if not exists idx_couples_member_ids_gin
  on public.couples using gin(member_ids);

create index if not exists idx_couples_connected_members
  on public.couples using gin(member_ids)
  where connection_status = 'connected';

-- Enforce at most one active pending invitation per sender at database level.
create unique index if not exists idx_invitations_sender_pending_unique
  on public.partner_invitations(sender_id)
  where status = 'pending';

create index if not exists idx_invitations_recipient_status
  on public.partner_invitations(recipient_id, status);

create index if not exists idx_invitations_status_expires
  on public.partner_invitations(status, expires_at);

-- ---------------------------------------------------------------------------
-- 3. Trigger Functions
-- ---------------------------------------------------------------------------

create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists trg_couples_updated_at on public.couples;
create trigger trg_couples_updated_at
  before update on public.couples
  for each row execute function public.set_updated_at();

drop trigger if exists trg_profiles_updated_at on public.profiles;
create trigger trg_profiles_updated_at
  before update on public.profiles
  for each row execute function public.set_updated_at();

-- Prevent a user from belonging to more than one active connected couple.
create or replace function public.ensure_exclusive_active_couple()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if new.connection_status = 'connected' then
    if exists (
      select 1
      from public.couples c
      where c.id <> new.id
        and c.connection_status = 'connected'
        and c.member_ids && new.member_ids
    ) then
      raise exception 'A user cannot belong to two active couples.' using errcode = '23505';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_couples_exclusive_active on public.couples;
create trigger trg_couples_exclusive_active
  before insert or update on public.couples
  for each row execute function public.ensure_exclusive_active_couple();

-- Prevent direct client tampering with privileged profile columns.
create or replace function public.protect_profile_privileged_columns()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if current_setting('togetherly.internal_rpc', true) = 'true'
     or current_user in ('postgres', 'supabase_admin', 'service_role') then
    return new;
  end if;

  if new.id is distinct from old.id
     or new.email is distinct from old.email
     or new.couple_id is distinct from old.couple_id
     or new.account_status is distinct from old.account_status
     or new.created_at is distinct from old.created_at then
    raise exception 'Cannot modify protected profile fields directly.' using errcode = '42501';
  end if;

  return new;
end;
$$;

drop trigger if exists trg_profiles_protect_privileged on public.profiles;
create trigger trg_profiles_protect_privileged
  before update on public.profiles
  for each row execute function public.protect_profile_privileged_columns();

-- Auto-create profile row when a new auth.users account is created.
create or replace function public.handle_new_auth_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_name text;
begin
  v_name := coalesce(
    nullif(trim(new.raw_user_meta_data->>'display_name'), ''),
    nullif(trim(new.raw_user_meta_data->>'full_name'), ''),
    nullif(split_part(coalesce(new.email, ''), '@', 1), ''),
    'Togetherly User'
  );

  insert into public.profiles (id, display_name, email, profile_image)
  values (
    new.id,
    left(v_name, 100),
    coalesce(new.email, ''),
    new.raw_user_meta_data->>'avatar_url'
  )
  on conflict (id) do nothing;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_auth_user();

-- ---------------------------------------------------------------------------
-- 4. RLS Helper & Policies
-- ---------------------------------------------------------------------------

create or replace function public.is_connected_partner(target_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.couples c
    where c.connection_status = 'connected'
      and auth.uid() = any(c.member_ids)
      and target_user_id = any(c.member_ids)
      and target_user_id <> auth.uid()
  );
$$;

alter table public.couples enable row level security;
alter table public.profiles enable row level security;
alter table public.partner_invitations enable row level security;
alter table public.invitation_attempts enable row level security;

-- profiles policies (no direct client DELETE; account deletion is handled via Edge Function)
drop policy if exists "profiles_select_own_or_partner" on public.profiles;
create policy "profiles_select_own_or_partner"
  on public.profiles for select
  using (auth.uid() = id or public.is_connected_partner(id));

drop policy if exists "profiles_insert_own" on public.profiles;
create policy "profiles_insert_own"
  on public.profiles for insert
  with check (
    auth.uid() = id
    and couple_id is null
    and account_status = 'active'
  );

drop policy if exists "profiles_update_own" on public.profiles;
create policy "profiles_update_own"
  on public.profiles for update
  using (auth.uid() = id)
  with check (auth.uid() = id);

drop policy if exists "profiles_delete_own" on public.profiles;

-- couples policies (read-only for active members; mutations via RPC only)
drop policy if exists "couples_select_active_member" on public.couples;
create policy "couples_select_active_member"
  on public.couples for select
  using (
    auth.uid() = any(member_ids)
    and connection_status = 'connected'
  );

-- partner_invitations policies (read-only for sender/recipient; mutations via RPC only)
drop policy if exists "invitations_select_participant" on public.partner_invitations;
create policy "invitations_select_participant"
  on public.partner_invitations for select
  using (
    auth.uid() = sender_id
    or auth.uid() = recipient_id
  );

-- invitation_attempts has RLS enabled with no client policies (RPC/service_role only).

-- ---------------------------------------------------------------------------
-- 5. Function Execute Privileges
-- ---------------------------------------------------------------------------

revoke all on function public.set_updated_at() from public, anon, authenticated;
revoke all on function public.ensure_exclusive_active_couple() from public, anon, authenticated;
revoke all on function public.protect_profile_privileged_columns() from public, anon, authenticated;
revoke all on function public.handle_new_auth_user() from public, anon, authenticated;
revoke all on function public.is_connected_partner(uuid) from public, anon;
grant execute on function public.is_connected_partner(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- 6. Realtime Publication
-- ---------------------------------------------------------------------------

do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    alter publication supabase_realtime add table public.profiles, public.couples, public.partner_invitations;
  end if;
exception
  when duplicate_object then null;
end $$;
