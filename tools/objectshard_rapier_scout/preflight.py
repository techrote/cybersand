#!/usr/bin/env python3
"""Read-only ref/worktree reconnaissance; merge-tree may write unreachable objects.
Requires both exact donor commits locally. No network, checkout, merge, or ref update.
"""
import json
import subprocess
import sys

BASE = "7b991938a2b66e3d82e062873eac654eada02282"
OBJECT = "7d8dee034ef3411e3a45638b2c6488ed09273e9b"
RAPIER = "d95db7c36ece51126450d808ea800e7fa751ff2f"

def git(*args, check=True):
    return subprocess.run(["git", "--no-replace-objects", *args],
                          stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=check)

def txt(*args):
    return git(*args).stdout.decode("utf-8").strip()

def names(head):
    raw = git("diff", "--name-only", "--no-renames", "-z", BASE, head).stdout
    return set(x.decode("utf-8", "surrogateescape") for x in raw.split(b"\0") if x)

def main():
    pins = {label: txt("rev-parse", sha+"^{commit}") for label, sha in
            (("base", BASE), ("object", OBJECT), ("rapier", RAPIER))}
    if pins != {"base": BASE, "object": OBJECT, "rapier": RAPIER}:
        raise RuntimeError("pin mismatch")
    bases = txt("merge-base", "--all", RAPIER, OBJECT).splitlines()
    if bases != [BASE]:
        raise RuntimeError("unexpected merge base: "+str(bases))
    a, b = names(OBJECT), names(RAPIER)
    merged = git("merge-tree", "--write-tree", "--name-only", "--messages", RAPIER, OBJECT, check=False)
    if merged.returncode not in (0, 1):
        raise RuntimeError(merged.stderr.decode("utf-8", "replace"))
    print(json.dumps({"pins": pins, "merge_base": bases[0],
        "trees": {key: txt("rev-parse", sha+"^{tree}") for key, sha in pins.items()},
        "counts": {"object": len(a), "rapier": len(b), "overlap": len(a & b)},
        "shared_paths": sorted(a & b), "merge_tree_exit": merged.returncode,
        "merge_tree_stdout": merged.stdout.decode("utf-8", "replace"),
        "merge_tree_stderr": merged.stderr.decode("utf-8", "replace"),
        "classification": "TEXTUAL_CONFLICT" if merged.returncode else "TEXTUAL_CLEAN_ONLY",
        "runtime": "NOT_RUN"}, indent=2))
    return merged.returncode

if __name__ == "__main__":
    try:
        sys.exit(main())
    except (RuntimeError, subprocess.CalledProcessError, OSError) as exc:
        print("PRECONDITION_FAILED: "+str(exc), file=sys.stderr)
        sys.exit(2)
