#!/bin/bash
# Run against the installed sample only. Use a disposable copy of the scene.
set -euo pipefail
cd "$(dirname "$0")/.."
godot=${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}
adb=${ADB:-${ANDROID_HOME:-$HOME/Library/Android/sdk}/platform-tools/adb}
export QUEST_KEY_APK="$PWD/build/quest.apk"
test -s "$QUEST_KEY_APK"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/addons"
cp -R addons/quest_live "$work/addons/"
cp -R project.godot sample tests/generate_model.gd tests/device_reload.gd openxr_action_map.tres "$work/"
cd "$work"
export QUEST_FIXTURE_DIR="$(pwd -P)"
"$godot" --headless --xr-mode off -s generate_model.gd
"$godot" --headless --xr-mode off --import >import.log 2>&1
"$adb" reverse tcp:6088 tcp:26192
trap 'rm -rf "$work"; "$adb" reverse tcp:6088 tcp:6088' EXIT
package=org.godotengine.questlive
"$adb" shell am start -S -a android.intent.action.MAIN -c android.intent.category.LAUNCHER "$package"
for i in {1..30}; do
    pid=$("$adb" shell pidof "$package" | tr -d '\r' || true)
    if [[ -n "$pid" ]]; then break; fi
    sleep 0.5
done
test -n "$pid"
"$godot" --headless --xr-mode off --max-fps 120 -s device_reload.gd
test "$pid" = "$("$adb" shell pidof "$package" | tr -d '\r')"
"$adb" logcat -d --pid="$pid" -s godot >device.log
grep 'QuestLiveTest' device.log
for i in {1..10}; do
    grep -Eq "QuestLiveTest GLB=true texture=true result=$((18+i)) score=$i$" device.log
done
if grep -E 'SCRIPT ERROR|ERROR:|camera doesn.t match' device.log; then exit 1; fi
echo "Quest 3 reload and reconnect PASS"
