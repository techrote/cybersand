#!/usr/bin/env python3
"""Join the full original and separately registered 008 forest populations.

Five already independently reduced archives are reread. All original controls
keep their actual completed or censored outcomes; each candidate must complete
within 600 native seconds. Supplemental controls may use their registered 3600
seconds. No timing ratio combines observations from different hosts.
"""
import argparse
import csv
import gzip
import hashlib
import io
import json
from pathlib import Path, PurePosixPath
import statistics
import zipfile

p = argparse.ArgumentParser(description=__doc__)
p.add_argument('--manifest', type=Path, required=True)
p.add_argument('--output', type=Path, required=True)
a = p.parse_args()
sha = lambda raw: hashlib.sha256(raw).hexdigest()


def require(ok, why):
    if not ok:
        raise ValueError(why)


manifest_raw = a.manifest.read_bytes()
manifest = json.loads(manifest_raw)
source = manifest['source_commit']
control = '867b31fcb3bee9a7b092e74641e30053fe1bb27a'
case = 'botanical-forest-8192x1024'
workers = [1, 2, 4, 6]
require(len(manifest['extended']) == 4, 'all four separately registered extended populations required')
canonical = {}
canonical_state = None
inputs = None
receipts = []
outcomes = []
extended_groups = []
original_status = None


def read_ledger(z, directory):
    inventory = json.loads(z.read(directory + '/raw-inventory.json'))
    entry = next(x for x in inventory if x['path'] == 'ticks.csv')
    packed = z.read(directory + '/' + entry['retained_as'])
    require(sha(packed) == entry['retained_sha256'], 'sealed raw ledger differs')
    raw = gzip.decompress(packed)
    require(len(raw) == entry['bytes'] and sha(raw) == entry['sha256'], 'literal raw ledger differs')
    reader = csv.DictReader(io.StringIO(raw.decode()))
    fields = reader.fieldnames
    require(fields and len(fields) == len(set(fields)) and 'native_ns' in fields
            and 'observed_workers' in fields and 'tick' in fields, 'original work schema absent')
    rows = list(reader)
    require(rows and all(set(r) == set(fields) and all(v is not None and v.isascii() and v.isdecimal()
                        for v in r.values()) for r in rows), 'malformed native work ledger')
    rows = [{k: int(v) for k, v in r.items()} for r in rows]
    require([r['tick'] for r in rows] == list(range(1, len(rows) + 1)), 'missing or duplicate tick')
    semantic_fields = tuple(k for k in fields if k not in ('native_ns', 'observed_workers'))
    semantic = [tuple(r[k] for k in semantic_fields) for r in rows]
    return rows, semantic_fields, semantic, sha(raw)


