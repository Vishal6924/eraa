-- Togetherly Stage 1 Migration: Transactional Partner Connection RPCs
-- All sensitive couple & invitation mutations execute server-side with row locks,
-- explicit EXECUTE grants, fixed search_path, and persistent rate-limit/expiry handling.

create or replace function public.create_partner_invitation()
returns jsonb
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  v_uid uuid := auth.uid();
  v_profile public.profiles%rowtype;
  v_alphabet constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  v_bytes bytea;
  v_raw text := '';
  v_code text;
  v_hash text;
  v_expires_at timestamptz := now() + interval '24 hours';
  v_inv_id uuid;
  v_i int;
begin
  if v_uid is null then
    raise exception 'Authentication required.' using errcode = '28000';
  end if;

  select * into v_profile
  from public.profiles
  where id = v_uid
  for update;

  if not found then
    raise exception 'User profile not found.' using errcode = 'P0002';
  end if;
  if v_profile.account_status <> 'active' then
    raise exception 'Account is not active.' using errcode = '42501';
  end if;
  if v_profile.couple_id is not null then
    raise exception 'You are already connected with a partner.' using errcode = 'P0001';
  end if;

  -- Expire any stale pending invitations from this sender before checking uniqueness.
  update public.partner_invitations
  set status = 'expired'
  where sender_id = v_uid
    and status = 'pending'
    and expires_at <= now();

  if exists (
    select 1 from public.partner_invitations
    where sender_id = v_uid and status = 'pending'
  ) then
    raise exception 'You already have an active pending invitation.' using errcode = '23505';
  end if;

  v_bytes := extensions.gen_random_bytes(8);
  for v_i in 0..7 loop
    v_raw := v_raw || substr(v_alphabet, (get_byte(v_bytes, v_i) % length(v_alphabet)) + 1, 1);
  end loop;
  v_code := substr(v_raw, 1, 4) || '-' || substr(v_raw, 5, 4);
  v_hash := encode(extensions.digest(replace(v_code, '-', ''), 'sha256'), 'hex');

  insert into public.partner_invitations (
    sender_id, recipient_id, invitation_code_hash, status, expires_at
  )
  values (v_uid, null, v_hash, 'pending', v_expires_at)
  returning id into v_inv_id;

  return jsonb_build_object(
    'ok', true,
    'invitation_id', v_inv_id,
    'code', v_code,
    'expires_at', v_expires_at,
    'status', 'pending'
  );
end;
$$;

create or replace function public.submit_invitation_code(p_code text)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  v_uid uuid := auth.uid();
  v_normalized text;
  v_hash text;
  v_claimer public.profiles%rowtype;
  v_sender public.profiles%rowtype;
  v_inv public.partner_invitations%rowtype;
  v_attempt public.invitation_attempts%rowtype;
  v_next_count integer;
  v_lock_until timestamptz;
