#!/bin/bash
set -euo pipefail
mkdir -p build/Payload
xcodebuild -quiet -project PushCall.xcodeproj -scheme PushCall -configuration Release \
  -destination "generic/platform=iOS" -derivedDataPath build/device \
  CODE_SIGNING_ALLOWED=NO build
app=build/device/Build/Products/Release-iphoneos/PushCall.app
for file in Coach.caf Assets.car PrivacyInfo.xcprivacy PushCall; do test -s "$app/$file"; done
for key in NSCameraUsageDescription NSAlarmKitUsageDescription CFBundleIdentifier CFBundleVersion UIDeviceFamily.0; do
  plutil -extract "$key" raw "$app/Info.plist"
done
test "$(plutil -extract UIDeviceFamily.0 raw "$app/Info.plist")" = 1
ditto "$app" build/Payload/PushCall.app
cd build
ditto -c -k --keepParent Payload PushCall-unsigned.ipa
unzip -tq PushCall-unsigned.ipa
