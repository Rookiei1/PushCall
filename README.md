# PushCall

A free, English-only push-up counter and voice alarm for iPhone. No accounts, ads, subscriptions, analytics or network requests.

## Use

1. Allow alarms. The default goal is **20** and the alarm is **21:00** local time. Tap the sliders to change either, disable the alarm or preview the voice.
2. Tap **Start**. On first use allow the camera. Lay the phone flat, screen up, with its front camera under your face. Hold the top position until you see **Down**.
3. Lower, then return to the top. The counter registers a full cycle. Tap **Stop** between sets. All sets count toward today. Reaching the goal cancels the rest of today's alert without disabling future days.

Face distance is a proxy for movement, not an assessment of exercise form. Nodding or moving the phone may cause a false positive. A blocked or off-center camera can miss reps. Tracking requires an active session in the foreground. Frames and face geometry are never recorded. Daily totals and preferences stay on device.

AlarmKit uses a bundled English voice clip. The system controls volume and dismissal. The app schedules individual alarms over a rolling 14-day window so it can remove only today's alarm. Opening the app or dismissing an alarm via the stop intent refreshes this window. If you change time zones, open the app to realign reminders. Check **Allow alarms** or **Check alarms** if permission or scheduling fails.

## Build

Requires a face-tracking iPhone running iOS 26.1 or later, Xcode 26.1+ and Homebrew on macOS.

```sh
brew install xcodegen espeak-ng
bash Tools/prepare.sh
open PushCall.xcodeproj
```

Choose your team and a unique bundle ID in Xcode to run on your phone. The build script uses eSpeak NG to render speech, then afconvert to encode the local alarm. It does not bundle the speech engine.

[GitHub Actions](https://github.com/Rookiei1/PushCall/actions/workflows/ios.yml) runs the counter and date checks, builds an unsigned device IPA and launches the app on an iPhone simulator. The IPA needs signing before installation. No Apple credentials are used. To run the logic checks alone on macOS:

```sh
swiftc App/RepCounter.swift App/Day.swift Tests/main.swift -o /tmp/pushcall-check && /tmp/pushcall-check
```

## Device checks

- Verify camera denial, off-center tracking, a partial dip and five full cycles. Check the count after a relaunch.
- Set an alarm two minutes ahead, leave one rep unfinished, lock the phone and verify voice playback. Dismiss it.
- Set a second time and finish the goal first. Confirm silence, the completion check and next-day reminders.
- Verify toggling the alarm off cancels pending alerts and a new day starts at zero.

MIT license.
