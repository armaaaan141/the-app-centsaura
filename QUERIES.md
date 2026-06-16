# Centsaura V1 - Query Tracker

At-a-glance status of every task requested. Full detail lives in PROGRESS.md; this page is
the scannable summary. Latest commit: b631b71 (not yet pushed to origin).

## Completed

| # | Query | What it did | Commit |
|---|-------|-------------|--------|
| Stage 0 | System map | Mapped data flow, taxonomy, and boundary violations. Output only, no code. | (no code) |
| Q1 | Remove hourly wage everywhere | Wage / work-hours fully removed. Cost Receipt is budget-only with a count fallback. | 6d8e5cc |
| Q2 | Stop syncing CostEvents | CostEvents archive on-device only; cost_events table no longer synced (flagged droppable in supabase-setup.md). bypass_events is the sole synced log. | 6d8e5cc, f3a58b7 |
| Q3 | Unify taxonomy | One reason enum (ImpulseReason) + one emotion enum (EmotionTag). BypassEmotion/BypassNeed retired; Journal mood migrated to EmotionTag. | 6d8e5cc |
| Q4 | Auth into onboarding | Supabase auth + legal/13+ gate folded into onboarding before any personal data; name + goal sync to the user's row; pitch pages merged. | f7b6ea1 |
| Q5 | Collapse UnlockView to 4 phases | Cost Receipt -> reflection -> escalating pushups -> savings. Pushups only. Accessibility Mode swaps only the pushup step for one typed commitment. Adversarial-review fixed a critical deadline/record race. | dd82f8d |
| Q6 | Insight tab | InsightView (Swift Charts): 12-week trend, ranked impulse reasons, all-time stats, bypasses vs clean days, weekly report card. Vault + Journal deleted. ChallengeManager cleaned of all vault/journal state/helpers. 4 tabs -> 3. | b628251 |
| Q7 | Settings cleanup | SettingsSection custom collapsible component. Six sections: Blocking & Protection, Challenge, Your Data, About, Account, Developer. No functionality removed. | 0c8a3f7 |
| Q8 | End-to-end verify | Traced full chain (shield tap -> CostEvent/ShieldEvent -> ChallengeManager -> Insight). Added category-block warning in onboarding. Threaded coarse `source` ("app"/"category"/"web") through ShieldActionExtension into CostEvent (both the stay-blocked and reflection paths) since no writer populated it before. Fixed stale onboarding/legal copy still referencing removed Vault/Journal/multi-exercise features. /security-review on the boundary: no findings, source never carries more than the coarse literal and CostEvent still never syncs. | b631b71 |
| B3 | Monitor coarse source | Monitor no longer leaks the raw event name as source (part of Q8, done early). | 6d8e5cc |

## Remaining

None - all 8 queries + B3 complete.

## Side work (not part of the coherence pass)

| Item | Status |
|------|--------|
| Waitlist landing page (index.html) + count-safe Supabase SQL | DONE. Live on Netlify (deluxe-valkyrie-c8b258.netlify.app), keys wired, signup + email-read boundary verified. |

## Known debt to revisit (outside the original 8)

- Pre-existing em-dashes in user-facing copy + comments across the codebase (most legal-doc blocks
  not directly touched by Q8 still have them).
- Two parallel event logs (ShieldEvent -> bypass_events vs on-device CostEvent) still both record a bypass.
- AppMeta.weeklyBudget key still stores a monthly value (legacy key kept for back-compat).
- UnlockView never clears `cr_active_token` / `cr_active_source` on its own (only ReflectionGateView
  does); pre-existing asymmetry, not a correctness bug today but worth tidying if a third reader
  of those keys is ever added.
