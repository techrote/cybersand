#!/usr/bin/env python3
"""Stage and seal the separate exact48 engineering observer apparatus."""
import argparse
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import sys
import zipfile

SOURCE = '7ce9fe403f50d1a7eab653d3e6c59ce74cf6cb11'
HERE = Path(__file__).resolve().parent
PROFILE = 'megaflora-observer-contract-008.json'
HOOK = HERE / 'megaflora_delivery_008_sitecustomize.py'


def need(value, message):
    if not value:
        raise ValueError(message)


def sha(path):
    with Path(path).open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def module(path, name):
    spec = importlib.util.spec_from_file_location(name, path)
    result = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(result)
    return result


def git(root, *args):
    return subprocess.check_output(['git', '-C', str(root), *args])


def prepare(args):
    root = args.checkout.resolve()
    need(os.name == 'nt', 'Engineering interpreter staging requires Windows')
    need(git(root, 'rev-parse', 'HEAD').decode().strip() == SOURCE, 'Product source changed')
    need(not args.output.exists() and not args.output.resolve().is_relative_to(root),
         'Choose a new private interpreter outside immutable source')
    hook = module(HOOK, 'megaflora008_exact_observer')
    original = root / hook.CONTRACT_PATH
    hook.authenticate(original)
    need(original.read_bytes() == git(root, 'show', SOURCE + ':' + hook.CONTRACT_PATH),
         'Original observer file differs from frozen Git')
    helper = 'tools/package_materials_lab_candidate.py'
    need((root / helper).read_bytes() == git(root, 'show', SOURCE + ':' + helper),
         'Original interpreter copying helper changed')
    lab = module(root / helper, 'megaflora008_original_interpreter_copy')
    lab.copy_python(Path(sys.base_prefix), args.output)
    target = args.output / 'Lib/sitecustomize.py'
    need(not target.exists(), 'Private interpreter already contains startup apparatus')
    target.write_bytes(HOOK.read_bytes())
    profile = {
        'schema': 'cybersand.megaflora008.engineering-observer.v1',
        'id': 'original40-plus-living8-exact-v1', 'product_source_commit': SOURCE,
        'packaging_apparatus_commit': os.environ.get('GITHUB_SHA', ''),
        'hook_git_path': '.github/qualification/' + HOOK.name, 'hook_sha256': sha(HOOK),
        'stager_git_path': '.github/qualification/' + Path(__file__).name,
        'stager_sha256': sha(__file__), 'original_contract_path': hook.CONTRACT_PATH,
        'original_contract_sha256': hook.CONTRACT_SHA256,
        'original_extension': list(hook.ORIGINAL), 'additional_frames': list(hook.LIVING),
        'observer_modules': list(hook.OBSERVER_MODULES),
        'original_required_frame_count': 40, 'required_frame_count': 48,
        'frozen_source_files_changed': False, 'native_or_application_bytes_changed': False,
        'pixel_and_publication_predicates_changed': False, 'watchdogs_changed': False,
        'python_executable_sha256': sha(args.output / 'python.exe'),
        'original_interpreter_copy_helper_sha256': sha(root / helper),
        'scope': 'Separate CI engineering observer only; exact original40 plus all8 Living frames',
    }
    need(len(profile['packaging_apparatus_commit']) == 40, 'Full apparatus commit required')
    (args.output / 'Lib' / PROFILE).write_text(json.dumps(profile, sort_keys=True, indent=2) + '\n')
    probe = ('import importlib.util,json;'
             f's=importlib.util.spec_from_file_location("_material_convergence_captures",{str(original)!r});'
             'm=importlib.util.module_from_spec(s);s.loader.exec_module(m);'
             'assert len(m.AUDITION_SCENES)==41;'
             'print(json.dumps(m.MEGAFLORA_008_OBSERVER_CONTRACT,sort_keys=True))')
    observed = json.loads(subprocess.check_output([str(args.output / 'python.exe'), '-B', '-c', probe], text=True))
    need(observed['required_frames'] == 48 and observed['additional_frames'] == list(hook.LIVING),
         'Private interpreter did not apply the registered exact extension')
    if os.environ.get('GITHUB_ENV'):
        with open(os.environ['GITHUB_ENV'], 'a', encoding='utf-8') as stream:
            stream.write('ENGINEERING_PYTHON=' + str(args.output / 'python.exe') + '\n')
    print(json.dumps(profile, sort_keys=True, indent=2))


