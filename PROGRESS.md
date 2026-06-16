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
- [x] QUERY 5   - DONE (build green; adversarial-reviewer run). UnlockView 1699 -> 1012
                  lines, 4 phases (Cost Receipt -> reflection -> escalating pushups ->
                  savings), pushups only. Accessibility Mode swaps ONLY the pushup step for
                  one typed commitment (no menu, no second track). startAtChallenge lets the
                  shield-gate path skip reflection (NotificationCoordinator); ReflectionGate
                  kept intact (reason input stays there per 2.5.1). Retired CopingChoice +
                  BypassCopingChoice + BypassAuditEntry + recordBypassAudit +
                  personalizedTypingPhrase + mostCommonBypassEmotion + copingWinsCount;
                  pickRandomChallenge forced to .pushups. ChallengeType enum cases kept to
                  avoid touching the Vision rep engine (constraint 4); flow is pushups-only.
                  Reflection writes a CostEvent with reason = picked or fuzzy-matched
                  (word-overlap, no AI). Camera requested at point of use with a denied state.
                  ADVERSARIAL FIX (Saboteur, CRITICAL): recordPunishment moved to the
                  punishment-complete buttons + deadline timer stopped on completion +
                  guarded, so a cleared deadline can no longer flip to "expired" after a real
                  win and a swipe-away cannot skip the record; interactiveDismissDisabled on
                  the punishment sheets.
- [x] QUERY 6   - DONE (build green). InsightView.swift created: 12-week trend bar chart
                  (Swift Charts), all-time stats (budget saved, peak hour), ranked impulse-
                  reason breakdown with proportion bars, bypasses vs clean days, WeeklyReport
                  feed card + sheet. Tab bar: 4 tabs -> 3 (Dashboard, Insights, Settings).
                  VaultView.swift + JournalView.swift DELETED. ChallengeManager: JournalEntry,
                  BypassJournalEntry, VaultItem structs + all vault/journal @Published vars,
                  keys, actions, computed helpers (moodScore, recentMoodAverage,
                  avgTemptationThisWeek, temptationByWeekday, hardestWeekdayName,
                  vaultConversionRate, unlockedVaultItems, lockedVaultItems) removed.
                  Day31TransitionView: vault-items recap row replaced with 4-row stat table.
