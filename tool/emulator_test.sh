#!/usr/bin/env bash
# Prova l'app su un emulatore e salva le schermate annunciate con SHOT:<nome>.
set -uo pipefail
APP=dev.dmutuolab.d_mutuo_lab
mkdir -p shots
( for _ in $(seq 1 600); do adb shell pm grant $APP android.permission.POST_NOTIFICATIONS >/dev/null 2>&1; sleep 1; done ) >/dev/null 2>&1 &
G=$!
trap 'kill $G 2>/dev/null' EXIT
flutter test integration_test -d emulator-5554 --reporter expanded 2>&1 | while IFS= read -r r; do
  echo "$r"; echo "$r" >> emu.log
  case "$r" in *SHOT:*)
    n=${r##*SHOT:}; n=$(echo "$n" | tr -cd 'a-z0-9_')
    [ "$n" = notifiche ] && { adb shell cmd statusbar expand-notifications; sleep 2; }
    adb exec-out screencap -p > "shots/$n.png"
    [ "$n" = notifiche ] && adb shell cmd statusbar collapse;;
  esac
done
esito=${PIPESTATUS[0]}
echo "::notice title=notifiche::$(grep -E 'NOTIFICHE:|BACKGROUND:|PRIMOPIANO:' emu.log | tr '\n' ' ')"
if [ "$esito" -ne 0 ]; then
  echo "::error title=emulatore::$(grep -n -i -E 'error|exception|Expected|Actual|failed|what went wrong|reason' emu.log | tail -30 | sed 's/%/%25/g' | awk 'BEGIN{ORS="%0A"} {print}')"
fi
exit "$esito"
