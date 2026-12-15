#!/bin/zsh
# Copy all ProxyPile logs (study sessions and kitchen pilot runs) from the Quest into ./sessions_from_quest/
# Works with debug builds (adb run-as). The Quest runs apps as Android user 10.
cd "${0:A:h}/.."
ADB=${ADB:-$HOME/Library/Android/sdk/platform-tools/adb}
USER_ID=${QUEST_USER:-$($ADB shell am get-current-user | tr -d '\r')}
mkdir -p sessions_from_quest
# Study sessions (scenes/main.tscn) and kitchen pilot runs (scenes/kitchen.tscn); either may be missing.
for dir in sessions pilot_logs; do
  if $ADB shell run-as org.proxypile.app --user $USER_ID ls files/$dir >/dev/null 2>&1; then
    $ADB exec-out run-as org.proxypile.app --user $USER_ID tar c -C files $dir | tar x -C sessions_from_quest
    ls -la sessions_from_quest/$dir
  else
    echo "(no $dir on the headset yet)"
  fi
done
