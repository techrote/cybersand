#!/usr/bin/env python3
"""Source-bound draft ordinary Workbench evaluator, plus native comparison.
The original admission failures travel in the manifest. No admission claim
is inferred from construction or successful extraction."""
import argparse
import configparser
import hashlib
import importlib.util
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess
import tarfile
import tempfile
import zipfile

NATIVE = "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"
RAPIER_LOCK = "godot/third_party/rapier2d.lock.json"
MANIFEST = "candidate-manifest.json"
ENGINE = "Godot_v4.7-stable_win64"
MISSION = "MEGAFLORA-DEFINITIVE-COMPLETION-008"

def need(test, why):
    if not test:
        raise ValueError(why)

def digest(p):
    with p.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()

def read(p):
    return json.loads(p.read_text(encoding="utf-8-sig"))

def write(p, value):
    p.write_text(json.dumps(value, indent=2, sort_keys=True)+"\n", encoding="utf-8")

def safe(name):
    p = PurePosixPath(name)
    need(str(p) == name and p.parts and not p.is_absolute()
         and all(x not in (".", "..") and not x.endswith((".", " "))
                 and not re.match(r"(?i)^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(\.|$)", x) for x in p.parts)
         and not re.search(r'[\\:\x00-\x1f\x7f<>"|?*]', name), "unsafe member: "+name)

def inventory(root):
    result = {}
    for p in sorted(root.rglob("*")):
        need(not p.is_symlink(), "link in package")
        if p.is_file() and p != root / MANIFEST:
            name = p.relative_to(root).as_posix()
            safe(name)
            result[name] = digest(p)
    need(len({n.casefold() for n in result}) == len(result), "case-colliding members")
    return result

def verify(root, source):
    m = read(root / MANIFEST)
    need(m["source_commit"] == source and m["mission"] == MISSION and m["disposition"] == "Draft/HOLD", "source/disposition mismatch")
    need(m["files_sha256"] == inventory(root), "package inventory mismatch")
    need(digest(root / NATIVE) == m["native_sha256"], "native digest mismatch")
    if m.get("schema", 1) >= 2:
        dependency = m["rapier_dependency"]
        safe(dependency["path"])
        need(digest(root/dependency["path"]) == dependency["sha256"]
             and (root/dependency["path"]).stat().st_size == dependency["bytes"],
             "packaged Rapier dependency differs")
    need(m["physical_owner_acceptance"] is False and m["runtime_publication_eligible"] is False, "inadmissible promotion")
    return m

def git(root, *args):
    return subprocess.check_output(["git", "-C", str(root), *args])

def archive_source(src, source, stream, paths):
    # Checkout-only Git environment does not persist into later archive calls.
    # Pin conversion here: unlisted metadata (for example .gitattributes) is
    # byte-bound by the candidate ledger, while explicit source attributes stay
    # authoritative for the registered text-normalization contract.
    subprocess.run(["git", "-c", "core.autocrlf=false", "-c", "core.eol=lf",
                    "-C", str(src), "archive", "--format=tar", source, *paths],
                   stdout=stream, check=True, env={**os.environ,"GIT_LFS_SKIP_SMUDGE":"1"})

def verify_application_inputs(src, out, candidate, source):
    # Reuse the frozen qualification policy. Do not enlarge its normalizer to
    # admit accidental archive conversion. Only the explicitly packaged Gentek
    # Windows object has a separate immutable-pointer/materialized-payload join.
    policy = src/"tools/ci/run_material_audition_qualification.py"
    spec = importlib.util.spec_from_file_location("frozen_portable_custody_policy", policy)
    custody = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(custody)
    inputs = {name:value for name,value in candidate["execution_inputs"].items() if name.startswith("godot/")}
    need(bool(inputs), "missing registered application inputs")
    materialized = {}
    for name, expected in inputs.items():
        path = out/name
        need(path.is_file() and not path.is_symlink(), "missing archived application input: "+name)
        data = path.read_bytes()
        if path.suffix in custody.TEXT_SUFFIXES or path.name in custody.TEXT_FILENAMES:
            data = data.replace(b"\r\n", b"\n")
        if hashlib.sha256(data).hexdigest() == expected:
            continue
        need(name == "godot/tools/gentek_reciprocal.exe", "archived application input differs: "+name)
        pointer = git(src, "show", source+":"+name)
        match = re.fullmatch(rb"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize (\d+)\n", pointer)
        need(match is not None and hashlib.sha256(pointer).hexdigest() == expected,
             "Gentek pointer differs from qualified application input")
        need(hashlib.sha256(data).hexdigest() == match[1].decode() and len(data) == int(match[2]),
             "Gentek materialization differs from qualified pointer")
        materialized[name] = {"pointer_sha256":expected, "payload_sha256":match[1].decode(), "payload_bytes":int(match[2])}
    return {"source_commit":source, "scope":"Complete registered Godot application inputs; original normalization policy unchanged",
            "registered_input_count":len(inputs), "inputs_sha256":inputs, "materialized_lfs":materialized}

