#!/bin/zsh
# Export the debug APK, install it on the connected Quest and launch it.
# Then print the Godot log lines (errors, warnings, ProxyPile lines).
cd "${0:A:h}/.."
G=${GODOT:-$HOME/Godot/Godot_mono.app/Contents/MacOS/Godot}
ADB=${ADB:-$HOME/Library/Android/sdk/platform-tools/adb}
mkdir -p build
$G --headless --path . --export-debug "Meta Quest 3S" build/ProxyPile.apk > build/export.log 2>&1
echo "export exit=$? ($(ls -la build/ProxyPile.apk | awk '{print $5}') bytes)"
grep -E "ERROR|SCRIPT ERROR" build/export.log | grep -vE "EditorSettings not instantiated" | head -20
$ADB install -r build/ProxyPile.apk | tail -1 || exit 1
$ADB shell am force-stop org.proxypile.app
$ADB logcat -c
$ADB shell am start -n org.proxypile.app/com.godot.game.GodotAppLauncher | tail -1
/bin/sleep ${WAIT:-12}
echo "pid: $($ADB shell pidof org.proxypile.app)"
$ADB logcat -d -s "godot:*" | grep -vE "released|pressed (trigger|grip|primary|secondary|ax|by|menu|select)" | tail -${LINES_MAX:-60}
