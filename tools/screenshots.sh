#!/usr/bin/env bash
# Screenshots of every iPhone app screen on several iPad models (and one
# iPhone), portrait and landscape, with sample data, so the layout can be
# checked on each model. Needs macOS with Xcode. Used by
# .github/workflows/ios-screenshots.yml; output in build/screenshots.
set -euo pipefail
cd "$(dirname "$0")/.."
OUT=build/screenshots
mkdir -p "$OUT"

xcodebuild build -quiet \
  -project MtcCounter.xcodeproj -scheme MtcCounter -configuration Debug \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath build/dd CODE_SIGNING_ALLOWED=NO
APP=$(find build/dd/Build/Products/Debug-iphonesimulator -maxdepth 1 -name '*.app' | head -1)
BUNDLE=com.mtc.counter
echo "App: $APP"

# One simulator per model, newest iOS first: "udid|name" lines.
xcrun simctl list devices available -j | python3 -c '
import json, re, sys
data = json.load(sys.stdin)["devices"]
runtimes = sorted((r for r in data if "iOS" in r), reverse=True)
wanted = ["iPad mini", "iPad Air 11", "iPad Air 13", "iPad Pro 11", "iPad Pro 13", r"iPad \(",
          r"iPhone 1[6-9] Pro$", r"iPhone (SE|1[6-9]e)"]
seen = set()
for pattern in wanted:
    for r in runtimes:
        hit = next((d for d in data[r] if re.search(pattern, d["name"]) and d["name"] not in seen), None)
        if hit:
            seen.add(hit["name"]); print(hit["udid"] + "|" + hit["name"]); break
' > build/devices.txt
cat build/devices.txt

# name|launch arguments
SHOTS='counter|-mtcTab counter
counter-locked|-mtcTab counter -mtcLocked
details|-mtcTab counter -mtcDetails
offertory|-mtcTab offertory
history|-mtcTab history
settings|-mtcTab settings
ml-counter|-mtcLang ml -mtcTab counter
ml-counter-locked|-mtcLang ml -mtcTab counter -mtcLocked
ml-save|-mtcLang ml -mtcTab counter -mtcSave
ml-details|-mtcLang ml -mtcTab counter -mtcDetails
ml-details-end|-mtcLang ml -mtcTab counter -mtcDetails -mtcBottom
ml-offertory|-mtcLang ml -mtcTab offertory
ml-offertory-end|-mtcLang ml -mtcTab offertory -mtcBottom
ml-history|-mtcLang ml -mtcTab history
ml-settings|-mtcLang ml -mtcTab settings
ml-settings-end|-mtcLang ml -mtcTab settings -mtcBottom
statistics-offertory|-mtcTab settings -mtcOffertoryStats
statistics-year|-mtcTab settings -mtcStatsYear
ml-statistics-offertory|-mtcLang ml -mtcTab settings -mtcOffertoryStats
ml-statistics-year|-mtcLang ml -mtcTab settings -mtcStatsYear
counter-landscape|-mtcTab counter -mtcLandscape
offertory-landscape|-mtcTab offertory -mtcLandscape
settings-landscape|-mtcTab settings -mtcLandscape
ml-counter-landscape|-mtcLang ml -mtcTab counter -mtcLandscape'

while IFS='|' read -r UDID NAME; do
  [ -n "$UDID" ] || continue
  SLUG=$(echo "$NAME" | tr -c 'A-Za-z0-9' '-' | tr -s '-' | sed 's/-$//')
  echo "== $NAME"
  xcrun simctl boot "$UDID" 2>/dev/null || true
  xcrun simctl bootstatus "$UDID" -b >/dev/null
  # Show this device in the Simulator app, so it can be turned to landscape
  # (an iPad app can't turn the screen itself).
  open -a Simulator --args -CurrentDeviceUDID "$UDID" || true
  sleep 6
  TURNED=0
  xcrun simctl status_bar "$UDID" override --time 9:41 2>/dev/null || true
  xcrun simctl install "$UDID" "$APP"
  while IFS='|' read -r SHOT ARGS; do
    # Malayalam (longer labels) on the narrowest and widest models only, to save time;
    # the counter on all, to see that every tab fits.
    if [[ "$SHOT" == ml-* && "$SHOT" != ml-counter && ! "$NAME" =~ ^(iPhone|iPad\ mini|iPad\ Pro\ 13) ]]; then continue; fi
    if [ "$TURNED" = 0 ] && [[ "$SHOT" == *landscape* ]]; then
      # Device > Rotate Left (Command-Left Arrow) in the Simulator app.
      osascript -e 'tell application "Simulator" to activate' \
        -e 'delay 1' \
        -e 'tell application "System Events" to key code 123 using command down' \
        && echo "  turned to landscape" || echo "  (couldn't turn the simulator)"
      TURNED=1
      sleep 3
    fi
    xcrun simctl terminate "$UDID" "$BUNDLE" 2>/dev/null || true
    # shellcheck disable=SC2086
    xcrun simctl launch "$UDID" "$BUNDLE" -mtcScreenshot $ARGS >/dev/null
    sleep 5
    xcrun simctl io "$UDID" screenshot "$OUT/$SLUG--$SHOT.png" >/dev/null 2>&1 || echo "  (no screenshot for $SHOT)"
  done <<< "$SHOTS"
  if [ "$TURNED" = 1 ]; then
    osascript -e 'tell application "System Events" to key code 124 using command down' || true
  fi
  xcrun simctl shutdown "$UDID" || true
done < build/devices.txt
ls -la "$OUT"

# Also print each screenshot into the log as a small JPEG (base64, in
# chunks), so it can be read where the uploaded files can't be downloaded.
mkdir -p build/small
for f in "$OUT"/*.png; do
  n=$(basename "$f" .png)
  sips -Z 900 -s format jpeg -s formatOptions 55 "$f" --out "build/small/$n.jpg" >/dev/null
  base64 -i "build/small/$n.jpg" | tr -d '\n' | fold -w 60000 | awk -v n="$n" '{ print "MTCSHOT " n " " NR " " $0 }'
done
