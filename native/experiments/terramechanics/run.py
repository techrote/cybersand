#!/usr/bin/env python3
"""Build native terrain specimens and a self-contained viewer of their cell grids."""
from __future__ import annotations
import argparse
import base64
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import platform
import shlex
import struct
import subprocess
import sys
import time
import zlib

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
CORE = ["world", "material_rules", "scheduler_geometry", "settled_world_discovery"]
FLAGS = ["-std=c++20", "-O2", "-g0", "-pthread", "-Wall", "-Wextra", "-Wconversion", "-pedantic"]
TESTS = ["test_pressure", "test_shear", "test_materials", "test_lab", "test_track_contact_adapter"]


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            h.update(block)
    return h.hexdigest()


def text_hash(text: str) -> str:
    return hashlib.sha256(text.encode()).hexdigest()


def write_json(path: Path, value) -> None:
    path.write_text(json.dumps(value, indent=2, sort_keys=True) + "\n", encoding="utf-8")


def sources() -> dict:
    files = []
    for directory in [ROOT / "native/include", ROOT / "native/src", HERE]:
        files.extend(p for p in directory.rglob("*")
                     if p.is_file() and p.suffix in {".hpp", ".h", ".cpp", ".inc", ".py"})
    return {p.relative_to(ROOT).as_posix(): sha256(p) for p in sorted(set(files))}


def git_info(*args) -> str:
    r = subprocess.run(["git", *args], cwd=ROOT, text=True, stdout=subprocess.PIPE,
                       stderr=subprocess.PIPE, check=False)
    return r.stdout.strip() if r.returncode == 0 else "unavailable"


def run(command: list[str], log: Path, timeout=900) -> dict:
    print("$ " + shlex.join(command), flush=True)
    start = time.monotonic()
    with log.open("w", encoding="utf-8") as stream:
        stream.write("$ " + shlex.join(command) + "\n")
        stream.flush()
        process = subprocess.run(command, cwd=ROOT, stdout=stream,
                                 stderr=subprocess.STDOUT, timeout=timeout, check=False)
    record = {"command": command, "returncode": process.returncode,
              "wall_seconds": time.monotonic() - start, "log": str(log)}
    text = log.read_text(encoding="utf-8", errors="replace")
    print(text[-16000 if process.returncode else -4000:], end="", flush=True)
    if process.returncode:
        raise RuntimeError(f"command failed ({process.returncode}); see {log}")
    return record


def png(path: Path, grid: bytes, width: int, height: int, palette: list) -> None:
    if len(grid) != width * height:
        raise ValueError(f"wrong native grid size for {path}")
    rgb = [bytes(colour) for colour in palette]
    rows = b"".join(b"\x00" + b"".join(rgb[x] for x in grid[y * width:(y + 1) * width])
                    for y in range(height))
    def chunk(kind: bytes, body: bytes) -> bytes:
        return struct.pack(">I", len(body)) + kind + body + struct.pack(
            ">I", zlib.crc32(kind + body) & 0xffffffff)
    path.write_bytes(b"\x89PNG\r\n\x1a\n" +
                     chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)) +
                     chunk(b"IDAT", zlib.compress(rows, 9)) + chunk(b"IEND", b""))


def rle(data: bytes) -> str:
    result = bytearray()
    position = 0
    while position < len(data):
        value, end = data[position], position + 1
        while end < len(data) and data[end] == value and end - position < 65535:
            end += 1
        count = end - position
        result.extend((value, count & 255, count >> 8))
        position = end
    return base64.b64encode(result).decode("ascii")


