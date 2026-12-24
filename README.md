# PushCall

Count push-ups with a live body overlay. Set a daily target and get a voice alarm if you leave reps unfinished. No account or advertising.

[Setup and support](SUPPORT.md) · [Privacy](PRIVACY.md)

## Use

Stand the iPhone upright 2–3 m to your side, screen facing you. Tap **Start camera**, get into a plank and hold straight arms until the skeleton turns green. Bend and straighten your arms for one rep. Tap **Stop** between sets. Use the share button to export your daily score without a photo.

Camera-based estimates depend on lighting and a clear side view. PushCall does not assess exercise form. Processing happens on device.

The default goal is 20 and the alarm time is 21:00. Tap the sliders to change them. AlarmKit uses a bundled English voice clip. The system controls volume and dismissal. The app schedules individual alarms over a rolling 14-day window so it can remove only today's alarm. Opening the app or dismissing an alarm via the stop intent refreshes this window. If you change time zones, open the app to realign reminders. Check **Allow alarms** or **Check alarms** if permission or scheduling fails.

## Build

Requires an iPhone with a front camera running iOS 26.1 or later, Xcode 26.1+ and Homebrew on macOS.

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
