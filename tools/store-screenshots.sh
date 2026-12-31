#!/usr/bin/env bash
# Full-size App Store screenshots: iPhone (1206x2622), iPad 13-inch
# (2064x2752) and Apple Watch Ultra (422x514), with sample data. Needs macOS with
# Xcode. Used by .github/workflows/store-screenshots.yml; output in
# build/store. Also printed into the log as "MTCSTORE name chunk base64".
set -euo pipefail
cd "$(dirname "$0")/.."
OUT=build/store
mkdir -p "$OUT"

xcodebuild build -quiet -project MtcCounter.xcodeproj -scheme MtcCounter -configuration Debug \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath build/dd CODE_SIGNING_ALLOWED=NO
xcodebuild build -quiet -project MtcCounter.xcodeproj -scheme "MtcCounterWatch Watch App" -configuration Debug \
  -destination 'generic/platform=watchOS Simulator' -derivedDataPath build/dd-watch CODE_SIGNING_ALLOWED=NO
PHONE_APP=$(find build/dd/Build/Products/Debug-iphonesimulator -maxdepth 1 -name '*.app' | head -1)
WATCH_APP=$(find build/dd-watch/Build/Products/Debug-watchsimulator -maxdepth 1 -name '*.app' | head -1)

PHONE_SHOTS='1-counter|-mtcTab counter
2-offertory|-mtcTab offertory
3-history|-mtcTab history
4-statistics|-mtcTab settings -mtcStatsYear
5-malayalam|-mtcLang ml -mtcTab counter
6-locked|-mtcTab counter -mtcLocked'
WATCH_SHOTS='1-counter|-mtcPage counter
2-rounds|-mtcPage rounds
3-offertory|-mtcPage offertory
4-statistics|-mtcPage statistics'

# find_device <platform> <name pattern>: the newest simulator that matches.
find_device() {
  xcrun simctl list devices available -j | python3 -c '
import json, re, sys
platform, pattern = sys.argv[1:]
data = json.load(sys.stdin)["devices"]
version = lambda r: [int(n) for n in re.findall(r"\d+", r.split(platform)[-1])]
for r in sorted((r for r in data if "." + platform + "-" in r), key=version, reverse=True):
    for d in data[r]:
        if re.search(pattern, d["name"]):
            print(d["udid"]); sys.exit()
sys.exit("No simulator matches " + pattern)' "$1" "$2"
}

# take <label> <width> <height> <udid> <app> <bundle> <shots>
take() {
  local label=$1 w=$2 h=$3 udid=$4 app=$5 bundle=$6 shots=$7 name args f
  echo "== $label"
  xcrun simctl boot "$udid" 2>/dev/null || true
  xcrun simctl bootstatus "$udid" -b >/dev/null
  sleep 10
  xcrun simctl status_bar "$udid" override --time 9:41 --batteryState charged --batteryLevel 100 2>/dev/null || true
  xcrun simctl install "$udid" "$app"
  # The first launch after a boot is slow; don't photograph it.
  xcrun simctl launch "$udid" "$bundle" -mtcScreenshot >/dev/null
  sleep 15
  while IFS='|' read -r name args; do
    f="$OUT/$label--$name.png"
    xcrun simctl terminate "$udid" "$bundle" 2>/dev/null </dev/null || true
    # shellcheck disable=SC2086
    xcrun simctl launch "$udid" "$bundle" -mtcScreenshot $args >/dev/null </dev/null
    sleep 7
    xcrun simctl io "$udid" screenshot "$f" >/dev/null 2>&1 </dev/null
    # The size must be one that App Store Connect accepts.
    test "$(sips -g pixelWidth "$f" | awk '/pixelWidth/ {print $2}')x$(sips -g pixelHeight "$f" | awk '/pixelHeight/ {print $2}')" = "${w}x${h}" \
      || { echo "::error::$f is not ${w}x${h}"; sips -g pixelWidth -g pixelHeight "$f"; exit 1; }
  done <<< "$shots"
  xcrun simctl shutdown "$udid" || true
}

take iphone 1206 2622 "$(find_device iOS '^iPhone 1[67] Pro$|^iPhone 17$')" "$PHONE_APP" com.mtc.counter "$PHONE_SHOTS"
take ipad 2064 2752 "$(find_device iOS '^iPad Pro 13')" "$PHONE_APP" com.mtc.counter "$PHONE_SHOTS"
take watch 422 514 "$(find_device watchOS 'Ultra')" "$WATCH_APP" com.mtc.counter.watchkitapp "$WATCH_SHOTS"
ls -la "$OUT"

for f in "$OUT"/*.png; do
  n=$(basename "$f" .png)
  # JPEG: no transparency, which App Store Connect requires.
  sips -s format jpeg -s formatOptions 90 "$f" --out "$OUT/$n.jpg" >/dev/null
  base64 -i "$OUT/$n.jpg" | tr -d '\n' | fold -w 60000 | awk -v n="$n" '{ print "MTCSTORE " n " " NR " " $0 }'
done
