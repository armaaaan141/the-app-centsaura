# Centsaura

Centsaura is an iOS app that helps you stop impulse spending. You pick the shopping apps and sites that tempt you, and Centsaura blocks them with Apple's Screen Time shields. To get past the block, you have to slow down, reflect on why you want in, and earn it with push-ups that the app counts using your camera.

## How it works

1. **Block.** During onboarding you choose the apps, categories and websites to block (FamilyControls / ManagedSettings).
2. **Reflect.** Tapping a blocked app opens a shield. To continue, you see a Cost Receipt showing how much of this month's budget is left, then pick a reason for the impulse (bored, stressed, sale/FOMO, saw an ad, and so on).
3. **Earn it.** Push-ups unlock the app. Reps are counted on device with Apple Vision body pose detection. The rep count rises the more you unlock in a week (10, then 15, 25, 40), and there is a hard block after 10 unlocks in a week.
4. **See the pattern.** The Insights tab charts bypasses vs clean days over 12 weeks, ranks your top impulse reasons, and tracks money saved. Streaks, XP and "Aura" levels reward clean days.

## Tech stack

- **Swift + SwiftUI**, targeting iOS 26
- **Screen Time APIs:** FamilyControls, ManagedSettings, DeviceActivity, with shield configuration and shield action extensions
- **Apple Vision + AVFoundation** for push-up rep counting (`VNDetectHumanBodyPoseRequest`, joint-angle hysteresis)
- **Swift Charts** for the Insights tab
- **Supabase** for auth and syncing coarse progress data, with Row Level Security on every table
- **GitHub Actions** keep-alive job for the Supabase project
- A static **waitlist landing page** (`index.html`) backed by Supabase

## Project structure

| Folder | What it is |
| --- | --- |
| `Centsaura/` | The main app: onboarding, dashboard, unlock flow, insights, settings |
| `CentsauraShield/` | Shield configuration extension (the screen shown over a blocked app) |
| `CentsauraShieldAction/` | Handles button taps on the shield and hands off to the app |
| `CentsauraMonitor/` | DeviceActivity monitor extension |
| `Shared/` | Code and data models shared between the app and its extensions |
| `CentsauraTests/` | Standalone test harness for the rep counting engine (see its README) |
| `index.html` | Waitlist landing page |

## Privacy

- Blocked app names never leave the device. Only a coarse source (app, category or web) is synced.
- Reflection text and spending details stay on device.
- Supabase tables use Row Level Security, and users can delete their account and data.

## Running it

1. Open `Centsaura.xcodeproj` in Xcode.
2. Set your own development team and bundle IDs for the app and all three extensions. The Family Controls capability and an App Group are required.
3. Follow `supabase-setup.md` to create a Supabase project, then put your project URL and publishable key in `Centsaura/SupabaseManager.swift`.
4. Run on a **real iPhone**. Screen Time shields and camera rep counting do not work in the simulator.

## Status

V1 is feature complete. The most recent work was a full coherence pass (see `PROGRESS.md`): unifying the data model, simplifying the unlock flow to four steps, and tightening what data syncs to the backend. Development is currently paused.

Built by Armaan Manjiyani.
