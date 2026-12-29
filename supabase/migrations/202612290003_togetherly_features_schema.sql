-- Togetherly Feature Migration: Routines, Alarms, Location, Find My Phone,
-- Consent-Based Camera Assistance, Partner Care, Shared Calendar & Privacy Center.

create or replace function public.is_active_couple_member(target_couple_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.couples c
    where c.id = target_couple_id
      and c.connection_status = 'connected'
      and auth.uid() = any(c.member_ids)
  );
$$;

revoke all on function public.is_active_couple_member(uuid) from public, anon;
grant execute on function public.is_active_couple_member(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- 1. Privacy, Consent & Sharing Preferences
-- ---------------------------------------------------------------------------

create table if not exists public.routine_sharing_settings (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  share_routines boolean not null default false,
  share_completion_alerts boolean not null default false,
  updated_at timestamptz not null default now()
);

create table if not exists public.notification_preferences (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  routine_reminders boolean not null default true,
  partner_routine_alerts boolean not null default true,
  location_alerts boolean not null default true,
  calendar_reminders boolean not null default true,
  care_messages boolean not null default true,
  quiet_hours_enabled boolean not null default false,
  quiet_start text not null default '22:30',
  quiet_end text not null default '07:00',
  updated_at timestamptz not null default now()
);

create table if not exists public.consent_records (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  share_routines boolean not null default false,
  share_location boolean not null default false,
  background_location boolean not null default false,
  receive_ring_requests boolean not null default false,
  allow_camera_assistance boolean not null default false,
  notifications_enabled boolean not null default true,
  shared_calendar_enabled boolean not null default true,
  routines_consented_at timestamptz,
  location_consented_at timestamptz,
  ring_consented_at timestamptz,
  camera_consented_at timestamptz,
  updated_at timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- 2. Personal & Shared Routines + Smart Alarms
-- ---------------------------------------------------------------------------

create table if not exists public.personal_routines (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  title text not null check (char_length(trim(title)) between 1 and 120),
  description text not null default '',
  category text not null default 'Wake Up',
  scheduled_time text not null, -- HH:mm
  repeat_days integer[] not null default array[1,2,3,4,5,6,7],
  is_shared boolean not null default false,
  is_enabled boolean not null default true,
  reminder_enabled boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.routine_completions (
  id uuid primary key default gen_random_uuid(),
  routine_id uuid not null references public.personal_routines(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  completed_date date not null,
  status text not null check (status in ('pending', 'completed', 'skipped')),
  completed_at timestamptz,
  note text,
  updated_at timestamptz not null default now(),
  unique (routine_id, completed_date)
);

create table if not exists public.smart_alarms (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  title text not null check (char_length(trim(title)) between 1 and 120),
  alarm_time text not null, -- HH:mm
  repeat_days integer[] not null default array[1,2,3,4,5,6,7],
  sound_name text not null default 'default',
  vibration boolean not null default true,
  is_enabled boolean not null default true,
  routine_id uuid references public.personal_routines(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- 3. Location Sharing, Find My Phone & Consent-Based Camera Assistance
-- ---------------------------------------------------------------------------

create table if not exists public.location_sharing_sessions (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  couple_id uuid references public.couples(id) on delete set null,
  is_sharing boolean not null default false,
  sharing_mode text not null default 'while_using'
    check (sharing_mode in ('while_using', 'background', 'temporary')),
  expires_at timestamptz,
  history_enabled boolean not null default false,
  battery_level integer,
  last_seen_at timestamptz,
  updated_at timestamptz not null default now()
);

create table if not exists public.location_updates (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  couple_id uuid not null references public.couples(id) on delete cascade,
  latitude double precision not null,
  longitude double precision not null,
  accuracy double precision,
  battery_level integer,
  recorded_at timestamptz not null default now()
);

create table if not exists public.device_registrations (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  device_name text not null default 'Android Device',
  platform text not null default 'android',
  battery_level integer,
  last_seen_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id, platform)
);

create table if not exists public.phone_ring_requests (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples(id) on delete cascade,
  requester_id uuid not null references public.profiles(id) on delete cascade,
  target_user_id uuid not null references public.profiles(id) on delete cascade,
  status text not null default 'ringing'
    check (status in ('ringing', 'stopped', 'expired', 'declined')),
  created_at timestamptz not null default now(),
  stopped_at timestamptz,
  check (requester_id <> target_user_id)
);

create table if not exists public.camera_sessions (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples(id) on delete cascade,
  requester_id uuid not null references public.profiles(id) on delete cascade,
  target_user_id uuid not null references public.profiles(id) on delete cascade,
  status text not null default 'requested'
    check (status in ('requested', 'accepted', 'declined', 'active', 'ended')),
  created_at timestamptz not null default now(),
  accepted_at timestamptz,
  ended_at timestamptz,
  check (requester_id <> target_user_id)
);

-- ---------------------------------------------------------------------------
-- 4. Partner Care & Shared Calendar
-- ---------------------------------------------------------------------------

create table if not exists public.care_messages (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples(id) on delete cascade,
  sender_id uuid not null references public.profiles(id) on delete cascade,
  recipient_id uuid not null references public.profiles(id) on delete cascade,
  message_type text not null default 'quick'
    check (message_type in ('quick', 'custom', 'note', 'reminder')),
  content text not null check (char_length(trim(content)) between 1 and 1000),
  is_read boolean not null default false,
  created_at timestamptz not null default now(),
  check (sender_id <> recipient_id)
);

create table if not exists public.shared_calendar_events (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples(id) on delete cascade,
  created_by uuid not null references public.profiles(id) on delete cascade,
  title text not null check (char_length(trim(title)) between 1 and 140),
  description text not null default '',
  event_type text not null default 'shared'
    check (event_type in ('shared', 'anniversary', 'birthday', 'reminder')),
  event_date timestamptz not null,
  reminder_minutes_before integer not null default 30,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- 5. Indexes & Triggers
-- ---------------------------------------------------------------------------

create index if not exists idx_personal_routines_user on public.personal_routines(user_id);
create index if not exists idx_routine_completions_user_date on public.routine_completions(user_id, completed_date);
create index if not exists idx_smart_alarms_user on public.smart_alarms(user_id);
create index if not exists idx_location_updates_user_time on public.location_updates(user_id, recorded_at desc);
create index if not exists idx_phone_ring_target_status on public.phone_ring_requests(target_user_id, status);
create index if not exists idx_camera_sessions_target_status on public.camera_sessions(target_user_id, status);
create index if not exists idx_care_messages_couple_time on public.care_messages(couple_id, created_at desc);
create index if not exists idx_calendar_events_couple_date on public.shared_calendar_events(couple_id, event_date);

do $$
declare
  t text;
begin
  foreach t in array array[
    'routine_sharing_settings',
    'notification_preferences',
    'consent_records',
    'personal_routines',
    'routine_completions',
    'smart_alarms',
    'location_sharing_sessions',
    'device_registrations',
    'shared_calendar_events'
  ] loop
    execute format('drop trigger if exists trg_%I_updated_at on public.%I', t, t);
    execute format('create trigger trg_%I_updated_at before update on public.%I for each row execute function public.set_updated_at()', t, t);
  end loop;
end $$;

-- ---------------------------------------------------------------------------
-- 6. Row Level Security (RLS)
-- ---------------------------------------------------------------------------

alter table public.routine_sharing_settings enable row level security;
alter table public.notification_preferences enable row level security;
alter table public.consent_records enable row level security;
alter table public.personal_routines enable row level security;
alter table public.routine_completions enable row level security;
alter table public.smart_alarms enable row level security;
alter table public.location_sharing_sessions enable row level security;
alter table public.location_updates enable row level security;
alter table public.device_registrations enable row level security;
alter table public.phone_ring_requests enable row level security;
alter table public.camera_sessions enable row level security;
alter table public.care_messages enable row level security;
alter table public.shared_calendar_events enable row level security;

-- routine_sharing_settings
create policy "rss_owner_all" on public.routine_sharing_settings
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "rss_partner_select" on public.routine_sharing_settings
  for select using (public.is_connected_partner(user_id));

-- notification_preferences (strictly private)
create policy "notif_owner_all" on public.notification_preferences
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- consent_records
create policy "consent_owner_all" on public.consent_records
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "consent_partner_select" on public.consent_records
  for select using (public.is_connected_partner(user_id));

-- personal_routines
create policy "routines_owner_all" on public.personal_routines
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "routines_partner_select_shared" on public.personal_routines
  for select using (
    is_shared = true
    and public.is_connected_partner(user_id)
    and exists (
      select 1 from public.routine_sharing_settings rss
      where rss.user_id = personal_routines.user_id and rss.share_routines = true
    )
  );

-- routine_completions
create policy "completions_owner_all" on public.routine_completions
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "completions_partner_select_shared" on public.routine_completions
  for select using (
    public.is_connected_partner(user_id)
    and exists (
      select 1 from public.personal_routines pr
      join public.routine_sharing_settings rss on rss.user_id = pr.user_id
      where pr.id = routine_completions.routine_id
        and pr.is_shared = true
        and rss.share_routines = true
    )
  );

-- smart_alarms (strictly private)
create policy "alarms_owner_all" on public.smart_alarms
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- location_sharing_sessions
create policy "loc_sess_owner_all" on public.location_sharing_sessions
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "loc_sess_partner_select" on public.location_sharing_sessions
  for select using (public.is_connected_partner(user_id));

-- location_updates
create policy "loc_upd_owner_all" on public.location_updates
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "loc_upd_partner_select_consented" on public.location_updates
  for select using (
    public.is_connected_partner(user_id)
    and exists (
      select 1 from public.location_sharing_sessions s
      where s.user_id = location_updates.user_id
        and s.is_sharing = true
        and (s.expires_at is null or s.expires_at > now())
    )
  );

-- device_registrations
create policy "device_owner_all" on public.device_registrations
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "device_partner_select" on public.device_registrations
  for select using (public.is_connected_partner(user_id));

-- phone_ring_requests
create policy "ring_participants_select" on public.phone_ring_requests
  for select using (
    public.is_active_couple_member(couple_id)
    and (auth.uid() = requester_id or auth.uid() = target_user_id)
  );
create policy "ring_requester_insert" on public.phone_ring_requests
  for insert with check (
    auth.uid() = requester_id
    and public.is_active_couple_member(couple_id)
    and public.is_connected_partner(target_user_id)
    and exists (
      select 1 from public.consent_records c
      where c.user_id = target_user_id and c.receive_ring_requests = true
    )
  );
create policy "ring_participants_update" on public.phone_ring_requests
  for update using (
    public.is_active_couple_member(couple_id)
    and (auth.uid() = requester_id or auth.uid() = target_user_id)
  );

-- camera_sessions (explicit per-session consent)
create policy "camera_participants_select" on public.camera_sessions
  for select using (
    public.is_active_couple_member(couple_id)
    and (auth.uid() = requester_id or auth.uid() = target_user_id)
  );
create policy "camera_requester_insert" on public.camera_sessions
  for insert with check (
    auth.uid() = requester_id
    and status = 'requested'
    and public.is_active_couple_member(couple_id)
    and public.is_connected_partner(target_user_id)
    and exists (
      select 1 from public.consent_records c
      where c.user_id = target_user_id and c.allow_camera_assistance = true
    )
  );
create policy "camera_participants_update" on public.camera_sessions
  for update using (
    public.is_active_couple_member(couple_id)
    and (
      auth.uid() = target_user_id
      or (auth.uid() = requester_id and status in ('requested', 'accepted', 'active'))
    )
  )
  with check (
    auth.uid() = target_user_id
    or (auth.uid() = requester_id and status = 'ended')
  );

-- care_messages
create policy "care_couple_select" on public.care_messages
  for select using (
    public.is_active_couple_member(couple_id)
    and (auth.uid() = sender_id or auth.uid() = recipient_id)
  );
create policy "care_sender_insert" on public.care_messages
  for insert with check (
    auth.uid() = sender_id
    and public.is_active_couple_member(couple_id)
    and public.is_connected_partner(recipient_id)
  );
create policy "care_recipient_update_read" on public.care_messages
  for update using (auth.uid() = recipient_id)
  with check (auth.uid() = recipient_id);

-- shared_calendar_events
create policy "calendar_couple_all" on public.shared_calendar_events
  for all using (public.is_active_couple_member(couple_id))
  with check (public.is_active_couple_member(couple_id));

-- ---------------------------------------------------------------------------
-- 7. Realtime Publication
-- ---------------------------------------------------------------------------

do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    alter publication supabase_realtime add table
      public.personal_routines,
      public.routine_completions,
      public.routine_sharing_settings,
      public.location_sharing_sessions,
      public.location_updates,
      public.phone_ring_requests,
      public.camera_sessions,
      public.care_messages,
      public.shared_calendar_events,
      public.consent_records;
  end if;
exception
  when duplicate_object then null;
end $$;
