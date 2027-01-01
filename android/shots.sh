# Used by check-on-emulator.sh and store-screenshots.sh, which set APP, OUT, STATUS and LAUNCHER.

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
