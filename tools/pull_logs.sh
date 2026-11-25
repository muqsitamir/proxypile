#!/bin/zsh
# Copy all ProxyPile session logs from the Quest into ./sessions_from_quest/
# Works with debug builds (adb run-as). The Quest runs apps as Android user 10.
cd "${0:A:h}/.."
ADB=${ADB:-$HOME/Library/Android/sdk/platform-tools/adb}
USER_ID=${QUEST_USER:-$($ADB shell am get-current-user | tr -d '\r')}
mkdir -p sessions_from_quest
$ADB exec-out run-as org.proxypile.app --user $USER_ID tar c -C files sessions | tar x -C sessions_from_quest
ls -la sessions_from_quest/sessions
