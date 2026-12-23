#!/usr/bin/env python3
"""Assemble a source-exact Draft/HOLD Windows evaluator from qualified candidates."""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import zipfile
import qualify_application as application
import run_candidate_adversarial as admission
import native_runtime
import runtime_publication
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tools/rapier_synthesis'))
import package_windows as retained
import package_artifact_review as artifact
import qualify


def owner_guide(source):
    return f'''# CyberSand production physics evaluator

**Draft/HOLD — physical owner acceptance remains outstanding.**

Extract the entire archive into a new folder. Double-click **Open Physics Workshop.cmd**, **Open Ordinary Workbench.cmd** or **Open Collision Bench.cmd**. Use **Open Compatibility Workbench.cmd** to compare the retained compatibility route with the same source, engine and libraries. All entry points verify every delivered file before importing and opening the packaged project. No installed Godot or source checkout is needed. The intended owner machine is Windows 11, Ryzen 5 5600X, TITAN RTX, at 1920×1080. Hosted execution does not establish acceptance on that machine.

Source commit: `{source}`. `physics-package.json` records the exact source tree, engine, selected corrected Rapier backend, native candidate, qualification receipt and file hashes. The package uses Godot 4.7, addon 0.35.2 and Rapier2D 0.35.1. A valid existing publication manifest is retained at its ordinary path when it describes the delivered bytes. Older declarations are labelled reference files; the original candidate manifests describe the delivered libraries. No historical declaration is relabelled.

## Ordinary Workbench

Open Ordinary Workbench. Paint and erase ordinary native matter, pause, step and resume. Add available physical actors and exercise their controls. Check that native progression, collisions, rendering and input remain responsive. This entry point selects the production owned session. Workbench launchers use the Vulkan renderer with material lighting; **Open Cumulative Workbench (plain renderer).cmd** opens the same build without it, where that launcher is included. If the PC has no Vulkan driver the Workbench says so and shows the plain picture. The separate Compatibility Workbench launcher selects the retained route explicitly; it does not change the accepted repository default. Structures remain disabled by default. Record visible glitches, stalled simulation, unexpected body motion or shutdown delays with the scene and actions that reproduce them. Close one route before opening the other when comparing performance.

## Physics workshop

The specimen selector offers bodies with sand, terrain removal, coherent fragments, an articulated mechanism, a vehicle proxy, a breakup proxy and **Body in Water**. The proxies are representative fixtures; they do not certify downstream PixelBoats, PixelTanks, PixelFlyers or ObjectShard applications.

Try populations 1, 3, 6, 12, 32, 64, 128 and 256. The native-worker selector controls the native World pool. The selected Rapier backend chooses its solver workers automatically; this selector does not change that pool. Compare active, settled and sleeping bodies. Use **Pause**, **Single step**, **Launch bodies**, **Sleep/Wake** and **Replace World**. Single step should advance one semantic physics turn. Repeat replacement and check that the old generation retires without lost controls or accumulating activity.

For terrain removal, press **Remove support** and watch only the unsupported body fall. For breakup, press **Release joints** and check that released bodies preserve motion and continue colliding. Inspect pinned links for stretching, unstable corrections or broken attachment. Watch fast bodies and thin terrain for missed collisions; known thin-wall and moving-target CCD limitations remain in the qualification ledger.

**Query current bodies** checks immediate spatial visibility without advancing physical time. **Capture frontier** reports whether the completed host state is currently capturable. Refusal with a pending native response or incomplete turn is intentional; it must preserve the pending work. Telemetry separates semantic step rate and latency percentiles from frame presentation. It is diagnostic evidence from this run, not a universal body limit.

Enable **Live diagnostics** for optional contact reports and phase timings. The display refreshes at most four times per second; the saved report retains the most recent 360 step/frame samples. Native ticks/s counts actual completed native turns per elapsed wall second. Graphical FPS is reported separately. Observation timing includes the work of flattening and copying completed state.

**Body in Water** starts a rotating body partly immersed in a closed basin. Observe displacement, contact and continued motion. The display and saved report retain the exact Water quantity, accumulated native contact reports, displaced cells and unresolved cells. Unresolved displacement stays visible. This specimen demonstrates the current native interaction route; it does not assert floating equilibrium, complete material continuity or reciprocal energy conservation. A refused native response stops the scene and records its frontier instead of silently advancing.

## Shared vehicle mechanics

From Physics Workshop, open **Vehicle mechanics**. Select the native Water propulsor, virtual tracked vehicle, distributed flight forces, finite rotary mechanism, native Sand boom or destructible Wood glider. Use **W/S** for drive, **A/D** for steering, **Shift** to brake or brace, **P** to pause, **N** for one step and **R** for a fresh World. Sliders provide the same controls. The white cross marks the centre of mass, the green point marks the propulsor, and cyan arrows show delivered forces or contact impulses. Forces applied away from the centre of mass should also produce rotation.

The Water specimen uses actual native Water sampling and displacement with pressure lift in zero gravity. The propulsor stops delivering thrust when its application point leaves Water. This is a bounded environmental interaction, not a complete floating-vessel admission. Virtual tracks exchange forces with their authored external terrain contract; the display does not assert reciprocal terrain momentum or a complete excavator cargo model. The distributed-flight specimen isolates the established aerodynamic force law.

The **Destructible Wood glider** joins that force law to actual native coherent material. It receives one launch impulse and then advances under gravity and distributed aerodynamics. W applies flaps, S applies the airbrake, and A/D controls pitch. **Erode glider wing** removes four actual Wood cells through an explicit native edit; **Sever glider tail** cuts the connecting cells and admits a continuing tail fragment. These actions pause the specimen: resume or single-step to watch both bodies continue and land. Surviving material changes the aerodynamic regions, collider geometry, mass, centre of mass and inertia. The edits are not Acid chemistry. Complete PixelFlyers support/linkage, weather integration and application migration remain separate obligations. Mechanical-only capture is refused for this native material specimen.

Try **Pause + capture**, then **Reconstruct** on an admitted mechanical specimen. The new generation should preserve the supported motion, geometry, mass and actuator state and continue when stepped. The native Water specimen refuses mechanical-only reconstruction because its material World requires a separate ownership handoff. Refusal is a visible boundary, not a saved complete World. The **Native Sand boom** uses a single fixed passive pin and bounded drive against actual native Sand. W lowers it, S reverses it and Shift brakes. Contact, displacement and unresolved relocation counts are shown separately. Mechanical-only capture is also refused for this material-bearing specimen. **Timing** enables optional diagnostics. Native workers are independently selectable at 1, 2, 4 and 6; changing them replaces the specimen through its ordinary lifecycle.

## Destructible matter and native segments

From Physics Workshop, open **Destructible matter + segments**. This route uses the actual native coherent-material owner and the same production mechanical authority. Follow the scene's actions to create material, admit detached bodies, corrode or separate them, observe continued motion and supported chemistry, and reabsorb settled matter. Native material identity and inventory remain authoritative as the shape, mass, centre of mass and inertia change. Geometry acknowledgement precedes further mechanical participation.

**New world** applies the preset, spawn population and native worker selections. Spawn population counts the initial bodies; the live body count can change after separation. Chemistry presets have a fixed specimen, so their population selector is disabled. Segment selection applies to subsequent intervals.

Compare the supported body populations and segment counts. One completed interval consumes one native semantic tick of 1/60 second, divided into the selected number of mechanical solver segments. A segment is not another native chemistry tick or another graphical frame. The display keeps these counts separate. An interval with no consumed time and no committed native effects can be cancelled. Material changes made before the first solver segment still require an explicit partial disposition and may require a fresh World. No control promises rollback of committed material or physical time. Structures in the ordinary Workbench remain disabled by default.

## Collision bench

Open **Collision bench** from the workshop. Compare a fast circle and box against a one-pixel static wall, then compare a crossing moving target with a true near miss. Each **Single step** executes exactly one physical turn of 1/60 second. **Slow replay** displays five unchanged turns per wall second and stops after eight. Reset for another attempt. The faint shapes show the initial positions; lines connect completed positions and do not depict internal solver substeps.

The result distinguishes changes in displacement from changes in velocity. A static-target CCD stop can limit displacement before the next contact solve changes velocity. The thin-wall observation also reports maximum measured penetration against its unchanged 0.25-pixel bound. An orange limitation remains a failed physical predicate even when the bench itself is functioning correctly. **Save observation** writes the bounded completed trajectory, actual engine/rendering identity and your note into the ordinary reports folder. These specimens make numerical boundaries visible; they do not establish universal CCD or physical owner acceptance.

## Mechanical reconstruction bench

Open **Reconstruction bench**. Select free body, limited pin, motor pin or spring. Try an offset impulse and observe both translation and rotation. Pause, capture the completed state, then reconstruct it. Supported logical identities, geometry, motion, mass properties, sleep and constraint configuration should continue in a fresh generation. Move or step after capture and verify that the old capture is refused while the current assembly remains usable. Fresh assembly starts the chosen specimen again.

Use **Split body** on the free-body specimen to prepare two fragments with explicit mass and momentum accounting. On a pinned specimen, try **Pin to spring**, then **Release joints**, and check the changed constraint response. Each structural replacement prepares a separate candidate and verifies that the old completed state still matches before activation. A refused operation must leave the current assembly usable.

This bench reconstructs supported mechanical semantics. It does not serialize opaque solver caches, arbitrary joints, or a complete native material World. The ordinary save schema is unchanged. Material conservation checks and offset-response checks do not establish exact reciprocal momentum or energy conservation.

## Sustained evaluation and reports

Let each workshop specimen reach at least 180 steps, perform its required action, add useful notes, then use **Record PASS** or **Record FAIL**. FAIL is available immediately; PASS also requires the specimen's objective conditions. **Open reports** opens the saved observations. Retain any failure record, its action sequence, population, workers and latency observations. Check repeated sleep/wake, replacement, returning to the launcher with F2, reopening the workshop and normal window-close shutdown.

Hosted qualification, extracted-archive checks and deliberate integrity-refusal controls are retained alongside the package. Visual feel, owner GPU behavior and sustained physical-machine acceptance remain the owner's decision. No result button promotes or merges this Draft/HOLD candidate.
'''


