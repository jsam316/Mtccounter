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

# A pair that comes with Xcode, on the newest watchOS here.
read -r PHONE WATCH < <(xcrun simctl list -j | python3 -c '
import json, re, sys
d = json.load(sys.stdin)
ok = {x["udid"]: [int(n) for n in re.findall(r"[0-9]+", r.split(".")[-1])]
      for r, xs in d["devices"].items() for x in xs if x["isAvailable"]}
pairs = [p for p in d["pairs"].values() if p["watch"]["udid"] in ok and p["phone"]["udid"] in ok]
best = max(pairs, key=lambda p: (ok[p["watch"]["udid"]], ok[p["phone"]["udid"]]))
print(best["phone"]["name"], "+", best["watch"]["name"], file=sys.stderr)
print(best["phone"]["udid"], best["watch"]["udid"])')
trap 'xcrun simctl shutdown "$PHONE" || true; xcrun simctl shutdown "$WATCH" || true' EXIT
boot() {
  xcrun simctl boot "$WATCH"; xcrun simctl boot "$PHONE"
  xcrun simctl bootstatus "$WATCH" -b >/dev/null; xcrun simctl bootstatus "$PHONE" -b >/dev/null
}
install() {
  xcrun simctl install "$WATCH" "$APP/Watch/MtcCounterWatch Watch App.app"
  xcrun simctl install "$PHONE" "$APP"
}
boot
install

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
    if [ "$p" = "$2" ] && [ "$w" = "$3" ]; then echo "ok   $1 ($((SECONDS - start)) s)"; link phone; return; fi
    sleep 0.5
  done
  echo "FAIL $1: phone '$p' (expected '$2'), watch '$w' (expected '$3')"; FAILED=1; link phone; link watch
}

# Simulators can take a while to notice each other's apps, and sometimes need
# a restart for it. That is not what is tested here, so wait for it first.
ready() { # seconds
  local start=$SECONDS
  while [ $((SECONDS - start)) -lt "$1" ]; do
    if grep -q "active 2 paired true installed true" "$(folder phone)/Documents/link.txt" 2>/dev/null &&
       grep -q "active 2 companion true" "$(folder watch)/Documents/link.txt" 2>/dev/null; then
      echo "ready after $((SECONDS - start)) s"; return 0
    fi
    sleep 1
  done
  echo "not ready after $1 s"; link phone; link watch; return 1
}
open_app watch; open_app phone
if ! ready 90; then
  echo "== installing again"; install; open_app watch; open_app phone
  if ! ready 60; then
    echo "== restarting both"
    xcrun simctl shutdown "$PHONE"; xcrun simctl shutdown "$WATCH"; boot
    open_app watch; open_app phone
    ready 180 || echo "::warning::The simulators never saw each other's apps"
  fi
fi
# Start again from nothing.
xcrun simctl terminate "$PHONE" $PHONE_APP; xcrun simctl terminate "$WATCH" $WATCH_APP
for d in phone watch; do rm -f "$(folder $d)/Documents/"*.txt; done

# One count on each, as if made while apart.
open_app phone; sleep 3; tell phone female
open_app watch; sleep 3; tell watch male
WAIT=90 expect "each gets the other's count"  "1 1 0 2 0 0" "1 1 0 2 0"
tell watch male
expect "a tap on the watch"           "2 1 0 3 0 0" "2 1 0 3 0"
tell phone female
expect "a tap on the iPhone"          "2 2 0 4 0 0" "2 2 0 4 0"
tell watch round
expect "a round on the watch"         "0 0 1 4 0 0" "0 0 1 4 0"
tell watch "send sheet"
expect "the offertory sheet arrives"  "0 0 1 4 60000 0" "0 0 1 4 0"
tell phone "use sheet"
expect "and is used"                  "0 0 1 4 0 0" "0 0 1 4 0"
tell phone save
expect "saving clears both, and the statistics arrive" "0 0 0 0 0 4" "0 0 0 0 60000"
xcrun simctl terminate "$WATCH" $WATCH_APP
tell phone male
sleep 3
open_app watch
expect "the watch catches up when opened" "1 0 0 1 0 4" "1 0 0 1 60000"
xcrun simctl terminate "$PHONE" $PHONE_APP
tell watch female
sleep 3
open_app phone
expect "the iPhone catches up when opened" "1 1 0 2 0 4" "1 1 0 2 60000"
[ "$FAILED" = 0 ] && echo "All in sync."
exit "$FAILED"
