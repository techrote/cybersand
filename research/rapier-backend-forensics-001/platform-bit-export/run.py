#!/usr/bin/env python3
"""Replay frozen contact controls with archived binaries and post-observation bits."""
from __future__ import annotations
import argparse
import ast
from datetime import datetime, timezone
import difflib
import hashlib
import json
import os
from pathlib import Path
import platform
import shutil
import stat
import struct
import subprocess
import sys
import time
import urllib.parse
import urllib.request
import zipfile

HERE = Path(__file__).resolve().parent
BASE = HERE.parent / 'addon-removal'
RECIPE = HERE.parent / 'addon-windows' / 'portability.json'
RECIPE_SHA = 'a97735db48226cf40e35db6cc69c35cc1abff5fbd882ca66cf778864c1d1e7bc'
BITS_MARKER = 'BACKEND_FORENSICS_ADDON_BITS '
PRINT = '\tprint("BACKEND_FORENSICS_ADDON_RESULT ", JSON.stringify(result))\n'
ADDITION = '\tprint("BACKEND_FORENSICS_ADDON_BITS ", JSON.stringify(forensic_bits_bundle(result)))\n'
EXCLUDED = {'godot', 'thread_environment', 'thread_name_counts'}
VARIANTS = ['stock', 'anchor-lifetime', 'anchor-and-placement', 'anchor-placement-refresh']
CASES = ['contact-anchor', 'contact-nonanchor']
WORDS = [0x443bd54a, 0x45008e91, 0x450ad569, 0x451a2555, 0x45297541, 0x4537bfd9, 0x456e8519, 0, 0x80000000]
ARCHIVES = {
    'Linux': {'run_id': 46558576195, 'artifact_id': 15444494276,
              'sha256': '5ae5d693d9f3edba2f326f87052c00b3e2a2d8a410b870fa58213cf5a6a40a0b',
              'bytes': 16099145, 'root': 'rapier-addon/output'},
    'Windows': {'run_id': 46568458334, 'artifact_id': 15450087005,
                'sha256': 'a54967d603ab6609a6b7a021f9ac1d33770f7604d8f5faf2efc1dd7e9a3c8fd2',
                'bytes': 15753231, 'root': 'output/campaign'},
}
LINUX_GODOT = {'url': 'https://github.com/godotengine/godot-builds/releases/download/4.7-stable/Godot_v4.7-stable_linux.x86_64.zip',
               'zip_sha256': '0b1a6c54c2c619c12e169fe9241edda4b81080b519451cec2984bf0d2c6cb73c',
               'console': 'Godot_v4.7-stable_linux.x86_64',
               'members': {'Godot_v4.7-stable_linux.x86_64': {'sha256': 'f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75'}}}

def sha(path):
    with Path(path).open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()

