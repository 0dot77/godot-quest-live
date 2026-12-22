#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/release
touch build/.gdignore
python3 - <<'PY'
from pathlib import Path
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED
from hashlib import sha256
from shutil import copyfile
import configparser

base = Path("addons/quest_live")
cfg = configparser.ConfigParser()
cfg.read(base / "plugin.cfg")
version = cfg["plugin"]["version"].strip('"')
out = Path("build/release") / f"godot-quest-live-{version}.zip"
files = {p: base / p for p in ("plugin.cfg", "client.gd.txt")}
for stem in ("adb", "bundle", "export", "plugin", "server", "vr", "runtime/hands", "runtime/live"):
    for ext in (".gd", ".gd.uid"):
        files[stem + ext] = base / (stem + ext)
for name in ("LICENSE", "SECURITY.md", "CHANGELOG.md", "docs/integration.md", "tools/vr-editor.sh", "tools/vr_status.gd", "tools/vr_status.gd.uid"):
    files[name] = Path(name)
def package(base, out, files):
    with ZipFile(out, "w", ZIP_DEFLATED) as archive:
        for dest, path in sorted(files.items()):
            if path.is_symlink() or not path.is_file():
                raise SystemExit(f"Missing or unsafe file: {path}")
            content = path.read_bytes()
            if b"/Users/" in content or b"PRIVATE KEY-----" in content:
                raise SystemExit(f"Check local data in {path}")
            info = ZipInfo((base / dest).as_posix(), (2026, 1, 1, 0, 0, 0))
            info.create_system = 3
            info.external_attr = (0o100755 if dest.endswith(".sh") else 0o100644) << 16
            archive.writestr(info, content, compress_type=ZIP_DEFLATED)
    digest = sha256(out.read_bytes()).hexdigest()
    Path(str(out) + ".sha256").write_text(f"{digest}  {out.name}\n")
    print(out, len(files), "files", digest)

package(base, out, files)
copyfile(out, "build/quest-live-addon.zip")
base = Path("addons/quest_live_spatial")
cfg.read(base / "plugin.cfg")
version = cfg["plugin"]["version"].strip('"')
out = Path("build/release") / f"godot-quest-live-spatial-{version}.zip"
files = {name: base / name for name in ("plugin.cfg", "plugin.gd", "plugin.gd.uid", "session.gd", "session.gd.uid", "room.gdshader", "room.gdshader.uid", "input_preview.gd", "input_preview.gd.uid")}
files["LICENSE"] = Path("LICENSE")
files["README.md"] = Path("docs/scene-mesh.md")
package(base, out, files)
copyfile(out, "build/quest-live-spatial.zip")
PY
