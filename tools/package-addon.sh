#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
touch build/.gdignore
python3 - <<'PY'
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED

files = [Path("tools/vr-editor.sh"), Path("tools/vr_status.gd"), Path("docs/integration.md"), Path("docs/vr.md")]
files.extend(p for p in sorted(Path("addons/quest_live").rglob("*"))
             if p.is_file() and not p.is_symlink() and (p.suffix in {".gd", ".uid"} or p.name in {"client.gd.txt", "plugin.cfg"}))
with ZipFile("build/quest-live-addon.zip", "w", ZIP_DEFLATED) as archive:
    for path in files:
        archive.write(path)
print("build/quest-live-addon.zip", len(files), "files")
PY
