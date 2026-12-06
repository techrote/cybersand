#!/usr/bin/env python3
"""Build and independently exercise an exact-source Draft/HOLD M5 evaluator."""
from __future__ import annotations
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import zipfile
import struct
import tempfile

import build_and_run as campaign
from stress_evidence import stage_references as stage_stress_references
ROOT=campaign.ROOT
sys.path.insert(0,str(ROOT/'tools'))
sys.path.insert(0,str(ROOT/'tools/rapier_synthesis'))
import package_explore001_candidate as desktop
import package_artifact_review as retained_artifact
from package_wave_flow_candidate import omit_regenerated_imports
# Load the retained helper by path: this file deliberately has the same
# descriptive filename and must not accidentally import itself.
import importlib.util
_spec=importlib.util.spec_from_file_location('m5_retained_package',ROOT/'tools/rapier_synthesis/package_windows.py')
retained=importlib.util.module_from_spec(_spec);_spec.loader.exec_module(retained)
inventory=retained.inventory;clean_generated_products=retained.clean_generated_products;checked=retained.checked
AUDIT='docs/audits/objectshard-m5-destruction-renaissance-002'
RECOVERY_AUDIT='docs/audits/objectshard-m5-renaissance-recovery-003'
DEFINITIVE_AUDIT='docs/audits/objectshard-definitive-completion-004'
SCENE='res://object_shard_m5_destruction.tscn'


def verify_scientific_evidence(identity, qualification, reports):
    """Bind retained failures to this executable without relabelling acceptance."""
    require=campaign.require
    expected={
        'original-motion':('cybersand.m5.original-motion-campaign.v1',60),
        'original-native':('cybersand.m5.original-native-campaign.v1',65),
    }
    require(set(reports)==set(expected),'Both original comparative reports are required')
    for name,(schema,population) in expected.items():
        report=reports[name]
        require(report.get('schema')==schema and report.get('execution_complete') is True and
            report.get('evidence_reduction')=='PASS' and report.get('platform')=='windows' and
            report.get('source')==identity['commit'] and report.get('tree')==identity['tree'] and
            report.get('native_runtime_sha256')==qualification['native_runtime_sha256'] and
            report.get('rapier_runtime_sha256')==qualification['rapier_runtime_sha256'] and
            report.get('partial_original_ids')==population,
            'Incomplete, stale or different-runtime scientific evidence: '+name)
        require(report.get('accepted') is False and report.get('owner_physical_acceptance') is False and
            report.get('original_405_fully_matched')=='NOT_RUN' and
            report.get('representation_equivalence')=='INCONCLUSIVE' and
            report.get('disposition')=='EXPERIMENTAL_DRAFT_HOLD',
            'Scientific evidence changed the retained admission boundaries: '+name)
    require(reports['original-native'].get('actual_trajectories')==130 and
        reports['original-native'].get('actual_native_intervals')==15600 and
        reports['original-native'].get('material_custody')=='PASS',
        'Original native population or material custody incomplete')
    # Physical FAIL is intentionally retained. Successful packaging certifies
    # executable identity and evidence completeness, never physical equivalence.
    return {name:{key:report.get(key) for key in (
        'physical_execution_disposition','occupancy_qualification','material_custody',
        'partial_original_ids','physical_failures','physical_predicate_failures',
        'original_405_fully_matched','representation_equivalence')}
        for name,report in reports.items()}


def verify_compact_rest_evidence(identity, qualification, report):
    """Keep the recovered census separate from the earlier 60/65 comparisons."""
    campaign.require(report.get('schema')=='cybersand.m5.original-compact-rest-campaign.v1' and
        report.get('execution_complete') is True and report.get('evidence_reduction')=='PASS' and
        report.get('platform')=='windows' and report.get('source')==identity['commit'] and
        report.get('tree')==identity['tree'] and
        report.get('native_runtime_sha256')==qualification['native_runtime_sha256'] and
        report.get('rapier_runtime_sha256')==qualification['rapier_runtime_sha256'] and
        report.get('admission_count')==65 and report.get('paired_case_count')==15,
        'Incomplete, stale or different-runtime recovered compact-rest evidence')
    campaign.require(report.get('accepted') is False and report.get('owner_physical_acceptance') is False and
        report.get('original405_matched_executions')==0 and report.get('original_405_fully_matched')=='NOT_RUN' and
        report.get('representation_equivalence')=='INCONCLUSIVE_NO_TOLERANCE' and
        report.get('disposition')=='EXPERIMENTAL_DRAFT_HOLD' and
        report.get('physical_execution_disposition')=='COMPLETED',
        'Recovered rest evidence changed the original matching or acceptance boundary')
    return {key:report.get(key) for key in ('physical_execution_disposition','admission_count',
        'paired_case_count','admission_dispositions','refusal_reasons','actual_engine_assertions',
        'original405_matched_executions','original_405_fully_matched','representation_equivalence',
        'admission_contract')}


