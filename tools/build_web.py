#!/usr/bin/env python3
"""Build CyberSand's C++ engine for Godot Web without altering desktop files.

Requires pinned godot-cpp, activated Emscripten 4.0.20, SCons 4.10.1,
Godot 4.7 and its Web templates. See docs/operations/web-threading.md.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

try:
    from web.browser_shell import install_browser_shell
except ModuleNotFoundError:
    from tools.web.browser_shell import install_browser_shell

ROOT = Path(__file__).resolve().parents[1]
CPP_REV = "101ae38034304346a46ea9ea84ae156d3e860496"
GODOT_VERSION = "4.7.stable.official.5b4e0cb0f"
EMSCRIPTEN_VERSION = "4.0.20"
SCONS_VERSION = "4.10.1"
SOURCES = [
    "godot/native_extension/cyber_native_cell_world.cpp",
    "godot/native_extension/cyber_world_generator.cpp",
    "godot/native_extension/cyber_object_shard_lab.cpp",
    "godot/native_extension/material_baseline_file.cpp",
    "godot/native_extension/persistent_area_storage.cpp",
    "godot/native_extension/register_types.cpp",
    "native/experiments/terramechanics/lab.cpp",
    "native/src/world.cpp", "native/src/render_snapshot.cpp", "native/src/settled_world_discovery.cpp",
    "native/src/object_shard.cpp", "native/src/object_shard_coordinator.cpp",
    "native/src/world_generation.cpp",
    "native/src/generation_fields.cpp",
    "native/src/generation_typed_fields.cpp",
    "native/src/generation_spatial.cpp",
    "native/src/generation_grammar.cpp",
    "native/src/generation_planes.cpp",
    "native/src/material_rules.cpp", "native/src/scheduler_geometry.cpp",
]


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


# Firefox has no WebAssembly.Function, so the pinned Emscripten dynamic-linking
# loader wraps every unresolved JS import in its own one-function wasm module.
# reportUndefinedSymbols does this for each GOT.func entry in the main thread and
# in every pthread worker: 357 imports x (1 + 32 pool workers) ~= 11,800 modules
# per Threaded document. Local wrapper-capacity probes suggest about 128 KiB
# per module against a roughly 2 GiB executable budget (an inference, not RSS
# or a promised platform limit); an ordinary owner transfer exhausted it (docs/operations/web-cumulative-qualification-004.md#threaded-loader-batching-source-join--15-december-2026).
# This keeps the loader's semantics and exact table-slot order (pthreads need
# identical function-pointer indices in every context; a JS function backing
# several symbols keeps one slot) and builds ONE module per context. The toolchain pin is unchanged; an unexpected loader shape fails closed.
THREADED_LOADER_TRANSFORM = "firefox-batched-undefined-symbol-wrappers-v1"
_UNDEFINED_SYMBOLS_ORIGINAL = ('reportUndefinedSymbols=()=>{for(var[symName,entry]of Object.entries(GOT)){if(entry.value==-1)'
            '{var value=resolveGlobalSymbol(symName,true).sym;if(!value&&!entry.required){entry.value=0;continue}'
            'if(typeof value=="function"){entry.value=addFunction(value,value.sig)}else if(typeof value=="number")'
            '{entry.value=value}else if(typeof value.value=="number"){entry.value=value}else{throw new Error(`bad '
            'export type for \'${symName}\': ${typeof value} (${value})`)}}}};')
_UNDEFINED_SYMBOLS_BATCHED = ('reportUndefinedSymbols=()=>{var cybersandBatch=[],cybersandPending=new Map;for(var[symName,entry]of Object.entries(GOT))'
               '{if(entry.value==-1){var value=resolveGlobalSymbol(symName,true).sym;if(!value&&!entry.required)'
               '{entry.value=0;continue}if(typeof value=="function"){var known=getFunctionAddress(value)||cybersandPending.get(value);if(known)'
               '{entry.value=known;continue}var slot=getEmptyTableSlot();try{setWasmTableEntry(slot,value);'
               'functionsInTableMap.set(value,slot);entry.value=slot}catch(err){if(!(err instanceof TypeError))'
               '{throw err}cybersandPending.set(value,slot);cybersandBatch.push([entry,value,slot])}}else if(typeof value=="number"){entry.value=value}'
               'else if(typeof value.value=="number"){entry.value=value}else{throw new Error(`bad export type for '
               '\'${symName}\': ${typeof value} (${value})`)}}}cybersandBatchWrap(cybersandBatch)};'
               # One module per context: K typed imports, each re-exported (same calling
               # semantics as convertJsFunctionToWasm's single import re-export).
               'var cybersandBatchWrap=pending=>{if(!pending.length)return;var leb=n=>{var o=[];do{var b=n&127;'
               'n>>>=7;if(n)b|=128;o.push(b)}while(n);return o};var name=s=>[...leb(s.length),...Array.from(s,'
               'c=>c.charCodeAt(0))];var section=(id,body)=>[id,...leb(body.length),...body];var types=[],typeIndex='
               'new Map(),imports=[],exports=[],functions={};pending.forEach(([entry,func,slot],i)=>{var sig=func.sig;'
               'if(!typeIndex.has(sig)){typeIndex.set(sig,types.length);types.push([96,...generateTypePack(sig.slice(1)),'
               '...generateTypePack(sig[0]==="v"?"":sig[0])])}imports.push(...name("e"),...name(""+i),0,'
               '...leb(typeIndex.get(sig)));exports.push(...name(""+i),0,...leb(i));functions[""+i]=func});'
               'var bytes=Uint8Array.from([0,97,115,109,1,0,0,0,...section(1,[...leb(types.length),...types.flat()]),'
               '...section(2,[...leb(pending.length),...imports]),...section(7,[...leb(pending.length),...exports])]);'
               'var instance=new WebAssembly.Instance(new WebAssembly.Module(bytes),{e:functions});'
               'pending.forEach(([entry,func,slot],i)=>{setWasmTableEntry(slot,instance.exports[""+i]);'
               'functionsInTableMap.set(func,slot);entry.value=slot})};')


def batch_undefined_symbol_wrappers(loader: str) -> str:
    if loader.count(_UNDEFINED_SYMBOLS_ORIGINAL) != 1:
        raise RuntimeError("Pinned Emscripten reportUndefinedSymbols shape not found exactly once; "
                           "refusing to emit an unbatched Firefox Threaded loader")
    return loader.replace(_UNDEFINED_SYMBOLS_ORIGINAL, _UNDEFINED_SYMBOLS_BATCHED)


FRAME_COMMIT_SCISSOR_TRANSFORM = "offscreen-scissor-is-enabled-v1"
_FRAME_COMMIT_SCISSOR_ORIGINAL = (
    "blitOffscreenFramebuffer:context=>{var gl=context.GLctx;"
    "var prevScissorTest=gl.getParameter(3089);"
)
_FRAME_COMMIT_SCISSOR_ENABLED = _FRAME_COMMIT_SCISSOR_ORIGINAL.replace(
    "gl.getParameter(3089)", "gl.isEnabled(3089)"
)


def transform_web_loader(loader: str, profile: str) -> tuple[str, dict]:
    """Patch pinned loader calls and bind every stage to its actual UTF-8 bytes.

    SCISSOR_TEST is a boolean capability in both WebGL queries. Chromium's
    getParameter path can synchronously drain queued graphics work each frame;
    isEnabled preserves the enable/disable/restore decision without that query.
    Only the pinned offscreen-commit call changes, not global WebGL methods.
    """
    if profile not in ("compat", "threaded"):
        raise ValueError("Unknown Web loader profile")
    digest = lambda value: hashlib.sha256(value.encode("utf-8")).hexdigest()
    exported = digest(loader)
    stages = []
    if profile == "threaded":
        before = digest(loader)
        loader = batch_undefined_symbol_wrappers(loader)
        stages.append({"name": THREADED_LOADER_TRANSFORM,
                       "input_sha256": before, "output_sha256": digest(loader)})
    if loader.count(_FRAME_COMMIT_SCISSOR_ORIGINAL) != 1:
        raise RuntimeError("Pinned offscreen frame-commit scissor query not found exactly once; "
                           "refusing to emit an unidentified loader")
    before = digest(loader)
    loader = loader.replace(_FRAME_COMMIT_SCISSOR_ORIGINAL, _FRAME_COMMIT_SCISSOR_ENABLED)
    stages.append({"name": FRAME_COMMIT_SCISSOR_TRANSFORM,
                   "input_sha256": before, "output_sha256": digest(loader)})
    return loader, {"name": "cybersand-pinned-loader-chain-v1",
                    "index_js_exported_sha256": exported,
                    "index_js_sha256": digest(loader), "stages": stages}


def verify_source_commit(source_commit: str | None) -> str | None:
    """Refuse a Git label that does not describe this checkout before mutation."""
    head = subprocess.run(["git", "-C", str(ROOT), "rev-parse", "--verify", "HEAD"],
                          text=True, capture_output=True, timeout=30)
    if head.returncode == 0:
        current = head.stdout.strip()
        if source_commit is not None and source_commit != current:
            raise RuntimeError("--source-commit does not match Git HEAD: requested " +
                               source_commit + ", checkout " + current +
                               ". Check out that commit or omit --source-commit; "
                               "an explicit snapshot label cannot relabel another checkout.")
        return current
    if (ROOT / ".git").exists():
        raise RuntimeError("Cannot verify Git HEAD; refusing to label this checkout as a source archive")
    if source_commit is None:
        raise RuntimeError("A source archive without Git history requires --source-commit")
    return None


def source_identity_commit(args: argparse.Namespace) -> str:
    return (args.source_commit or getattr(args, "checkout_commit", None)
            or output(["git", "-C", str(ROOT), "rev-parse", "HEAD"]))


def verified_template_hashes(directory: Path) -> dict[str, str]:
    lock = json.loads((ROOT / "third_party/web-toolchain.lock.json").read_text(encoding="utf-8"))
    if (lock.get("schema") != "cybersand-web-toolchain-lock-v1"
        or lock["godot"]["version"] != GODOT_VERSION
        or lock["emscripten"]["version"] != EMSCRIPTEN_VERSION
        or lock["godot_cpp"]["revision"] != CPP_REV
        or lock["scons"]["version"] != SCONS_VERSION):
        raise RuntimeError("Web toolchain lock does not match the selected compiler/editor")
    hashes = lock["godot"]["templates"]["files"]
    for name, expected in hashes.items():
        path = directory / name
        if not path.is_file() or sha256(path) != expected:
            raise RuntimeError(f"Pinned Web template missing or changed: {name}")
    return hashes


def write_goblin_entry(output_dir: Path, identity: dict, native_library: Path) -> None:
    """Opt-in Goblin evaluator with a fresh, nonpersistent Godot filesystem.

    Isolation is configured before Engine construction. The page shares the
    exact exported application and runtime bytes; no separate simulation or
    desktop provenance is invented. Profile admission remains in shared Godot.
    """
    html = (output_dir / "index.html").read_text(encoding="utf-8")
    marker = "const engine = new Engine(GODOT_CONFIG);"
    if html.count(marker) != 1:
        raise RuntimeError("Official Web shell changed; isolated Goblin startup cannot be established")
    if not identity.get("rapier_sha256"):
        raise RuntimeError("Isolated Goblin startup requires a declared Rapier Web runtime")
    provenance = {
        "source_commit": identity["source_commit"], "source_tree": identity["source_tree"],
        "source_dirty": identity["has_local_changes"], "platform": "web-" + identity["profile"],
        "godot_sha256": sha256(output_dir / "index.wasm"),
        "godot_side_sha256": sha256(output_dir / "index.side.wasm"),
        "native_sha256": sha256(native_library), "rapier_sha256": identity["rapier_sha256"],
        "application_inputs_sha256": identity["application_inputs_sha256"],
    }
    encoded = json.dumps(provenance, sort_keys=True, separators=(",", ":"))
    bootstrap = (
        "// Explicit isolated Goblin evaluator: no IDBFS mount or persisted drops.\n"
        "GODOT_CONFIG.persistentPaths = [];\nGODOT_CONFIG.persistentDrops = false;\n"
        "GODOT_CONFIG.serviceWorker = '';\nGODOT_CONFIG.args = ['--', '--web-goblin'];\n"
        "Object.defineProperty(window, 'CyberSandGoblinBootstrap', {\n"
        "  value: Object.freeze({schema:'cybersand-web-goblin-bootstrap-v1', isolated_memfs:true,\n"
        f"    provenance:Object.freeze({encoded})}}),\n"
        "  writable:false, configurable:false, enumerable:true\n});\n"
    )
    (output_dir / "goblin.html").write_text(html.replace(marker, bootstrap + marker), encoding="utf-8")



def native_inputs() -> dict[str, str]:
    """Bind every native source/header, including inline implementations.

    A branch or commit label does not establish freshness after local edits.
    Export-only therefore checks the actual compiled inputs and side-module bytes.
    """
    paths = {ROOT / source for source in SOURCES}
    for directory in ("native/include", "native/src", "godot/native_extension",
                      "native/experiments/terramechanics", "tools/objectshard_m5/native_debris"):
        paths.update(path for path in (ROOT / directory).rglob("*")
                     if path.is_file() and path.suffix in {".h", ".hpp", ".cpp", ".inc"})
    paths.update((ROOT / "tools/build_web.py", ROOT / "tools/web/build_profile.json",
                  ROOT / "third_party/web-toolchain.lock.json"))
    return {path.relative_to(ROOT).as_posix(): sha256(path) for path in sorted(paths)}


def manifest_path(library: Path) -> Path:
    return library.with_suffix(library.suffix + ".build.json")


def verify_compiled_library(library: Path, threaded: bool) -> dict:
    manifest = json.loads(manifest_path(library).read_text(encoding="utf-8"))
    expected = {"schema_version": 2, "profile": "threaded" if threaded else "compat",
                "godot_cpp": CPP_REV, "emscripten": EMSCRIPTEN_VERSION,
                "scons": SCONS_VERSION, "sha256": sha256(library),
                "native_inputs": native_inputs()}
    changed = [key for key, value in expected.items() if manifest.get(key) != value]
    if changed:
        raise RuntimeError("Web side module is stale or mismatched (" + ", ".join(changed) +
                           "); rebuild without --export-only")
    if library.read_bytes()[:4] != b"\x00asm":
        raise RuntimeError("Web side module is not WebAssembly")
    return manifest


def staged_application_inputs(stage: Path) -> dict[str, str]:
    """Content identity for application inputs, including untracked new scripts.

    Godot's import cache and newly generated UID sidecars are derived products.
    Tracked UID identities and all texture import settings remain source inputs;
    an import parameter can change rendered pixels without changing its PNG.
    The exported PCK and engine files are independently bound by SHA256SUMS.
    Native modules have their own compiler manifests.
    """
    tracked = subprocess.run(["git", "-C", str(ROOT), "ls-files", "-z", "--", "godot"],
                             text=True, capture_output=True, timeout=30)
    if tracked.returncode == 0:
        source_uids = {name.removeprefix("godot/") for name in tracked.stdout.split("\0")
                       if name.endswith(".uid")}
    else:
        # A source archive has no Git index. Existing source sidecars are inputs;
        # only additional IDs generated inside the disposable stage are omitted.
        source_uids = {path.relative_to(ROOT / "godot").as_posix()
                       for path in (ROOT / "godot").rglob("*.uid")}
    excluded_suffixes = {".wasm", ".dll", ".so", ".dylib", ".a"}
    return {path.relative_to(stage).as_posix(): sha256(path)
            for path in sorted(stage.rglob("*"))
            if path.is_file() and ".godot" not in path.relative_to(stage).parts
            and path.suffix not in excluded_suffixes
            and (path.suffix != ".uid" or path.relative_to(stage).as_posix() in source_uids)
            and path.name not in {"web-application-source.json", "export_presets.cfg"}}


def write_application_identity(stage: Path, args: argparse.Namespace) -> dict:
    files = staged_application_inputs(stage)
    status = subprocess.run(["git", "-C", str(ROOT), "status", "--porcelain=v1",
                             "--untracked-files=all", "--", "godot", "examples/worldgen",
                             "tools/build_web.py", "tools/web/build_profile.json",
                             "tools/web/browser_shell.py", "tools/web/browser_shell.mjs",
                             "tools/web/browser_shell.css", "tools/web/browser_startup.js",
                             "tools/web/payload_integrity.py", "tools/serve_web.py",
                             "third_party/web-toolchain.lock.json"],
                            text=True, capture_output=True, timeout=30)
    # New UID sidecars are generated during editor scans. A changed tracked
    # identity is still a source delta, as are texture import settings.
    dirty_paths = [line for line in status.stdout.splitlines()
                   if not (line.startswith("?? ") and line.endswith(".uid"))]
    source = source_identity_commit(args)
    tree = subprocess.run(["git", "-C", str(ROOT), "rev-parse", source + "^{tree}"],
                          text=True, capture_output=True, timeout=30)
    identity = {"schema_version": 1, "source_commit": source,
                "source_tree": tree.stdout.strip() if tree.returncode == 0 else None,
                "source_identity_kind": "snapshot-base-with-content-manifest" if args.source_commit
                                        else "git-checkout-with-content-manifest",
                "has_local_changes": bool(dirty_paths) if status.returncode == 0 else None,
                "local_changes": dirty_paths if status.returncode == 0 else None,
                "profile": args.profile, "entry_scene": "res://feature_launcher.tscn",
                "input_count": len(files),
                "inputs_sha256": hashlib.sha256(json.dumps(files, sort_keys=True,
                    separators=(",", ":")).encode()).hexdigest(),
                "inputs": files}
    (stage / "web-application-source.json").write_text(json.dumps(identity, indent=2, sort_keys=True) + "\n",
                                                       encoding="utf-8")
    return identity

def run(args: list[str], *, cwd: Path = ROOT, timeout: int = 1200) -> None:
    print("+", " ".join(map(str, args)), flush=True)
    if "--headless" in args:
        result = subprocess.run(resolve_command(args), cwd=cwd, timeout=timeout,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                text=True, encoding="utf-8", errors="replace")
        print(result.stdout, end="", flush=True)
        result.check_returncode()
        # Godot can return zero and write a PCK despite GDScript parse errors.
        if "ERROR:" in result.stdout:
            raise RuntimeError("Godot reported errors; this is not a valid export")
    else:
        subprocess.run(resolve_command(args), cwd=cwd, check=True, timeout=timeout)

def resolve_command(args: list[str]) -> list[str]:
    # CreateProcess does not search PATHEXT for Emscripten's Windows .bat tools.
    executable = shutil.which(str(args[0]))
    if executable is None:
        raise RuntimeError(f"Executable not found on PATH: {args[0]}")
    return [executable, *map(str, args[1:])]

def output(args: list[str]) -> str:
    return subprocess.check_output(resolve_command(args), text=True, timeout=30).strip()

def compile_extension(cpp: Path, dest: Path, platform: str, threaded: bool,
                      source_commit: str | None = None) -> Path:
    if output(["git", "-C", str(cpp), "rev-parse", "HEAD"]) != CPP_REV:
        raise RuntimeError("godot-cpp revision does not match M11")
    if output(["git", "-C", str(cpp), "status", "--porcelain", "--untracked-files=no"]):
        raise RuntimeError("godot-cpp tracked source is dirty")
    web = platform == "web"
    target = "template_release" if web else "template_debug"
    arch = "wasm32" if web else "x86_64"
    run([sys.executable, "-m", "SCons", "-C", str(cpp), f"platform={platform}",
         f"target={target}", f"arch={arch}", f"threads={'yes' if threaded else 'no'}",
         "api_version=4.7", f"build_profile={ROOT / 'tools/web/build_profile.json'}",
         "lto=none", "debug_symbols=no", "-j", os.environ.get("SCONS_JOBS", "2")])
    libs = list((cpp / "bin").glob(f"libgodot-cpp.{platform}.{target}.{arch}*.a"))
    libs = [p for p in libs if ("nothreads" not in p.name) == threaded]
    if len(libs) != 1:
        raise RuntimeError(f"Ambiguous godot-cpp library: {libs}")
    dest.mkdir(parents=True, exist_ok=True)
    name = ("libcybersand_native.web." + ("threads" if threaded else "nothreads") + ".wasm"
            if web else "libcybersand_native.linux.x86_64.so")
    artifact = dest / name
    inputs_before = native_inputs()
    flags = ["-std=c++20", "-O3", "-DNDEBUG", "-fPIC", "-fno-math-errno"]
    if web:
        # Match the existing Windows bridge build's Vector2 narrowing policy.
        flags += ["-Wno-c++11-narrowing", "-sSIDE_MODULE=1", "-sWASM_BIGINT", "-sMEMORY64=0",
                  "-sSUPPORT_LONGJMP=wasm", "-fwasm-exceptions", "-sWASM_LEGACY_EXCEPTIONS=1", "-fvisibility=hidden"]
        # Inline godot-cpp diagnostics contain __FILE__. Canonicalize checkout
        # paths so local and hosted builds with the same pinned inputs produce
        # the same side-module bytes, rather than different string addresses.
        # This affects diagnostic filenames only, never desktop build flags.
        flags += [f"-ffile-prefix-map={ROOT}=.",
                  f"-ffile-prefix-map={cpp.resolve()}=godot-cpp"]
        if threaded:
            flags += ["-pthread"]
    else:
        flags += ["-shared", "-pthread"]
    includes = [ROOT / "native/include", cpp / "include", cpp / "gen/include", cpp / "gdextension"]
    command = ["em++" if web else os.environ.get("CXX", "g++"), *flags]
    command += [f"-I{p}" for p in includes]
    command += [str(ROOT / p) for p in SOURCES] + [str(libs[0])]
    if web:
        # SIDE_MODULE omits system libraries. The official Godot template has
        # no C++ exception runtime, while the solver validates by throwing.
        # Own the matching SDK runtime and bind it within this module; C++
        # exceptions and STL objects never cross the C GDExtension boundary.
        suffix = "-mt-legacyexcept" if threaded else "-legacyexcept"
        runtime = ["libc++" + suffix, "libc++abi" + suffix, "libunwind" + suffix]
        embuilder = Path(resolve_command(["em++"])[0]).with_name("embuilder.py")
        run([sys.executable, str(embuilder), "--pic", "build", *runtime])
        command += ["-Wl,-Bsymbolic", *("-l" + name[3:] for name in runtime)]
    command += ["-o", str(artifact)]
    run(command)
    data = artifact.read_bytes()
    if web and data[:4] != b"\x00asm":
        raise RuntimeError("Compiler output is not WebAssembly")
    print("BUILT", artifact.name, len(data), hashlib.sha256(data).hexdigest(), flush=True)
    if web:
        if inputs_before != native_inputs():
            raise RuntimeError("Native inputs changed while compiling; rebuild the side module")
        record = {"schema_version": 2, "source_commit": source_commit or output(["git", "-C", str(ROOT), "rev-parse", "HEAD"]),
                  "profile": "threaded" if threaded else "compat", "godot_cpp": CPP_REV,
                  "emscripten": EMSCRIPTEN_VERSION, "scons": SCONS_VERSION,
                  "sha256": hashlib.sha256(data).hexdigest(), "size": len(data),
                  "godot_cpp_library_sha256": sha256(libs[0]), "native_inputs": inputs_before}
        manifest_path(artifact).write_text(json.dumps(record, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    else:
        if inputs_before != native_inputs():
            raise RuntimeError("Native inputs changed while compiling the editor extension")
        if data[:4] != b"\x7fELF":
            raise RuntimeError("Editor extension is not a Linux ELF binary")
        record = {
            "schema_version": 1, "kind": "source-built-linux-editor-extension",
            "source_commit": source_commit or output(["git", "-C", str(ROOT), "rev-parse", "HEAD"]),
            "source_tree": output(["git", "-C", str(ROOT), "rev-parse", "HEAD^{tree}"]),
            "godot_version": GODOT_VERSION, "godot_cpp_commit": CPP_REV, "scons": SCONS_VERSION,
            "compiler": output([command[0], "--version"]).splitlines()[0],
            "artifact": "godot/addons/cybersand_native/bin/" + artifact.name,
            "sha256": sha256(artifact), "size": len(data),
            "godot_cpp_library_sha256": sha256(libs[0]), "native_inputs": inputs_before,
            "scope": "disposable Web export editor runtime; not desktop publication or qualification",
        }
        manifest_path(artifact).write_text(json.dumps(record, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    return artifact

def web_export_exclusions(stage: Path) -> list[str]:
    """Omit standalone test entrypoints, retaining runtime fixtures and support.

    The imported editor stage keeps every source/test file. Only the shipped
    PCK excludes tests/test_* and their literal resource dependents. The current
    application has no dependency on those entrypoints; refuse a future product
    dependency rather than silently removing part of the browser application.
    """
    seeds = {path.relative_to(stage).as_posix()
             for path in (stage / "tests").glob("test_*") if path.is_file()}
    references: dict[str, set[str]] = {}
    for path in stage.rglob("*"):
        relative = path.relative_to(stage)
        if (not path.is_file() or ".godot" in relative.parts
                or path.suffix not in {".gd", ".tscn", ".tres"}):
            continue
        references[relative.as_posix()] = set(re.findall(
            r'''res://([^"'\n]+)''', path.read_text(encoding="utf-8")))
    omitted = set(seeds)
    while True:
        dependents = {path for path, dependencies in references.items()
                      if dependencies & omitted} - omitted
        if not dependents:
            break
        omitted.update(dependents)
    editor_tools = {
        "tools/qualify_gentek80_compositions.gd",
        "tools/qualify_gentek80_main_integration.gd",
        "tools/qualify_gentek80_workbench.gd",
        "tools/test_gentek80_workbench_receipt.gd",
    }
    product_dependencies = sorted(path for path in omitted
        if (not path.startswith("tests/") or path.startswith("tests/support/"))
        and path not in editor_tools)
    if product_dependencies:
        raise RuntimeError("Browser runtime depends on excluded test entrypoints: "
                           + ", ".join(product_dependencies))
    return ["tests/test_*", *sorted(omitted - seeds)]


def stage_project(library: Path, native_library: Path | None, cellular_only: bool, threaded: bool) -> Path:
    if not cellular_only:
        verify_rapier(threaded)
    stage = ROOT / "build" / ("web-project-threaded" if threaded else "web-project")
    if not stage.resolve().is_relative_to((ROOT / "build").resolve()):
        raise RuntimeError("Web staging path escapes the build directory")
    if stage.exists():
        shutil.rmtree(stage)  # Only this tool's disposable, fixed staging directory.
    shutil.copytree(ROOT / "godot", stage, ignore=shutil.ignore_patterns(".godot", "native_extension"))
    binaries = stage / "addons/cybersand_native/bin"
    shutil.copy2(library, binaries / library.name)
    if native_library:
        receipt = json.loads(manifest_path(native_library).read_text(encoding="utf-8"))
        if (receipt.get("kind") != "source-built-linux-editor-extension" or
            receipt.get("sha256") != sha256(native_library) or
            receipt.get("native_inputs") != native_inputs() or
            receipt.get("source_commit") != output(["git", "-C", str(ROOT), "rev-parse", "HEAD"]) or
            receipt.get("source_tree") != output(["git", "-C", str(ROOT), "rev-parse", "HEAD^{tree}"])):
            raise RuntimeError("Native editor extension does not match the actual export source")
        installed = binaries / native_library.name
        shutil.copy2(native_library, installed)
        if sha256(installed) != receipt["sha256"]:
            raise RuntimeError("Staged native editor extension changed during installation")
        # Replace only the disposable Linux receipt. Do not relabel the retained
        # repository desktop binary or its historical qualification evidence.
        (binaries.parent / "runtime-provenance.linux.json").write_text(
            json.dumps(receipt, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    # The Web application uses the same launcher, Workbench and navigation as
    # desktop. The old web_main scene is retained only as historical apparatus.
    project = (stage / "project.godot").read_text(encoding="utf-8")
    project = re.sub(r'^run/main_scene="[^"]+"$',
                     'run/main_scene="res://feature_launcher.tscn"', project, flags=re.MULTILINE)
    if 'run/main_scene="res://feature_launcher.tscn"' not in project:
        raise RuntimeError("Unexpected project main-scene configuration")
    if cellular_only:
        shutil.rmtree(stage / "addons/godot-rapier2d")
        project = project.replace('"Rapier2D"', '"GodotPhysics2D"')
    # Only the disposable Web project overrides desktop settings.
    project, replacements = re.subn(r'^native_worker_threads=\d+$',
        f"native_worker_threads={0 if threaded else 1}\nweb_demo=false\nweb_renaissance=true", project,
        flags=re.MULTILINE)
    if replacements != 1:
        raise RuntimeError("Expected one native-worker project setting")
    project = project.replace("viewport_width=1920", "viewport_width=1280")
    project = project.replace("viewport_height=1080", "viewport_height=800")
    project = project.replace("window_width_override=1920", "window_width_override=1280")
    project = project.replace("window_height_override=1080", "window_height_override=800")
    (stage / "project.godot").write_text(project, encoding="utf-8")
    # Match the established portable-desktop resource path. Exported projects
    # cannot reach res://../examples outside their PCK.
    shutil.copytree(ROOT / "examples/worldgen", stage / "authoring/worldgen", dirs_exist_ok=True)
    return stage

def verify_rapier(threaded: bool) -> dict:
    lock = json.loads((ROOT / "godot/third_party/rapier2d.lock.json").read_text())
    artifact = lock["web_libraries"]["threaded" if threaded else "compat"]
    path = ROOT / "godot/addons/godot-rapier2d" / artifact["path"]
    data = path.read_bytes()
    if data[:4] != b"\x00asm" or hashlib.sha256(data).hexdigest() != artifact["sha256"]:
        raise RuntimeError(f"Restore the pinned Rapier v0.35.2 release binary: {path}")
    return artifact

def write_runtime_identity(stage: Path, library: Path, args: argparse.Namespace) -> dict:
    data = library.read_bytes()
    compiled = verify_compiled_library(library, args.profile == "threaded")
    identity = {
        "schema_version": 2,
        "status": "source-built-web-export-unqualified",
        "source_commit": source_identity_commit(args),
        "source_identity_kind": "snapshot-base-with-local-setup-changes" if args.source_commit else "git-checkout",
        "artifact": library.name,
        "sha256": hashlib.sha256(data).hexdigest(),
        "size": len(data),
        "build_target": "Godot Web " + args.profile,
        "browser_execution_status": "not-established-by-export",
        "profile": args.profile,
        "godot": GODOT_VERSION,
        "godot_cpp": CPP_REV,
        "emscripten": "4.0.20",
        "native_worker_threads": "auto" if args.profile == "threaded" else 1,
        "compiled_source_commit": compiled["source_commit"],
        "native_inputs": compiled["native_inputs"],
        "godot_cpp_library_sha256": compiled["godot_cpp_library_sha256"],
    }
    destination = stage / "addons/cybersand_native/runtime-provenance.web.json"
    destination.write_text(json.dumps(identity, indent=2) + "\n", encoding="utf-8")
    return identity

def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cpp", type=Path, default=os.environ.get("GODOT_CPP_ROOT"))
    parser.add_argument("--godot", default=os.environ.get("GODOT_BIN", "godot"))
    parser.add_argument("--templates", type=Path, default=os.environ.get("WEB_TEMPLATE_ROOT"))
    parser.add_argument("--profile", choices=["compat", "threaded"], default="compat")
    parser.add_argument("--cellular-only", action="store_true")
    parser.add_argument("--compile-only", action="store_true")
    parser.add_argument("--export-only", action="store_true", help="Export the already-built side module")
    parser.add_argument("--source-commit", help="Base commit of a source snapshot without Git history")
    parser.add_argument("--native-cpp", type=Path, help="Separate native godot-cpp checkout for --native-tests")
    parser.add_argument("--native-tests", action="store_true")
    parser.add_argument("--source-matched-editor", action="store_true",
                        help="Build and attest the staged Linux editor extension from the exact Web source")
    args = parser.parse_args()
    if not args.cpp or not args.cpp.is_dir():
        parser.error("Set GODOT_CPP_ROOT or --cpp to the pinned godot-cpp checkout")
    if args.compile_only and args.export_only:
        parser.error("Choose either --compile-only or --export-only")
    if (args.native_tests or args.source_matched_editor) and (not args.native_cpp or args.native_cpp.resolve() == args.cpp.resolve()):
        parser.error("Source-matched editor or native tests require a separate --native-cpp checkout")
    if args.source_matched_editor and args.source_commit:
        parser.error("Source-matched editor qualification requires a Git checkout, not a snapshot label")
    if args.source_commit and not re.fullmatch(r"[0-9a-f]{40}", args.source_commit):
        parser.error("--source-commit must be a full Git commit ID")
    checkout_commit = verify_source_commit(args.source_commit)
    args.checkout_commit = checkout_commit
    for compiler in ("emcc", "em++"):
        if not re.search(r"\b4\.0\.20\b", output([compiler, "--version"]).splitlines()[0]):
            raise RuntimeError("Emscripten 4.0.20 is required by the M13 handover")
    import SCons
    if SCons.__version__ != "4.10.1":
        raise RuntimeError("SCons 4.10.1 is required")
    threaded = args.profile == "threaded"
    libs = ROOT / "build/web-libs"
    library = libs / ("libcybersand_native.web." + ("threads" if threaded else "nothreads") + ".wasm")
    if args.export_only:
        if not library.is_file() or library.read_bytes()[:4] != b"\x00asm":
            raise RuntimeError("Build the Web side module before --export-only")
        verify_compiled_library(library, threaded)
    else:
        library = compile_extension(args.cpp.resolve(), libs, "web", threaded,
                                    args.source_commit or checkout_commit)
    native_library = None
    if args.native_tests or args.source_matched_editor:
        native_library = compile_extension(args.native_cpp.resolve(), libs, "linux", True,
                                           args.source_commit or checkout_commit)
    if checkout_commit is not None:
        verify_source_commit(checkout_commit)
    if args.compile_only:
        return
    if output([args.godot, "--version"]) != GODOT_VERSION:
        raise RuntimeError(f"Expected Godot {GODOT_VERSION}")
    if args.templates is None:
        parser.error("Set WEB_TEMPLATE_ROOT or --templates to extracted Godot 4.7 Web templates")
    template_hashes = verified_template_hashes(args.templates)
    stage = stage_project(library, native_library, args.cellular_only, threaded)
    web_runtime_identity = write_runtime_identity(stage, library, args)
    output_dir = ROOT / "build" / ("web-threaded" if threaded else "web")
    # Re-exporting must not leave a previous engine/module or obsolete worker in
    # a self-contained package. This fixed build path is wholly disposable.
    if output_dir.exists():
        shutil.rmtree(output_dir)
    output_dir.mkdir(parents=True, exist_ok=True)
    preset = (ROOT / "godot/export_presets.cfg").read_text()
    preset = preset.replace('include_filter=""', 'include_filter="*.json,*.jsonl,*.cys,*.txt,*.md"')
    exclusions = web_export_exclusions(stage)
    preset, exclusion_count = re.subn(r'^exclude_filter=""$',
        'exclude_filter="' + ",".join(exclusions) + '"', preset, flags=re.MULTILINE)
    if exclusion_count != 1:
        raise RuntimeError("Expected one empty Web export exclusion setting")
    (stage / "web-export-policy.json").write_text(json.dumps({
        "schema": "cybersand-web-export-policy-v1",
        "scope": "PCK only; complete imported editor stage retained for qualification",
        "excluded_resource_patterns": exclusions,
    }, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    for kind in ("debug", "release"):
        template = args.templates / f"web_dlink_{'' if threaded else 'nothreads_'}{kind}.zip"
        if not template.is_file():
            raise RuntimeError(f"Missing template: {template}")
        preset = preset.replace(f'custom_template/{kind}=""', f'custom_template/{kind}="{template.resolve().as_posix()}"')
    if threaded:
        preset = preset.replace("variant/thread_support=false", "variant/thread_support=true")
        # Retain the historical prewarm reference for source-bound comparison.
        # This is not a hard cap: the pinned template can create more workers.
        # Overlapping native owners and Firefox contention remain separate
        # browser qualifications; a per-World worker count does not prove them.
        preset += "\nthreads/emscripten_pool_size=32\nthreads/godot_pool_size=2\n"
    (stage / "export_presets.cfg").write_text(preset)
    run([args.godot, "--headless", "--editor", "--path", str(stage), "--import"], timeout=240)
    if args.native_tests:
        tests = ["test_cell_world.gd", "test_material_appearance_lut.gd",
                 "test_native_render_bridge_regression.gd", "test_render_patch_handoff_regression.gd",
                 "test_native_fire_presentation_regression.gd", "test_native_edge_contact_regression.gd",
                 "test_web_demo_setup.gd"]
        if not args.cellular_only:
            tests += ["test_rapier_backend_preflight.gd", "test_rapier_drop_in.gd", "test_rapier_manual_step.gd"]
        for name in tests:
            run([args.godot, "--headless", "--path", str(stage), "--script", f"res://tests/{name}"], timeout=240)
    if checkout_commit is not None:
        verify_source_commit(checkout_commit)
    application_identity = write_application_identity(stage, args)
    run([args.godot, "--headless", "--path", str(stage), "--export-release", "Web Demo", str(output_dir / "index.html")], timeout=240)
    if checkout_commit is not None:
        verify_source_commit(checkout_commit)
    if application_identity["inputs"] != staged_application_inputs(stage):
        raise RuntimeError("Staged application inputs changed during export; re-export the source snapshot")
    for name in ("index.html", "index.js", "index.wasm", "index.pck"):
        if not (output_dir / name).is_file():
            raise RuntimeError(f"Export missing {name}")
    exported_native = output_dir / library.name
    if not exported_native.is_file() or sha256(exported_native) != sha256(library):
        raise RuntimeError("Export omitted or selected the wrong native Web side module")
    loader = output_dir / "index.js"
    transformed_loader, loader_transform = transform_web_loader(
        loader.read_bytes().decode("utf-8"), "threaded" if threaded else "compat")
    loader.write_bytes(transformed_loader.encode("utf-8"))
    shutil.copy2(stage / "web-application-source.json", output_dir / "web-application-source.json")
    for name in ("THIRD_PARTY_NOTICES.md", "LICENSE_STATUS.md"):
        shutil.copy2(ROOT / name, output_dir / name)
    if not args.cellular_only:
        artifact = verify_rapier(threaded)
        exported = output_dir / "godot_rapier.wasm"
        if not exported.is_file() or hashlib.sha256(exported.read_bytes()).hexdigest() != artifact["sha256"]:
            raise RuntimeError("Export omitted or selected the wrong Rapier Web binary")
        for source_name, export_name in (("LICENSE", "RAPIER_LICENSE.txt"), ("THIRDPARTY.txt", "RAPIER_THIRDPARTY.txt")):
            shutil.copy2(ROOT / "godot/addons/godot-rapier2d" / source_name, output_dir / export_name)
    shutil.copy2(ROOT / "tools/serve_web.py", output_dir / "serve_web.py")
    shutil.copy2(ROOT / "tools/web/payload_integrity.py", output_dir / "payload_integrity.py")
    identity = {"source_commit": source_identity_commit(args),
                "source_identity_kind": application_identity["source_identity_kind"],
                "source_tree": application_identity["source_tree"],
                "has_local_changes": application_identity["has_local_changes"],
                "application_inputs_sha256": application_identity["inputs_sha256"],
                "application_source_manifest": "web-application-source.json",
                "godot": GODOT_VERSION, "godot_cpp": CPP_REV,
                "web_toolchain_lock_sha256": sha256(ROOT / "third_party/web-toolchain.lock.json"),
                "web_template_sha256": template_hashes[f"web_dlink_{'' if threaded else 'nothreads_'}release.zip"],
                "emscripten": "4.0.20", "profile": args.profile,
                "native_worker_threads": "auto" if threaded else 1,
                "auto_worker_policy": "logical<4:2; logical<12:4; otherwise:6",
                "rapier": "disabled" if args.cellular_only else "0.35.2",
                "rapier_sha256": None if args.cellular_only else artifact["sha256"],
                "water_runtime": web_runtime_identity,
                "loader_transform": loader_transform}
    identity["editor_runtime"] = (
        json.loads(manifest_path(native_library).read_text(encoding="utf-8"))
        if native_library else {
            "kind": "retained-editor-binary-not-source-matched",
            "sha256": sha256(stage / "addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so"),
            "scope": "not evidence of source-matched desktop native behavior",
        })
    identity["browser_shell"] = install_browser_shell(output_dir, identity)
    # The cellular evaluator has no qualified mechanical backend. Preserve the
    # isolated historical helper/control without publishing an unusable entry.
    if not args.cellular_only:
        write_goblin_entry(output_dir, identity, exported_native)
    (output_dir / "build-info.json").write_text(json.dumps(identity, indent=2) + "\n")
    (output_dir / "SHA256SUMS").write_text("".join(
        f"{hashlib.sha256(p.read_bytes()).hexdigest()}  {p.name}\n"
        for p in sorted(output_dir.iterdir()) if p.is_file() and p.name != "SHA256SUMS"))
    print("WEB_EXPORT", output_dir, flush=True)

if __name__ == "__main__":
    try:
        main()
    except (OSError, RuntimeError, subprocess.SubprocessError) as exc:
        print(f"Web build failed: {exc}", file=sys.stderr)
        raise SystemExit(1)
