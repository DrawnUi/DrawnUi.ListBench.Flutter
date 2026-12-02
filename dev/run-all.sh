#!/bin/sh
# Runs every check on the Android phone adb sees, one cold launch per check, and prints the result lines.
# Same protocol and the same flings as dev/run-all.sh of DrawnUi.ListBench, so the numbers compare.
# Diagnostics: the app's own frame clock, allocations and long-frame report (BENCH_DIAG). The scored numbers come
# from dev/measure.sh of DrawnUi.ListBench, which reads the frames the phone presented, for all the twin apps at once;
# it also installs the fling helper used here (one process feeds all 16 flings).
set -e
# Do Not Disturb while measuring (no notification over the app); the phone's own setting comes back at the end
ZEN=$(adb shell settings get global zen_mode | tr -d '')
trap 'case "$ZEN" in 1) z=priority;; 2) z=none;; 3) z=alarms;; *) z=off;; esac; adb shell cmd notification set_dnd $z' EXIT
adb shell cmd notification set_dnd on
P=com.drawnui.listbench_flutter
A=$P/.MainActivity

LOG=$(mktemp)
# the app's lines are streamed to a file: the phone's small log buffer drops them under system log spam
wait_for() { timeout "$2" sh -c "until grep -q \"$1\" $LOG; do sleep 0.5; done" || echo "  timed out waiting for: $1"; }

check() { # mode rows
  adb shell am force-stop $P
  adb logcat -c
  : > $LOG
  adb logcat -s flutter:I > $LOG &
  LOGPID=$!
  adb shell am start -n $A -e BENCH_AUTORUN "$1" -e BENCH_ROWS "$2" -e BENCH_DIAG 1 >/dev/null
  case "$1" in
    loadmore)
      wait_for "LISTBENCH scroll ready" 60
      adb shell CLASSPATH=/data/local/tmp/listbench-fling.dex app_process / Fling 16 750 540 1900 500 100 >/dev/null
      wait_for "LISTBENCH autorun done" 30 ;;
    *) wait_for "LISTBENCH autorun done" 300 ;;
  esac
  kill $LOGPID 2>/dev/null || true
  grep -E 'LISTBENCH (scroll|loadmore) kind|LISTBENCH longframes' $LOG | sed 's/.*LISTBENCH /  /' | cut -c1-400
  echo "$1 $2 done"
}

for rows in even uneven; do check list $rows; done
for rows in even uneven; do check loadmore $rows; done

adb shell am force-stop $P