def verify_current_compact_rest_contract(report):
    """Current assembly cannot relabel a different census as this source's v2."""
    from original_compact_rest_inputs import inputs
    campaign.require(report.get('admission_contract') == inputs()['admission_contract'],
        'Recovered compact-rest admission contract differs from the exact package source')


def exercise_extracted_recovery(root, console_name, evidence, manifest):
    """Execute recutting from the fresh extraction, with independent readers."""
    from reduce_compact_step_budget import reduce_report as budget, adverse as budget_adverse
    from reduce_compact_ui_cancel import reduce_report as cancel, adverse as cancel_adverse
    from reduce_compact_ui_pump import reduce_report as pump, adverse as pump_adverse
    from reduce_recut_retirement_reuse import reduce_report as reuse, adverse as reuse_adverse
    from reduce_graphical_lifecycle import reduce_report as lifecycle, adverse as lifecycle_adverse
    from reduce_navigation_retirement import reduce_report as navigation, adverse as navigation_adverse, read_report as read_navigation
    from reduce_original_cover_followup import reduce_report as cover, adverse as cover_adverse, read_log as read_cover
    population = (
        ('compact_step_budget','M5_COMPACT_STEP_BUDGET_RESULT',budget,budget_adverse),
        ('compact_ui_cancel','M5_RENAISSANCE_COMPACT_UI_CANCEL_RESULT',cancel,cancel_adverse),
        ('compact_ui_pump','M5_RENAISSANCE_COMPACT_UI_PUMP_RESULT',pump,pump_adverse),
        ('recut_retirement_reuse','M5_RECUT_RETIREMENT_REUSE_RESULT',reuse,reuse_adverse),
        ('graphical_lifecycle','M5_RENAISSANCE_GRAPHICAL_LIFECYCLE_RESULT',lifecycle,lifecycle_adverse),
        ('navigation_retirement','M5_RENAISSANCE_NAVIGATION_RETIREMENT_RESULT',navigation,navigation_adverse),
        ('original_cover_followup','M5_ORIGINAL_COVER_FOLLOWUP_RESULT',cover,cover_adverse),
    )
    prefix=[str(root/console_name),'--headless','--audio-driver','Dummy','--path',str(root/'godot')]
    rows=[]
    for name,marker,reader,adverse in population:
        label='extracted-'+name
        logfile=evidence/(label+'.log')
        # Every preceding package cleanup removes .godot. Rebuild the real
        # extension/class/import registry before this cold extracted process.
        # An exit-zero script with unresolved native classes is still refused.
        imported=checked(prefix+['--editor','--import','--quit'],
                         evidence/(label+'-import.log'),timeout=600)
        process=checked(prefix+['--script','res://tests/test_object_shard_m5_'+name+'.gd',
            '--','--rapier-production-owned'],logfile,marker+' ',timeout=1200)
        terminal=(read_navigation(logfile) if name=='navigation_retirement' else
                  read_cover(logfile) if name=='original_cover_followup' else
                  campaign.terminal(logfile.read_text(encoding='utf-8',errors='replace'),marker))
        reduction=reader(terminal)
        reduction['adverse_controls']=adverse(terminal)
        campaign.require(reduction.get('ok') is True,'Independent extracted recovery reader failed: '+name)
        campaign.write(evidence/(label+'.independent.json'),reduction)
        rows.append({'test':name,'import_process':imported,'process':process,'independent_reduction':reduction,
                     'raw_sha256':campaign.digest(logfile)})
        clean_generated_products(root,manifest['files_sha256'])
    return rows


