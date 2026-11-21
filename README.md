# StepLock

Walk more, scroll less.

StepLock is an iPhone app that keeps your most distracting apps locked until you walk. Every 100 steps earns 1 minute of screen time. Spend minutes to unlock your apps for a while, and they lock again on their own when the time runs out. Each day there's one thing to find outside; photograph it for 15 bonus minutes.

## Built with
- Swift and SwiftUI (iOS 17)
- CoreMotion for step counting
- Apple's Screen Time APIs: FamilyControls, ManagedSettings and DeviceActivity (a background extension re-locks apps)
- A Cloudflare Worker (`server/`) for the daily photo check, so no API keys live in the app

## Run it
Open `StepLock.xcodeproj` in Xcode, choose your iPhone and press Run. Screen Time only works on a real device; the Simulator uses demo mode.
