# Centsaura — Supabase Setup Guide

---

## Step 1: Create the Supabase project

1. Go to [https://supabase.com](https://supabase.com) and sign in.
2. Click **New project**.
3. Name it `centsaura`, pick a region close to your users (e.g. US East), set a strong database password, click **Create new project**.
4. Wait ~2 minutes for provisioning.

---

## Step 2: Get your API keys

1. In the Supabase dashboard sidebar click **Settings → API**.
2. Copy two values:
   - **Project URL** — looks like `https://abcdefgh.supabase.co`
   - **anon / public** key — a long JWT starting with `eyJ...`

> **Important:** Use the `anon` key in the app. The `service_role` / `sb_secret_` key bypasses Row Level Security and must never go in client code.

Open `Centsaura/SupabaseManager.swift` and replace the placeholders:

```swift
static let url     = URL(string: "https://YOUR_PROJECT_REF.supabase.co")!
static let anonKey = "eyJ..."   // paste your anon/public key here
```

---

## Step 3: Run the SQL in Supabase

In the Supabase dashboard sidebar click **SQL Editor → New query**, paste the block below, and click **Run**.

```sql
-- ── challenges table ─────────────────────────────────────────────────────────
CREATE TABLE public.challenges (
  id               UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id          UUID        NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  challenge_active BOOLEAN     NOT NULL DEFAULT FALSE,
  start_date       TIMESTAMPTZ,
  streak_count     INTEGER     NOT NULL DEFAULT 0,
  bypass_count     INTEGER     NOT NULL DEFAULT 0,
  display_name     TEXT                 DEFAULT '',  -- user's own first name (NOT an app name); synced from onboarding
  user_goal        TEXT                 DEFAULT '',
  aura_level       INTEGER     NOT NULL DEFAULT 0,
  xp_points        INTEGER     NOT NULL DEFAULT 0,
  UNIQUE (user_id)
);

-- For deployments that created `challenges` before the display_name column existed,
-- run this once (safe to re-run):
--     ALTER TABLE public.challenges ADD COLUMN IF NOT EXISTS display_name TEXT DEFAULT '';

-- ── Row Level Security: users can only touch their own row ────────────────────
ALTER TABLE public.challenges ENABLE ROW LEVEL SECURITY;

CREATE POLICY "select_own_challenge"
  ON public.challenges FOR SELECT
  USING (auth.uid() = user_id);

CREATE POLICY "insert_own_challenge"
  ON public.challenges FOR INSERT
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY "update_own_challenge"
  ON public.challenges FOR UPDATE
  USING (auth.uid() = user_id);

CREATE POLICY "delete_own_challenge"
  ON public.challenges FOR DELETE
  USING (auth.uid() = user_id);

-- ── bypass_events table ───────────────────────────────────────────────────────
-- One row per shield/bypass event. The app upserts on client_event_id so
-- retried syncs after connectivity loss never create duplicates.
CREATE TABLE public.bypass_events (
  id               UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
  client_event_id  UUID        NOT NULL UNIQUE,
  user_id          UUID        NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  occurred_at      TIMESTAMPTZ NOT NULL,
  kind             TEXT        NOT NULL,  -- bypass_tap | usage_threshold | punishment_completed | punishment_expired
  source           TEXT,                  -- coarse only: app | category | web
  reps_completed   INTEGER,
  challenge_type   TEXT
  -- NOTE: deliberately NO app_name / domain column. The identity of blocked
  -- apps is Screen Time data and must never leave the device (Apple rejects
  -- apps that exfiltrate FamilyControls data).
);

ALTER TABLE public.bypass_events ENABLE ROW LEVEL SECURITY;

CREATE POLICY "select_own_bypass_events"
  ON public.bypass_events FOR SELECT
  USING (auth.uid() = user_id);

CREATE POLICY "insert_own_bypass_events"
  ON public.bypass_events FOR INSERT
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY "update_own_bypass_events"
  ON public.bypass_events FOR UPDATE
  USING (auth.uid() = user_id);

CREATE INDEX bypass_events_user_occurred
  ON public.bypass_events (user_id, occurred_at DESC);

-- ── cost_events table  [DEPRECATED, droppable server-side] ───────────────────
-- DEPRECATION (V1 coherence pass): the client NO LONGER syncs cost events to
-- this table. CostEvents now live entirely on-device (cr_event_history + the
-- month-unlock tally) and power the in-app Insight report only. They carried
-- token_key (a per-app Screen Time identifier) and reflection_text (the user's
-- own words), neither of which may leave the device, so the sync was removed.
--
-- This table is now safe to DROP server-side. It is intentionally left here and
-- NOT auto-dropped, so existing deployments decide when to remove it. When you
-- are ready, run (manually, not part of setup):
--
--     DROP TABLE IF EXISTS public.cost_events;
--
-- The block below remains only for reference / older deployments.
CREATE TABLE public.cost_events (
  id                       UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
  client_event_id          UUID        NOT NULL UNIQUE,
  user_id                  UUID        NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  created_at               TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  occurred_at              TIMESTAMPTZ NOT NULL,
  token_key                TEXT        NOT NULL,  -- opaque serialized Screen Time token; NEVER an app name
  shield_shown_count       INTEGER     NOT NULL,
  reflection_text          TEXT,                   -- the user's own words; nullable
  outcome                  TEXT        NOT NULL CHECK (outcome IN ('proceeded','stayedBlocked','didPushups')),
  unlock_duration_granted  INTEGER     NOT NULL DEFAULT 0  -- seconds
  -- PRIVACY: token_key is opaque. No app name/domain column — Screen Time
  -- identity must never leave the device.
);

ALTER TABLE public.cost_events ENABLE ROW LEVEL SECURITY;

CREATE POLICY "select_own_cost_events"
  ON public.cost_events FOR SELECT
  USING (auth.uid() = user_id);

CREATE POLICY "insert_own_cost_events"
  ON public.cost_events FOR INSERT
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY "update_own_cost_events"
  ON public.cost_events FOR UPDATE
  USING (auth.uid() = user_id);

CREATE INDEX cost_events_user_occurred
  ON public.cost_events (user_id, occurred_at DESC);

-- ── Account deletion (App Store Guideline 5.1.1(v)) ───────────────────────────
-- The app calls this via supabase.rpc("delete_account"). It runs as SECURITY
-- DEFINER (owner privileges) so an anon-key client can delete only its OWN
-- account. ON DELETE CASCADE on the foreign keys removes challenges +
-- bypass_events automatically when the auth.users row goes.
CREATE OR REPLACE FUNCTION public.delete_account()
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Not authenticated';
  END IF;
  DELETE FROM auth.users WHERE id = auth.uid();
END;
$$;

REVOKE ALL ON FUNCTION public.delete_account() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.delete_account() TO authenticated;
```

Verify it worked: click **Table Editor** in the sidebar — you should see a `challenges` table with the columns above.

---

## Step 4: Configure email auth settings (optional but recommended)

In the Supabase dashboard: **Authentication → Settings → Email**.

| Setting | Recommended value |
|---------|------------------|
| Enable email signup | On |
| Confirm email | Off (for development) / On (for production) |
| Minimum password length | 6 |

If **Confirm email** is ON, new users will receive a confirmation email before they can sign in. The `SignUpView` handles this case and shows a "Check your inbox" message.

---

## Step 5: Add the Supabase Swift package to Xcode

1. In Xcode open the **Centsaura** project.
2. Click **File → Add Package Dependencies…**
3. In the search bar paste: `https://github.com/supabase/supabase-swift`
4. Click **Add Package**.
5. When prompted to add to targets, check **Centsaura** (main target only — extensions don't need it).
6. Click **Add Package**.

---

## Step 6: Add the new Swift files to the Xcode target

Drag these files from Finder into the Xcode **Centsaura** group (the one with the blue folder icon). When the dialog appears make sure **Centsaura** target is checked.

```
Centsaura/SupabaseManager.swift
Centsaura/AuthManager.swift
Centsaura/AuthComponents.swift
Centsaura/AuthRootView.swift
Centsaura/LoginView.swift
Centsaura/SignUpView.swift
Centsaura/ForgotPasswordView.swift
```

`ContentView.swift` and `NotificationCoordinator.swift` were already in the project — they were edited in place so no action needed.

---

## Step 7: Build and test

1. **Build** (⌘B) — resolve any missing Supabase import errors by checking Step 5 above.
2. Run on a real device (Simulator is fine for auth; FamilyControls still needs device).
3. Test the full flow:
   - Sign up with a new email → should route to ConsentView.
   - Kill and relaunch the app → should skip login (session persisted).
   - Sign out from Settings → should route back to LoginView.
   - Wrong password → should show inline error.
   - Forgot password → check your inbox for the reset email.

---

## Sign-out (add to SettingsView)

Add a sign-out button anywhere in `SettingsView`. Example:

```swift
Button("Sign Out", role: .destructive) {
    Task {
        try? await AuthManager.shared.signOut()
        // ContentView automatically routes to AuthRootView
        // because auth.isAuthenticated flips to false
    }
}
```

---

## Auth flow diagram

```
App launch
    │
    ├─ auth.isAuthenticated == false
    │       └─ AuthRootView (Login / SignUp / ForgotPassword)
    │               └─ on successful auth →
    │
    ├─ hasAgreedToTerms == false
    │       └─ ConsentView
    │
    ├─ challenge.challengeActive == false
    │       └─ OnboardingView
    │
    └─ MainTabView
```
