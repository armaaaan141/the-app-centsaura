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
| Shield "Tell me why" return-to-app bug + "Not now" button removal | DONE (build green). See below. |

## Known debt to revisit (outside the original 8)

- Pre-existing em-dashes in user-facing copy + comments across the codebase (most legal-doc blocks
  not directly touched by Q8 still have them).
- Two parallel event logs (ShieldEvent -> bypass_events vs on-device CostEvent) still both record a bypass.
- AppMeta.weeklyBudget key still stores a monthly value (legacy key kept for back-compat).
- UnlockView never clears `cr_active_token` / `cr_active_source` on its own (only ReflectionGateView
  does); pre-existing asymmetry, not a correctness bug today but worth tidying if a third reader
  of those keys is ever added.

## Shield "Tell me why" + button removal (post-Q8)

User report: tapping "Tell me why" doesn't reliably bring the user back into the app, and the
copy should ask "what happened, why did you do this" more directly.

Root cause: a `ShieldActionDelegate` can never launch its host app (hard iOS sandboxing rule,
not a bug we can route around). The only paths back are (1) the user manually reopening
Centsaura, which `scenePhase == .active` already catches reliably (NotificationCoordinator.swift),
or (2) tapping the scheduled "Open Centsaura and tell yourself why" notification. Path 2 only
exists if notification permission was ever granted, and the only place that permission was
requested was a silent ad-hoc call in `NotificationCoordinator.swift`'s `.onAppear` with the
result discarded, never surfaced during onboarding. For most users that dialog likely never
fired somewhere they noticed, so they had no obvious way back beyond manually reopening the app.

Fixed: onboarding's Screen Time permission page (OnboardingView.swift page 4 / case 4) now also
requests notification permission in the same flow (both the main button and the "Try Again"
alert path), with copy telling the user to expect two system dialogs. The existing silent
request in NotificationCoordinator.swift is left in place as a harmless fallback for
already-onboarded installs.

Copy fixed: ReflectionGateView header now reads "What happened?" / "You just tried to open
something blocked. Tell yourself why before you decide." and the text field asks "Why did you
do this?" instead of the forward-looking "Why do you need this right now?".

Removed: the "Not now" secondary button on the shield (CentsauraShield/ShieldConfigurationExtension.swift)
since the user can already leave by exiting the blocked app. `ShieldConfiguration.secondaryButtonLabel`
is optional (confirmed against the ManagedSettingsUI swiftinterface) so omitting it removes the
button entirely. `.secondaryButtonPressed` handling in ShieldActionExtension.swift is left in
place but is now unreachable (no UI can trigger it); removing the case would produce a compiler
exhaustiveness warning for no benefit, so it stays as a defensive no-op.

Build green (iOS Simulator). Not yet device-tested (per CLAUDE.md, shield/notification behavior
must be verified on a real device, not the simulator).

Follow-up: user tested and the notification prompt still didn't appear. No entitlement is
needed for local notifications (confirmed against Centsaura.entitlements - only family-controls
+ app-group are present, and that's correct; aps-environment is only for remote push). Root
cause: iOS shows the permission dialog exactly once per install. NotificationCoordinator.swift's
silent onAppear request had already run on a prior build/launch and recorded a decision (almost
certainly denied, since that's the original symptom) - the new onboarding-time request can never
re-trigger the dialog on an already-decided install, only a fresh delete+reinstall would.
Added a "Notifications are off" warning card in SettingsView.swift's Blocking & Protection
section (checks `getNotificationSettings().authorizationStatus == .denied` on appear) with a
button that deep-links to iOS Settings, since code can never re-prompt once denied. Build green.