def rapier_dependency(src, source):
    """Resolve the frozen selected addon, then bind its descriptor and LFS bytes.

    The build-time candidate lock is not the selection authority. The retained
    Rapier dependency lock selects the Windows override and its provenance.
    No directory-name guessing or fallback to a moving release is permitted.
    """
    inputs = {}
    def frozen(path):
        safe(path)
        data = git(src, "show", source+":"+path)
        inputs[path] = hashlib.sha256(data).hexdigest()
        return data
    lock = json.loads(frozen(RAPIER_LOCK))
    need(lock["selection_status"] == "vendored-and-selected", "Rapier selection differs")
    descriptor = lock["expected_gdextension"]
    addon = lock["expected_addon_directory"]
    need(descriptor.startswith("res://") and addon.startswith("res://"), "Rapier descriptor is not project-local")
    descriptor = "godot/"+descriptor.removeprefix("res://")
    addon = "godot/"+addon.removeprefix("res://")
    need(str(PurePosixPath(descriptor).parent) == addon, "Rapier directory differs from descriptor")
    config = configparser.ConfigParser(interpolation=None)
    config.read_string(frozen(descriptor).decode("utf-8"))
    debug = json.loads(config["libraries"]["windows.debug.x86_64"])
    release = json.loads(config["libraries"]["windows.release.x86_64"])
    need(debug == release and debug.startswith("bin/") and debug.endswith(".dll"), "Rapier Windows library selection differs")
    artifact = str(PurePosixPath(addon)/debug)
    safe(artifact)
    provenance_path = lock["runtime_overrides"]["windows"]
    provenance = json.loads(frozen(provenance_path))
    need(provenance["artifact"] == artifact, "Rapier runtime artifact differs from descriptor")
    pointer = frozen(artifact).decode("ascii")
    oid = re.fullmatch(r"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)\n", pointer)
    need(oid is not None, "Rapier source is not an exact LFS pointer")
    need(provenance["sha256"] == oid[1] and provenance["size"] == int(oid[2]), "Rapier provenance differs from frozen LFS pointer")
    record = provenance["build_record"]
    build_lock_path = "third_party/rapier-bvh-build.lock.json"
    build_lock = json.loads(frozen(build_lock_path))
    need(record["build_inputs"] == build_lock and record["build_lock_sha256"] == inputs[build_lock_path], "Rapier build lock differs from published receipt")
    need(build_lock["addon_tag"] == lock["rapier_tag"], "Rapier selected version differs")
    need(record["artifacts"][PurePosixPath(artifact).name] == oid[1], "Rapier build output differs")
    for path, expected in provenance["source_inputs"].items():
        need(hashlib.sha256(frozen(path)).hexdigest() == expected, "Rapier build input differs: "+path)
    return {"path": artifact, "sha256": oid[1], "bytes": int(oid[2]),
            "descriptor": descriptor, "provenance": provenance_path,
            "addon_tag": build_lock["addon_tag"], "crate_version": build_lock["crate_version"],
            "source_inputs_sha256": inputs}

