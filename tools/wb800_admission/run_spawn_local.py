"""Run the committed spawn witness with an explicitly local native build.

Only the runtime custody reader is replaced: the CI reader requires an original
pinned CI build record. The local DLL is declared as such in its manifest and in
IDENTITY.json; the witness, fixtures, staging, import and pass checks are the
committed ones. Usage: run_spawn_local.py <repo> <native-dir> <run_spawn args...>
"""
import hashlib, json, sys
from pathlib import Path

repo = Path(sys.argv[1]).resolve()
native_dir = Path(sys.argv[2]).resolve()
sys.argv = [str(repo / "tools/pubpres_mainline/run_spawn.py")] + sys.argv[3:]
sys.path.insert(0, str(repo / "tools/pubpres_mainline"))
import common  # noqa: E402

dll = native_dir / "cybersand_native.windows.x86_64.dll"
sha = hashlib.sha256(dll.read_bytes()).hexdigest()
original_observed = common.observed_runtime


def manifest(root, platform):
    source = common.source_identity(root)
    return {"schema_version": 1, "status": "LOCAL llvm-mingw diagnostic build; not CI custody",
            "artifact": common.NATIVE[platform], "source_commit": source["source_commit"],
            "source_tree": source["source_tree"], "build_commit": source["source_commit"],
            "sha256": sha, "size": dll.stat().st_size, "local_build_log": (native_dir / "build.log").read_text(),
            "production_runtime_promotion": False}


def install_runtime(root, directory, project, platform):
    project = Path(project)
    target = project / common.NATIVE[platform].removeprefix("godot/")
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_bytes(dll.read_bytes())
    derived = manifest(root, platform)
    common.write_json(project / common.MANIFEST[platform].removeprefix("godot/"), derived)
    override = project / "override.cfg"
    if not override.exists():
        override.write_text(common.OVERRIDE, encoding="utf-8")
    return derived


def observed_runtime(root, directory, project, platform):
    project = Path(project)
    native = project / common.NATIVE[platform].removeprefix("godot/")
    common.require(hashlib.sha256(native.read_bytes()).hexdigest() == sha, "Loaded native differs from local build")
    rapier = project / common.RAPIER[platform].removeprefix("godot/")
    pointer = common.git(root, "show", "HEAD:" + common.RAPIER[platform])
    import re
    match = re.fullmatch(rb"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)\n", pointer)
    common.require(match is not None and hashlib.sha256(rapier.read_bytes()).hexdigest() == match[1].decode(),
                   "Loaded Rapier differs from the committed pointer")
    return {"runtime_source_commit": common.source_identity(root)["source_commit"], "local_build": True,
            "cybersand_runtime": {"path": common.NATIVE[platform], "sha256": sha, "size": native.stat().st_size},
            "rapier_runtime": {"path": common.RAPIER[platform], "sha256": match[1].decode(), "size": int(match[2])}}


common.install_runtime = install_runtime
common.observed_runtime = observed_runtime
import runpy  # noqa: E402
runpy.run_path(sys.argv[0], run_name="__main__")