def viewer(output: Path, report: dict, evidence: dict) -> None:
    data = dict(report)
    data["evidence"] = {k: evidence[k] for k in
                        ["source_tree_sha256", "git_head", "binary_sha256", "created_utc"]}
    data["specimens"] = []
    for original in report["specimens"]:
        row = dict(original)
        directory = output / "specimens" / row["name"]
        for stage in ("before", "after"):
            raw = (directory / f"{stage}.mat8").read_bytes()
            png(directory / f"{stage}.png", raw, row["grid_width"], row["grid_height"], report["palette"])
            row[f"{stage}_rle"] = rle(raw)
        data["specimens"].append(row)
    payload = json.dumps(data, separators=(",", ":")).replace("<", r"\u003c")
    (output / "index.html").write_text(HTML.replace("__PAYLOAD__", payload), encoding="utf-8")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--build-dir", type=Path)
    parser.add_argument("--quick", action="store_true")
    parser.add_argument("--optimization", choices=["O0", "O2"], default="O2")
    parser.add_argument("--sanitize", action="store_true",
                        help="Linux ASan/UBSan build at O1; errors fail the gate.")
    parser.add_argument("--tests-only", action="store_true",
                        help="Run five suites without specimens, legacy full-scale probe or viewer.")
    parser.add_argument("--fleet-performance", action="store_true",
                        help="Also qualify terrain-only 1/2/4-machine scaling on both Mechanogenesis landscapes.")
    parser.add_argument("--long-ticks", type=int, default=10000)
    parser.add_argument("--case", help="One native specimen; suites and full-scale probe still run.")
    parser.add_argument("--compiler", default=os.environ.get("CXX", "g++"))
    args = parser.parse_args()
    if not 1 <= args.long_ticks <= 100000:
        parser.error("--long-ticks must be 1..100000")
    if args.sanitize and os.name == "nt":
        parser.error("--sanitize is the Linux qualification lane")
    if args.tests_only and args.case:
        parser.error("--case cannot be combined with --tests-only")
    output = args.output.resolve()
    if output.exists() and any(output.iterdir()):
        parser.error("--output must be empty; preserve old evidence and use --build-dir to reuse compiled objects")
    build = args.build_dir.resolve() if args.build_dir else output / "build"
    output.mkdir(parents=True, exist_ok=True)
    build.mkdir(parents=True, exist_ok=True)
    logs = output / "logs"
    logs.mkdir(exist_ok=True)
    compiler = [args.compiler] if Path(args.compiler).is_file() else shlex.split(args.compiler)
    records = []
    optimization = "O1" if args.sanitize else args.optimization
    flags = [f"-{optimization}" if flag == "-O2" else flag for flag in FLAGS]
    if args.sanitize:
        flags.extend(["-fno-omit-frame-pointer", "-fsanitize=address,undefined",
                      "-fno-sanitize-recover=all"])
    if os.name == "nt":
        flags = [flag for flag in flags if flag != "-pthread"]
    suffix = ".exe" if os.name == "nt" else ""
    before = sources()
    identity = text_hash(json.dumps(before, sort_keys=True, separators=(",", ":")))
    version = subprocess.run([*compiler, "--version"], text=True, check=True,
                             stdout=subprocess.PIPE, stderr=subprocess.STDOUT).stdout
    evidence = {
        "schema": "terramechanics-source-evidence-v1",
        "created_utc": datetime.now(timezone.utc).isoformat(),
        "git_head": git_info("rev-parse", "HEAD"), "git_branch": git_info("branch", "--show-current"),
        "git_status": git_info("status", "--short"), "source_tree_sha256": identity,
        "source_files": before, "compiler": version, "flags": flags, "optimization": optimization,
        "sanitizers": ["address", "undefined"] if args.sanitize else [],
        "tests_only": args.tests_only,
        "fleet_performance_requested": args.fleet_performance,
        "timing_classification": "diagnostic only" if args.sanitize or optimization == "O0" else "optimized cloud reference",
        "platform": platform.platform(), "python": sys.version,
        "quick": args.quick, "single_case": args.case, "status": "running",
    }
    write_json(output / "source_manifest.json", evidence)
    try:
        native = {name: value for name, value in before.items()
                  if name.startswith(("native/include/", "native/src/"))}
        key = text_hash(json.dumps(native, sort_keys=True) + version + repr(flags))
        stamp = build / "native_compile_identity.txt"
        fresh = stamp.exists() and stamp.read_text() == key
        objects = []
        for name in CORE:
            target = build / f"{name}.o"
            if not fresh or not target.exists():
                records.append(run([*compiler, *flags, "-I", str(ROOT / "native/include"),
                                    "-c", str(ROOT / f"native/src/{name}.cpp"), "-o", str(target)],
                                   logs / f"compile-{name}.log"))
            objects.append(str(target))
        stamp.write_text(key)
        includes = ["-I", str(ROOT / "native/include"), "-I", str(HERE)]
        lab = build / "lab.o"
        records.append(run([*compiler, *flags, *includes, "-c", str(HERE / "lab.cpp"),
                            "-o", str(lab)], logs / "compile-lab.log"))
        binaries = {}
        programs = list(TESTS) if args.tests_only else [*TESTS, "experiment", "full_scale"]
        if args.fleet_performance:
            programs.append("fleet_performance")
        for name in programs:
            source = HERE / f"{name}.cpp"
            if not source.exists():
                raise RuntimeError(f"required qualification source missing: {source}")
            target = build / (name + suffix)
            shared = [*objects, str(lab)] if name in {"test_lab", "experiment", "full_scale", "fleet_performance"} else []
            records.append(run([*compiler, *flags, *includes, str(source), *shared, "-o", str(target)],
                               logs / f"link-{name}.log"))
            binaries[name] = {"path": str(target), "sha256": sha256(target)}
            if name in TESTS:
                records.append(run([str(target)], logs / f"{name}.log"))
        evidence["binaries"] = binaries
        evidence["binary_sha256"] = None if args.tests_only else binaries["experiment"]["sha256"]
        if args.fleet_performance:
            records.append(run([str(build / ("fleet_performance" + suffix)), "--output",
                                str(output / "fleet-performance.json")],
                               logs / "fleet-performance.log", timeout=900))
            evidence["fleet_performance"] = json.loads((output / "fleet-performance.json").read_text())
            if evidence["fleet_performance"].get("status") != "pass":
                raise RuntimeError("fleet terrain performance probe did not report status=pass")
        report = None
        if not args.tests_only:
            command = [str(build / ("experiment" + suffix)), "--output", str(output),
                       "--long-ticks", str(args.long_ticks)]
            if args.quick:
                command.append("--quick")
            if args.case:
                command.extend(["--case", args.case])
            records.append(run(command, logs / "experiment.log", timeout=1800))
            records.append(run([str(build / ("full_scale" + suffix)), "--output",
                                str(output / "full-scale.json")],
                               logs / "full-scale.log", timeout=900))
            evidence["full_scale"] = json.loads((output / "full-scale.json").read_text())
            if evidence["full_scale"].get("status") != "pass":
                raise RuntimeError("full-scale probe did not report status=pass")
            report = json.loads((output / "report.json").read_text())
        after = sources()
        if before != after:
            changed = sorted(n for n in set(before) | set(after) if before.get(n) != after.get(n))
            evidence["changed_during_run"] = changed
            raise RuntimeError("source changed during qualification: " + ", ".join(changed))
        if report is not None:
            for row in report["specimens"]:
                if not all(row[k] for k in ("deterministic_replay", "exact_checkpoint_continuation",
                                            "material_payload_temperature_conserved")) or row["lost_cells"]:
                    raise RuntimeError("failed specimen invariant: " + row["name"])
            viewer_report = dict(report)
            viewer_report["full_scale"] = evidence["full_scale"]
            viewer(output, viewer_report, evidence)
        specimen_count = 0 if report is None else len(report["specimens"])
        evidence.update(status="pass", specimen_count=specimen_count, commands=records)
        write_json(output / "source_manifest.json", evidence)
        artifacts = {}
        for path in sorted(output.rglob("*")):
            if not path.is_file() or path == output / "artifact_sha256.json" or build in path.parents:
                continue
            artifacts[path.relative_to(output).as_posix()] = {"sha256": sha256(path), "bytes": path.stat().st_size}
        write_json(output / "artifact_sha256.json", artifacts)
        if args.tests_only:
            print("PASS: five native suites (tests-only; no specimen/report/viewer claim)")
        else:
            print(f"PASS: {specimen_count} native specimens plus full-scale probe; viewer {output / 'index.html'}")
        return 0
    except Exception as error:
        evidence.update(status="fail", error=str(error), commands=records)
        write_json(output / "source_manifest.json", evidence)
        print(f"TERRAMECHANICS QUALIFICATION FAILED: {error}", file=sys.stderr)
        return 1