def write_launchers(output, source, console, profile='production-physics'):
    ordinary = ('@echo off\nsetlocal\n'
        'powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Start Physics Workshop.ps1" -Workbench %*\n'
        'set "production_exit=%errorlevel%"\n'
        'if not "%production_exit%"=="0" if /i not "%~1"=="-Smoke" pause\n'
        'exit /b %production_exit%\n')
    (output/'Open Ordinary Workbench.cmd').write_text(ordinary, encoding='utf-8', newline='\r\n')
    (output/'Open Compatibility Workbench.cmd').write_text(
        ordinary.replace('-Workbench %*', '-Workbench -Compatibility %*'), encoding='utf-8', newline='\r\n')
    (output/'Open Collision Bench.cmd').write_text(
        ordinary.replace('-Workbench %*', '-CollisionBench %*'), encoding='utf-8', newline='\r\n')
    if profile == 'cumulative-mechanical':
        (output/'Open CyberSand Cumulative Workbench.cmd').write_text(
            ordinary.replace('-Workbench %*', '-Workbench -CumulativeMechanical %*'),
            encoding='utf-8', newline='\r\n')
    if profile == 'cumulative-mechanical':
        shutil.copy2(output/'Open CyberSand Cumulative Workbench.cmd', output/'Open Cumulative Workbench.cmd')
        (output/'Open Cumulative Workbench (plain renderer).cmd').write_text(
            ordinary.replace('-Workbench %*', '-Workbench -CumulativeMechanical -PlainRenderer %*'),
            encoding='utf-8', newline='\r\n')
    artifact.write_launchers(output, source, console, 'res://rapier_synthesis.tscn')
    path = output/'Start Physics Workshop.ps1'
    script = path.read_text()
    script = script.replace('param([switch]$Smoke, [switch]$GraphicalSmoke)',
                            'param([switch]$Smoke, [switch]$GraphicalSmoke, [switch]$Workbench, [switch]$Compatibility, [switch]$CollisionBench, [switch]$CumulativeMechanical, [switch]$PlainRenderer)')
    original = '    if ($Smoke) {\n'
    branch = '''    if ($CollisionBench) {
        if ($Smoke) {
            if ($GraphicalSmoke) {
                & $engine --audio-driver Dummy --path (Join-Path $root 'godot') --rendering-method gl_compatibility --resolution 1920x1080 --script res://tests/test_rapier_collision_bench.gd -- --rapier-production-owned
            } else {
                & $engine --headless --audio-driver Dummy --path (Join-Path $root 'godot') --script res://tests/test_rapier_collision_bench.gd -- --rapier-production-owned
            }
        } else {
            & $engine --audio-driver Dummy --path (Join-Path $root 'godot') --rendering-method gl_compatibility --resolution 1920x1080 'res://rapier_collision_bench.tscn' -- --rapier-production-owned
        }
    } elseif ($Workbench) {
        $ownerArguments = @()
        if (-not $Compatibility) { $ownerArguments = @('--rapier-production-owned') }
        # Lit Vulkan is the evaluator default. Without a Vulkan driver the Workbench says so on screen.
        $renderer = @('--rendering-method','forward_plus','--rendering-driver','vulkan')
        $lighting = @('--lighting')
        if ($PlainRenderer -or $env:CYBERSAND_EVALUATOR_RENDERER -eq 'plain') { $renderer = @('--rendering-method','gl_compatibility'); $lighting = @() }
        elseif (-not $Smoke) { $env:CYBERSAND_MATERIAL_PUBLICATION = 'blit' }
        if ($Smoke) {
            if ($CumulativeMechanical) {
                if ($GraphicalSmoke) {
                    & $engine --audio-driver Dummy --path (Join-Path $root 'godot') --rendering-method gl_compatibility --resolution 1920x1080 --script res://tests/test_cumulative_mechanical_workbench.gd -- @ownerArguments
                } else {
                    & $engine --headless --audio-driver Dummy --path (Join-Path $root 'godot') --script res://tests/test_cumulative_mechanical_workbench.gd -- @ownerArguments
                }
            } else {
                & $engine --headless --audio-driver Dummy --path (Join-Path $root 'godot') --script res://tests/test_rapier_production_workbench.gd -- @ownerArguments
            }
        } else {
            & $engine --audio-driver Dummy --path (Join-Path $root 'godot') @renderer --resolution 1920x1080 -- --workbench --preserve-window-geometry @lighting @ownerArguments
        }
    } elseif ($Smoke) {
'''
    admission.require(script.count(original)==1, 'Retained launcher structure changed')
    script = script.replace(original, branch)
    script = script.replace('-- --rapier-synthesis-smoke', '-- --rapier-synthesis-smoke --rapier-production-owned')
    script = script.replace("1920x1080 'res://rapier_synthesis.tscn'\n", "1920x1080 'res://rapier_synthesis.tscn' -- --rapier-production-owned\n")
    path.write_text(script, encoding='utf-8', newline='\r\n')


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--godot-archive', type=Path, required=True)
    p.add_argument('--native-input-custody', type=Path)
    p.add_argument('--qualification', type=Path, required=True)
    p.add_argument('--rapier-build', type=Path, required=True)
    p.add_argument('--native-build', type=Path, required=True)
    p.add_argument('--engine-notices', type=Path, required=True)
    p.add_argument('--vc-runtime', type=Path, required=True)
    p.add_argument('--output', type=Path, required=True)
    p.add_argument('--zip', type=Path, required=True)
    p.add_argument('--profile', choices=['production-physics', 'cumulative-mechanical'], default='production-physics')
    p.add_argument('--guide-edition', choices=['admission-001', 'admission-recovery-002'], default='admission-001',
                   help='Select the committed owner guide; the predecessor edition remains the default')
    a = p.parse_args()
    admission.require(a.guide_edition == 'admission-001' or a.profile == 'cumulative-mechanical',
                      'Recovery guide requires the cumulative Workbench profile')
    admission.require(os.name=='nt', 'Windows evaluator must be assembled and executed on Windows')
    q = admission.strict_json(a.qualification)
    source = admission.git(ROOT, 'rev-parse', 'HEAD')
    admission.require(q.get('schema')=='cybersand.rapier-production.application-qualification.v1' and q.get('ok') is True
        and q.get('complete') is True and q.get('complete_case_registry') is True and q.get('source')==source
        and q.get('host','').startswith('Windows'), 'Passing complete exact-source Windows application qualification required')
    current = application.source_custody()
    admission.require(current['sha256']==q['custody_after']['sha256'], 'Application or apparatus changed after qualification')
    console, engine = retained.prepare_godot(a.godot_archive.resolve())
    gui = console.with_name(console.name.replace('_console.exe','.exe'))
    admission.require(admission.digest(console)==q['engine']['sha256'], 'Packaged engine differs from qualified engine')
    backend = admission.verify_build(ROOT,a.rapier_build,q['runtime_admission']['backend_build_source'],console)
    native = native_runtime.verify(ROOT,a.native_build,'windows')
    admission.require(backend['manifest_sha256']==q['runtime_admission']['manifest_sha256']
        and native['manifest_sha256']==q['native_source']['manifest_sha256'], 'Package candidate differs from qualified candidate')
    output, archive = a.output.resolve(), a.zip.resolve()
    admission.require(not output.exists() and not archive.exists(), 'Package output must be new')
    output.mkdir(parents=True); archive.parent.mkdir(parents=True,exist_ok=True)
    retained.desktop.verify_vc_runtime(a.vc_runtime)
    names=['godot','native','examples/worldgen','tools/rapier_production','tools/rapier_synthesis',
        'tools/rapier_mechanical_consumers','tools/rapier_consumer_contracts','tools/cumulative_mechanical','tools/ci',
        'tools/build_native_extension.sh','tools/build_native_extension_windows.sh','tools/build_pinned_godot_cpp.sh',
        'tools/requirements-build.txt','tools/toolchains','docs/architecture/rapier-owned-physics-sessions.md',
        'docs/operations/rapier-production-convergence.md','docs/operations/mechanical-consumer-convergence.md',
        'docs/architecture/mechanical-consumers.md','docs/architecture/mechanical-consumer-adapters.md',
        'docs/architecture/workbench-mechanical-material.md',
        'third_party/godot-runtime.lock.json','third_party/native-toolchain.lock.json',
        'third_party/rapier-bvh-build.lock.json','third_party/patches','research/rapier-backend-repair-001',
        'THIRD_PARTY_NOTICES.md','LICENSE_STATUS.md']
    retained.desktop.stage_project_archive(retained.desktop.committed_archive(names,root=ROOT),None,output,root=ROOT)
    omitted=retained.omit_regenerated_imports(output)
    for build in [backend,native]:
        target=output/'godot'/build['runtime_path']; target.unlink(); shutil.copy2(build['library'],target)
        admission.require(admission.digest(target)==build['runtime_sha256'], 'Packaged runtime changed')
    provenance_layout = {}
    for kind, build, relative in [('native',native,'godot/addons/cybersand_native/runtime-provenance.json'),
                                 ('backend',backend,'godot/addons/godot-rapier2d/runtime-provenance.windows.json')]:
        historical = output/relative
        declaration = admission.strict_json(historical)
        matching = False
        if declaration.get('sha256') == build['runtime_sha256']:
            try:
                runtime_publication.verify_provenance(ROOT,declaration,'windows',kind)
                matching = True
            except ValueError:
                # Identical bytes alone do not repair invalid publication custody.
                pass
        if matching:
            provenance_layout[kind] = {'path':relative,'scope':'existing verified publication for delivered bytes'}
        else:
            reference = historical.with_name(historical.stem+'.reference.json')
            historical.rename(reference)
            provenance_layout[kind] = {'path':reference.relative_to(output).as_posix(),'scope':'historical reference only'}
    for binary in [console,gui]: shutil.copy2(binary,output/binary.name)
    for name in ['LICENSE.txt','COPYRIGHT.txt']:
        shutil.copy2(a.engine_notices/name,output/('Godot-'+name))
    vc=retained.desktop.stage_vc_runtime(a.vc_runtime,output)
    shutil.copy2(a.qualification,output/'hosted-qualification.json')
    shutil.copy2(a.rapier_build,output/'backend-build.json')
    shutil.copy2(a.native_build,output/'native-candidate.json')
    if a.native_input_custody:
        sys.path.insert(0, str(ROOT / 'tools/cumulative_runtime_preflight'))
        import custody
        custody.verify(ROOT, a.native_input_custody, a.native_build, 'windows')
        shutil.copy2(a.native_input_custody, output/'native-input-custody.json')
    guide = owner_guide(source)
    guide_identity = {'edition': 'production-physics'}
    if a.profile == 'cumulative-mechanical':
        guide_path = 'tools/cumulative_mechanical/' + (
            'owner_quickstart_recovery.md' if a.guide_edition == 'admission-recovery-002' else 'owner_guide.md')
        guide_raw = subprocess.check_output(['git', '-C', str(ROOT), 'show', source + ':' + guide_path], timeout=60)
        guide = guide_raw.decode('utf-8').replace('{{SOURCE}}', source).replace('{{ARCHIVE}}', archive.name)
        if a.native_input_custody:
            guide = guide.replace('Open Cumulative Workbench.cmd', 'Open CyberSand Cumulative Workbench.cmd')
        guide_identity = {'edition': a.guide_edition, 'source_path': guide_path,
                          'source_sha256': hashlib.sha256(guide_raw).hexdigest()}
        if a.guide_edition == 'admission-recovery-002':
            admission.require(archive.name == 'CyberSand-Cumulative-Production-Admission-Recovery-002-Windows-' + source + '.zip',
                              'Recovery owner guide requires its exact source-named archive')
            reference = subprocess.check_output(['git', '-C', str(ROOT), 'show',
                source + ':tools/cumulative_mechanical/owner_guide.md'], timeout=60).decode('utf-8')
            reference = reference.replace('CyberSand-Cumulative-Production-Admission-001-Windows-{{SOURCE}}.zip', archive.name)
            (output/'Cumulative-Mechanics-Reference.md').write_text(reference.replace('{{SOURCE}}', source), encoding='utf-8')
        (output/'Physics-Reference-Guide.md').write_text(owner_guide(source),encoding='utf-8')
    (output/'READ-ME.md').write_text(guide,encoding='utf-8')
    guide_identity['read_me_sha256'] = admission.digest(output/'READ-ME.md')
    write_launchers(output,source,console.name,a.profile)
    baseline = retained.inventory(output)
    smoke_dir = archive.parent/(archive.stem+'-smoke')
    smoke_dir.mkdir(parents=True, exist_ok=False)
    base = [str(output/console.name),'--headless','--audio-driver','Dummy','--path',str(output/'godot')]
    smoke = [retained.checked(base+['--editor','--quit'],smoke_dir/'import.log')]
    for label,script,marker,owned in application.CASES:
        if label not in {'owned-contract','production-evaluator','collision-evaluator','collision-entry','native-application-points','semantic','evaluator','workbench-owned',
                         'mechanical-workshop-navigation','mechanical-consumer-workshop','objectshard-workshop',
                         'mechanical-interval-lifecycle','objectshard-native-cancellation','objectshard-owned-continuity',
                         'cumulative-worker-lease','cumulative-material-continuity','cumulative-ordinary-workbench'}:
            continue
        command = base + application.application_cases.arguments(script, owned)
        smoke.append(retained.checked(command,smoke_dir/(label+'.log'),marker,timeout=600))
    generated = retained.clean_generated_products(output,baseline)
    manifest = {'schema':artifact.SCHEMA,'production_schema':'cybersand.rapier-production.windows-evaluator.v1',
        'source_commit':source,'source_tree':admission.git(ROOT,'rev-parse','HEAD^{tree}'),
        'disposition':'Draft/HOLD','owner_physical_acceptance':False,'scene':'res://rapier_synthesis.tscn',
        'delivery_profile':a.profile,
        'owner_guide':guide_identity,
        'primary_launcher':('Open CyberSand Cumulative Workbench.cmd' if a.native_input_custody else 'Open Cumulative Workbench.cmd') if a.profile=='cumulative-mechanical' else 'Open Physics Workshop.cmd',
        'primary_scene':'res://main.tscn' if a.profile=='cumulative-mechanical' else 'res://rapier_synthesis.tscn',
        'engine':engine,'runtime':{'rapier':backend,'native':native},'vc_runtime_sha256':vc,
        'runtime_provenance_layout':provenance_layout,
        'qualification_sha256':admission.digest(a.qualification),'packaged_smoke':smoke,
        'omitted_regenerated_imports_sha256':omitted,'removed_generated_smoke_products':generated,
        'files_sha256':retained.inventory(output)}
    artifact.write_manifest(output,manifest)
    launches = [('owner-launcher',artifact.launch_command(output),'RAPIER_SYNTHESIS_WORKSHOP_SMOKE'),
                ('ordinary-workbench-launcher',[os.environ.get('COMSPEC','cmd.exe'),'/d','/c',
                    str(output/'Open Ordinary Workbench.cmd'),'-Smoke'],'RAPIER_PRODUCTION_WORKBENCH_TEST'),
                ('compatibility-workbench-launcher',[os.environ.get('COMSPEC','cmd.exe'),'/d','/c',
                    str(output/'Open Compatibility Workbench.cmd'),'-Smoke'],'RAPIER_PRODUCTION_WORKBENCH_TEST'),
                ('collision-bench-launcher',[os.environ.get('COMSPEC','cmd.exe'),'/d','/c',
                    str(output/'Open Collision Bench.cmd'),'-Smoke'],'RAPIER_COLLISION_BENCH')]
    if a.profile == 'cumulative-mechanical':
        launches.append(('cumulative-workbench-launcher',[os.environ.get('COMSPEC','cmd.exe'),'/d','/c',
            str(output/'Open CyberSand Cumulative Workbench.cmd'),'-Smoke'],'CUMULATIVE_MECHANICAL_WORKBENCH'))
    launcher_rows = []
    for label,command,marker in launches:
        row = qualify.execute(label,command,smoke_dir,600,marker)
        if row['status']=='pass':
            row['terminal_report'] = qualify.terminal_report((smoke_dir/(label+'.log')).read_text(encoding='utf-8', errors='replace'),marker)
        admission.require(row['status']=='pass','Packaged owner entry point failed: '+label)
        if label in {'ordinary-workbench-launcher','compatibility-workbench-launcher'}:
            admission.require(row.get('terminal_report',{}).get('owned') is (label=='ordinary-workbench-launcher'),
                'Packaged Workbench selected the wrong ownership route: '+label)
        launcher_rows.append(row)
    manifest.update(owner_launcher_smoke=launcher_rows,
                    removed_launcher_products=retained.clean_generated_products(output,manifest['files_sha256']),
                    files_sha256=retained.inventory(output))
    artifact.write_manifest(output,manifest)
    with zipfile.ZipFile(archive,'w',compression=zipfile.ZIP_DEFLATED,compresslevel=6) as bundle:
        for path in sorted(output.rglob('*')):
            if path.is_file(): bundle.write(path,path.relative_to(output).as_posix())
    with zipfile.ZipFile(archive) as bundle:
        admission.require(bundle.testzip() is None,'Portable archive CRC failure')
        for relative,digest in manifest['files_sha256'].items():
            admission.require(hashlib.sha256(bundle.read(relative)).hexdigest()==digest,'Archive readback mismatch: '+relative)
        for relative in artifact.METADATA:
            admission.require(hashlib.sha256(bundle.read(relative)).hexdigest()==admission.digest(output/relative),'Metadata readback mismatch')
    review = artifact.review(archive,output,manifest,gui.name,smoke_dir,retained.clean_generated_products)
    receipt = {'schema':'cybersand.rapier-production.evaluator-delivery.v1','source':source,
        'tree':manifest['source_tree'],'zip':archive.name,'bytes':archive.stat().st_size,'sha256':admission.digest(archive),
        'manifest_sha256':admission.digest(output/artifact.MANIFEST),'ok':True,'disposition':'Draft/HOLD',
        'owner_physical_acceptance':False,'delivery_profile':a.profile,
        'primary_launcher':manifest['primary_launcher'],
        'fresh_artifact_review_sha256':admission.digest(smoke_dir/'fresh-artifact-review.json'),
        'graphical_smoke_qualified':review['graphical']['qualified'],
        'default_owner_launch_qualified':review['default_owner']['qualified'],'graphical_scope':review['graphical_scope']}
    archive.with_suffix('.json').write_text(json.dumps(receipt,indent=2)+'\n',encoding='utf-8')
    print(json.dumps(receipt))


if __name__=='__main__': main()
