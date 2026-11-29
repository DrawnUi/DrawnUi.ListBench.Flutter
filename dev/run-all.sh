#!/bin/sh
# Runs every check on the Android phone adb sees, one cold launch per check, and prints the result lines.
# Same protocol and the same flings as dev/run-all.sh of DrawnUi.ListBench, so the numbers compare.
set -e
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
  adb shell am start -n $A -e BENCH_AUTORUN "$1" -e BENCH_ROWS "$2" >/dev/null
  case "$1" in
    loadmore)
      wait_for "LISTBENCH scroll ready" 60
      for i in $(seq 1 16); do adb shell input swipe 540 1900 540 500 100; sleep 0.45; done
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