begin
  if v_uid is null then
    raise exception 'Authentication required.' using errcode = '28000';
  end if;

  -- Lock & evaluate rate-limit state for this user.
  insert into public.invitation_attempts (user_id, failed_count, last_attempt_at)
  values (v_uid, 0, now())
  on conflict (user_id) do nothing;

  select * into v_attempt
  from public.invitation_attempts
  where user_id = v_uid
  for update;

  if v_attempt.locked_until is not null and v_attempt.locked_until > now() then
    return jsonb_build_object(
      'ok', false,
      'code', 'rate_limited',
      'message', 'Too many failed attempts. Please try again later.',
      'retry_after', v_attempt.locked_until
    );
  end if;

  if v_attempt.locked_until is not null and v_attempt.locked_until <= now() then
    update public.invitation_attempts
    set failed_count = 0,
        locked_until = null
    where user_id = v_uid;

    v_attempt.failed_count := 0;
    v_attempt.locked_until := null;
  end if;

  v_normalized := upper(regexp_replace(coalesce(p_code, ''), '[^A-Za-z0-9]', '', 'g'));
  if char_length(v_normalized) < 6 then
    return jsonb_build_object(
      'ok', false,
      'code', 'invalid_format',
      'message', 'Please enter a valid invitation code.'
    );
  end if;

  v_hash := encode(extensions.digest(v_normalized, 'sha256'), 'hex');

  select * into v_claimer
  from public.profiles
  where id = v_uid
  for update;

  if not found or v_claimer.account_status <> 'active' then
    raise exception 'Your account is not eligible.' using errcode = '42501';
  end if;
  if v_claimer.couple_id is not null then
    return jsonb_build_object(
      'ok', false,
      'code', 'already_connected',
      'message', 'You are already connected with a partner.'
    );
  end if;

  select * into v_inv
  from public.partner_invitations
  where invitation_code_hash = v_hash
  for update;

  if not found then
    v_next_count := v_attempt.failed_count + 1;
    v_lock_until := case when v_next_count >= 5 then now() + interval '15 minutes' else null end;
    update public.invitation_attempts
    set failed_count = v_next_count,
        last_attempt_at = now(),
        locked_until = v_lock_until
    where user_id = v_uid;

    return jsonb_build_object(
      'ok', false,
      'code', 'not_found',
      'message', 'Invitation code not found.'
    );
  end if;

  if v_inv.status <> 'pending' then
    return jsonb_build_object(
      'ok', false,
      'code', 'invalid_status',
      'status', v_inv.status,
      'message', format('This invitation is already %s.', v_inv.status)
    );
  end if;

  if v_inv.expires_at <= now() then
    -- Return structured response without raising so the 'expired' update persists.
    update public.partner_invitations set status = 'expired' where id = v_inv.id;
    return jsonb_build_object(
      'ok', false,
      'code', 'expired',
      'status', 'expired',
      'message', 'This invitation code has expired.'
    );
  end if;

  if v_inv.sender_id = v_uid then
    return jsonb_build_object(
      'ok', false,
      'code', 'self_invitation',
      'message', 'You cannot use your own invitation code.'
    );
  end if;

  if v_inv.recipient_id is not null and v_inv.recipient_id <> v_uid then
    return jsonb_build_object(
      'ok', false,
      'code', 'already_claimed',
      'message', 'This invitation has already been claimed by another user.'
    );
  end if;

  select * into v_sender
  from public.profiles
  where id = v_inv.sender_id
  for update;

  if not found or v_sender.account_status <> 'active' then
    return jsonb_build_object(
      'ok', false,
      'code', 'sender_unavailable',
      'message', 'Sender account is unavailable.'
    );
  end if;

  if v_sender.couple_id is not null then
    return jsonb_build_object(
      'ok', false,
      'code', 'sender_connected',
      'message', 'The sender is already connected with a partner.'
    );
  end if;

  update public.partner_invitations
  set recipient_id = v_uid
  where id = v_inv.id;

  update public.invitation_attempts
  set failed_count = 0,
      last_attempt_at = now(),
      locked_until = null
  where user_id = v_uid;

  return jsonb_build_object(
    'ok', true,
    'invitation_id', v_inv.id,
    'sender_id', v_inv.sender_id,
    'sender_display_name', v_sender.display_name,
    'expires_at', v_inv.expires_at,
    'status', 'pending'
  );
end;
$$;

