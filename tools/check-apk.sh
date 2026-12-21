#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
sdk=${ANDROID_HOME:-$HOME/Library/Android/sdk}
bins="$sdk/build-tools/36.1.0"
apk=${1:-build/quest.apk}
"$bins/apksigner" verify "$apk"
manifest=$("$bins/aapt" dump xmltree "$apk" AndroidManifest.xml)
for required in org.godotengine.questlive com.oculus.intent.category.VR com.oculus.feature.PASSTHROUGH com.oculus.permission.USE_SCENE com.oculus.permission.USE_ANCHOR_API com.oculus.permission.HAND_TRACKING android.permission.INTERNET; do
    grep -Fq "$required" <<< "$manifest" || { echo "Missing $required" >&2; exit 1; }
done
python3 - "$apk" <<'PY'
import re, zipfile, sys
from pathlib import Path
with zipfile.ZipFile(sys.argv[1]) as apk:
    for name in ("libgodotopenxrvendors.so", "libopenxr_loader.so"):
        apk.getinfo("lib/arm64-v8a/"+name)
    meta=Path(".godot/editor/project_metadata.cfg").read_text()
    key=re.search(r'^secret="([0-9a-f]{64})"$',meta,re.M)
    if not key or apk.read("assets/quest_live.key").hex()!=key[1]:
        raise SystemExit("Rebuild APK with this editor's project key")
    if apk.read("assets/quest_live.client")!=Path("addons/quest_live/client.gd.txt").read_bytes():
        raise SystemExit("Rebuild APK with current client")
print("Quest APK signature, manifest, libraries, key and client PASS")
PY
