#!/usr/bin/env bash
set -euo pipefail
variant="$1"
library="$2"
evidence="$3"
root="$(cd "$(dirname "$0")" && pwd)"
project="$(mktemp -d)"
trap 'rm -rf "$project"' EXIT
mkdir -p "$project/addons/rapier" "$project/.godot" "$evidence/$variant"
cp "$root/project.godot" "$root/probe.gd" "$project/"
cp "$library" "$project/addons/rapier/libgodot_rapier.so"
cat > "$project/addons/rapier/rapier.gdextension" <<'EOF'
[configuration]
entry_symbol = "rapier_2d_init"
compatibility_minimum = "4.7"
reloadable = false

[libraries]
linux.debug.x86_64 = "res://addons/rapier/libgodot_rapier.so"
linux.release.x86_64 = "res://addons/rapier/libgodot_rapier.so"
EOF
sha256sum "$library" "$project/addons/rapier/libgodot_rapier.so" > "$evidence/$variant/library-sha256.txt"
cmp "$library" "$project/addons/rapier/libgodot_rapier.so"
printf '%s\n' 'res://addons/rapier/rapier.gdextension' > "$project/.godot/extension_list.cfg"
sha256sum "$project/probe.gd" "$project/project.godot" "$project/addons/rapier/rapier.gdextension" "$project/.godot/extension_list.cfg" > "$evidence/$variant/fixture-sha256.txt"
# Avoid opening the headless editor merely to discover the extension: both accepted and
# candidate proved they register before the editor later aborts while loading docks.
# The portable extension registry is the same runtime bootstrap contract CyberSand uses.
# Separate fresh game process per execution; record peak process RSS, not live solver bytes.
status=0
/usr/bin/time -v -o "$evidence/$variant/process-time.txt" timeout 600 "$GODOT_BIN" --headless --path "$project" --script res://probe.gd > "$evidence/$variant/runtime.log" 2>&1 || status=$?
cat "$evidence/$variant/runtime.log"
echo "$status" > "$evidence/$variant/exit-code.txt"
python3 - "$evidence/$variant" <<'PY'
import json, sys
from pathlib import Path
p = Path(sys.argv[1])
markers = [line.split("R03_RID_PROBE ", 1)[1] for line in (p/"runtime.log").read_text().splitlines() if line.startswith("R03_RID_PROBE ")]
if len(markers) != 1:
    raise SystemExit(f"Expected one result marker, got {len(markers)}")
result = json.loads(markers[0])
(p/"report.json").write_text(json.dumps(result, indent=2) + "\n")
if not result.get("ok"):
    raise SystemExit("RID witness failed")
PY
cmp "$library" "$project/addons/rapier/libgodot_rapier.so"
exit "$status"
