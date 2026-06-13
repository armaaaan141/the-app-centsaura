# Centsaura — Project Context

SwiftUI iOS app that blocks impulse shopping apps via Screen Time API and enforces physical punishment challenges (push-ups, squats, etc.) when the user tries to bypass a block.

## Architecture

- **Main target**: `Centsaura/`
- **Shield UI extension**: `CentsauraShield/` — custom UI shown when a blocked app is opened
- **Shield action extension**: `CentsauraShieldAction/` — handles button taps on the shield screen
- **Device activity monitor**: `CentsauraMonitor/` — re-applies blocks after app kill

## Key Files

| File | Purpose |
|------|---------|
| `Centsaura/CentsauraGradients.swift` | Full design system v2 — color tokens, gradients, view modifiers, `CentsauraStatCard` |
| `Centsaura/RepCountingEngine.swift` | Pure rep-counting logic — `PoseGeometry.jointAngle`, hysteresis `RepStateMachine` (UP→DESCENDING→DOWN→ASCENDING→UP). Unit-tested via `CentsauraTests/` |
| `Centsaura/ShieldEventSync.swift` | Drains `pending_shield_events` from the App Group, keeps local history, syncs to Supabase `bypass_events` table (upsert on `client_event_id`) |
| `Centsaura/ChallengeManager.swift` | All app state — streak, XP, aura, vault items, journal, notifications |
| `Centsaura/BlockingManager.swift` | FamilyControls auth + `ManagedSettingsStore` shield application |
| `Centsaura/NotificationCoordinator.swift` | App entry point (`CentsauraApp`) + notification delegate |
| `Centsaura/ContentView.swift` | Root router: Consent → Onboarding → MainTab |
| `Centsaura/MainTabView.swift` | 4-tab nav with custom floating tab bar |
| `Centsaura/DailyMessage.swift` | DashboardView + NotificationInboxView |
| `Centsaura/UnlockView.swift` | Punishment challenge screen |
| `Centsaura/OnboardingView.swift` | 12-page onboarding flow |
| `Centsaura/SplashView.swift` | Cinematic intro animation |
| `Centsaura/VaultView.swift` | 48-hour impulse vault |
| `Centsaura/JournalView.swift` | Mood/temptation journal |
| `Centsaura/SettingsView.swift` | Settings + emergency pause + dev testing |
| `Centsaura/Day31TransitionView.swift` | Post-challenge decision screen |
| `CentsauraShield/ShieldConfigurationExtension.swift` | Custom shield UI (coral brand, dynamic copy) |
| `CentsauraShieldAction/ShieldActionExtension.swift` | Shield button handler + punishment notification |
| `CentsauraMonitor/DeviceActivityMonitorExtension.swift` | Re-applies block on schedule |

## Design System v2

- **Background**: `#000000` (OLED black)
- **Card**: `#111111`, Elevated: `#191919`, Divider: `#252525`
- **Coral** (primary): `#E8604A`, Deep: `#B03020`
- **Gold** (XP/milestones): `#FFB800`, Deep: `#CC8800`
- **Text**: Primary `#F0EBE8`, Secondary `#857D7A`
- **Buttons**: `cornerRadius(16)` — rounded rect, NOT pill
- **Modifiers**: `.centsauraCard()`, `.coralGlow()`, `.goldGlow()`, `.primaryButtonStyle()`, `.ghostButtonStyle()`, `.goldButtonStyle()`

## App Group

All targets share `group.serenity.centsaura` via `UserDefaults(suiteName:)`.

Key shared defaults:
- `punishment_pending` — Bool, set by shield extension when blocked app is opened
- `punishment_deadline` — Date, 3 hours from first bypass attempt
- `activity_selection` — Encoded `FamilyActivitySelection`
- `weekly_unlock_count` — Int, bypass attempts this week
- `user_goal` — String, user's stated savings goal
- `pending_shield_events` — `[[String: Any]]`, bypass events written by extensions; drained by `ShieldEventSync` on foreground. PRIVACY: contains NO app/domain name — only that a bypass happened + coarse source. Blocked-app identity is Screen Time data and never leaves the device.
- `has_seen_intro` — Bool, cinematic splash plays once then is skipped
- `shield_event_history` / `unsynced_shield_events` — JSON `[ShieldEvent]`, local log + Supabase retry queue

## Bundle IDs

- Main app: `serenity.Centsaura`
- Shield: `serenity.Centsaura.shield`
- ShieldAction: `serenity.Centsaura.shieldaction`
- Monitor: `serenity.Centsaura.monitor`

## Entitlements (all targets)

- `com.apple.developer.family-controls`
- `com.apple.security.application-groups: group.serenity.centsaura`

## Deep Link

`centsaura://punishment` → opens `UnlockView` punishment sheet

## Notes

- FamilyControls requires a real device — simulator won't work
- `ShieldConfigurationDataSource` methods use `Application`, `ActivityCategory`, `WebDomain` and must use `override`
- `ShieldActionDelegate` methods use the TOKEN types (`ApplicationToken`, `ActivityCategoryToken`, `WebDomainToken`) and must use `override` — non-override methods with `Application`/`WebDomain` params compile but are never called (this bug silently killed the whole bypass flow once)
- Shield extensions' `NSExtensionPointIdentifier` must be exactly `com.apple.ManagedSettingsUI.shield-configuration-service` (CentsauraShield) and `com.apple.ManagedSettingsUI.shield-action-service` (CentsauraShieldAction). Wrong/invented identifiers make iOS silently never load the extension — builds + embeds fine, heartbeat (`shield_ext_run_count`) never increments, no logs under process `CentsauraShield`, default gray shield shows, and App Store Connect rejects the build. Diagnose via Settings → Dev Testing "Shield extension runs" counter or Console.app filtered on process `CentsauraShield`.
- `GENERATE_INFOPLIST_FILE = NO` for all targets — manual Info.plist files used
- Main target builds with `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` + `MemberImportVisibility` — new files using Supabase need an explicit `import Supabase`
- Rep-engine tests: `swiftc -o /tmp/reptest Centsaura/RepCountingEngine.swift CentsauraTests/RepCountingEngineCLITests.swift && /tmp/reptest`