def save(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes((json.dumps(value, indent=2) + '\n').encode())

def load(path):
    return json.loads(path.read_text(encoding='utf-8'))

def canonical(value):
    return json.dumps(value, sort_keys=True, separators=(',', ':'), ensure_ascii=False)

def physics(value):
    return {k: v for k, v in value.items() if k not in EXCLUDED}

def numeric_fields(value, path='$'):
    if isinstance(value, float):
        yield path, value
    elif isinstance(value, dict):
        for key in sorted(value):
            if path != '$' or key not in EXCLUDED:
                yield from numeric_fields(value[key], path + '.' + key)
    elif isinstance(value, list):
        for i, item in enumerate(value):
            yield from numeric_fields(item, path + '[' + str(i) + ']')

class SafeRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        target = super().redirect_request(req, fp, code, msg, headers, newurl)
        if target and urllib.parse.urlparse(req.full_url).netloc != urllib.parse.urlparse(newurl).netloc:
            target.remove_header('Authorization')
        return target

def download(url, target, token=None):
    headers = {'User-Agent': 'rapier-backend-forensics-bit-export'}
    if token: headers['Authorization'] = 'Bearer ' + token
    request = urllib.request.Request(url, headers=headers)
    opener = urllib.request.build_opener(SafeRedirect())
    with opener.open(request, timeout=180) as response, target.open('wb') as output:
        shutil.copyfileobj(response, output)

def extract(archive, target):
    with zipfile.ZipFile(archive) as package:
        for member in package.infolist():
            path = Path(member.filename)
            assert not path.is_absolute() and '..' not in path.parts
            assert not stat.S_ISLNK(member.external_attr >> 16)
        package.extractall(target)

def function(source, name):
    node = next(n for n in ast.parse(source).body if isinstance(n, ast.FunctionDef) and n.name == name)
    return ast.get_source_segment(source, node)

def prepare(output, target):
    assert sha(RECIPE) == RECIPE_SHA, 'Frozen portability recipe changed'
    recipe = load(RECIPE)
    fixture = output / 'prepared-fixture'
    fixture.mkdir(parents=True, exist_ok=False)
    audit = {'recipe_sha256': sha(RECIPE), 'files': {}, 'target': target}
    patches = []
    for name in ['run.py', 'probe.gd', 'project.godot', 'backend.gdextension']:
        source = BASE / name
        assert sha(source) == recipe['base_sha256'][name], name
        original = source.read_text(encoding='utf-8')
        prepared = original
        if target == 'Windows':
            for before, after in recipe['replacements'].get(name, []):
                assert prepared.count(before) == 1
                prepared = prepared.replace(before, after)
        if name == 'probe.gd':
            helper = (HERE / 'numeric_bits.gd.inc').read_text(encoding='utf-8')
            assert prepared.count(PRINT) == 1 and 'forensic_bits_bundle' not in prepared
            prepared = prepared.replace(PRINT, PRINT + ADDITION) + helper
            assert prepared.removesuffix(helper).replace(ADDITION, '') == original
        if name == 'run.py':
            assert all(function(original, f) == function(prepared, f) for f in ['cases', 'product_oracle'])
        (fixture / name).write_bytes(prepared.encode())
        audit['files'][name] = {'before_sha256': sha(source), 'after_sha256': sha(fixture/name)}
        patches.extend(difflib.unified_diff(original.splitlines(True), prepared.splitlines(True), fromfile='a/'+name, tofile='b/'+name, n=3))
    (output / 'observation-only.patch').write_bytes(''.join(patches).encode())
    audit.update(patch_sha256=sha(output/'observation-only.patch'), unchanged_physics_functions=True,
                 unchanged_case_and_oracle_definitions=True, bit_print_after_original_json=True,
                 helper_sha256=sha(HERE/'numeric_bits.gd.inc'))
    save(output / 'preparation.json', audit)
    return recipe, fixture, audit

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--work-dir', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--artifact-archive', type=Path)
    parser.add_argument('--godot', type=Path)
    parser.add_argument('--prepare-only', action='store_true')
    parser.add_argument('--target', choices=['Linux', 'Windows'], default=platform.system())
    args = parser.parse_args()
    if args.target not in ARCHIVES: parser.error('Use a Linux x64 or Windows x64 executor')
    if not args.prepare_only and args.target != platform.system(): parser.error('Target must match execution host')
    args.work_dir, args.output = args.work_dir.resolve(), args.output.resolve()
    args.work_dir.mkdir(parents=True, exist_ok=True)
    args.output.mkdir(parents=True, exist_ok=True)
    recipe, fixture, preparation = prepare(args.output, args.target)
    if args.prepare_only:
        print(json.dumps({'prepared': True, 'physics_and_case_definitions_unchanged': True, 'target': args.target}))
        return 0
    archive_pin = ARCHIVES[args.target]
    archive = args.artifact_archive.resolve() if args.artifact_archive else args.work_dir / 'original-artifact.zip'
    if not args.artifact_archive:
        token = os.environ.get('GH_TOKEN') or os.environ.get('GITHUB_TOKEN')
        if not token: parser.error('GH_TOKEN or GITHUB_TOKEN required to acquire the original Actions artifact')
        download('https://api.github.com/repos/techrote/cybersand/actions/artifacts/' + str(archive_pin['artifact_id']) + '/zip', archive, token)
    assert sha(archive) == archive_pin['sha256'] and archive.stat().st_size == archive_pin['bytes'], 'Original artifact identity mismatch'
    extracted = args.work_dir / 'original-artifact'
    extract(archive, extracted)
    original_root = extracted / archive_pin['root']
    original_build = load(original_root / 'build-receipt.json')
    godot_pin = recipe['godot'] if args.target == 'Windows' else LINUX_GODOT
    if args.godot:
        godot = args.godot.resolve()
    else:
        godot_dir = args.work_dir / 'godot'
        godot_dir.mkdir(exist_ok=True)
        godot_archive = godot_dir / 'godot.zip'
        download(godot_pin['url'], godot_archive)
        assert sha(godot_archive) == godot_pin['zip_sha256']
        if 'zip_bytes' in godot_pin: assert godot_archive.stat().st_size == godot_pin['zip_bytes']
        with zipfile.ZipFile(godot_archive) as package:
            for name in godot_pin['members']:
                with package.open(name) as src, (godot_dir/name).open('wb') as dst: shutil.copyfileobj(src,dst)
        godot = godot_dir / godot_pin['console']
    for name, pin in godot_pin['members'].items():
        member = godot.parent/name
        assert sha(member) == pin['sha256'], 'Godot member identity mismatch'
        if 'bytes' in pin: assert member.stat().st_size == pin['bytes']
    if args.target == 'Linux': godot.chmod(0o755)
    assert sha(godot) == original_build['godot_sha256']
    repo = HERE.parents[2]
    report = {'schema': 'rapier-addon-post-observation-bit-replay/v1', 'started_utc': datetime.now(timezone.utc).isoformat(),
              'host': platform.platform(), 'target': args.target, 'python': sys.version,
              'source_commit': subprocess.check_output(['git','rev-parse','HEAD'],cwd=repo,text=True).strip(),
              'source_tree': subprocess.check_output(['git','rev-parse','HEAD^{tree}'],cwd=repo,text=True).strip(),
              'source_sha256': {p.name:sha(p) for p in HERE.iterdir() if p.is_file()},
              'original_artifact': archive_pin, 'original_build_receipt_sha256':sha(original_root/'build-receipt.json'),
              'godot':godot_pin, 'godot_executable_sha256':sha(godot), 'preparation':preparation,
              'excluded_original_fields':sorted(EXCLUDED), 'rows':[], 'errors':[], 'commands':[],
              'scope':'Post-observation bytes from unchanged isolated contact controls; exact archived binaries, no addon rebuild or production promotion.'}
    summary = args.output/'results.json'
    save(summary,report)
    for variant in VARIANTS:
        library = original_root / (('godot_rapier-' if args.target=='Windows' else 'libgodot_rapier-') + variant + ('.dll' if args.target=='Windows' else '.so'))
        assert sha(library) == original_build[variant]['library_sha256']
        old_path=original_root/variant/'campaign.json'
        assert sha(old_path) == original_build[variant]['observation_summary']['campaign_sha256']
        baseline={row['id']:row for row in load(old_path)['rows']}
        for case in CASES:
            output=args.output/'observations'/variant/case
            command=[sys.executable,str(fixture/'run.py'),'--godot',str(godot),'--library',str(library),'--output',str(output),'--label',variant+'-post-observation-bits','--library-origin','source-build','--workers','1,4','--repeat','1','--only',case]
            start=time.monotonic()
            child_environment=os.environ.copy()
            for secret_name in ['GH_TOKEN','GITHUB_TOKEN']:
                child_environment.pop(secret_name,None)
            done=subprocess.run(command,capture_output=True,timeout=150,check=False,env=child_environment)
            label=variant+'-'+case
            for kind in ['stdout','stderr']:
                (args.output/(label+'.'+kind)).write_bytes(getattr(done,kind))
            report['commands'].append({'command':command,'returncode':done.returncode,'wall_seconds':time.monotonic()-start,'stdout_sha256':sha(args.output/(label+'.stdout')),'stderr_sha256':sha(args.output/(label+'.stderr'))})
            if done.returncode != 0: report['errors'].append(label+'/driver-exit')
            campaign=load(output/'campaign.json')
            for row in campaign['rows']:
                key=variant+'/'+row['id']
                old=baseline[row['id']]
                errors=[]
                if not row['execution_ok']: errors.append('apparatus')
                if canonical(physics(row.get('result',{}))) != canonical(physics(old['result'])): errors.append('original-observation-changed')
                if row.get('topology_correct') != old['topology_correct']: errors.append('original-topology-changed')
                result=row.get('result',{})
                if result.get('godot',{}).get('hash')!='5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88':errors.append('Godot-version')
                if result.get('thread_environment')!=str(row['workers']):errors.append('requested-pool-environment')
                stream=(output/(row['id']+'.stdout')).read_text(encoding='utf-8')
                markers=[line[len(BITS_MARKER):] for line in stream.splitlines() if line.startswith(BITS_MARKER)]
                bits=json.loads(markers[0]) if len(markers)==1 else {}
                if not bits or bits.get('precision_double') is not False:errors.append('bits-or-standard-precision')
                fields=bits.get('fields',[])
                values=list(numeric_fields(result))
                if [v[0] for v in values] != [field['path'] for field in fields]:errors.append('numeric-field-paths')
                json_zero_sign_loss=[]
                for (path,value),field in zip(values,fields):
                    if struct.pack('<f',value).hex()!=field['f32_le_hex']:
                        captured32=struct.unpack('<f',bytes.fromhex(field['f32_le_hex']))[0]
                        if value==0 and captured32==0:json_zero_sign_loss.append(path)
                        else:errors.append('reported-f32/'+path)
                    widened=struct.unpack('<d',bytes.fromhex(field['f64_le_hex']))[0]
                    if struct.pack('<f',widened).hex()!=field['f32_le_hex']:errors.append('f64-to-f32/'+path)
                constants=bits.get('known_f32_constants',[])
                if [c['input_u32']for c in constants]!=WORDS:errors.append('constant-word-set')
                for constant in constants:
                    encoded=struct.pack('<I',constant['input_u32'])
                    exact=struct.unpack('<f',encoded)[0]
                    if constant['f32_le_hex']!=encoded.hex() or constant['f64_le_hex']!=struct.pack('<d',exact).hex():errors.append('constant-byte-roundtrip')
                    if struct.pack('<f',json.loads(constant['default_json']))!=encoded and exact!=0:errors.append('constant-default-json')
                    if float(json.loads(constant['full_precision_json']))!=exact:errors.append('constant-full-precision-json')
                report['rows'].append({'variant':variant,'case':case,'id':row['id'],'workers':row['workers'],'attempt':row['attempt'],
                                       'execution_ok':row['execution_ok'],'original_fields_match': 'original-observation-changed' not in errors,
                                       'topology_correct':row.get('topology_correct'),'library_sha256':sha(library),'original_campaign_sha256':sha(old_path),
                                       'replay_campaign_sha256':sha(output/'campaign.json'),'stdout_sha256':row['stdout_sha256'],'stderr_sha256':row['stderr_sha256'],
                                       'numeric_field_count':len(fields),'default_json_lost_zero_sign_paths':json_zero_sign_loss,'bits':bits,'errors':errors})
                report['errors'].extend(key+'/'+error for error in errors)
            save(summary,report)
    if len(report['rows'])!=16:report['errors'].append('expected-exactly-16-processes')
    report['finished_utc']=datetime.now(timezone.utc).isoformat()
    report['verdict']='REPLAY_AND_BIT_CAPTURE_PASS' if not report['errors'] else 'REVIEW_FAILURES'
    save(summary,report)
    print(json.dumps({'verdict':report['verdict'],'rows':len(report['rows']),'errors':report['errors']}))
    return int(bool(report['errors']))

if __name__=='__main__':raise SystemExit(main())