HTML = r"""<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>CyberSand · Terramechanics Laboratory</title>
<style>
:root{color-scheme:dark;--bg:#0c1017;--panel:#151c26;--ink:#e7eef6;--muted:#9eafc3;--accent:#5ae0b0;--line:#2d3a4b}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--ink);font:16px/1.5 system-ui,sans-serif}
main{max-width:1440px;margin:auto;padding:32px}header{display:flex;justify-content:space-between;gap:24px;align-items:flex-start}
h1{margin:0;font-size:clamp(26px,4vw,40px);letter-spacing:-.04em}h2{font-size:18px;margin:0 0 12px}
p{margin:8px 0 20px;color:var(--muted)}.eyebrow{font:700 12px/1.3 system-ui;letter-spacing:.15em;color:var(--accent);margin-bottom:8px}
.badge{border:1px solid var(--line);padding:7px 12px;border-radius:100px;font-size:12px;white-space:nowrap}
.controls{display:flex;gap:16px;align-items:end;flex-wrap:wrap;margin:18px 0}label{display:block;font-size:12px;color:var(--muted)}
select,button{font:inherit;background:var(--panel);color:var(--ink);border:1px solid var(--line);border-radius:8px;padding:11px 12px}
select{min-width:290px}button{cursor:pointer}button:hover{border-color:var(--accent)}
.layout{display:grid;grid-template-columns:minmax(0,1fr) 320px;gap:20px}
.panel{background:var(--panel);border:1px solid var(--line);border-radius:14px;padding:18px;overflow:hidden}
.canvas-wrap{background:#080b12;border-radius:8px;overflow:hidden}
canvas{display:block;width:100%;height:auto;image-rendering:pixelated}
.canvas-labels{display:flex;justify-content:space-between;color:var(--muted);font-size:12px;margin:8px 0}
input[type=range]{width:100%;accent-color:var(--accent)}
.metrics{display:grid;grid-template-columns:1fr 1fr;gap:10px}.metric{background:var(--bg);border:1px solid var(--line);border-radius:8px;padding:12px}
.metric strong{display:block;font-size:24px;line-height:1.2}.metric span{display:block;color:var(--muted);font-size:11px;margin-top:7px}
.details{margin-top:18px;font-size:12px}.details div{display:flex;justify-content:space-between;gap:12px;padding:6px 0;border-bottom:1px solid var(--line)}
.status{color:var(--accent)}.note{font-size:12px;margin:14px 0 0}.table-wrap{overflow:auto;margin-top:20px}
table{width:100%;border-collapse:collapse;font-size:12px}th,td{text-align:right;padding:10px;border-bottom:1px solid var(--line);white-space:nowrap}
th:first-child,td:first-child{text-align:left}th{color:var(--muted);font-weight:500}tbody tr{cursor:pointer}tbody tr:hover{background:#202c3b}
summary{cursor:pointer}details{margin-top:20px}.provenance{font:11px/1.6 ui-monospace,monospace;word-break:break-all;white-space:pre-wrap;margin-top:18px}
@media(max-width:950px){.layout{grid-template-columns:1fr}.side{display:grid;grid-template-columns:1fr 1fr;gap:18px}.details{margin-top:0}}
@media(max-width:600px){main{padding:18px}header{display:block}.badge{display:inline-block;margin-top:12px}.side{display:block}select{min-width:0;width:100%}.controls>div{width:100%}}
</style></head><body><main>
<header><div><div class="eyebrow">CYBERSAND / TERRAMECHANICS-LAB-001</div>
<h1>Terrain remembers.</h1><p>Native cellular ruts, displaced berms, compaction and local recovery under neutral moving loads.</p></div>
<div class="badge">Research · Draft/HOLD · Cloud evidence</div></header>
<div class="controls"><div><label for="specimen">SPECIMEN</label><select id="specimen"></select></div>
<button id="previous">← Previous</button><button id="next">Next →</button>
<button id="before">All before</button><button id="after">All after</button></div>
<div class="layout"><section class="panel"><h2 id="title"></h2><p id="subtitle" class="note"></p>
<div class="canvas-labels"><span>BEFORE</span><span>AFTER</span></div><div class="canvas-wrap"><canvas id="terrain" width="1024" height="704"></canvas></div>
<label for="split">BEFORE / AFTER SPLIT</label><input id="split" type="range" min="0" max="100" value="35">
<p class="note">Every displayed pixel is a stored native material ID. Colours come from CyberSand's material table.
The split compares the same coordinates; it does not interpolate or paint a track effect.</p></section>
<aside class="panel side"><div><h2>Measured response</h2><div class="metrics" id="metrics"></div></div><div>
<div class="details" id="details"></div><p class="note">Runtime measures only contact and local recovery calls.
Construction, census, hashing, checkpoint validation and rendering are excluded.</p></div></aside></div>
<section class="panel table-wrap"><h2>Campaign comparison</h2><table><thead><tr>
<th>Specimen</th><th>Width</th><th>Calls</th><th>Rut</th><th>Berm</th><th>Moves</th><th>p95 µs</th><th>Max examined</th><th>Loss</th>
</tr></thead><tbody id="rows"></tbody></table></section>
<details class="panel"><summary>Scope, material aliases and source evidence</summary>
<p class="note">Coefficients are authored dimensionless gameplay proxies. Rock uses GraniteBlock; gravel uses granular Stone;
mud uses Paste; snow uses PackedSnow; clay uses RawClay. Wet sediment is Sand beside native Water.
Vegetation is existing Plant over Sand. Ordinary material kernels are not advanced in this contact-isolation campaign.</p>
<p class="note">Each scenario checks exact material counts, the multiset of material/state/temperature tuples, and native Water quantity.
It compares deterministic replay and continuation after saving/restoring the native World plus the terrain history.
Large-world rows use actual 8192 × 1024 logical bounds and an explicitly prepared local region, not a full resident world.
Results establish cloud behaviour only; vehicle feel, physical soil calibration and owner Windows acceptance remain outside this evidence.</p>
<div class="provenance" id="provenance"></div></details>
</main><script id="data" type="application/json">__PAYLOAD__</script>
<script>
"use strict";
const D=JSON.parse(document.getElementById("data").textContent), rows=D.specimens;
const select=document.getElementById("specimen"), canvas=document.getElementById("terrain"), ctx=canvas.getContext("2d");
const slider=document.getElementById("split"); let images=null;
function title(s){return s.replaceAll("-"," ").replace(/\b\w/g,x=>x.toUpperCase())}
function number(v,n=0){return Number(v).toLocaleString("en-GB",{maximumFractionDigits:n})}
function unpack(encoded,length){const raw=atob(encoded),out=new Uint8Array(length);let p=0;
for(let i=0;i<raw.length;i+=3){const count=raw.charCodeAt(i+1)+(raw.charCodeAt(i+2)<<8);out.fill(raw.charCodeAt(i),p,p+count);p+=count}
if(p!==length)throw Error("Native grid length mismatch");return out}
function raster(s,key){const values=unpack(s[key],s.grid_width*s.grid_height),c=document.createElement("canvas");
c.width=s.grid_width;c.height=s.grid_height;const x=c.getContext("2d"),im=x.createImageData(c.width,c.height);
values.forEach((id,i)=>{im.data.set([...(D.palette[id]||[255,0,255]),255],i*4)});x.putImageData(im,0,0);return c}
function draw(){if(!images)return;ctx.imageSmoothingEnabled=false;const cut=Math.round(canvas.width*Number(slider.value)/100);
ctx.drawImage(images[0],0,0,canvas.width,canvas.height);ctx.save();ctx.beginPath();ctx.rect(cut,0,canvas.width-cut,canvas.height);ctx.clip();
ctx.drawImage(images[1],0,0,canvas.width,canvas.height);ctx.restore();
if(cut>0&&cut<canvas.width){ctx.strokeStyle="#5ae0b0";ctx.lineWidth=3;ctx.beginPath();ctx.moveTo(cut,0);ctx.lineTo(cut,canvas.height);ctx.stroke()}}
function show(i){select.value=String(i);const s=rows[i];images=[raster(s,"before_rle"),raster(s,"after_rle")];
document.getElementById("title").textContent=title(s.name);document.getElementById("subtitle").textContent=
title(s.soil)+" · footprint "+s.width+" cells · load "+number(s.normal_load)+" · slip "+(s.slip_q8/256).toFixed(1)+
" cells/tick · "+s.passes+" pass"+(s.passes===1?"":"es")+(s.precompacted?" · already compacted":"");
const m=[["Deepest rut",s.max_geometric_rut_cells,"cells"],["Highest berm",s.max_geometric_berm_cells,"cells"],
["Matter moved",s.moves,"relocations"],["Peak compaction",s.peak_contact_compaction_q8/256,"/ 255"],
["Operation p95",s.runtime_us_p95,"µs"],["Changed cells",s.changed_cells,"stored material IDs"]];
document.getElementById("metrics").replaceChildren(...m.map(([label,v,unit])=>{const c=document.createElement("div");c.className="metric";
const strong=document.createElement("strong");strong.textContent=number(v,1);const span=document.createElement("span");span.textContent=label+" · "+unit;c.append(strong,span);return c}));
const fields=[["Logical world",number(s.world_width)+" × "+number(s.world_height)],["Prepared region",number(s.prepared_cells)+" cells"],
["History",s.history_columns+" columns"],["Maximum examination",number(s.max_examined_per_call)+" cells/call"],
["Limited calls",number(s.work_limited_calls)],["Material lost",number(s.lost_cells)],["Replay",s.deterministic_replay?"Exact":"FAILED"],
["Checkpoint continuation",s.exact_checkpoint_continuation?"Exact":"FAILED"],["Payload accounting",s.material_payload_temperature_conserved?"Conserved":"FAILED"]];
document.getElementById("details").replaceChildren(...fields.map(([label,value])=>{const d=document.createElement("div"),a=document.createElement("span"),b=document.createElement("span");
a.textContent=label;b.textContent=value;if(["Exact","Conserved"].includes(value))b.className="status";d.append(a,b);return d}));draw()}
rows.forEach((s,i)=>{const option=document.createElement("option");option.value=String(i);option.textContent=title(s.name);select.append(option);
const tr=document.createElement("tr");[title(s.name),s.width,s.calls,s.max_geometric_rut_cells,s.max_geometric_berm_cells,s.moves,number(s.runtime_us_p95,1),s.max_examined_per_call,s.lost_cells].forEach(v=>{const td=document.createElement("td");td.textContent=String(v);tr.append(td)});tr.onclick=()=>{show(i);canvas.scrollIntoView({behavior:"smooth",block:"center"})};document.getElementById("rows").append(tr)});
select.onchange=()=>show(Number(select.value));slider.oninput=draw;
document.getElementById("before").onclick=()=>{slider.value="100";draw()};document.getElementById("after").onclick=()=>{slider.value="0";draw()};
document.getElementById("previous").onclick=()=>show((Number(select.value)+rows.length-1)%rows.length);
document.getElementById("next").onclick=()=>show((Number(select.value)+1)%rows.length);
document.getElementById("provenance").textContent="Source tree SHA256: "+D.evidence.source_tree_sha256+
"\nGit head: "+D.evidence.git_head+"\nExecutable SHA256: "+D.evidence.binary_sha256+
"\nCampaign: "+rows.length+" specimens · "+(D.quick?"quick duration":"standard duration")+(D.case_filter?" · filter "+D.case_filter:"")+"\nCreated UTC: "+D.evidence.created_utc;
show(Math.max(0,rows.findIndex(s=>s.name==="sand-route-20")));
</script></body></html>
"""

if __name__ == "__main__":
    raise SystemExit(main())