for cohort, entry in [('original', manifest['original'])] + [('extended', e) for e in manifest['extended']]:
    archive = Path(entry['archive'])
    metadata_raw = Path(entry['artifact_metadata']).read_bytes()
    metadata = json.loads(metadata_raw)
    review_path = Path(entry['independent_review'])
    review_raw = review_path.read_bytes()
    review = json.loads(review_raw)
    full_raw = review_path.with_suffix('.full.json').read_bytes()
    full = json.loads(full_raw)
    raw = archive.read_bytes()
    require(metadata['digest'] == 'sha256:' + sha(raw) and metadata['size_in_bytes'] == len(raw)
            and metadata['expired'] is False and metadata['workflow_run']['head_sha'] == source,
            'actual archive/producer identity differs')
    require(review['candidate_source'] == source and review['archive_sha256'] == sha(raw)
            and review['artifact_id'] == metadata['id'] and review['full_review_sha256'] == sha(full_raw)
            and review['kind'] == ('matched' if cohort == 'original' else 'extended'),
            'independent review identity differs')
    with zipfile.ZipFile(io.BytesIO(raw)) as z:
        require(len(z.namelist()) == len(set(z.namelist())), 'duplicate archive member')
        report_raw = z.read('report.json')
        require(sha(report_raw) == review['source_report_sha256'], 'independently reviewed report differs')
        report = json.loads(report_raw)
        actual_inputs = {role: report['source_inputs'][role]['inputs'] for role in ('control', 'candidate')}
        require(all(report['source_inputs'][role]['commit'] == ref for role, ref in
                    (('control', control), ('candidate', source))), 'native source differs')
        if inputs is None:
            inputs = actual_inputs
        require(inputs == actual_inputs, 'original and extended native input identities differ')
        if cohort == 'original':
            require(full['native_source_custody_verified'] and full['raw_and_work_ledgers_verified']
                    and report['workers'] == workers and report['cases'] == [case]
                    and report['abba_blocks'] == 1 and report['native_budget_seconds'] == 600,
                    'complete original registration required')
            original_status = report['status']
            # The retained original contract records executable identities but
            # does not publish executable bytes. Authenticate all actual build
            # commands/logs without claiming those unavailable bytes were read.
            flags = ['-std=c++20', '-O2', '-g0', '-pthread', '-Inative/include', '-Wall', '-Wextra']
            core = ('world', 'material_rules', 'scheduler_geometry', 'settled_world_discovery')
            for role in ('control', 'candidate'):
                build = report['builds'][role]
                require(json.loads(z.read(f'build/{role}/build.json')) == build
                        and build['flags'] == flags and '13.3.0' in build['compiler']
                        and len(build['processes']) == 5, 'original build receipt differs')
                link = build['processes'][-1]['command']
                output = PurePosixPath(link[-1])
                require(output.is_absolute() and output.name == 'megaflora-scale'
                        and output.parent.parts[-2:] == ('build', role)
                        and PurePosixPath(link[0]).name == 'g++-13', 'original linker identity differs')
                expected_link = [link[0], *flags, 'native/bench/megaflora_scale.cpp',
                                 *[str(output.parent / (name + '.o')) for name in core], '-o', str(output)]
                require(link == expected_link, 'original linker input population differs')
                for name, process in zip((*core, 'link'), build['processes']):
                    require(process['returncode'] == 0 and not process.get('timed_out', False)
                            and process['timeout_seconds'] == 1800
                            and sha(z.read(f'build/{role}/{name}.log')) == process['log_sha256'],
                            'original actual compiler/linker log differs')
                    if name != 'link':
                        require(process['command'] == [link[0], *flags, '-c', f'native/src/{name}.cpp',
                                                        '-o', str(output.parent / (name + '.o'))],
                                'original compiler command differs')
                require(f'build/{role}/megaflora-scale' not in z.namelist(),
                        'original executable retention scope changed')
        else:
            reg = full['registration']
            require(full['all_extended_groups_complete'] and full['candidate_absolute_600_second_feasibility']
                    and full['control_source'] == control and reg['schema'] == 'cybersand.megaflora-008.extended-controls-registration.v1'
                    and reg['registered_workers'] == workers and len(reg['workers']) == 1
                    and reg['candidate_feasibility_native_seconds'] == 600
                    and reg['supplementary_native_budget_seconds'] == 3600,
                    'complete separately registered 008 extended population required')
            for role in ('control', 'candidate'):
                require(sha(z.read(f'build/{role}/extended-controls')) == report['builds'][role]['binary_sha256'],
                        'actual supplemental executable bytes differ')
        for group in report['groups']:
            worker = group['workers']
            require(worker in workers and [(r['sequence'], r['role']) for r in group['runs']] ==
                    [(0, 'control'), (1, 'candidate'), (2, 'candidate'), (3, 'control')],
                    'original ABBA sequence differs')
            loaded = []
            for run in group['runs']:
                role, sequence = run['role'], run['sequence']
                directory = (f'runs/{case}-w{worker}/{sequence}-{role}/{case}' if cohort == 'original' else run['directory'])
                rows, fields, semantics, raw_hash = read_ledger(z, directory)
                result, process = run['result'], run['process']
                summary = result['summary']
                require(summary['case'] == case and summary['source_label'] == (source if role == 'candidate' else control)
                        and summary['width'] == 8192 and summary['height'] == 1024
                        and summary['planned_ticks'] == 32768 and summary['completed_ticks'] == len(rows)
                        and summary['configured_workers'] == worker
                        and summary['native_budget_seconds'] == (600 if cohort == 'original' else 3600),
                        'original workload, window or source differs')
                require(not process.get('timed_out', False) and process['timeout_seconds'] ==
                        (1800 if cohort == 'original' else 4200)
                        and all(0 <= r['observed_workers'] <= worker for r in rows),
                        'orchestration timeout or observed worker bound differs')
                if cohort == 'original':
                    require(process['command'][0] == report['builds'][role]['processes'][-1]['command'][-1]
                            and PurePosixPath(process['command'][1]) == PurePosixPath(result['directory']).parent,
                            'executed original binary/output path differs from its build/result receipt')
                durations = [r['native_ns'] for r in rows]
                total = sum(durations)
                complete = result['complete'] and summary['completed_window'] and len(rows) == 32768
                if complete:
                    require(process['returncode'] == 0 and total <=
                            (600 if cohort == 'original' or role == 'candidate' else 3600) * 10**9,
                            'complete observation exceeds its unchanged registered budget')
                    state = (result['recipe_sha256'], result['semantic_census'], result['events'],
                             summary['content_hash'], summary['final_flora'], summary['cut_cells'], summary['exact_water_conserved'])
                    if canonical_state is None:
                        canonical_state = state
                    require(state == canonical_state, 'complete biological state/census differs across cohorts or workers')
                    status = 'complete'
                else:
                    require(cohort == 'original' and role == 'control' and process['returncode'] == 2
                            and summary['completed_window'] is False and 0 < len(rows) < 32768
                            and sum(durations[:-1]) < 600 * 10**9 <= total,
                            'original failure is not solely actual control native-budget censoring')
                    status = 'censored-at-original-native-budget'
                loaded.append((role, fields, semantics))
                outcomes.append({'cohort': cohort, 'artifact_id': metadata['id'], 'workers': worker,
                                 'role': role, 'sequence': sequence, 'status': status,
                                 'completed_ticks': len(rows), 'observed_native_nanoseconds': total,
                                 'complete_native_seconds': total / 1e9 if complete else None,
                                 'process_returncode': process['returncode'],
                                 'timed_out': process.get('timed_out', False),
                                 'raw_tick_sha256': raw_hash,
                                 'semantic_tick_sha256': sha(json.dumps([fields, semantics], separators=(',', ':')).encode()),
                                 'candidate_600_second_feasibility': role != 'candidate' or complete and total <= 600 * 10**9})
            if cohort == 'original':
                canonical[worker] = next((fields, rows) for role, fields, rows in loaded if role == 'candidate')
            require(worker in canonical, 'extended worker lacks its original candidate')
            for role, fields, rows in loaded:
                expected_fields, expected_rows = canonical[worker]
                require(fields == expected_fields and rows == expected_rows[:len(rows)],
                        'original censored prefix or extended complete semantic work differs')
            if cohort == 'extended':
                reviewed = next(g for g in full['groups'] if g['workers'] == worker)
                comparison = reviewed['comparison']
                phases = {}
                for name, values in comparison['speedups'].items():
                    if values is None:
                        phases[name] = None
                    else:
                        require(values['comparable'], 'extended phase changes its observed tick population')
                        phases[name] = dict(values, candidate_over_control_median_p99=
                                            statistics.median(values['candidate_p99_ms']) / statistics.median(values['control_p99_ms']))
                elapsed_costs = {}
                for name, field in (('full', 'all'), ('active', 'active'), ('rest', 'rest')):
                    arms = {role: [r[field] for r in reviewed['runs'] if r['role'] == role]
                            for role in ('control', 'candidate')}
                    elapsed_costs[name] = {
                        'control_native_seconds': [r['native_seconds'] for r in arms['control']],
                        'candidate_native_seconds': [r['native_seconds'] for r in arms['candidate']],
                        'candidate_over_control_elapsed':
                            statistics.median(r['native_seconds'] for r in arms['candidate']) /
                            statistics.median(r['native_seconds'] for r in arms['control']),
                        'candidate_over_control_p99': statistics.median(r['p99_ms'] for r in arms['candidate']) /
                            statistics.median(r['p99_ms'] for r in arms['control'])}
                extended_groups.append({'workers': worker, 'artifact_id': metadata['id'], 'hardware': full['hardware'],
                                        'complete_semantic_work_equal': reviewed['complete_semantic_work_equal'],
                                        'original_candidate_semantic_work_equal': True, 'phases': phases,
                                        'elapsed_costs': elapsed_costs})
        receipts.append({'cohort': cohort, 'artifact_id': metadata['id'], 'name': metadata['name'],
                         'archive_sha256': sha(raw), 'archive_bytes': len(raw), 'metadata_sha256': sha(metadata_raw),
                         'independent_review_sha256': sha(review_raw), 'full_review_sha256': sha(full_raw),
                         'source_report_sha256': sha(report_raw), 'hardware': report['hardware']})
