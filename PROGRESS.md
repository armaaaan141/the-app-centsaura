# Centsaura V1 - Coherence Pass Progress

Read this and CLAUDE.md at the start of every session. Update it at the end of every
session, and at least once every 5 queries. Build (filtered) between every query.

## Run order

- [x] PROMPT 0  - System map (Stage 0). Output only, no code. HARD STOP for review. DONE.
- [x] QUERY 1   - Remove hourly wage everywhere. Build after. DONE (build green).
- [x] QUERY 2   - Stop syncing CostEvents (keep on-device archive). Build after. DONE
                  (build green). CostEventRow + pushCostUnsynced + cost_events upsert
                  removed; drainAndSyncCostEvents renamed archivePendingCostEvents.
- [x] QUERY 3   - Unify taxonomy on ImpulseReason + EmotionTag, retire BypassNeed. DONE
                  (build green). Mapping approved below. Journal MIGRATED (Option A):
                  JournalEntry.mood -> EmotionTag, Journal tab still working. Journal
                  helpers (moodScore, recentMoodAverage, avgTemptationThisWeek) remain
                  transitional, to be removed in Query 6.
- [x] QUERY 4   - Auth moved INTO onboarding before any personal data. DONE (build green).
                  New page order (13 pages, 0-12): 0 Intro (merged 3 pitch pages),
                  1 Legal+13+ gate, 2 Account (Supabase signup/login/forgot), 3 App-lock
                  info, 4 Permissions (Screen Time ONLY; camera deferred to first pushup),
                  5 Name (-> row), 6 Goal (-> row), 7 Accessibility, 8 Blocked-app picker
                  (apps/categories + category warning; nicknames/budgets REMOVED, deferred
                  post-V1), 9 Browser double-check, 10 Passcode, 11 Disable app deletion,
                  12 Commitment + Start. AuthManager.updateProfile(name:goal:) writes both
                  to the challenges row; display_name column added in supabase-setup.md
                  (RLS unchanged). ContentView routes signed-out/unfinished users into
                  onboarding; standalone AuthRootView/ConsentView no longer top-level gates.
- [ ] QUERY 5   - Flatten UnlockView from ~21 phases to 4 (Cost Receipt -> reflection
                  -> escalating pushups -> savings reveal). Pushups only. Build after.
- [ ] QUERY 6   - Replace Journal AND Vault with the Insight tab (Swift Charts, coral /
                  warm-black, hero trend graph + ranked reason breakdown). Drop Vault
                  entirely. Tear down Journal + transitional helpers here. Build after.
- [ ] QUERY 7   - Settings cleanup into DisclosureGroup sections. Build after.
- [~] QUERY 8   - Verify handoffs + boundaries end to end. B3 (Monitor source -> coarse
                  value) DONE EARLY. Still pending: full end-to-end boundary verify +
                  /security-review on the boundary. Final pass.

## Current status

Queries 1-3 complete and building green (xcodebuild iOS Simulator). B3 from Query 8 also
done. Shield appex 652K, no Assets.car (jetsam invariant holds).

Q2 remainder closed: supabase-setup.md now flags cost_events as DEPRECATED / droppable
server-side (DROP statement documented, not executed).

Q3 retirement sequencing: BypassEmotion + BypassNeed already deleted. CopingChoice and
BypassAuditEntry are ONLY used by the reward-audit + coping gates inside UnlockView, which
Query 5 deletes. Retiring them now would mean doing Query 5's surgery twice, so they are
folded into Query 5 (retire with decode-safe migration when their call sites are removed).

Q4 done and green. NEXT: QUERY 5 (collapse UnlockView ~21 phases -> 4, pushups only).
Q5 also retires CopingChoice + BypassAuditEntry (their only call sites are the gates Q5
removes) with decode-safe migration.

Boundary fixes shipped in this pass (privacy):
- CostEvents no longer sync to Supabase at all (carried token_key + reflection_text).
- bypass_events is the only synced event log. cost_events table is now droppable
  server-side (flag in supabase-setup.md, not yet executed).
- Monitor no longer leaks event.rawValue as source.

## Notes / open decisions

- Vault: dropped entirely in Query 6 (enum, tab, icon, views, nav). Slot taken by Insight.
- Cost Receipt: budget-only (wage removed). Count-based fallback when no budget.
- cost_events table can be dropped server-side after Query 2 (flag in supabase-setup.md,
  do not execute the drop).
- DEVIATION to reconcile in a later query: CLAUDE.md canonical model says BypassAuditEntry
  and CopingChoice are retired. Current state after Query 3: BypassAuditEntry was MIGRATED
  to store EmotionTag (still exists, repurposed), and CopingChoice is NOT yet retired.
  Retire both during Query 5/6 cleanup with decode-safe migration.
- KNOWN DEBT (out of scope so far): pre-existing em-dashes in user-facing copy + comments
  across the codebase (e.g. JournalView "Plan ahead - avoid triggers"); two parallel event
  logs (ShieldEvent vs on-device CostEvent) still both record a bypass; AppMeta.weeklyBudget
  key still stores a monthly value.

## Mapping table approval (Query 3) - APPROVED

- EmotionTag end state = SUPERSET (non-lossy):
  proud, neutral, regret, bored, stressed, anxious, lonely, excited, sad.
  Has .label, .emoji, .score (1-5), and .legacy(_:) decoder.
- BypassEmotion -> EmotionTag:  folded as superset; .fine -> .neutral, the rest share names.
- journal moods -> EmotionTag:  legacy emoji decode (the high-mood emojis -> proud/excited,
                                neutral -> neutral, the negative emojis -> stressed/anxious).
- BypassNeed retirement:        deleted (the one accepted lossy step).
- Journal:                      MIGRATE not delete (Option A).
- Approved? [x]
