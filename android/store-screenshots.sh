#!/bin/bash
# With an emulator running: photographs the app, with sample data, at the full
# sizes Google Play asks for (9:16) into build/store, and prints them into the
# log as "MTCSTORE <name> <n> <base64>".
set -euo pipefail
cd "$(dirname "$0")"
OUT=build/store
mkdir -p "$OUT"
APP=com.mtc.counter.debug
STATUS=0
LAUNCHER=com.google.android.apps.nexuslauncher
adb install -r app/build/outputs/apk/debug/app-debug.apk
adb shell settings put global hide_error_dialogs 1
adb shell am force-stop $LAUNCHER
. ./shots.sh

screen() { # <size> <density>; the clock goes back to the real time after a change of size
  adb shell wm size "$1"; adb shell wm density "$2"; sleep 3
  demo enter; demo clock -e hhmm 0941; demo notifications -e visible false
  demo battery -e level 100 -e plugged false; demo network -e wifi show -e level 4 -e fully true
}

screen 1080x1920 400
shot phone-1-counter 0
shot phone-2-offertory 1 --es tab offertory
shot phone-3-signed 5 --es tab offertory --ez signed true
shot phone-4-history 0 --es tab history
shot phone-5-statistics 0 --es tab settings --ez year true
shot phone-6-malayalam 0 --es lang ml
shot phone-7-locked 0 --ez locked true

tablet() {
  screen "$2" "$3"
  shot $1-1-counter 0
  shot $1-2-offertory 0 --es tab offertory
  shot $1-3-history 0 --es tab history --es show record
  shot $1-4-statistics 0 --es tab settings --ez year true
}
tablet tablet7 1080x1920 280
tablet tablet10 1440x2560 280
adb shell wm size reset; adb shell wm density reset

python3 -c 'import PIL' 2>/dev/null || pip install -q --break-system-packages pillow
python3 - "$OUT" <<'PY'
import base64, io, pathlib, sys
from PIL import Image
for f in sorted(pathlib.Path(sys.argv[1]).glob('*.png')):
    out = io.BytesIO()
    Image.open(f).convert('RGB').save(out, 'PNG', optimize=True)  # Google refuses transparency
    text = base64.b64encode(out.getvalue()).decode()
    for i in range(0, len(text), 60000):
        print('MTCSTORE', f.stem, i // 60000 + 1, text[i:i + 60000])
PY
exit $STATUS
