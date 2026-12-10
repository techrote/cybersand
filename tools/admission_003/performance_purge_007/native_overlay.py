"""Explicit producer-authenticated 006B runtime; the recorded B runtime is retained.

This is not a runtime-publication receipt. No original guard is weakened and no
binary is relabelled: source-built 02ee bytes remain a source-built candidate.
"""
from __future__ import annotations
import hashlib
import io
import json
from pathlib import Path
import tarfile

SOURCE = '02ee99eb882890301af2946c4566ab8b64e587eb'
TREE = '8c3a5229c6ff6a66a7dc719cc52637f182871d10'
DLL = 'f3a0a66e09e1767a74323b354c884cec931160b18be2eb47034c2d87e65e89ad'
SIZE = 7984640
FILES = {
    'candidate-provenance.json':'11f52a1fdc4ce875a1a9d45a96dc8fe8a1a59db53b0795a1ae795c478ce79a04',
    'toolchain.txt':'f98fdba363587b356edff2f39e9ed1ec133eea37829be352d5737c0a3b869b16',
    'source-sha.txt':'23009b7efc583b9fe8c633b84b2de60cdc0dc0772ec67a51a62b6570225a2244',
    'runtime.sha256':'b4690abe8c2c9ea556ed9ecd8d26ed38bd39cda5edfef45388c12c2c9db39aa2',
}
SCOPES = ['native/include','native/src','godot/native_extension','third_party/native-toolchain.lock.json',
          'tools/build_pinned_godot_cpp.sh','tools/build_native_extension.sh','tools/build_native_extension_windows.sh',
          'tools/requirements-build.txt','tools/toolchains','tools/verify_pinned_source_tree.py',
          'tools/check_linux_runtime_floor.sh','tools/prepare_native_build_env.sh']


def ledger(repo, source, git):
    raw = git(repo,'-c','core.autocrlf=false','archive',source,'--',*SCOPES)
    inputs = {}
    with tarfile.open(fileobj=io.BytesIO(raw)) as archive:
        for entry in archive:
            if entry.isfile():
                inputs[entry.name] = {'sha256':hashlib.sha256(archive.extractfile(entry).read()).hexdigest(),
                                     'mode':entry.mode}
    return inputs


def verify(repo, selected, binary, git, sha, equivalence):
    root = Path(__file__).resolve().parent/'native-overlay-006b'
    for name, expected in FILES.items():
        if sha(root/name) != expected:
            raise ValueError('Original 006B producer record changed: '+name)
    record = json.loads((root/'candidate-provenance.json').read_text())
    if record['build_commit'] != SOURCE or record['source_commit'] != SOURCE or record['source_tree'] != TREE or record['sha256'] != DLL or record['size'] != SIZE:
        raise ValueError('006B original producer identity changed')
    if binary.stat().st_size != SIZE or sha(binary) != DLL:
        raise ValueError('006B genuine producer DLL unavailable')
    if git(repo,'rev-parse',SOURCE+'^{tree}').decode().strip() != TREE:
        raise ValueError('006B genuine compiled Git source differs')
    original_inputs = ledger(repo,SOURCE,git)
    selected_inputs = ledger(repo,selected,git)
    if selected_inputs != original_inputs:
        raise ValueError('Complete compiled native/build scope differs from 006B source; rebuild required')
    definitions = equivalence(repo,selected,record,'native')
    return {'producer_directory':root,'producer_record':record,'producer_files_sha256':FILES,
            'receipt':{'schema':'cybersand007.explicit-native-runtime-overlay.v1','compiled_source':SOURCE,
                       'compiled_tree':TREE,'producer_run':48586115226,'producer_artifact':16425640956,
                       'producer_url':'https://github.com/techrote/cybersand/actions/runs/48586115226',
                       'sha256':DLL,'bytes':SIZE,'definition_equivalence':definitions,
                       'complete_scope_input_count':len(original_inputs),
                       'complete_scope_sha256':hashlib.sha256(json.dumps(original_inputs,sort_keys=True).encode()).hexdigest(),
                       'complete_scope_equivalent':True,'scopes':SCOPES,
                       'original_runtime_publication':False,'owner_physical_acceptance':False,
                       'limitations':['Original committed B pointer/provenance retained under provenance/source-original.',
                                      'Producer candidate manifest remains unchanged and does not grant accepted runtime status.',
                                      'Original qualification and source-guard registrations remain unchanged.',
                                      'Additional participation-counter inequalities and eleven unticketed Step observations remain unresolved.']}}
