"""Run the corrected extraction observer with unchanged application readers."""
from __future__ import annotations
import argparse
import hashlib
import importlib.util
import json
from pathlib import Path
import sys
import reextract


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ('application', 'archive', 'installation', 'output'):
        parser.add_argument('--' + name, type=Path, required=True)
    parser.add_argument('--sha256', required=True)
    parser.add_argument('--admit-only', action='store_true',
                        help='Check exact source/reader binding without executing or claiming extraction')
    args = parser.parse_args()
    request = reextract.read_request()
    app = args.application.resolve(strict=True)
    reextract.need(reextract.git(app, 'rev-parse', 'HEAD') == request['application_commit']
                   and reextract.git(app, 'rev-parse', 'HEAD^{tree}') == request['application_tree']
                   and not reextract.git(app, 'status', '--porcelain', '--untracked-files=no'),
                   'Extraction application checkout changed')
    reextract.need(args.sha256 == request['inner_sha256'], 'Extraction archive identity changed')
    for name in ('common', 'package', 'qualification', 'extracted', 'ramcache_strata_qualification',
                 'ramcache_strata_lab_package', 'package_ramcache_strata', 'strata3_cold_launcher'):
        reextract.need(name not in sys.modules, 'Foreign cached application reader: ' + name)
    sys.path.insert(0, str(app / 'tools/pubpres_mainline'))
    path = Path(__file__).with_name('extracted.py').resolve(strict=True)
    spec = importlib.util.spec_from_file_location('_pubpres_recovery_extracted_driver', path)
    module = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = module
    spec.loader.exec_module(module)
    readers = {}
    for reader, relative in ((module.common, 'tools/pubpres_mainline/common.py'),
            (module.evaluator, 'tools/pubpres_mainline/package.py'),
            (module.qualification, 'tools/pubpres_mainline/qualification.py'),
            (module.evaluator.lab, 'tools/ci/ramcache_strata_lab_package.py'),
            (module.qualification.inherited, 'tools/ci/ramcache_strata_qualification.py'),
            (module.accepted, 'tools/package_ramcache_strata.py'),
            (module.cold, 'tools/ci/strata3_cold_launcher.py')):
        actual = Path(reader.__file__).resolve(strict=True)
        reextract.need(actual == app / relative, 'Foreign application semantic reader: ' + relative)
        raw = actual.read_bytes()
        import subprocess
        committed = subprocess.check_output(['git', '-C', str(app), 'show', 'HEAD:' + relative], timeout=60)
        reextract.need(raw == committed, 'Application semantic reader bytes changed: ' + relative)
        readers[relative] = hashlib.sha256(raw).hexdigest()
    custody = {'schema': 'pubpres-extracted-driver-custody-v1', 'application_commit': request['application_commit'],
               'application_tree': request['application_tree'],
               'driver_commit': reextract.git(reextract.ROOT, 'rev-parse', 'HEAD'),
               'driver_tree': reextract.git(reextract.ROOT, 'rev-parse', 'HEAD^{tree}'),
               'extracted_driver_sha256': hashlib.sha256(path.read_bytes()).hexdigest(),
               'unchanged_application_readers_sha256': readers,
               'correction': 'Persistent freshness uses validated PID plus process creation time, with ordered nonoverlapping lifetimes; bare PID reuse does not imply process reuse.',
               'status': 'failed', 'physical_owner_evaluated': False, 'merge_authorized': False}
    if args.admit_only:
        print(json.dumps({**custody, 'status': 'source-admission-only', 'extracted_execution': 'not-run'}, indent=2))
        return
    try:
        result = module.run(args)
        custody['status'] = result['status']
        print(json.dumps({'status': result['status'], 'source_commit': result['source_commit']}))
    finally:
        record = args.output / 'extracted-verification.json'
        if record.is_file():
            custody['extracted_record_sha256'] = hashlib.sha256(record.read_bytes()).hexdigest()
        if args.output.is_dir():
            (args.output / 'extracted-driver-custody.json').write_text(json.dumps(custody, indent=2) + '\n', encoding='utf-8')


if __name__ == '__main__':
    main()
