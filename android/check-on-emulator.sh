#!/bin/bash
# With an emulator running: tests the app by using it, then photographs every
# screen with sample data into build/screenshots.
set -euo pipefail
cd "$(dirname "$0")"
OUT=build/screenshots
mkdir -p "$OUT"
APP=com.mtc.counter.debug

adb install -r app/build/outputs/apk/debug/app-debug.apk
adb install -r app/build/outputs/apk/androidTest/debug/app-debug-androidTest.apk
STATUS=0

# A slow emulator says that its own home screen "isn't responding", on top of
# the app and in every picture. The home screen isn't needed here.
LAUNCHER=com.google.android.apps.nexuslauncher
adb shell settings put global hide_error_dialogs 1
adb shell am force-stop $LAUNCHER
adb shell am instrument -w $APP.test/androidx.test.runner.AndroidJUnitRunner | tee build/tests.txt
grep -q '^OK (' build/tests.txt || { echo "::error::A test on the emulator failed"; STATUS=1; }
adb pull "/sdcard/Android/data/$APP/files/offertory-pdf.png" "$OUT/" || true

# The status bar as in a shop window.
adb shell settings put global sysui_demo_allowed 1
demo() { adb shell am broadcast -a com.android.systemui.demo -e command "$@" >/dev/null; }
demo enter; demo clock -e hhmm 0941; demo notifications -e visible false
demo battery -e level 100 -e plugged false; demo network -e wifi show -e level 4 -e fully true

# shot <name> <screens to scroll down> <start options…>
shot() {
  local name=$1 down=$2; shift 2
  adb shell am force-stop $APP
  adb shell am start -W -n $APP/com.mtc.counter.MainActivity --ez sample true "$@" >/dev/null
  sleep 2
  read -r W H < <(adb shell wm size | tail -1 | grep -oE '[0-9]+x[0-9]+' | tr x ' ')
  if [[ $(adb shell dumpsys window | grep mCurrentFocus) != *"$APP"* ]]; then
    adb shell am force-stop $LAUNCHER; sleep 1
    [[ $(adb shell dumpsys window | grep mCurrentFocus) == *"$APP"* ]] || { echo "::error::Something covers the app in $name"; STATUS=1; }
  fi
  if [[ ${LANDSCAPE:-} ]]; then local T=$W; W=$H; H=$T; fi
  for ((i = 0; i < down; i++)); do adb shell input swipe $((W * 9 / 10)) $((H * 75 / 100)) $((W * 9 / 10)) $((H * 25 / 100)) 700; sleep 1; done
  adb exec-out screencap -p > "$OUT/$name.png"
}

shot counter 0
shot counter-locked 0 --ez locked true
shot save 0 --es show save
shot details 0 --es show details
shot details-end 2 --es show details
shot offertory 0 --es tab offertory
shot offertory-rows 1 --es tab offertory
shot offertory-signed 5 --es tab offertory --ez signed true
shot history 0 --es tab history
shot record 0 --es tab history --es show record
shot settings 0 --es tab settings
shot statistics-offertory 1 --es tab settings --ez year true
shot settings-end 5 --es tab settings
for s in "counter 0" "details 0 --es show details" "offertory 0 --es tab offertory" "offertory-signed 5 --es tab offertory --ez signed true" \
         "history 0 --es tab history" "settings 0 --es tab settings" "settings-end 5 --es tab settings"; do
  shot ml-$s --es lang ml
done

adb shell cmd uimode night yes
shot dark-counter 0
shot dark-offertory 1 --es tab offertory
adb shell cmd uimode night no

# Large text, as some people set it
adb shell settings put system font_scale 1.3
shot large-text-counter 0
shot large-text-ml-counter 0 --es lang ml
adb shell settings put system font_scale 1.0

turn() { adb shell settings put system accelerometer_rotation 0; adb shell settings put system user_rotation "$1"; sleep 2; }
turn 1
LANDSCAPE=1 shot landscape-counter 0
LANDSCAPE=1 shot landscape-offertory 0 --es tab offertory
turn 0

# A small phone, then a tablet on its side
adb shell wm size 720x1280; adb shell wm density 320
shot small-counter 0
shot small-ml-counter 0 --es lang ml
adb shell wm size 1600x2560; adb shell wm density 320
shot tablet-counter 0
turn 1
LANDSCAPE=1 shot tablet-landscape-counter 0
LANDSCAPE=1 shot tablet-landscape-history 0 --es tab history --es show record
turn 0
adb shell wm size reset; adb shell wm density reset

# The try-out app, which is shrunk like the one for Google Play, must open and count.
adb install -r app/build/outputs/apk/preview/app-preview.apk
adb logcat -c
adb shell am start -W -n com.mtc.counter.preview/com.mtc.counter.MainActivity --ez sample true
sleep 3
adb exec-out screencap -p > "$OUT/preview-app.png"
if adb logcat -d | grep -A20 'FATAL EXCEPTION'; then echo "::error::The try-out app crashed"; exit 1; fi

# Smaller copies printed into the log, where they can be read when the
# uploaded files can't be downloaded: "MTCSHOT <name> <n> <base64>".
python3 -c 'import PIL' 2>/dev/null || pip install -q --break-system-packages pillow
python3 - "$OUT" <<'PY'
import base64, io, pathlib, sys
from PIL import Image
for f in sorted(pathlib.Path(sys.argv[1]).glob('*.png')):
    im = Image.open(f).convert('RGB')
    im.thumbnail((1100, 1100))
    out = io.BytesIO()
    im.save(out, 'JPEG', quality=60)
    text = base64.b64encode(out.getvalue()).decode()
    for i in range(0, len(text), 60000):
        print('MTCSHOT', f.stem, i // 60000 + 1, text[i:i + 60000])
PY

exit $STATUS
