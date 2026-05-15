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
| `Centsaura/CentsauraGradients.swift` | Full design system v2 — color tokens, gradients, view modifiers, `CentsauraSphere` logo |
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
- Shield extension method signatures use `Application`, `ActivityCategory`, `WebDomain` (not the old `Token` variants)
- `ShieldConfigurationDataSource` methods must use `override`
- `GENERATE_INFOPLIST_FILE = NO` for all targets — manual Info.plist files used
