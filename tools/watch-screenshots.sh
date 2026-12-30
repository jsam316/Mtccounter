#!/usr/bin/env bash
# Screenshots of every Apple Watch screen on watches from 40 to 49 mm, with
# sample data (WatchScreenshotMode.swift, debug builds only), so the layout can
# be checked on each. Needs macOS with Xcode. Used by
# .github/workflows/watch-screenshots.yml; output in build/watch-screenshots.
set -euo pipefail
cd "$(dirname "$0")/.."
OUT=build/watch-screenshots
SMALL=build/watch-small
mkdir -p "$OUT" "$SMALL"

xcodebuild build -quiet \
  -project MtcCounter.xcodeproj -scheme "MtcCounterWatch Watch App" -configuration Debug \
  -destination 'generic/platform=watchOS Simulator' \
  -derivedDataPath build/dd-watch CODE_SIGNING_ALLOWED=NO
APP=$(find build/dd-watch/Build/Products/Debug-watchsimulator -maxdepth 1 -name '*.app' | head -1)
BUNDLE=com.mtc.counter.watchkitapp
echo "App: $APP"

# One watch of each size, smallest to largest, newest watchOS first: "udid|name" lines.
xcrun simctl list devices available -j | python3 -c '
import json, re, sys
data = json.load(sys.stdin)["devices"]
version = lambda r: [int(n) for n in re.findall(r"\d+", r.split("watchOS")[-1])]
runtimes = sorted((r for r in data if "watchOS" in r), key=version, reverse=True)
for r in runtimes:
    print(r, [d["name"] for d in data[r]], file=sys.stderr)
for pattern in [r"40mm", r"42mm", r"44mm", r"46mm", r"49mm|Ultra"]:
    hit = next((d for r in runtimes for d in data[r] if re.search(pattern, d["name"])), None)
    if hit is None:
        sys.exit("No simulator matches " + pattern)
    print(hit["udid"] + "|" + hit["name"])
' > build/watches.txt
cat build/watches.txt

# name|launch arguments
SHOTS='counter|-mtcPage counter
counter-locked|-mtcPage counter -mtcLocked
counter-large|-mtcPage counter -mtcLarge
counter-large-locked|-mtcPage counter -mtcLarge -mtcLocked
rounds|-mtcPage rounds
rounds-large|-mtcPage rounds -mtcLarge
rounds-end|-mtcPage rounds -mtcScroll clear
rounds-empty|-mtcPage rounds -mtcEmpty
offertory|-mtcPage offertory
offertory-signatures|-mtcPage offertory -mtcScroll signatures
offertory-buttons|-mtcPage offertory -mtcScroll clear
offertory-units|-mtcPage offertory -mtcOpen units
offertory-sign|-mtcPage offertory -mtcOpen sign
statistics|-mtcPage statistics
statistics-types|-mtcPage statistics -mtcScroll types
statistics-end|-mtcPage statistics -mtcScroll updated
statistics-empty|-mtcPage statistics -mtcEmpty'

MISSING=0
while IFS='|' read -r UDID NAME; do
  SLUG=$(echo "$NAME" | tr -c 'A-Za-z0-9' '-' | tr -s '-' | sed 's/-$//')
  echo "== $NAME"
  xcrun simctl boot "$UDID" 2>/dev/null || true
  xcrun simctl bootstatus "$UDID" -b >/dev/null
  sleep 10
  xcrun simctl install "$UDID" "$APP"
  # The first launch after a boot is slow; don't photograph it.
  xcrun simctl launch "$UDID" "$BUNDLE" -mtcScreenshot >/dev/null
  sleep 15
  while IFS='|' read -r SHOT ARGS; do
    xcrun simctl terminate "$UDID" "$BUNDLE" 2>/dev/null || true
    # shellcheck disable=SC2086
    xcrun simctl launch "$UDID" "$BUNDLE" -mtcScreenshot $ARGS >/dev/null </dev/null
    sleep 6
    if ! xcrun simctl io "$UDID" screenshot "$OUT/$SLUG--$SHOT.png" >/dev/null 2>&1 </dev/null; then
      echo "  (no screenshot for $SHOT)"; MISSING=1
    fi
  done <<< "$SHOTS"
  xcrun simctl shutdown "$UDID" || true
done < build/watches.txt
ls -la "$OUT"

# Also print each screenshot into the log as a small JPEG (base64, in
# chunks), so it can be read where the uploaded files can't be downloaded.
for f in "$OUT"/*.png; do
  n=$(basename "$f" .png)
  sips -s format jpeg -s formatOptions 70 "$f" --out "$SMALL/$n.jpg" >/dev/null
  base64 -i "$SMALL/$n.jpg" | tr -d '\n' | fold -w 60000 | awk -v n="$n" '{ print "MTCSHOT " n " " NR " " $0 }'
done
exit "$MISSING"
