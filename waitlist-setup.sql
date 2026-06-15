-- Centsaura waitlist: table + count-safe read
-- Run this in the Supabase SQL editor. Kept fully separate from the app tables
-- (challenges, bypass_events). The anon/public key can INSERT a signup and read
-- ONLY the total count, never the list of emails.

-- ── waitlist table ───────────────────────────────────────────────────────────
create table if not exists public.waitlist (
  id          uuid        primary key default gen_random_uuid(),
  email       text        not null unique,         -- duplicate signups raise 23505; the page treats that as success
  segment     text,                                -- "Online shopping" | "Food delivery" | "Doom-scrolling" | "All of it" | null
  wants_beta  boolean     not null default false,
  created_at  timestamptz not null default now()
);

alter table public.waitlist enable row level security;

-- ── Anon may INSERT only ─────────────────────────────────────────────────────
-- There is deliberately NO select/update/delete policy for anon. With RLS on and
-- no select policy, the anon role can never read, list, or change the email rows.
grant insert on public.waitlist to anon;

create policy "waitlist_anon_insert"
  on public.waitlist
  for insert
  to anon
  with check (true);

-- ── Count-safe read ──────────────────────────────────────────────────────────
-- Returns ONLY the number of signups. SECURITY DEFINER runs as the function owner
-- so it can count past RLS, but it exposes nothing except the integer. The anon
-- role gets EXECUTE on this function and nothing else, so the email list stays
-- unreadable from the public key.
create or replace function public.waitlist_count()
returns integer
language sql
security definer
set search_path = public
as $$
  select count(*)::int from public.waitlist;
$$;

revoke all on function public.waitlist_count() from public;
grant execute on function public.waitlist_count() to anon;

-- ── How to verify the boundary (run as the anon key, e.g. from the page) ─────
--   supabase.rpc('waitlist_count')              -> returns the number  (allowed)
--   supabase.from('waitlist').select('email')   -> returns []          (RLS blocks the read)
