-- =====================================================================
-- CENTSAURA SUPABASE DATABASE SETUP
-- =====================================================================
-- Paste this entire file into the Supabase SQL Editor and click "Run".
-- SQL Editor: https://supabase.com/dashboard/project/kdcxrjlhpkbvofvwgnoo/sql/new
-- =====================================================================


-- =====================================================================
-- 1. PROFILES TABLE
-- Stores extended user data (name, avatar, stats, etc.) keyed to auth.users
-- =====================================================================
create table if not exists public.profiles (
    id              uuid references auth.users(id) on delete cascade primary key,
    name            text,
    email           text,
    avatar_url      text,
    created_at      timestamptz default now() not null,
    updated_at      timestamptz default now() not null,

    -- Centsaura stats (synced from device)
    current_streak       int     default 0  not null,
    longest_streak       int     default 0  not null,
    total_days_completed int     default 0  not null,
    bypass_count         int     default 0  not null,
    saved_amount         numeric default 0  not null,
    aura_xp              int     default 0  not null,
    aura_level           int     default 1  not null,
    last_synced_at       timestamptz
);


-- =====================================================================
-- 2. ROW LEVEL SECURITY (RLS)
-- Users can only read/write their own profile.
-- =====================================================================
alter table public.profiles enable row level security;

-- Drop existing policies if they exist (so this script is re-runnable)
drop policy if exists "Users can read own profile"   on public.profiles;
drop policy if exists "Users can insert own profile" on public.profiles;
drop policy if exists "Users can update own profile" on public.profiles;

create policy "Users can read own profile"
    on public.profiles for select
    using (auth.uid() = id);

create policy "Users can insert own profile"
    on public.profiles for insert
    with check (auth.uid() = id);

create policy "Users can update own profile"
    on public.profiles for update
    using (auth.uid() = id)
    with check (auth.uid() = id);


-- =====================================================================
-- 3. AUTO-CREATE PROFILE ON SIGNUP
-- When a new user signs up via supabase.auth.signUp, automatically
-- create a matching row in public.profiles using the user_metadata.name
-- =====================================================================
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
    insert into public.profiles (id, name, email)
    values (
        new.id,
        coalesce(new.raw_user_meta_data->>'name', split_part(new.email, '@', 1)),
        new.email
    )
    on conflict (id) do nothing;
    return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;

create trigger on_auth_user_created
    after insert on auth.users
    for each row execute function public.handle_new_user();


-- =====================================================================
-- 4. AUTO-UPDATE updated_at TIMESTAMP
-- =====================================================================
create or replace function public.handle_updated_at()
returns trigger
language plpgsql
as $$
begin
    new.updated_at = now();
    return new;
end;
$$;

drop trigger if exists on_profile_updated on public.profiles;

create trigger on_profile_updated
    before update on public.profiles
    for each row execute function public.handle_updated_at();


-- =====================================================================
-- 5. (Optional) BYPASS LOG TABLE
-- Tracks bypass attempts across devices for analytics/sync
-- =====================================================================
create table if not exists public.bypass_log (
    id              uuid default gen_random_uuid() primary key,
    user_id         uuid references auth.users(id) on delete cascade not null,
    challenge_type  text,
    completed       boolean default false,
    used_grace_day  boolean default false,
    emotion_tag     text,
    created_at      timestamptz default now() not null
);

alter table public.bypass_log enable row level security;

drop policy if exists "Users can read own bypass log"   on public.bypass_log;
drop policy if exists "Users can insert own bypass log" on public.bypass_log;

create policy "Users can read own bypass log"
    on public.bypass_log for select
    using (auth.uid() = user_id);

create policy "Users can insert own bypass log"
    on public.bypass_log for insert
    with check (auth.uid() = user_id);


-- =====================================================================
-- 6. (Optional) JOURNAL ENTRIES TABLE
-- Cloud-sync journal entries
-- =====================================================================
create table if not exists public.journal_entries (
    id                uuid default gen_random_uuid() primary key,
    user_id           uuid references auth.users(id) on delete cascade not null,
    mood              text,
    temptation_level  int,
    note              text,
    created_at        timestamptz default now() not null
);

alter table public.journal_entries enable row level security;

drop policy if exists "Users can read own journal"   on public.journal_entries;
drop policy if exists "Users can insert own journal" on public.journal_entries;
drop policy if exists "Users can update own journal" on public.journal_entries;
drop policy if exists "Users can delete own journal" on public.journal_entries;

create policy "Users can read own journal"
    on public.journal_entries for select
    using (auth.uid() = user_id);

create policy "Users can insert own journal"
    on public.journal_entries for insert
    with check (auth.uid() = user_id);

create policy "Users can update own journal"
    on public.journal_entries for update
    using (auth.uid() = user_id);

create policy "Users can delete own journal"
    on public.journal_entries for delete
    using (auth.uid() = user_id);


-- =====================================================================
-- DONE!
-- =====================================================================
-- Verify everything worked:
--   select * from public.profiles;        (should be empty until first signup)
--   select * from auth.users;             (admin view of users)
-- =====================================================================
