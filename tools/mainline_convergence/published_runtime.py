"""Read-only custody for measurements of the actual cumulative publication."""
from __future__ import annotations
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/ci"))
from mainline_native_publication_view import KIND, verify_native_publication_view
NATIVE = {
    "linux": "godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so",
    "windows": "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll",
}
MANIFESTS = {p: "godot/addons/cybersand_native/runtime-provenance" +
             (".linux" if p == "linux" else "") + ".json" for p in NATIVE}
RAPIER = {
    "linux": "godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so",
    "windows": "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll",
}


def require(value, message):
    if not value:
        raise ValueError(message)


def digest(path):
    with Path(path).open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def git(root, *args):
    return subprocess.check_output(["git", "-C", str(root), *args], timeout=120)


def check_transition(publication, implementation, parents, changed):
    require(all(re.fullmatch(r"[0-9a-f]{40}", value) for value in (publication, implementation)),
            "Full implementation and publication identities are required")
    require(parents == [publication, implementation], "Publication must be the implementation's direct single-parent successor")
    allowed = set(NATIVE.values()) | set(MANIFESTS.values())
    require(set(MANIFESTS.values()).issubset(changed) and set(changed).issubset(allowed),
            "Publication must update both provenance records and only the four registered runtime paths")


def check_manifest(manifest, platform, implementation, source_tree, inputs, runtime, workflow_run):
    if manifest.get("kind") == KIND or "full_build_custody" in manifest:
        manifest = verify_native_publication_view(manifest)
    expected = dict(source_commit=implementation, build_commit=implementation, source_tree=source_tree,
                    schema_version=1, platform=platform, status="validated-development-runtime",
                    evidence="docs/audits/mainline-convergence-002/runtime-publication.md", workflow_run=workflow_run,
                    **inputs, **runtime)
    require(all(manifest.get(key) == value for key, value in expected.items()),
            "Published runtime has foreign source, inputs, binary or qualification identity: " + platform)
    require(bool(manifest.get("toolchain")) and re.fullmatch(r"[0-9a-f]{64}", manifest.get("validation_sha256", "")),
            "Published runtime lacks build or validation custody")
    for field in ("workflow_attempt", "build_attempt"):
        require(isinstance(manifest.get(field), str) and manifest[field].isdecimal() and int(manifest[field]) > 0,
                "Published runtime lacks a valid producing attempt")


def verify_publication(root, publication, implementation, workflow_run):
    root = Path(root).resolve()
    require(git(root, "rev-parse", "HEAD").decode().strip() == publication, "Checkout is not the published source")
    parents = git(root, "rev-list", "--parents", "-n", "1", publication).decode().split()
    changed = git(root, "diff", "--name-only", implementation, publication).decode().splitlines()
    check_transition(publication, implementation, parents, changed)
    require(root == ROOT, "Published runtime reader must belong to the measured checkout")
    sys.path.insert(0, str(root / "tools/ci"))
    import mainline_runtime_publication as profile
    import check_repository
    inputs = profile.input_ledgers(implementation)
    source_tree = git(root, "rev-parse", implementation + "^{tree}").decode().strip()
    result = {"implementation_sha": implementation, "publication_sha": publication,
              "publication_tree": git(root, "rev-parse", publication + "^{tree}").decode().strip(),
              "source_tree": source_tree, "workflow_run": workflow_run,
              "publication_changed_paths": changed, "runtimes": {}, "rapier": {}}
    for platform in NATIVE:
        path = root / MANIFESTS[platform]
        require(path.read_bytes().replace(b"\r\n", b"\n") == git(root, "show", publication + ":" + MANIFESTS[platform]),
                "Published provenance working bytes differ")
        manifest = json.loads(path.read_text(encoding="utf-8"))
        runtime = profile.runtime_identity(root / NATIVE[platform], platform)
        check_manifest(manifest, platform, implementation, source_tree, inputs, runtime, workflow_run)
        for relative in (NATIVE[platform], RAPIER[platform]):
            pointer = git(root, "show", publication + ":" + relative)
            match = re.fullmatch(rb"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)\n", pointer)
            require(match and digest(root / relative) == match[1].decode()
                    and (root / relative).stat().st_size == int(match[2]), "Fresh LFS bytes differ: " + relative)
        result["runtimes"][platform] = dict(runtime, manifest_sha256=digest(path),
            validation_sha256=manifest["validation_sha256"], source_inputs=manifest["source_inputs"])
        result["rapier"][platform] = dict(artifact=RAPIER[platform], sha256=digest(root / RAPIER[platform]),
                                         size=(root / RAPIER[platform]).stat().st_size)
    errors = check_repository.verify_rapier_overrides(root, json.loads((root / "godot/third_party/rapier2d.lock.json").read_text()))
    require(not errors, "Selected Rapier custody differs: " + "; ".join(errors))
    result["scope"] = "Fresh published bytes and complete source/build inputs; upstream target-OS qualification remains separately recorded"
    return result


class PublishedAdapter:
    """Adapt the retained witness to verified publication, without editing its gates."""
    def __init__(self, root, custody, override):
        self.root, self.custody, self.override = Path(root).resolve(), custody, override

    def guard(self, root, directory, platform):
        require(Path(root).resolve() == self.root and Path(directory).resolve() == self.root / "godot/addons/cybersand_native",
                "Observer selected a foreign publication or runtime directory")
        require(platform in NATIVE, "Unsupported publication platform")

    def install_runtime(self, root, directory, project, platform):
        self.guard(root, directory, platform)
        project = Path(project)
        for relative in (NATIVE[platform], MANIFESTS[platform]):
            target = project / relative.removeprefix("godot/")
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(self.root / relative, target)
        override = project / "override.cfg"
        if override.exists():
            require(override.read_text(encoding="utf-8") == self.override, "Unexpected staged render override")
        else:
            override.write_text(self.override, encoding="utf-8")
        return json.loads((self.root / MANIFESTS[platform]).read_text(encoding="utf-8"))

    def observed_runtime(self, root, directory, project, platform):
        self.guard(root, directory, platform)
        native = self.custody["runtimes"][platform]
        rapier = self.custody["rapier"][platform]
        project = Path(project)
        for value in (native, rapier):
            path = project / value["artifact"].removeprefix("godot/")
            require(path.stat().st_size == value["size"] and digest(path) == value["sha256"], "Staged runtime differs from publication")
        provenance = project / MANIFESTS[platform].removeprefix("godot/")
        require(digest(provenance) == native["manifest_sha256"], "Staged provenance differs from publication")
        require((project / "override.cfg").read_text(encoding="utf-8") == self.override, "Staged rendering configuration differs")
        return {"runtime_source_commit": self.custody["implementation_sha"],
                "runtime_publication_commit": self.custody["publication_sha"],
                "runtime_provenance": {"path": MANIFESTS[platform], "sha256": native["manifest_sha256"]},
                "native_source_inputs": native["source_inputs"],
                "cybersand_runtime": {"path": NATIVE[platform], "sha256": native["sha256"], "size": native["size"]},
                "rapier_runtime": {"path": RAPIER[platform], "sha256": rapier["sha256"], "size": rapier["size"]}}
