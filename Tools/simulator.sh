#!/bin/bash
set -euo pipefail
id=$(xcrun simctl list devices available -j | python3 -c '
import json,sys
phones=[p for k,items in json.load(sys.stdin)["devices"].items() if "iOS-26" in k for p in items if p["name"].startswith("iPhone")]
print(next((p for p in phones if "Pro Max" in p["name"] and ("17" in p["name"] or "16" in p["name"])), phones[0])["udid"])')
xcrun simctl boot "$id" || xcrun simctl bootstatus "$id"
xcodebuild -quiet -project PushCall.xcodeproj -scheme PushCall -configuration Debug \
  -destination "platform=iOS Simulator,id=$id" -derivedDataPath build/sim CODE_SIGNING_ALLOWED=NO build
xcrun simctl bootstatus "$id" -b
xcrun simctl install "$id" build/sim/Build/Products/Debug-iphonesimulator/PushCall.app
pid=$(xcrun simctl launch "$id" com.rookiei1.pushcall -preview | awk '{print $NF}')
sleep 4
kill -0 "$pid"
xcrun simctl io "$id" screenshot build/Home.png

for screen in guide settings; do
  xcrun simctl terminate "$id" com.rookiei1.pushcall
  xcrun simctl launch "$id" com.rookiei1.pushcall -preview "-$screen"
  sleep 4
  xcrun simctl io "$id" screenshot "build/$screen.png"
done
