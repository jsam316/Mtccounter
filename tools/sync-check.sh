#!/usr/bin/env bash
# Runs the iPhone and Watch apps on a paired iPhone and Apple Watch simulator
# and checks that the count, the offertory sheet and the statistics really
# travel between them. Debug builds only (SyncCheck in ScreenshotMode.swift and
# WatchScreenshotMode.swift). Needs macOS with Xcode; used by
# .github/workflows/sync-check.yml.
set -euo pipefail
cd "$(dirname "$0")/.."
PHONE_APP=com.mtc.counter
WATCH_APP=com.mtc.counter.watchkitapp

xcodebuild build -quiet -project MtcCounter.xcodeproj -scheme MtcCounter -configuration Debug \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath build/dd-sync CODE_SIGNING_ALLOWED=NO
APP=build/dd-sync/Build/Products/Debug-iphonesimulator/MtcCounter.app

# A new pair on the newest iOS and watchOS here.
read -r IOS WATCHOS PHONE_TYPE WATCH_TYPE < <(xcrun simctl list -j | python3 -c '
import json, sys
d = json.load(sys.stdin)
def newest(name):
    rs = [r for r in d["runtimes"] if r["isAvailable"] and r["name"].startswith(name + " ")]
    return max(rs, key=lambda r: [int(n) for n in r["version"].split(".")])
i, w = newest("iOS"), newest("watchOS")
phone = [t for t in i["supportedDeviceTypes"] if t["name"].startswith("iPhone")][-1]
watch = [t for t in w["supportedDeviceTypes"] if "Apple Watch Series" in t["name"]][-1]
print(i["identifier"], w["identifier"], phone["identifier"], watch["identifier"])')
echo "$IOS $WATCHOS $PHONE_TYPE $WATCH_TYPE"
PHONE=$(xcrun simctl create sync-phone "$PHONE_TYPE" "$IOS")
WATCH=$(xcrun simctl create sync-watch "$WATCH_TYPE" "$WATCHOS")
trap 'xcrun simctl delete "$PHONE" "$WATCH" || true' EXIT
xcrun simctl pair "$WATCH" "$PHONE"
xcrun simctl boot "$PHONE"; xcrun simctl boot "$WATCH"
xcrun simctl bootstatus "$PHONE" -b >/dev/null; xcrun simctl bootstatus "$WATCH" -b >/dev/null
xcrun simctl list pairs
xcrun simctl install "$PHONE" "$APP"
xcrun simctl install "$WATCH" "$APP/Watch/MtcCounterWatch Watch App.app"
sleep 20

folder() { # phone|watch
  if [ "$1" = phone ]; then xcrun simctl get_app_container "$PHONE" $PHONE_APP data
  else xcrun simctl get_app_container "$WATCH" $WATCH_APP data; fi
}
open_app() {
  if [ "$1" = phone ]; then xcrun simctl launch "$PHONE" $PHONE_APP -mtcSync "${@:2}"
  else xcrun simctl launch "$WATCH" $WATCH_APP -mtcSync "${@:2}"; fi
}
state() { cat "$(folder "$1")/Documents/state.txt" 2>/dev/null || true; }
tell() { # phone|watch what
  echo "-- $1: $2"
  printf '%s' "$2" > "$(folder "$1")/Documents/do.tmp"
  mv "$(folder "$1")/Documents/do.tmp" "$(folder "$1")/Documents/do.txt"
}
FAILED=0
# phone: male female rounds total sheet-waiting last-record; watch: male female rounds total statistics
link() { echo "     $1 link: $(cat "$(folder "$1")/Documents/link.txt" 2>/dev/null)"; }
expect() { # name phone-state watch-state
  local start=$SECONDS p w
  while [ $((SECONDS - start)) -lt ${WAIT:-40} ]; do
    p=$(state phone); w=$(state watch)
    if [ "$p" = "$2" ] && [ "$w" = "$3" ]; then echo "ok   $1 ($((SECONDS - start)) s)"; return; fi
    sleep 0.5
  done
  echo "FAIL $1: phone '$p' (expected '$2'), watch '$w' (expected '$3')"; FAILED=1; link phone; link watch
}

# Counts kept by the version before sharing, one on each.
open_app phone -mtc_live_female 5
open_app watch -mtc_watch_live_male 7
WAIT=90 expect "each gets the other's count"  "7 5 0 12 0 0" "7 5 0 12 0"
tell watch male
expect "a tap on the watch"           "8 5 0 13 0 0" "8 5 0 13 0"
tell phone female
expect "a tap on the iPhone"          "8 6 0 14 0 0" "8 6 0 14 0"
tell watch round
expect "a round on the watch"         "0 0 1 14 0 0" "0 0 1 14 0"
tell watch "send sheet"
expect "the offertory sheet arrives"  "0 0 1 14 60000 0" "0 0 1 14 0"
tell phone "use sheet"
expect "and is used"                  "0 0 1 14 0 0" "0 0 1 14 0"
tell phone save
expect "saving clears both, and the statistics arrive" "0 0 0 0 0 14" "0 0 0 0 60000"
xcrun simctl terminate "$WATCH" $WATCH_APP
tell phone male
sleep 3
open_app watch
expect "the watch catches up when opened" "1 0 0 1 0 14" "1 0 0 1 60000"
xcrun simctl terminate "$PHONE" $PHONE_APP
tell watch female
sleep 3
open_app phone
expect "the iPhone catches up when opened" "1 1 0 2 0 14" "1 1 0 2 60000"
[ "$FAILED" = 0 ] && echo "All in sync."
exit "$FAILED"