def review_windows_display(root,gui_name,evidence,manifest):
    """Keep actual display/WM_CLOSE separate from the mandatory headless gate."""
    from package_window_close import run as default_owner, unsupported_renderer
    cwd=evidence/'unrelated-working-directory';cwd.mkdir()
    captures=evidence/'windows-captures'
    command=[os.environ.get('COMSPEC','cmd.exe'),'/d','/c',str(root/'Open Destruction Laboratory.cmd'),'-Smoke','-GraphicalSmoke']
    previous=os.environ.get('CYBERSAND_PRODUCTION_CAPTURE')
    os.environ['CYBERSAND_PRODUCTION_CAPTURE']=str(captures)
    try:
        graphic=campaign.qualify.execute('extracted-graphical-launch',command,evidence,600,
            'M5_RENAISSANCE_LAB_RESULT',cwd=cwd)
    finally:
        if previous is None:os.environ.pop('CYBERSAND_PRODUCTION_CAPTURE',None)
        else:os.environ['CYBERSAND_PRODUCTION_CAPTURE']=previous
    text=(evidence/'extracted-graphical-launch.log').read_text(encoding='utf-8', errors='replace')
    # The retained process wrapper parses only its registered legacy markers.
    # Bind this route to the actual M5 terminal record before checking paths.
    if graphic['status']=='pass':
        graphic['terminal_report']=campaign.terminal(text,'M5_RENAISSANCE_LAB_RESULT')
        campaign.write(evidence/'extracted-graphical-launch.process.json',graphic)
    qualified=graphic['status']=='pass' and retained_artifact.verify_launched_paths(graphic,root,gui_name)
    unavailable=(unsupported_renderer(text) and graphic.get('joined') and not graphic.get('timed_out')
        and 'M5_PACKAGE_ENGINE_START' in text and 'SCRIPT ERROR:' not in text)
    campaign.require(qualified or unavailable,'Extracted graphical route failed without an explicit unavailable-renderer diagnosis')
    pictures=[]
    if qualified:
        report=graphic['terminal_report']
        campaign.require(report.get('display')!='headless','Graphical package witness unexpectedly headless')
        observed=report.get('display_observation',{})
        campaign.require(observed.get('configured_target')==[1920,1080],'Evaluator target resolution changed')
        for item in report.get('captures',[]):
            path=Path(item['path']).resolve();campaign.require(path.parent==captures.resolve(),'Capture outside admitted directory')
            data=path.read_bytes();campaign.require(data[:8]==b'\x89PNG\r\n\x1a\n','Actual graphical capture is not PNG')
            size=struct.unpack('>II',data[16:24])
            campaign.require(list(size)==observed.get('rendered_viewport_pixels') and
                size==(item.get('width'),item.get('height')),'PNG, capture and actual rendered viewport dimensions disagree')
            window=observed.get('window_pixels',[])
            campaign.require(len(window)==2 and all(type(x) is int and x>0 for x in window) and
                size[0]<=window[0] and size[1]<=window[1],
                'Actual rendered viewport does not fit the observed client window')
            # The hosted Windows desktop may constrain the physical window.
            # Aspect-preserved content may also be smaller than that window.
            # Keep the real pixels and report both; never resize evidence
            # or count this as a 1920x1080 owner-hardware observation.
            campaign.require(1024<=size[0]<=1920 and 576<=size[1]<=1080,
                'Hosted graphical window is outside the reviewed display domain')
            pictures.append({'case':item['case'],'file':path.name,'bytes':len(data),'sha256':campaign.digest(path),
                'width':size[0],'height':size[1]})
        campaign.require(len(pictures)==4,'Missing actual Windows scene captures')
    clean_generated_products(root,manifest['files_sha256'])
    owner=default_owner(root,cwd,gui_name,SCENE,evidence,timeout=120,
        launcher='Open Destruction Laboratory.cmd',ready_marker='OBJECT_SHARD_M5_RENAISSANCE_READY',
        label='extracted-default-owner',required_ready={'experimental':True,'scene_key':'masonry-cascade','startup_failures':[],
            'recipe_schema':'cybersand.objectshard004.shared-acceleration-scene.v1','recipe_gravity':60})
    owner_text=(evidence/'extracted-default-owner.log').read_text(encoding='utf-8', errors='replace')
    owner_unavailable=(unsupported_renderer(owner_text) and owner.get('joined') and not owner.get('forced_cleanup')
        and not owner.get('error') and 'M5_PACKAGE_ENGINE_START' in owner_text and 'SCRIPT ERROR:' not in owner_text)
    campaign.require(owner.get('ok') or owner_unavailable,'Default extracted owner launcher failed its actual READY/WM_CLOSE route')
    contract=owner.get('ready_report',{}).get('motion_contract',{})
    campaign.require(owner_unavailable or (contract.get('accepted') is True and
        contract.get('contract')=='shared_uniform60' and contract.get('native_acceleration')==60),
        'Default extracted owner did not authenticate the shared60 production motion contract')
    clean_generated_products(root,manifest['files_sha256'])
    result={'graphical':{'qualified':qualified,'renderer_unavailable':unavailable,'process':graphic},
        'default_owner':{'qualified':owner.get('ok',False),'renderer_unavailable':owner_unavailable,'process':owner},
        'captures':pictures,
        'target_resolution_exercised':bool(pictures) and all((x['width'],x['height'])==(1920,1080) for x in pictures),
        'scope':'Actual hosted Compatibility window dimensions only; Windows 11 owner GPU and 1920x1080 acceptance remain pending'}
    campaign.write(evidence/'windows-display-review.json',result)
    return result


