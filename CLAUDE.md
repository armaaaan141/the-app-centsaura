# Centsaura - project rules for Claude Code

Centsaura is an iOS impulse-spending intervention app (Swift/SwiftUI, FamilyControls /
Screen Time, Supabase backend). All intended V1 features exist but were built
incrementally and do not communicate well. The current work is a STRUCTURAL coherence
pass: make existing features share one data model, hand off data cleanly, and enforce
security boundaries. Do NOT add new features during this pass.

## Hard constraints (never violate)

1. Shield extension (CentsauraShield.appex) has a ~50MB jetsam cap. It is killed if
   exceeded. It MUST NOT touch cr_event_history or decode large images. It reads ONLY the
   small capped pending queue + the compact cr_month_unlocks tally. The coral icon is
   drawn at render time, never loaded as a large PNG. Always device-test shield changes;
   the simulator does not enforce jetsam limits.
2. No app identity ever leaves the device. Supabase sync carries only coarse source
   (app / category / web), never blocked-app names. Two public tables only: challenges,
   bypass_events, both RLS=true. delete_account() is SECURITY DEFINER.
3. Custom input (text fields, dropdowns) is FORBIDDEN on the shield surface
   (App Review 2.5.1). Impulse-reason capture lives ONLY in the in-app ReflectionGateView.
4. Rep counting is native Apple Vision only (VNDetectHumanBodyPoseRequest +
   AVCaptureSession, BodyPoseRepCounter + pure RepCountingEngine, hysteresis on joint
   angles). Never reintroduce QuickPose or any external pose SDK. Pushups are the only
   challenge type.
5. Hourly wage and any "cost in work-hours" feature is fully removed from V1. Never ask
   for a wage anywhere, never display work-hours, never store it. The Cost Receipt is
   budget-only (budget remaining this month) with a count-based fallback.
6. No em-dashes anywhere, in code, comments, or user-facing copy.

## Canonical data model

- Bypass REASON: ImpulseReason is the single reason enum
  (Bored, Stressed, Sale/FOMO, Saw an ad, Treating myself, Habit, Other). The pushup
  reward-audit flow writes an ImpulseReason the Insight report can read.
- EMOTION: EmotionTag is the single emotion enum. BypassEmotion and journal moods fold
  into it.
- BypassNeed is retired (redundant). BypassEmotion, BypassNeed, BypassAuditEntry, and
  CopingChoice are retired with a decode-safe migration for stored entries.
- End state: each bypass moment records one ImpulseReason + optionally one EmotionTag,
  nothing else. No third taxonomy survives.

## Ownership of state

- ChallengeManager is the single source of truth: streak (current/longest), clean days,
  XP / Aura level, saved-amount, grace day, weekly reset, day-rollover. Nothing else holds
  duplicate state. State changes go through ChallengeManager, not scattered @State.

## Build check

Build with FILTERED output only (raw xcodebuild logs are huge):

    xcodebuild build -scheme Centsaura -destination 'generic/platform=iOS Simulator' 2>&1 \
      | grep -E 'error:|warning:|BUILD (SUCCEEDED|FAILED)'

Run after each change stage. The rep-engine CLI test stays untouched.

## Token / context discipline

- Prefer grep + narrow line-range reads over reading whole files. The heavyweights
  (ChallengeManager.swift ~1200 lines, UnlockView.swift ~1700, OnboardingView.swift ~1400)
  should be read only in the relevant region around the target symbol, not in full, unless
  a full read is truly needed.
- Stay within the current query's file scope. Do not read files outside the active query.
- Use the filtered build command above; do not dump full build logs into context.

## How to work this pass

- One query at a time, build between each. Do not batch multiple subsystems into one run.
- Each query ends by listing every file changed.
- At session start, read this file and PROGRESS.md before doing anything.
- At session end, update PROGRESS.md with what was completed.
