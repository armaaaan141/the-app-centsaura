# Centsaura

I built Centsaura to help people stop impulse buying. It's an iOS app that blocks the shopping apps and sites you pick using Apple's Screen Time. If you want back in, you have to stop and think about why, and then do push-ups to earn it. The app counts the push-ups with your camera.

## How it works

1. **Block.** When you set up the app, you pick the apps, categories and websites you want blocked.
2. **Reflect.** When you try to open one, you get a shield screen. It shows how much of your monthly budget you have left and asks why you want to buy something right now (bored, stressed, there's a sale, saw an ad, etc).
3. **Earn it.** You unlock it by doing push-ups. I count the reps on device with Apple Vision body pose detection. The more you unlock in a week, the more reps it takes (10, then 15, 25, 40). After 10 unlocks in a week you're hard blocked.
4. **See the pattern.** The Insights tab shows the last 12 weeks, your most common reasons for wanting to spend, and how much money you've saved. You also get streaks, XP and Aura levels for clean days.

## What I used

- Swift and SwiftUI, targeting iOS 26
- Screen Time APIs (FamilyControls, ManagedSettings, DeviceActivity) with shield configuration and shield action extensions
- Apple Vision and AVFoundation for counting push-ups (`VNDetectHumanBodyPoseRequest` with joint angle hysteresis)
- Swift Charts for the Insights tab
- Supabase for accounts and syncing basic progress data, with Row Level Security on every table
- A GitHub Actions job that keeps the Supabase project awake
- A waitlist landing page (`index.html`) that also uses Supabase

## How the project is set up

| Folder | What's in it |
| --- | --- |
| `Centsaura/` | The main app: onboarding, dashboard, unlock flow, insights, settings |
| `CentsauraShield/` | The shield screen you see over a blocked app |
| `CentsauraShieldAction/` | Handles the buttons on the shield and sends you into the app |
| `CentsauraMonitor/` | DeviceActivity monitor extension |
| `Shared/` | Code and models the app and extensions share |
| `CentsauraTests/` | A test script for the rep counting engine (see its README) |
| `index.html` | Waitlist page |

## Privacy

I didn't want this app knowing more than it needs to.

- The names of the apps you block never leave your phone. The only thing that syncs is whether it was an app, a category or a website.
- What you write when you reflect, and your spending info, stay on your phone.
- Every Supabase table has Row Level Security, and you can delete your account and data.

## Running it

1. Open `Centsaura.xcodeproj` in Xcode.
2. Set your own team and bundle IDs for the app and all three extensions. You need the Family Controls capability and an App Group.
3. Follow `supabase-setup.md` to make a Supabase project, then put your project URL and publishable key in `Centsaura/SupabaseManager.swift`.
4. Run it on a real iPhone. Screen Time shields and the camera rep counting don't work in the simulator.

## Where it's at

V1 has all the features. The last thing I did was a big cleanup pass (it's all in `PROGRESS.md`). I merged everything onto one data model, cut the unlock flow down to four steps, and locked down what data gets synced. I'm taking a break from it right now.

Made by Armaan Manjiyani.