def copy_lfs(src, p, out, source):
    # Frozen candidate source receipts can deliberately bind an LFS POINTER.
    # Do not hydrate that tracked source input before candidate verification:
    # fetch the immutable LFS object into git's object store instead.
    pointer_bytes = git(src, "show", source+":"+p)
    pointer = pointer_bytes.decode("ascii")
    oid = re.search(r"(?m)^oid sha256:([0-9a-f]{64})$", pointer)
    size = re.search(r"(?m)^size (\d+)$", pointer)
    need(oid and size, "not a retained source LFS pointer: "+p)
    path = src/p
    need(path.is_file() and not path.is_symlink(), "missing source LFS input: "+p)
    if path.stat().st_size == int(size[1]) and digest(path) == oid[1]:
        materialized = path
    else:
        # This branch requires the original tracked pointer to remain EXACT.
        # The corresponding downloaded binary is authenticated separately.
        need(path.read_bytes() == pointer_bytes,
             "tracked source LFS pointer changed: "+p)
        store = git(src, "rev-parse", "--git-path",
                    f"lfs/objects/{oid[1][:2]}/{oid[1][2:4]}/{oid[1]}").decode().strip()
        materialized = Path(store)
        if not materialized.is_absolute():
            materialized = src/materialized
    need(materialized.is_file() and not materialized.is_symlink()
         and materialized.stat().st_size == int(size[1])
         and digest(materialized) == oid[1],
         "LFS object digest/length mismatch: "+p)
    target = out/p
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(materialized, target)