- [x] QUERY 7   - DONE (build green). SettingsView rewritten with custom SettingsSection
                  collapsible component (icon + title + animated chevron). Six sections:
                  Blocking & Protection (open), Challenge (open), Your Data (closed),
                  About (closed), Account (closed), Developer (#if DEBUG, closed). No
                  functionality removed; reset moved to Account section.
- [x] QUERY 8   - DONE (build green). Traced the full chain: shield tap (ShieldActionExtension)
                  -> reflection gate / UnlockView (CostEvent) -> ChallengeManager.recordPunishment
                  /handleExpiredPunishment (ShieldEvent -> bypass_events) -> InsightView read.
                  Findings fixed:
                  1. No writer ever populated CostEvent.source (the coarse app/category/web
                     bucket only existed as a concept, not a stored value). Added
                     CostEvent.source: String? (decode-safe) + CostReceiptKeys.activeSource
                     App Group key. ShieldActionExtension's three token-type overrides now pass
                     a literal "app"/"category"/"web" into the shared handler, which stamps it
                     directly on secondaryButtonPressed's CostEvent and persists it to the App
                     Group for primaryButtonPressed; ReflectionGateView and UnlockView read it
                     back and stamp it on the reflection-step CostEvent. ReflectionGateView
                     clears the new key alongside the existing activeToken clear.
                  2. Onboarding's blocked-app picker page had no warning when the user selected
                     an entire Activity Category (broad, blocks everything in it). Added a
                     one-line caution note shown only when categoryTokens is non-empty.
                  3. Stale copy from before Q5/Q6: the onboarding Accessibility page still
                     described "typing challenges and word unscramble" (removed in Q5 - Q5's
                     real behavior is ONE typed-commitment screen, no menu), and the legal
                     Privacy/ToS blocks still referenced Vault/Journal (removed in Q6) and
                     squats/sit-ups/wall-sits (Q5 made it pushups-only). Rewrote all of these
                     to match actual current behavior. Also fixed two stale code comments in
                     Shared/CostReceipt.swift claiming CostEvents still sync to Supabase
                     (Q2 already stopped that; the comments just hadn't caught up).
                  4. Verified (and confirmed via /security-review, no findings): CostEvent
                     still never syncs to Supabase (archivePendingCostEvents only writes
                     on-device history); the new source field can only ever hold one of the
                     three hardcoded literals, never free text or app identity; it does not
                     cross-contaminate with the separate, already-synced ShieldEvent.source
                     pipeline (bypass_events).
                  B3 (Monitor source -> coarse value) was already done earlier in the pass.

## Current status

QUERIES 1-8 COMPLETE + B3, all building green (xcodebuild iOS Simulator). /security-review
run on the Q8 diff: no findings. NEXT: none - coherence pass complete. Remaining items are
documented known debt (see QUERIES.md "Known debt to revisit"), not required for V1.

Done-state recap:
- Q1 wage removal; Q2 stop CostEvent sync (+ supabase-setup.md flags cost_events droppable);
  Q3 taxonomy on ImpulseReason + EmotionTag (Journal migrated, Option A); Q4 auth into
  onboarding; Q5 UnlockView collapse to 4 phases pushups-only + retirements (CopingChoice,
  BypassCopingChoice, BypassAuditEntry and friends now fully removed); B3 Monitor coarse
  source.
- The waitlist landing page (index.html + waitlist-setup.sql) shipped live on Netlify,
  separate from the V1 coherence pass.

Off the main pass but still open later: pre-existing em-dashes in user-facing copy/comments
across the codebase; the two parallel event logs (ShieldEvent vs on-device CostEvent);
AppMeta.weeklyBudget key still holds a monthly value.

## QUERY 5 DESIGN (AS IMPLEMENTED in dd82f8d; kept as the record)

Founder decisions: 1a (single non-physical fallback, Accessibility-Mode-ONLY, no menu,
default funnel stays the pure 4-phase pushup flow) + 2a (keep savings amount logging).
HIG pass (apple-hig-expert) done. adversarial-reviewer runs AFTER the build is green.

REFLECTION OWNERSHIP (resolves the "no duplication" + constraint-3 tension):
- UnlockView becomes the canonical 4-phase flow and gains `init(startAtChallenge: Bool=false)`.
- ReflectionGateView (shield-tap gate) stays. Its onDoPushups path presents
  UnlockView(startAtChallenge: true), which SKIPS costReceipt+reflection so reflection
  never runs twice in one journey. Direct/forced entries (punishment_pending) run the full
  flow. Update 3 instantiation sites: NotificationCoordinator:102 (showPunishment, full),
  :106-112 (gate handoff -> startAtChallenge:true), DailyMessage:328 (banner, full),
  SettingsView:566 (dev, full).

4 PHASES (UnlockPhase reduced to): costReceipt -> reflection -> pushups(instructions ->
countdown -> exercising -> punishmentComplete) -> savingsReveal. Plus terminal hardBlocked,
deadlineExpired. Accessibility: `commitmentType` replaces the pushups sub-flow ONLY when
challenge.accessibilityMode (type the commitment phrase to clear; one screen, no menu).

onAppear: drop the daily==2/daily>=3 branching (goalConfirmation/mandatoryReflection gates
gone). Start phase = startAtChallenge ? .instructions : .costReceipt. Keep recordBypassAttempt
+ startDeadlineCountdown.

REMOVE phases+views+helpers: goalReminder, goalConfirmation, journalPrompt, emotionalSupport,
rewardAuditEmotion, breathing, wallSitting, typing, unscrambling, emotionTagging, old
mandatoryReflection. Remove startWallSit, handleTypingInput, checkUnscramble, breathing
logic, MoneyWords usage, and their @State. Pushups only: beginChallenge always startCountdown;
no weeklyUnlockCount==0 breathing-first; challengeDescription = "<reps> Push-Ups";
exercisingView/startPoseSession use .pushups.

KEEP VERBATIM (core, do not break): exercisingView + CameraPreviewView + startPoseSession +
BodyPoseRepCounter wiring (native Vision), countdownView/startCountdown, punishmentCompleteView,
savingsRevealView (incl. loggedBypassAmount), deadline banner + startDeadlineCountdown +
handleExpiredPunishment, hardBlockedView, deadlineExpiredView.

CHALLENGEMANAGER: force currentChallengeType = .pushups; remove pickRandomChallenge + the
situps/squats/wallSit/typing/unscramble branches + breathing-first; confirm/keep repsRequired
escalation 10 -> +5 -> +10 -> +15 by weeklyUnlockCount, 3h deadline, hard block after 10
weekly unlocks (isHardBlocked). RETIRE (decode-safe, their only callers are the removed
UnlockView gates): CopingChoice, BypassCopingChoice, recordBypassCopingChoice,
bypassCopingChoices, copingWinsCount, BypassAuditEntry, recordBypassAudit, bypassAuditEntries,
lastBypassEmotion, mostCommonBypassEmotion, personalizedTypingPhrase.

REFLECTION step: ImpulseReason Menu + TextEditor (>=15 chars). Fuzzy match (NO AI): on submit,
if no dropdown reason picked, score the text against each ImpulseReason label via pure string
similarity (token-overlap or normalized Levenshtein) and store nearest as CostEvent.reason.
Write a CostEvent like ReflectionGateView does, then -> instructions.

HIG to apply: a 4-step progress indicator; request camera ONLY at exercising (point of use)
with a graceful denied/Settings state; 44pt targets; VoiceOver labels on the reason Menu +
TextEditor; keep phase switching IN-VIEW (no modal-within-modal).

--- earlier raw investigation notes below ---

## QUERY 5 resume notes (investigation done, implementation NOT started)

Goal: collapse UnlockView (~1700 lines, ~21 phases) to 4 phases, pushups only.
Target flow: Cost Receipt -> reflection (ImpulseReason dropdown + written >=15 chars,
fuzzy-matched to nearest ImpulseReason via string similarity, NO AI) -> escalating
pushups -> savings reveal.

Current UnlockPhase cases (UnlockView.swift ~line 73):
  goalReminder, goalConfirmation, mandatoryReflection, journalPrompt, emotionalSupport,
  rewardAuditEmotion, instructions, countdown, exercising, wallSitting, typing,
  unscrambling, breathing, punishmentComplete, savingsReveal, emotionTagging, hardBlocked,
  deadlineExpired.

KEEP / map to 4 phases:
  - Cost Receipt  -> new/lead phase (reuse receiptText from Shared/CostReceipt.swift)
  - reflection    -> mandatoryReflectionView (ImpulseReason dropdown + text + fuzzy match)
  - pushups       -> instructions -> countdown -> exercising -> punishmentComplete
  - savings reveal-> savingsRevealView
  - KEEP escalation states: hardBlocked, deadlineExpired.

REMOVE: goalReminder, goalConfirmation, journalPrompt, emotionalSupport (coping),
  rewardAuditEmotion, wallSitting, typing, unscrambling, breathing, emotionTagging, and
  the consequence-mirror/2nd-3rd-daily-confirmation gates.
ALSO retire here (their only call sites are these removed gates): CopingChoice,
  BypassCopingChoice, recordBypassCopingChoice, BypassAuditEntry, recordBypassAudit,
  mostCommonBypassEmotion, personalizedTypingPhrase, lastBypassEmotion (decode-safe).

Escalation to preserve (in ChallengeManager): reps 10 -> +5 -> +10 -> +15 by
  weeklyUnlockCount, repsRequired, 3-hour deadline, hard block after 10 weekly unlocks
  (isHardBlocked). Pushup rep counting via BodyPoseRepCounter + RepCountingEngine (native
  Vision, do NOT touch).

OPEN DECISIONS to confirm with founder before/while implementing:
  1. Accessibility Mode currently swaps physical challenge for typing/unscramble, and the
     ToS references it as the non-physical alternative (see memory). Q5 says remove typing
     + unscramble. CONFLICT: removing them drops the legally-referenced non-physical option
     (App Review / accessibility / 13-17 supervision implications). Decide: (a) keep ONE
     minimal non-physical fallback gated behind accessibilityMode, or (b) remove fully and
     update ToS separately. Pushups-only is constraint 4, so leaning (b) but flag it.
  2. savingsRevealView "how much were you about to spend?" amount logging (loggedBypassAmount)
     is the one non-pushup bit in the 4-phase spec. Keep it (it feeds savings stats) or cut?

SKILLS to use for the rewrite (founder asked): apple-hig-expert (lock the 4-phase flow to
  iOS patterns) before implementing; adversarial-reviewer or code-reviewer to audit the
  collapse after the build passes.

Also Q5 must ensure ReflectionGateView (in-app reflection) and UnlockView do not DUPLICATE
the reflection step. Trace how UnlockView is entered (deep link centsaura://punishment vs
ReflectionGate "do pushups" handoff) before finalizing which surface owns the reflection.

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
