#!/bin/zsh
# Validate the project headlessly: import, then run the main scene for a few hundred frames.
# Usage: tools/check.sh   (prints only errors/warnings and ProxyPile lines)
cd "${0:A:h}/.."
G=${GODOT:-$HOME/Godot/Godot_mono.app/Contents/MacOS/Godot}
echo "== import"
$G --headless --path . --import 2>&1 | grep -vE "^\s*$|^\[ |\[ DONE \]|EditorSettings not instantiated|handle_crash|^\[[0-9]+\]|backtrace|BACKTRACE|^=+$|Engine version|Dumping|Load address|at: _EDITOR_GET" | grep -E "ERROR|WARNING|Parse|SCRIPT|error" 
echo "== run"
$G --headless --path . --xr-mode off --quit-after ${FRAMES:-300} "$@" 2>&1 | grep -vE "^\s*$" | grep -vE "^Godot Engine" | head -${LINES_MAX:-80}