def launchers(output,source,console):
    retained_artifact.write_launchers(output,source,console,SCENE)
    old=output/'Start Physics Workshop.ps1'
    script=old.read_text(encoding='utf-8')
    replacements={
        'Open Physics Workshop.cmd':'Open Destruction Laboratory.cmd',
        'Start Physics Workshop.ps1':'Start Destruction Laboratory.ps1',
        'godot/rapier_synthesis.tscn':'godot/object_shard_m5_destruction.tscn',
        'godot/scripts/rapier_synthesis_workshop.gd':'godot/scripts/object_shard_m5_destruction_lab.gd',
        '--rapier-synthesis-smoke':'--m5-renaissance-smoke',
        'RAPIER_PACKAGE_':'M5_PACKAGE_',
        'Physics workshop':'Destruction laboratory',
    }
    for a,b in replacements.items():script=script.replace(a,b)
    # Only ordinary interactive launch opens the authored gallery. Retain the
    # original four-scene smoke command and its assertion population exactly.
    interactive="--rendering-method gl_compatibility --resolution 1920x1080 '"+SCENE+"'\n"
    campaign.require(script.count(interactive)==1,'Retained interactive launcher entry changed')
    script=script.replace(interactive,interactive.rstrip('\n')+' -- --m5-gallery --objectshard004-shared-acceleration\n',1)
    # The retained console bootstrap failed before Godot at the 299-character
    # extraction path in campaign 47420484032. Refuse the bounded unsupported
    # launch domain explicitly instead of reporting an opaque native error.
    anchor="try {\n    $manifestPath"
    campaign.require(anchor in script,'Retained launcher integrity entry changed')
    guard=("try {\n    $launchPath = Join-Path $root '"+console+"'\n"
        "    if ($launchPath.Length -gt 240) { throw 'Extract this package to a shorter folder, such as C:\\CyberSand-M5; the supported engine path is at most 240 characters' }\n"
        "    $manifestPath")
    script=script.replace(anchor,guard,1)
    old.unlink()
    (output/'Start Destruction Laboratory.ps1').write_text(script,encoding='utf-8',newline='\r\n')
    old=output/'Open Physics Workshop.cmd'
    command=old.read_text(encoding='utf-8').replace('Start Physics Workshop.ps1','Start Destruction Laboratory.ps1')
    old.unlink()
    (output/'Open Destruction Laboratory.cmd').write_text(command,encoding='utf-8',newline='\r\n')


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--godot-archive',type=Path,required=True)
    p.add_argument('--qualification',type=Path,required=True)
    p.add_argument('--native-manifest',type=Path,required=True)
    p.add_argument('--dependencies',type=Path,required=True)
    p.add_argument('--comparison',type=Path,required=True)
    p.add_argument('--original-motion',type=Path,required=True)
    p.add_argument('--original-native',type=Path,required=True)
    p.add_argument('--original-compact-rest',type=Path,required=True)
    p.add_argument('--output',type=Path,required=True)
    p.add_argument('--zip',type=Path,required=True)
    args=p.parse_args()
    require=campaign.require;sha=campaign.digest
    require(os.name=='nt','The actual Windows evaluator must be assembled and exercised on Windows')
    identity=campaign.source();source=identity['commit']
    q=json.loads(args.qualification.read_text(encoding='utf-8'))
    require(q.get('schema')=='cybersand.m5.synthesis-engine-campaign.v1' and q.get('ok') is True and
        q.get('platform')=='windows' and q.get('source')==source and q.get('tree')==identity['tree'],
        'Passing exact-source complete Windows Renaissance campaign required')
    comparison=json.loads(args.comparison.read_text(encoding='utf-8'))
    require(comparison.get('schema')=='cybersand.m5.renaissance-matched-performance.v1' and
        comparison.get('ok') is True and comparison.get('errors')==[] and
        comparison.get('platform')=='windows' and comparison.get('source')==source and
        comparison.get('tree')==identity['tree'] and
        comparison.get('baseline_contract')=='recovery003-r5-v1' and
        comparison.get('baseline_source')=='26dc800174644d561a82a6406b2afe6d83bfba8b' and
        comparison.get('executed_processes')==comparison.get('expected_processes')==168,
        'Complete exact-source Windows comparative execution required; performance acceptance remains separate')
    scientific_paths={'original-motion':args.original_motion,'original-native':args.original_native}
    scientific_reports={name:json.loads(path.read_text(encoding='utf-8'))
        for name,path in scientific_paths.items()}
    scientific=verify_scientific_evidence(identity,q,scientific_reports)
    scientific_paths['original-compact-rest']=args.original_compact_rest
    scientific_reports['original-compact-rest']=json.loads(args.original_compact_rest.read_text(encoding='utf-8'))
    verify_current_compact_rest_contract(scientific_reports['original-compact-rest'])
    scientific['original-compact-rest']=verify_compact_rest_evidence(identity,q,scientific_reports['original-compact-rest'])
    for name,path in scientific_paths.items():
        require(scientific_reports[name].get('qualification_sha256')==sha(args.qualification) and
            scientific_reports[name].get('independent_reduction_sha256')==
                sha(path.parent/('independent-'+name+'.json')),
            'Scientific qualification or independent reduction bytes differ: '+name)
    native=campaign.native_runtime.verify(ROOT,args.native_manifest.resolve(),'windows')
    require(native['runtime_sha256']==q['native_runtime_sha256'],'Delivered native bytes differ from actual qualification')
    supplement=json.loads((args.native_manifest.parent/'m5-source-inputs.json').read_text())
    require(supplement==identity,'Compiled source input inventory differs from evaluator source')
    runtime=json.loads((args.qualification.parent/'runtime-identity.json').read_text())
    godot,engine=campaign.qualify.prepare_engine(args.godot_archive.resolve());console=Path(godot).resolve()
    require(sha(console)==runtime['engine']['console_sha256'],'Packaged console engine differs from qualified engine')
    gui=console.with_name(console.name.replace('_console.exe','.exe'))
    require(gui.is_file(),'Official Windows GUI executable missing')
    require(sha(gui)==runtime['engine']['runtime_sha256'],'Packaged GUI engine differs from qualified engine')
    rapier_path=ROOT/'godot/addons/godot-rapier2d/runtime-provenance.windows.json'
    rapier=json.loads(rapier_path.read_text())
    require(sha(ROOT/rapier['artifact'])==q['rapier_runtime_sha256']==rapier['sha256'],
        'Selected backend differs from qualified bytes')
    output=args.output.resolve();archive=args.zip.resolve()
    require(not output.exists() and not archive.exists(),'Preserve earlier package evidence: output paths must be new')
    output.mkdir(parents=True);archive.parent.mkdir(parents=True,exist_ok=True)
    names=['godot','examples/worldgen',AUDIT,RECOVERY_AUDIT,'third_party/godot-runtime.lock.json',
        'third_party/native-toolchain.lock.json','third_party/rapier-bvh-build.lock.json',
        'third_party/patches/rapier-0.35.1-cooperative-bvh-join.patch','THIRD_PARTY_NOTICES.md','LICENSE_STATUS.md']
    desktop.stage_project_archive(desktop.committed_archive(names,root=ROOT),Path(native['library']).parent,output,root=ROOT)
    omitted=omit_regenerated_imports(output)
    target=output/'godot'/native['runtime_path']
    require(sha(target)==native['runtime_sha256'],'Staged source-matched native DLL differs')
    old=output/'godot/addons/cybersand_native/runtime-provenance.json'
    if old.exists():old.rename(old.with_name('runtime-provenance.reference.json'))
    for binary in (console,gui):shutil.copy2(binary,output/binary.name)
    for name in ('LICENSE.txt','COPYRIGHT.txt'):
        shutil.copy2(args.dependencies/'notices'/name,output/('Godot-'+name))
    vc_sha=desktop.stage_vc_runtime(args.dependencies/'vc',output)
    for name,path in [('hosted-qualification.json',args.qualification),('native-candidate.json',args.native_manifest),
        ('native-build-custody.json',args.native_manifest.parent/'build-custody.json'),
        ('native-source-inputs.json',args.native_manifest.parent/'m5-source-inputs.json'),
        ('matched-performance.json',args.comparison),
        ('matched-performance-inputs.json',args.comparison.parent/'inputs.json')]:shutil.copy2(path,output/name)
    referenced_stress_evidence=stage_stress_references(q,args.qualification,output)
    for name,path in scientific_paths.items():
        shutil.copy2(path,output/(name+'-campaign.json'))
        shutil.copy2(path.parent/('independent-'+name+'.json'),output/('independent-'+name+'.json'))
    campaign.write(output/'scientific-status.json',{
        'source':source,'tree':identity['tree'],'disposition':'EXPERIMENTAL_DRAFT_HOLD',
        'owner_physical_acceptance':False,'original_comparisons':scientific,
        'catalogue_slots':132,'catalogue_schema':1,'cumulative_198_slot_schema5_integration':'NOT_RUN',
        'scope':'Exact executable custody; retained physical failures remain failures'})
    guide=campaign.git('show',source+':'+DEFINITIVE_AUDIT+'/owner-guide.md')
    (output/'READ-ME.md').write_text(guide+'\n\nExact evaluator source: `'+source+'`; tree `'+identity['tree']+'`.\n',encoding='utf-8')
    launchers(output,source,console.name)
    baseline=inventory(output)
    smoke=archive.parent/(archive.stem+'-package-evidence');smoke.mkdir(parents=True,exist_ok=False)
    prefix=[str(output/console.name),'--headless','--audio-driver','Dummy','--path',str(output/'godot')]
    rows=[checked(prefix+['--editor','--quit'],smoke/'staged-import.log',timeout=600),
        checked(prefix+['--script','res://tests/test_object_shard_m5_synthesis.gd','--','--rapier-production-owned'],
            smoke/'staged-authoritative-transfer.log','M5_SYNTHESIS_RESULT ',timeout=600),
        checked(prefix+[SCENE,'--','--m5-renaissance-smoke','--rapier-production-owned'],smoke/'staged-laboratory.log','M5_RENAISSANCE_LAB_RESULT ',timeout=600)]
    generated=clean_generated_products(output,baseline)
    manifest={'schema':retained_artifact.SCHEMA,'m5_schema':'cybersand.m5.renaissance-windows-evaluator.v1',
        'source_commit':source,'source_tree':identity['tree'],'scene':SCENE,'disposition':'Draft/HOLD',
        'default_gallery_scene':'masonry-cascade','gallery_scene_count':10,
        'assessment_scene_schema':'cybersand.objectshard004.shared-acceleration-scene.v1',
        'assessment_native_motion_contract':'shared_uniform60','assessment_gravity_cells_s2':60,
        'owner_physical_acceptance':False,'production_admission':False,
        'maximum_engine_launch_path_characters':240,
        'engine':engine,'native_runtime_sha256':native['runtime_sha256'],'rapier_runtime_sha256':rapier['sha256'],
        'vc_runtime_sha256':vc_sha,'qualification_sha256':sha(args.qualification),
        'referenced_stress_evidence':referenced_stress_evidence,
        'matched_performance_sha256':sha(args.comparison),'packaged_smoke':rows,
        'scientific_evidence_sha256':{name:sha(path) for name,path in scientific_paths.items()},
        'scientific_status':scientific,
        'native_historical_provenance':'godot/addons/cybersand_native/runtime-provenance.reference.json',
        'native_candidate_manifest':'native-candidate.json','omitted_regenerated_imports':omitted,
        'generated_smoke_products':generated,'files_sha256':inventory(output)}
    retained_artifact.write_manifest(output,manifest)
    # Final archive review follows below; source identity is not inferred from
    # a staging-directory execution alone.
    with zipfile.ZipFile(archive,'w',zipfile.ZIP_DEFLATED,compresslevel=6) as z:
        for path in sorted(output.rglob('*')):
            if path.is_file():z.write(path,Path(output.name)/path.relative_to(output))
    # A source-named evidence folder nested inside another source-named folder
    # exceeded the Windows console bootstrap's path domain. The independently
    # extracted archive keeps its original package name under a short fresh
    # runner temporary directory; receipts remain in the durable evidence path.
    extracted=Path(tempfile.mkdtemp(prefix='m5-extracted-',dir=os.environ.get('RUNNER_TEMP')))
    with zipfile.ZipFile(archive) as z:
        require(z.testzip() is None,'Produced ZIP failed CRC verification');z.extractall(extracted)
    review=extracted/output.name
    require(len(str(review/console.name))<=240,'Independent extracted engine path exceeds supported launch domain')
    campaign.write(smoke/'extracted-layout.json',{'archive':archive.name,'fresh_root':str(review),
        'engine_path_characters':len(str(review/console.name)),'maximum_engine_path_characters':240})
    require(inventory(review)==manifest['files_sha256'],'Independent extracted payload inventory differs')
    command=[os.environ.get('COMSPEC','cmd.exe'),'/d','/c',str(review/'Open Destruction Laboratory.cmd'),'-Smoke']
    extracted_row=checked(command,smoke/'extracted-owner-launcher.log','M5_RENAISSANCE_LAB_RESULT ',timeout=600)
    require(retained_artifact.verify_launched_paths(extracted_row,review,gui.name),
        'Extracted launcher did not identify its own actual engine/project')
    clean_generated_products(review,manifest['files_sha256'])
    extracted_recovery=exercise_extracted_recovery(review,console.name,smoke,manifest)
    display=review_windows_display(review,gui.name,smoke,manifest)
    # Reproduce the observed unsupported path domain without duplicating the
    # package, then restore the same verified extraction for the integrity test.
    # Put the engine just outside the admitted 240-character domain while
    # keeping the shorter CMD/PowerShell paths below Windows' legacy limit.
    # A much longer fixture could fail to open the launcher before its guard.
    long_component_length=244-len(str(review/console.name))-1
    require(12<=long_component_length<=200,'Cannot construct the bounded long-path refusal specimen')
    long_parent=extracted/('long-launch-'+('x'*(long_component_length-12)));long_parent.mkdir()
    long_review=long_parent/review.name
    require(240<len(str(long_review/console.name))<250 and
        len(str(long_review/'Start Destruction Laboratory.ps1'))<260,
        'Long-path refusal specimen does not isolate the admitted engine path boundary')
    review.rename(long_review)
    long_command=[os.environ.get('COMSPEC','cmd.exe'),'/d','/c',str(long_review/'Open Destruction Laboratory.cmd'),'-Smoke']
    path_result=subprocess.run(long_command,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=60)
    (smoke/'long-path-refusal.log').write_bytes(path_result.stdout)
    require(path_result.returncode!=0 and b'M5_PACKAGE_REFUSED' in path_result.stdout and
        b'shorter folder' in path_result.stdout and b'M5_PACKAGE_ENGINE_START' not in path_result.stdout,
        'Delivered launcher did not explicitly refuse the unsupported long launch path')
    long_review.rename(review);long_parent.rmdir()
    # This damaged extraction is external to the immutable produced archive.
    dll=review/'godot'/native['runtime_path'];dll.rename(dll.with_suffix('.dll.removed'))
    result=subprocess.run(command,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=60)
    (smoke/'missing-native-refusal.log').write_bytes(result.stdout)
    require(result.returncode!=0 and b'M5_PACKAGE_REFUSED' in result.stdout and b'M5_PACKAGE_ENGINE_START' not in result.stdout,
        'Delivered launcher failed the missing-native integrity refusal')
    require(campaign.source()==identity,'Source changed during evaluator construction')
    report={'schema':'cybersand.m5.renaissance-package-review.v1','ok':True,'source':source,'tree':identity['tree'],
        'archive':archive.name,'archive_sha256':sha(archive),'archive_bytes':archive.stat().st_size,
        'manifest_sha256':sha(output/retained_artifact.MANIFEST),'extracted_owner_launcher':extracted_row,
        'extracted_recovery_programmes':extracted_recovery,
        'windows_display_review':display,
        'long_engine_path_refused_before_engine':True,
        'missing_native_refused_before_engine':True,'physical_owner_acceptance':False,'disposition':'EXPERIMENTAL_DRAFT_HOLD'}
    campaign.write(smoke/'package-review.json',report)
    print('M5_RENAISSANCE_PACKAGE '+json.dumps(report,sort_keys=True),flush=True)


if __name__=='__main__':main()