create or replace function public.accept_partner_invitation(p_invitation_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_inv public.partner_invitations%rowtype;
  v_sender public.profiles%rowtype;
  v_recipient public.profiles%rowtype;
  v_couple_id uuid;
begin
  if v_uid is null then
    raise exception 'Authentication required.' using errcode = '28000';
  end if;

  select * into v_inv
  from public.partner_invitations
  where id = p_invitation_id
  for update;

  if not found then
    raise exception 'Invitation not found.' using errcode = 'P0002';
  end if;
  if v_inv.recipient_id is distinct from v_uid then
    raise exception 'Only the invitation recipient can accept this request.' using errcode = '42501';
  end if;
  if v_inv.status <> 'pending' then
    return jsonb_build_object(
      'ok', false,
      'code', 'invalid_status',
      'status', v_inv.status,
      'message', format('Invitation is already %s.', v_inv.status)
    );
  end if;
  if v_inv.expires_at <= now() then
    -- Return structured response without raising so the 'expired' update persists.
    update public.partner_invitations set status = 'expired' where id = v_inv.id;
    return jsonb_build_object(
      'ok', false,
      'code', 'expired',
      'status', 'expired',
      'message', 'This invitation has expired.'
    );
  end if;
  if v_inv.sender_id = v_uid then
    raise exception 'Cannot connect with yourself.' using errcode = '22023';
  end if;

  -- Lock both profiles in deterministic UUID order to avoid deadlocks.
  if v_inv.sender_id < v_uid then
    select * into v_sender from public.profiles where id = v_inv.sender_id for update;
    select * into v_recipient from public.profiles where id = v_uid for update;
  else
    select * into v_recipient from public.profiles where id = v_uid for update;
    select * into v_sender from public.profiles where id = v_inv.sender_id for update;
  end if;

  if v_sender.id is null or v_recipient.id is null then
    raise exception 'User profile missing.' using errcode = 'P0002';
  end if;
  if v_sender.couple_id is not null or v_recipient.couple_id is not null then
    return jsonb_build_object(
      'ok', false,
      'code', 'already_connected',
      'message', 'One of the accounts is already connected.'
    );
  end if;

  perform set_config('togetherly.internal_rpc', 'true', true);

  insert into public.couples (member_ids, connection_status)
  values (array[v_inv.sender_id, v_uid], 'connected')
  returning id into v_couple_id;

  update public.profiles
  set couple_id = v_couple_id
  where id in (v_inv.sender_id, v_uid);

  update public.partner_invitations
  set status = 'accepted', accepted_at = now()
  where id = v_inv.id;

  return jsonb_build_object(
    'ok', true,
    'couple_id', v_couple_id,
    'status', 'accepted'
  );
end;
$$;

create or replace function public.reject_partner_invitation(p_invitation_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_inv public.partner_invitations%rowtype;
begin
  if v_uid is null then
    raise exception 'Authentication required.' using errcode = '28000';
  end if;

  select * into v_inv
  from public.partner_invitations
  where id = p_invitation_id
  for update;

  if not found then
    raise exception 'Invitation not found.' using errcode = 'P0002';
  end if;
  if v_inv.recipient_id is distinct from v_uid then
    raise exception 'Only the invitation recipient can reject this request.' using errcode = '42501';
  end if;
  if v_inv.status <> 'pending' then
    return jsonb_build_object(
      'ok', false,
      'code', 'invalid_status',
      'status', v_inv.status,
      'message', format('Invitation is already %s.', v_inv.status)
    );
  end if;

  update public.partner_invitations
  set status = 'rejected'
  where id = v_inv.id;

  return jsonb_build_object('ok', true, 'status', 'rejected');
end;
$$;

create or replace function public.cancel_partner_invitation(p_invitation_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_inv public.partner_invitations%rowtype;
begin
  if v_uid is null then
    raise exception 'Authentication required.' using errcode = '28000';
  end if;

  select * into v_inv
  from public.partner_invitations
  where id = p_invitation_id
  for update;

  if not found then
    raise exception 'Invitation not found.' using errcode = 'P0002';
  end if;
  if v_inv.sender_id is distinct from v_uid then
    raise exception 'Only the sender can cancel this invitation.' using errcode = '42501';
  end if;
  if v_inv.status <> 'pending' then
    return jsonb_build_object(
      'ok', false,
      'code', 'invalid_status',
      'status', v_inv.status,
      'message', format('Invitation is already %s.', v_inv.status)
    );
  end if;

  update public.partner_invitations
  set status = 'cancelled'
  where id = v_inv.id;

  return jsonb_build_object('ok', true, 'status', 'cancelled');
end;
$$;

create or replace function public.disconnect_partner()
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_couple_id uuid;
  v_couple public.couples%rowtype;
begin
  if v_uid is null then
    raise exception 'Authentication required.' using errcode = '28000';
  end if;

  select couple_id into v_couple_id
  from public.profiles
  where id = v_uid
  for update;

  if v_couple_id is null then
    raise exception 'You are not connected to a partner.' using errcode = 'P0001';
  end if;

  select * into v_couple
  from public.couples
  where id = v_couple_id
  for update;

  perform set_config('togetherly.internal_rpc', 'true', true);

  if not found then
    update public.profiles set couple_id = null where id = v_uid;
    return jsonb_build_object('ok', true, 'status', 'disconnected');
  end if;

  if not (v_uid = any(v_couple.member_ids)) then
    raise exception 'You are not a member of this couple.' using errcode = '42501';
  end if;

  update public.profiles
  set couple_id = null
  where id = any(v_couple.member_ids);

  update public.couples
  set connection_status = 'disconnected'
  where id = v_couple_id;

  return jsonb_build_object('ok', true, 'status', 'disconnected');
end;
$$;

create or replace function public.expire_pending_invitations()
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_count integer;
begin
  if current_user not in ('postgres', 'supabase_admin', 'service_role')
     and coalesce(auth.role(), '') <> 'service_role' then
    raise exception 'Forbidden: service_role required.' using errcode = '42501';
  end if;

  update public.partner_invitations
  set status = 'expired'
  where status = 'pending'
    and expires_at <= now();

  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

-- ---------------------------------------------------------------------------
-- Explicit Function Execute Privileges
-- ---------------------------------------------------------------------------

revoke all on function public.create_partner_invitation() from public, anon;
grant execute on function public.create_partner_invitation() to authenticated;

revoke all on function public.submit_invitation_code(text) from public, anon;
grant execute on function public.submit_invitation_code(text) to authenticated;

revoke all on function public.accept_partner_invitation(uuid) from public, anon;
grant execute on function public.accept_partner_invitation(uuid) to authenticated;

revoke all on function public.reject_partner_invitation(uuid) from public, anon;
grant execute on function public.reject_partner_invitation(uuid) to authenticated;

revoke all on function public.cancel_partner_invitation(uuid) from public, anon;
grant execute on function public.cancel_partner_invitation(uuid) to authenticated;

revoke all on function public.disconnect_partner() from public, anon;
grant execute on function public.disconnect_partner() to authenticated;

revoke all on function public.expire_pending_invitations() from public, anon, authenticated;
grant execute on function public.expire_pending_invitations() to service_role;