def build(a):
    src, out, candidate, science = map(Path, (a.checkout, a.output, a.candidate, a.science))
    src, out, candidate, science = (p.resolve() for p in (src,out,candidate,science))
    need(git(src,"rev-parse","HEAD").decode().strip()==a.source,"frozen source mismatch")
    subprocess.run(["python", "tools/material_renaissance_002/qualification.py", "verify", "--candidate", str(candidate), "--platform", "windows"],cwd=src,check=True)
    c = read(candidate/"material-audition-candidate.json")
    need(c["source_commit"]==a.source and c["source_tree"]==git(src,"rev-parse","HEAD^{tree}").decode().strip(), "candidate provenance differs")
    need(digest(candidate/Path(NATIVE).name)==c["native_sha256"],"candidate DLL differs")
    rapier = rapier_dependency(src, a.source)
    science_apparatus = a.science_apparatus_source or a.apparatus_source
    r = read(science/"report.json")
    s = read(science/"summary.json")
    need(r["candidate"]==a.source and r["apparatus_ref"]==science_apparatus
         and r["status"]=="executed-pending-independent-review", "unexpected recovered science build")
    need(s["status"]=="PASS-SUCCESSORS-HISTORICAL-FAILURE-RETAINED"
         and s["candidate_source"]==a.source and s["apparatus_ref"]==science_apparatus
         and s["successor_requirements"]=={"fixed-time-disturbance":"PASS","matched-post-damage":"PASS"}
         and s["historical_refusals"]==4
         and s["original_requirement_outcomes"]=={"botanical-original-costs":"FAIL","original-early-cut-rest-precondition":"FAIL"},
         "scientific successor review differs")
    old = read(science/"original-portable/manifest.json")
    need(old["source_inputs"]["candidate"]["commit"]==a.source and old["source_inputs"]["control"]["commit"]==r["control"],"comparison identity differs")
    out.mkdir(parents=True, exist_ok=False)
    with tempfile.TemporaryDirectory() as tmp:
        tar = Path(tmp)/"source.tar"
        with tar.open("wb") as f:
            archive_source(src, a.source, f, ["godot","materials","examples/worldgen","THIRD_PARTY_NOTICES.md","LICENSE_STATUS.md","third_party","native/include","native/src","native/bench/megaflora_scale.cpp","native/bench/megaflora_recovery_admission_007.cpp","docs/operations/megaflora/living-landscapes-admission-007"])
        with tarfile.open(tar) as z:
            for member in z:
                if member.isdir():
                    continue
                name=member.name
                safe(name)
                need(member.isfile(),"nonregular tracked source")
                if "/bin/" in name or name == "godot/tools/gentek_reciprocal.exe":
                    continue
                target=out/name
                if name=="godot/addons/cybersand_native/runtime-provenance.json":
                    target=target.with_name("retained-runtime-provenance.reference.json")
                target.parent.mkdir(parents=True,exist_ok=True)
                with z.extractfile(member) as f, target.open("xb") as o:
                    shutil.copyfileobj(f,o)
    (out/NATIVE).parent.mkdir(parents=True,exist_ok=True)
    shutil.copyfile(candidate/Path(NATIVE).name,out/NATIVE)
    copy_lfs(src,rapier["path"],out,a.source)
    copy_lfs(src,"godot/tools/gentek_reciprocal.exe",out,a.source)
    shutil.copytree(candidate,out/"qualification/candidate")
    write(out/"qualification/application-inputs.json", verify_application_inputs(src, out, c, a.source))
    n=out/"native-comparison"
    n.mkdir()
    shutil.copytree(science/"original-portable",n/"historical")
    for role in ("control","candidate"):
        row=old["binaries"][role]
        need(digest(n/"historical"/row["file"])==row["sha256"]==old["builds"][role]["binary_sha256"],"historical binary differs")
        b=science/"build"/role/"recovery-admission-007.exe"
        need(digest(b)==r["builds"][role]["binary_sha256"],"scientific executable differs")
        shutil.copyfile(b,n/(role+"-recovery.exe"))
    for name in ("report.json","summary.json","execution-inputs.json","original-bundle-manifest.json"):
        shutil.copyfile(science/name,n/name)
    write(n/"source-labels.json",{"control":r["control"],"candidate":a.source})
    for name in (ENGINE+".exe",ENGINE+"_console.exe"):
        shutil.copyfile(Path(a.engine)/name,out/name)
    for name in ("LICENSE.txt","COPYRIGHT.txt"):
        shutil.copyfile(Path(a.notices)/name,out/("Godot-"+name))
    for p in Path(a.vc).iterdir():
        need(p.is_file(),"unexpected runtime member")
        shutil.copyfile(p,out/p.name)
    write(out/"source-built-candidate-provenance.json",{"source_commit":a.source,"source_tree":c["source_tree"],"sha256":c["native_sha256"],"original_material_candidate":"qualification/candidate/material-audition-candidate.json","original_material_candidate_sha256":digest(candidate/"material-audition-candidate.json")})
    shutil.copyfile(Path(__file__).with_name("megaflora_007_owner.ps1"),out/"owner.ps1")
    graphical_apparatus = Path(__file__).with_name("megaflora_008_app.gd")
    graphical_target = "godot/tests/test_living_landscapes_008_app.gd"
    shutil.copyfile(graphical_apparatus, out/graphical_target)
    witness_target = "godot/tests/megaflora_008_witnesses.gd"
    shutil.copyfile(Path(__file__).with_name("megaflora_008_witnesses.gd"), out/witness_target)
    for name,mode in (("Open Workbench","Open"),("Verify Package","Verify"),("Run Scientific Recovery","Science"),("Compare Native","Compare")):
        (out/(name+".cmd")).write_bytes(('@echo off\r\nsetlocal\r\ncd /d "%~dp0"\r\npowershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0owner.ps1" -Mode '+mode+' -ExpectedSource '+a.source+'\r\nset "result=%errorlevel%"\r\npause\r\nexit /b %result%\r\n').encode("ascii"))
    (out/"READ-ME.md").write_text("# CyberSand Living Landscapes 008 — Draft/HOLD\n\nExtract the entire ZIP. Run Verify Package.cmd, then Open Workbench.cmd. All authored gallery sources are retained (23 original + eight additions). Consult the delivery record for this exact archive's independent graphical qualification. Private copies and a persistent sibling profile hold edits/saves; the delivered payload stays unchanged. Authored-start reopening is not exact live-state continuation.\n\nRun Scientific Recovery.cmd for both prospective protocols, one and four workers, control and candidate. Compare Native.cmd runs the unchanged historical scale executable on a non-refusal benchmark. Results are raw observations, not automatic admission passes. The original tick-8192 global-rest failure remains FAIL. Source-matched MSVC successor science passed independent review before packaging; the earlier Windows CRLF recipe-serialization preflight failure remains retained historical evidence. The previous Windows graphical deadline failure also remains historical evidence. This is an evaluation package, not a production runtime. No compiler, Python or Git is needed for ordinary Workbench or bundled native experiments. The launcher applies its script execution option to its own PowerShell process only and does not change Windows policy.\n",encoding="utf-8")
    write(out/MANIFEST,{"mission":MISSION,"schema":2,"source_commit":a.source,"source_tree":c["source_tree"],"native_sha256":c["native_sha256"],"godot_version":"4.7-stable","disposition":"Draft/HOLD","owner_acceptance":"HOLD","physical_owner_acceptance":False,"runtime_publication_eligible":False,"historical_global_rest":"FAIL; prospectively superseded only","windows_science_attempt":"PASS at frozen candidate; prior exact-CRLF preflight failure retained","windows_science_apparatus":science_apparatus,"packaging_apparatus":a.apparatus_source,"graphical_apparatus":{"path":graphical_target,"sha256":digest(out/graphical_target),"witness_helper_path":witness_target,"witness_helper_sha256":digest(out/witness_target),"source_commit":a.apparatus_source,"post_reopen_ticks":128,"post_reopen_watchdog_seconds":120},"rapier_dependency":rapier,"windows_graphical_deadline":"FAIL at prior source; current fresh-extraction consumer pending","execution_status":"FRESH_EXTRACTION_PENDING","authored_starts_expected":31,"files_sha256":inventory(out)})
    verify(out,a.source)
    archive=Path(a.archive)
    archive.parent.mkdir(parents=True,exist_ok=True)
    with zipfile.ZipFile(archive,"x",compression=zipfile.ZIP_DEFLATED,compresslevel=6) as z:
        for p in sorted(out.rglob("*")):
            if p.is_file():
                z.write(p,p.relative_to(out).as_posix())
    identity={"archive_sha256":digest(archive),"archive_bytes":archive.stat().st_size,"source_commit":a.source,"manifest_sha256":digest(out/MANIFEST)}
    write(archive.with_suffix(".identity.json"),identity)
    verify(out,a.source)
    print(json.dumps(identity))