require(sorted(canonical) == workers and sorted(g['workers'] for g in extended_groups) == workers
        and len(outcomes) == 32 and sum(r['cohort'] == 'original' and r['role'] == 'candidate' for r in outcomes) == 8
        and sum(r['cohort'] == 'extended' and r['status'] == 'complete' for r in outcomes) == 16,
        'complete original and extended populations required')
require(all(canonical[worker] == canonical[1] for worker in workers),
        'complete semantic tick work differs across worker counts')
out = {'schema': 'cybersand.megaflora-008.independent-forest-cohort-review.v1',
       'status': 'COMPLETE-ORIGINAL-AND-EXTENDED-OBSERVATIONS', 'source_commit': source, 'control_source': control,
       'manifest_sha256': sha(manifest_raw), 'reader_sha256': sha(Path(__file__).read_bytes()),
       'original_status': original_status, 'historical_failures_relabelled': False,
       'native_execution_repeated': False, 'observations_pooled_across_hosts': False,
       'numeric_speedup_threshold_invented': False, 'all_candidate_600_second_budgets_preserved': True,
       'original_binary_evidence_scope': 'producer build and execution receipts; executable bytes not retained',
       'original_actual_build_logs_and_commands_authenticated': True,
       'extended_actual_binary_bytes_authenticated': True,
       'all_original_prefixes_and_extended_work_match': True, 'full_state_and_census_match_across_workers': True,
       'full_semantic_tick_work_equal_across_workers': True,
       'semantic_tick_excluded_fields': ['native_ns', 'observed_workers'],
       'complete_semantic_tick_work_sha256': sha(json.dumps(canonical[1], separators=(',', ':')).encode()),
       'workers': workers, 'original_processes': 16, 'extended_processes': 16,
       'original_censored_controls': sum(r['status'] != 'complete' for r in outcomes),
       'receipts': receipts, 'runs': outcomes, 'extended_groups': sorted(extended_groups, key=lambda g: g['workers']),
       'scope': 'Independent observed composite facts only. Programme admission records its explicit prospective disposition separately; original statuses and every native deadline remain preserved.'}
require(not a.output.exists(), 'immutable output already exists')
a.output.write_text(json.dumps(out, indent=2, sort_keys=True) + '\n')
print(json.dumps({'status': out['status'], 'source': source, 'original': 16, 'extended': 16,
                  'censored_controls': out['original_censored_controls']}))
