"""Re-read a complete frozen successor artifact without repeating native work."""
from pathlib import Path, PurePosixPath
import argparse, hashlib, json, subprocess, sys, tempfile, zipfile

def main():
    p = argparse.ArgumentParser(description=__doc__)
    for name in ('repository', 'archive', 'output'):
        p.add_argument('--' + name, type=Path, required=True)
    for name in ('source', 'archive-digest'):
        p.add_argument('--' + name, required=True)
    for name in ('run-id', 'artifact-id'):
        p.add_argument('--' + name, type=int, required=True)
    a = p.parse_args()
    root = a.repository.resolve()
    sys.path.insert(0, str(root / 'tools/megaflora_performance'))
    import admission_007_review as reader
    sha = lambda raw: hashlib.sha256(raw).hexdigest()
    assert sha(a.archive.read_bytes()) == a.archive_digest
    # Use the exact frozen native and receipt interpretation; this wrapper adds
    # authenticated artifact identity and temporary extraction only.
    for name in ('admission_007_review.py', 'admission_007.py', 'compare.py',
                 'timing.py', 'maturity_witness.py', 'science_review.py',
                 'review.py', 'delivery_contract.py'):
        rel = 'tools/megaflora_performance/' + name
        assert (root / rel).read_bytes() == subprocess.check_output(
            ['git', 'show', a.source + ':' + rel], cwd=root), rel
    with tempfile.TemporaryDirectory(prefix='science008-', dir=a.archive.parent) as scratch:
        with zipfile.ZipFile(a.archive) as z:
            names = z.namelist()
            assert len(names) == len(set(names))
            assert all(not PurePosixPath(n).is_absolute() and '..' not in PurePosixPath(n).parts
                       and '\\' not in n for n in names)
            z.extractall(scratch)
        base = Path(scratch) / 'science'
        value = reader.inspect(base / 'report.json', root, a.source)
        producer = json.loads((base / 'summary.json').read_text())
        # The reader uses tuples for comparison keys; JSON receipts encode them
        # as arrays. Normalize that in-memory representation, never raw inputs.
        assert json.loads(json.dumps(value)) == producer, 'independent complete raw reduction differs from producer'
        assert value['candidate_source'] == a.source and value['required_worker_population_complete']
        value['artifact_custody'] = {
            'run_id': a.run_id, 'run_attempt': 1, 'artifact_id': a.artifact_id,
            'archive_sha256': a.archive_digest, 'archive_bytes': a.archive.stat().st_size,
            'all_original_sources_binaries_logs_and_raw_observations_rehashed': True,
            'native_execution_repeated': False,
        }
    assert not a.output.exists()
    a.output.write_text(json.dumps(value, indent=2) + '\n')
    print(value['status'], value['historical_refusals'], value['observer_processes'], value['literal_pairs'])

if __name__ == '__main__':
    main()