def extract(a):
    archive, out=Path(a.archive),Path(a.output)
    need(digest(archive)==a.sha,"archive hash mismatch")
    with zipfile.ZipFile(archive) as z:
        names=[i.filename for i in z.infolist()]
        for i in z.infolist():
            safe(i.filename)
            need(not i.is_dir() and (i.external_attr>>16)&0o170000 != 0o120000,"nonregular ZIP member")
        need(len(set(n.casefold() for n in names))==len(names),"duplicate archive member")
        m=json.loads(z.read(MANIFEST))
        need(m["source_commit"]==a.source and set(names)==set(m["files_sha256"])|{MANIFEST},"archive inventory/source mismatch")
        out.mkdir(parents=True,exist_ok=False)
        for name in names:
            p=out/name
            p.parent.mkdir(parents=True,exist_ok=True)
            with z.open(name) as f,p.open("xb") as o: shutil.copyfileobj(f,o)
    verify(out,a.source)
    need(digest(archive)==a.sha,"archive changed")

if __name__=="__main__":
    p=argparse.ArgumentParser()
    s=p.add_subparsers(dest="mode",required=True)
    b=s.add_parser("build")
    for k in ("checkout","candidate","science","engine","notices","vc","output","archive","source","apparatus-source"): b.add_argument("--"+k,required=True)
    b.add_argument("--science-apparatus-source", default="")
    d=s.add_parser("dependencies")
    for k in ("checkout","source"): d.add_argument("--"+k, required=True)
    e=s.add_parser("extract")
    for k in ("archive","output","source","sha"): e.add_argument("--"+k,required=True)
    v=s.add_parser("verify")
    for k in ("output","source"): v.add_argument("--"+k,required=True)
    a=p.parse_args()
    if a.mode=="build": build(a)
    elif a.mode=="dependencies": print(json.dumps(rapier_dependency(Path(a.checkout), a.source)))
    elif a.mode=="extract": extract(a)
    else: verify(Path(a.output),a.source)