def annotate(args):
    package = args.package.resolve()
    profile_path = package / 'dependencies/python/Lib' / PROFILE
    profile = json.loads(profile_path.read_text())
    hook = module(HOOK, 'megaflora008_exact_observer')
    need(profile['product_source_commit'] == SOURCE and profile['hook_sha256'] == sha(HOOK) ==
         sha(package / 'dependencies/python/Lib/sitecustomize.py'), 'Sealed observer apparatus differs')
    need(profile['original_contract_sha256'] == hook.CONTRACT_SHA256 and
         profile['additional_frames'] == list(hook.LIVING) and profile['required_frame_count'] == 48,
         'Sealed observer population differs')
    need(sha(package / 'source' / hook.CONTRACT_PATH) == hook.CONTRACT_SHA256,
         'Frozen original contract was modified')
    manifest = package / 'material-audition-evaluator.json'
    value = json.loads(manifest.read_text())
    need(value['source_commit'] == SOURCE and 'engineering_observer_contract_008' not in value,
         'Expected new immutable engineering assembly')
    need(value['files_sha256']['dependencies/python/Lib/sitecustomize.py'] == profile['hook_sha256'] and
         value['files_sha256']['dependencies/python/Lib/' + PROFILE] == sha(profile_path),
         'Observer was not part of original sealed payload inventory')
    value['engineering_observer_contract_008'] = profile
    manifest.write_text(json.dumps(value, sort_keys=True, indent=2) + '\n')
    print('Registered exact48 observer; frozen product source and complete inventory unchanged')


def verify_archive(args):
    need(sha(args.archive) == args.sha256, 'Downloaded engineering archive digest differs')
    hook = module(HOOK, 'megaflora008_exact_observer')
    with zipfile.ZipFile(args.archive) as archive:
        manifest = json.loads(archive.read('material-audition-evaluator.json'))
        profile_path = 'dependencies/python/Lib/' + PROFILE
        raw = archive.read(profile_path)
        profile = json.loads(raw)
        need(manifest['source_commit'] == profile['product_source_commit'] == SOURCE,
             'Engineering observer has another immutable product source')
        need(profile == manifest['engineering_observer_contract_008'], 'Observer manifest/receipt differ')
        need(profile['packaging_apparatus_commit'] == os.environ.get('GITHUB_SHA'),
             'Engineering observer has another separately registered apparatus')
        need(profile['hook_sha256'] == sha(HOOK) ==
             hashlib.sha256(archive.read('dependencies/python/Lib/sitecustomize.py')).hexdigest(),
             'Downloaded engineering observer hook differs')
        need(profile['stager_sha256'] == sha(__file__) and
             profile['original_contract_sha256'] == hook.CONTRACT_SHA256 and
             profile['additional_frames'] == list(hook.LIVING) and profile['original_extension'] == list(hook.ORIGINAL)
             and profile['observer_modules'] == list(hook.OBSERVER_MODULES) and
             profile['required_frame_count'] == 48 and profile['original_required_frame_count'] == 40,
             'Downloaded exact observer contract differs')
        need(not any(profile[key] for key in ('frozen_source_files_changed', 'native_or_application_bytes_changed',
                     'pixel_and_publication_predicates_changed', 'watchdogs_changed')),
             'Observer altered an original implementation or predicate')
        need(hashlib.sha256(archive.read('source/' + hook.CONTRACT_PATH)).hexdigest() == hook.CONTRACT_SHA256,
             'Downloaded original contract file was modified')
        need(manifest['files_sha256'][profile_path] == hashlib.sha256(raw).hexdigest() and
             manifest['files_sha256']['dependencies/python/Lib/sitecustomize.py'] == profile['hook_sha256'],
             'Observer is missing from immutable payload inventory')
    print(json.dumps({'status': 'PASS-EXACT48-APPARATUS-CUSTODY-ONLY', 'archive_sha256': args.sha256,
                      'profile': profile}, sort_keys=True, indent=2))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest='command', required=True)
    prepare_parser = sub.add_parser('prepare')
    prepare_parser.add_argument('--checkout', type=Path, required=True)
    prepare_parser.add_argument('--output', type=Path, required=True)
    annotate_parser = sub.add_parser('annotate')
    annotate_parser.add_argument('--package', type=Path, required=True)
    verify_parser = sub.add_parser('verify-archive')
    verify_parser.add_argument('--archive', type=Path, required=True)
    verify_parser.add_argument('--sha256', required=True)
    args = parser.parse_args()
    {'prepare': prepare, 'annotate': annotate, 'verify-archive': verify_archive}[args.command](args)
