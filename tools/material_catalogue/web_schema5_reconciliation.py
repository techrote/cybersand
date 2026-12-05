"""Explicit Web schema-5 reconciliation over two independently retained histories.

This route does not admit a new material law, refresh the old lock or claim
the material donor is a Web ancestor. A PASS is source custody only.
"""
from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

WEB_SOURCE = "2c3fefa21f1aa89136345b124afae6afa4ca45e3"
WEB_TREE = "3f6dde192b1a17d39b564750ded9858cd494ac7e"
DONOR = "382be4d1f4459edb1d66ae48d7010be0e64c6ec6"
DONOR_TREE = "baa6053d24f0122d42e41c987097c6cd8d16e65f"
REGISTER = "tools/material_catalogue/web_schema5_sources.json"
REGISTER_BLOB = "3ea3ed7b5abd1d301643516e02f404c850d7f6c1"
RECORD = "docs/audits/web-schema5-provenance-005.md"
WEB_ONLY = frozenset((
    "godot/shaders/material_palette.gdshader",
    "native/include/cybersand/world.hpp",
    "native/src/world.cpp",
    "native/src/world_pressure.inc",
    "native/src/world_quantity.inc",
    "native/src/world_wave.inc",
))
DONOR_RESTORATIONS = frozenset((
    "tools/material_catalogue/compiler.py",
    "tools/material_catalogue/native_capabilities.py",
))

def require(condition, detail, guard):
    if not condition:
        raise guard.CompatibilityError("Web schema-5 reconciliation: " + detail)

def blob_id(data):
    return hashlib.sha1(b"blob " + str(len(data)).encode("ascii") + b"\0" + data).hexdigest()

def git(repo, guard, *args):
    result = guard._git(repo, *args)
    require(result.returncode == 0, "Git authentication failed: " + " ".join(args), guard)
    return result.stdout

def verify_inventory(root, repository, guard):
    import botanical_optimizations
    expected = guard.MEGAFLORA_INPUTS | botanical_optimizations.ALLOWED_PATHS
    require(len(expected) == 50, "protected inventory changed", guard)
    path = root / REGISTER
    require(path.is_file() and not path.is_symlink(), "missing source register", guard)
    raw = guard.lf(path.read_bytes())
    require(blob_id(raw) == REGISTER_BLOB, "source register changed", guard)
    record = json.loads(raw)
    require(record["web_source"] == WEB_SOURCE and record["donor_source"] == DONOR
            and record["web_tree"] == WEB_TREE and record["donor_tree"] == DONOR_TREE
            and record["schema"] == 1 and record["disposition"] == "Draft/HOLD",
            "source register identity changed", guard)
    require(git(repository, guard, "rev-parse", WEB_SOURCE + "^{tree}").decode().strip() == WEB_TREE
            and git(repository, guard, "rev-parse", DONOR + "^{tree}").decode().strip() == DONOR_TREE,
            "retained tree identity changed", guard)
    require(guard._is_ancestor(repository, WEB_SOURCE, "HEAD"),
            "Web checkpoint not in HEAD ancestry", guard)
    rows = record["inputs"]
    require(len(rows) == len(expected) and {row["path"] for row in rows} == expected,
            "exact input inventory required", guard)
    observed = {}
    for row in rows:
        name = row["path"]
        require(set(row) == {"path", "web_blob", "donor_blob", "selected"},
                "invalid register row", guard)
        web = guard._retained_file(repository, WEB_SOURCE, name)
        donor = guard._retained_file(repository, DONOR, name)
        require(blob_id(web) == row["web_blob"] and blob_id(donor) == row["donor_blob"],
                "retained source blob differs: " + name, guard)
        selection = "web" if name in WEB_ONLY else "donor" if name in DONOR_RESTORATIONS else "shared"
        require(row["selected"] == selection, "wrong source selection: " + name, guard)
        if selection == "shared":
            require(guard.lf(web) == guard.lf(donor), "unreviewed donor/Web difference: " + name, guard)
        else:
            require(guard.lf(web) != guard.lf(donor), "unexpected empty transition: " + name, guard)
        chosen = web if selection == "web" else donor
        candidate = root / name
        require(candidate.is_file() and not candidate.is_symlink(), "missing regular source: " + name, guard)
        require(guard.lf(candidate.read_bytes()) == guard.lf(chosen),
                "unreviewed candidate source-byte drift: " + name, guard)
        observed[name] = {"selected": selection, "lf_sha256": guard.sha(chosen)}
    return observed

def authenticate_donor(repository, guard):
    # A real Git worktree, with its HEAD pointing to the frozen donor; the
    # original donor guard therefore executes every original ancestry assertion.
    # Only source directories needed by the guard are materialized; historical
    # audit records are read by its original git-show path. LFS is not hydrated.
    env = dict(guard.git_environment(), GIT_LFS_SKIP_SMUDGE="1", PYTHONDONTWRITEBYTECODE="1")
    with tempfile.TemporaryDirectory(prefix="schema5-donor-") as directory:
        checkout = Path(directory) / "source"
        def run(cwd, *args):
            result = subprocess.run(args, cwd=cwd, env=env, capture_output=True, timeout=90)
            require(result.returncode == 0,
                    "donor execution failed: " + result.stderr.decode("utf-8", errors="replace")[-3000:], guard)
            return result.stdout
        run(repository, "git", "worktree", "add", "--detach", "--no-checkout", str(checkout), DONOR)
        try:
            run(checkout, "git", "checkout", DONOR, "--", "native", "godot",
                "materials/catalogue", "docs/reference", "tools/material_catalogue")
            require(run(checkout, "git", "rev-parse", "HEAD").decode().strip() == DONOR,
                    "donor HEAD mismatch", guard)
            proof = json.loads(run(checkout, sys.executable, "tools/material_catalogue/compatibility.py", "--check"))
            require(proof["status"] == "PASS" and proof["identity_successor"]["to_schema"] == 5
                    and proof["identity_successor"]["invalid_id"] == 10
                    and proof["runtime_execution"] is False,
                    "historical schema chain did not pass", guard)
            return proof
        finally:
            run(repository, "git", "worktree", "remove", "--force", str(checkout))

def check(root, lock, targets, repository, guard):
    # The parent checker already rebuilt the immutable #353-A lock and
    # authenticated its reviewed transitions against the Web's genuine history.
    observed = verify_inventory(root, repository, guard)
    donor_lock = guard._retained_file(repository, DONOR, guard.LOCK.as_posix())
    require(guard.lf((root / guard.LOCK).read_bytes()) == guard.lf(donor_lock),
            "historical lock differs from frozen donor", guard)
    require(guard.native_capability_consumers(root) == [guard.NATIVE_CAPABILITY_CONSUMER],
            "unexpected native capability consumer", guard)
    historical = authenticate_donor(repository, guard)
    require(verify_inventory(root, repository, guard) == observed,
            "candidate changed during historical execution", guard)
    return {"from_schema": 4, "to_schema": 5, "source_commit": WEB_SOURCE,
            "donor_commit": DONOR, "record": RECORD, "mission": "MATERIAL-PROVENANCE-AND-BOTANICAL-FEASIBILITY-005",
            "disposition": "Draft/HOLD", "runtime_execution": False,
            "input_count": len(observed), "registered_inputs": observed,
            "historical_donor_proof": historical["identity_successor"]}
