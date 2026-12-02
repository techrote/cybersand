"""Independent read-only replay of retained M4 focused/population receipts.
Not a replacement for execution, source custody, or evaluator acceptance.
"""
import argparse
import copy
import hashlib
import itertools
import json
import math
from pathlib import Path
import unittest
import zipfile


def need(condition, message):
    if not condition:
        raise ValueError(message)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def tail(values):
    need(isinstance(values, list) and all(type(x) in (int, float) and math.isfinite(x) and x >= 0 for x in values), 'invalid samples')
    if not values:
        return {'samples': 0}
    ordered = sorted(values)
    n = len(ordered)
    return {'samples': n, **{f'p{p}': ordered[(n*p+99)//100-1] for p in (50, 95, 99)}, 'worst': ordered[-1]}


COSTS = {'callback_usec', 'observed_semantic_interval_usec', 'native_tick_ms', 'worker_step_ms', 'snapshot_copy_ms', 'snapshot_publication_ms'}


def replay_window(row):
    raw, advances, cohorts = (row[k] for k in ('raw_cost_samples', 'semantic_tick_advances', 'cohorts'))
    callbacks = raw['callback_usec']
    need(isinstance(advances, list) and isinstance(callbacks, list) and len(callbacks) == len(advances) > 0, 'callback cardinality')
    need(all(type(n) is int and n >= 0 for n in callbacks+advances), 'callback domain')
    elapsed, ticks, physical, segments = (row[k] for k in ('elapsed_usec', 'semantic_ticks', 'physical_intervals', 'actual_main_segments'))
    need(all(type(n) is int and n > 0 for n in (elapsed, ticks, physical, segments)), 'clock domain')
    need(sum(advances) == ticks and abs(ticks-physical) <= 1 and abs(segments-4*physical) <= 4, 'clock disagreement')
    need(row['ended_usec']-row['started_usec'] == elapsed, 'elapsed disagreement')
    need(isinstance(cohorts, dict) and cohorts and all(type(c[k]) is int and c[k] >= 0 for c in cohorts.values() for k in ('wall_usec','semantic_ticks','callbacks')), 'cohort domain')
    need(sum(c['semantic_ticks'] for c in cohorts.values()) == ticks and sum(c['callbacks'] for c in cohorts.values()) == len(callbacks) and sum(c['wall_usec'] for c in cohorts.values()) == sum(callbacks) <= elapsed, 'cohort disagreement')
    prior = 0
    singles = []
    batch_count = 0
    for timestamp, advance in zip(itertools.accumulate(callbacks), advances):
        if advance == 1:
            singles.append(timestamp-prior)
        elif advance > 1:
            batch_count += 1
        if advance:
            prior = timestamp
    need(singles == raw['observed_semantic_interval_usec'] and batch_count == row['sampling']['batched_tick_observations'], 'observation disagreement')
    need(set(raw) == COSTS == set(row['cost_distributions']), 'cost inventory')
    for name in COSTS:
        need(tail(raw[name]) == row['cost_distributions'][name], 'tail disagreement: '+name)
        need(raw[name] or name == 'observed_semantic_interval_usec', 'missing cost samples')
    for key, count in (('semantic_ticks_per_second', ticks), ('physical_intervals_per_second', physical), ('physical_segments_per_second', segments)):
        need(math.isclose(row[key], count*1_000_000/elapsed, rel_tol=1e-12, abs_tol=1e-8), 'rate disagreement')
    return not singles


def verify_archive(path, expected_hash, commit, tree):
    need(digest(Path(path).read_bytes()) == expected_hash, 'provider digest mismatch')
    with zipfile.ZipFile(path) as z:
        need(len(set(z.namelist())) == len(z.namelist()) and z.testzip() is None, 'ZIP integrity')
        prefixes = ('resilience-focused/', 'admission-population/')
        fixed, pop = [json.loads(z.read(prefix+name)) for prefix, name in zip(prefixes, ('FOCUSED-QUALIFICATION.json','POPULATION-QUALIFICATION.json'))]
        for record in (fixed, pop):
            need(record['source'] == {'source_commit':commit,'source_tree':tree} and record['status'] == 'passed' and not record['failures'] and record['rendered'] is True, 'source/status/display mismatch')
        need(fixed['platform'] == pop['platform'] and fixed['runtime'] == pop['runtime'], 'runtime mismatch')
        for prefix, processes in zip(prefixes, (fixed['cases'], pop['processes'])):
            for proc in processes:
                need(proc['returncode'] == 0 and proc['natural_completion'] is True and not proc['timed_out'] and not proc['error_or_skip'], 'process failed')
                need(digest(z.read(prefix+proc['log'])) == proc['log_sha256'], 'process log hash')
        fixed_names = {'test_object_shard_m4_'+suffix for suffix in ('acid_severance admission_scenes capacity_recovery completed_sample constraint_bridge coupled_recovery disabled_input dynamics fragment_reabsorption large_world_sand large_world_water lava_continuity motion_recovery obstruction_release oil_contact optional_diagnostics reconstruction_refusal repeated_corrosion resilience resilience_fire same_world_physical_chain small_fragment_chain sparse_parent_motion workbench_completion').split()}
        need(len(fixed['cases']) == 25 and {c['name'] for c in fixed['cases']} == fixed_names|{'import'} and set(fixed['cases_selected']) == fixed_names, 'fixed case inventory')
        for case in fixed['cases']:
            if case['name'] != 'import':
                receipt = case['receipt']
                need(receipt['schema'] == fixed['cases_selected'][case['name']] and not receipt['failures'] and receipt.get('source_commit',commit)==commit, 'fixed case receipt')
        expected = {f'population-{m}-{b}' for m in ('dry','water','sand','lava') for b in (0,1,3,6,12)}
        need(len(pop['cases']) == 20 and {c['name'] for c in pop['cases']} == expected, 'population inventory')
        windows = empty = 0
        for case in pop['cases']:
            receipt = case['receipt']
            need(receipt['source_commit'] == commit and receipt['passed'] is True and not receipt['failures'], 'population case failed')
            for phase in ('cold_post_admission','settled' if receipt['settled_established'] else 'persistent_contact','post_mutation'):
                empty += replay_window(receipt[phase]); windows += 1
        reabsorb = next(c['receipt'] for c in fixed['cases'] if c['name']=='test_object_shard_m4_fragment_reabsorption')
        e = reabsorb['evidence']; p = e['settle_pointer']; r = e['reabsorption']
        need(not reabsorb['failures'] and len(e['pointer_mapping']) == 8 and all(m['requested']==m['shader_cell']==m['submitted_cell'] for m in e['pointer_mapping']), 'pointer mapping')
        need(p['action_after']==p['action_before']+1 and p['pending_kind']=='reabsorb_prepare' and r['source_target']==p['displayed_target'] and r['action_id']==p['action_after'], 'native pointer admission')
        need(all(r[k] is True for k in ('ok','applied','same_world','world_committed')) and r['phase']=='Retired' and r['retired_inventory_cells']==0 and r['world_material_counts'][7]==160 and e['final']['body_count']==0 and not e['final']['has_live_inventory'], 'native reabsorption')
        return {'platform':pop['platform'],'archive_sha256':expected_hash,'source_commit':commit,'source_tree':tree,'fixed_cases':24,'fixed_assertions':sum(c.get('receipt',{}).get('checks',0) for c in fixed['cases']),'process_logs':len(fixed['cases'])+len(pop['processes']),'population_cases':20,'windows':windows,'distributions':windows*len(COSTS),'empty_single_windows':empty,'reabsorption_assertions':reabsorb['checks'],'selected':p['displayed_target']['position']}


class ReplayControls(unittest.TestCase):
    def fixture(self):
        raw = {k:[1] for k in COSTS}
        raw.update(callback_usec=[10,20,30,40], observed_semantic_interval_usec=[30,40])
        return dict(raw_cost_samples=raw, semantic_tick_advances=[0,1,3,1], cohorts={'3/3':{'wall_usec':100,'semantic_ticks':5,'callbacks':4}}, elapsed_usec=101, semantic_ticks=5, physical_intervals=5, actual_main_segments=20, started_usec=0, ended_usec=101, sampling={'batched_tick_observations':1}, cost_distributions={k:tail(v) for k,v in raw.items()}, semantic_ticks_per_second=5e6/101, physical_intervals_per_second=5e6/101, physical_segments_per_second=20e6/101)

    def test_mixed(self):
        self.assertFalse(replay_window(self.fixture()))

    def test_all_batched(self):
        r=self.fixture(); r['semantic_tick_advances']=[0,3,0,2]; r['raw_cost_samples']['observed_semantic_interval_usec']=[]; r['cost_distributions']['observed_semantic_interval_usec']={'samples':0}; r['sampling']['batched_tick_observations']=2
        self.assertTrue(replay_window(r))

    def test_mutations(self):
        mutations = [lambda r:r.pop('semantic_tick_advances'), lambda r:r['semantic_tick_advances'].append(1), lambda r:r['semantic_tick_advances'].__setitem__(0,True), lambda r:r['semantic_tick_advances'].__setitem__(2,-1), lambda r:r['semantic_tick_advances'].__setitem__(2,0), lambda r:r['sampling'].__setitem__('batched_tick_observations',0), lambda r:r['raw_cost_samples']['observed_semantic_interval_usec'].append(40), lambda r:r['cohorts']['3/3'].__setitem__('semantic_ticks',6), lambda r:r.__setitem__('physical_intervals',8), lambda r:r.__setitem__('semantic_ticks_per_second',42), lambda r:r['cost_distributions']['callback_usec'].__setitem__('p99',0), lambda r:r.__setitem__('ended_usec',100), lambda r:r['semantic_tick_advances'].__setitem__(slice(None),[0,0,0,0])]
        for i, mutate in enumerate(mutations):
            with self.subTest(i=i):
                r=copy.deepcopy(self.fixture()); mutate(r)
                with self.assertRaises((ValueError,KeyError)):
                    replay_window(r)


if __name__ == '__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--self-test',action='store_true')
    parser.add_argument('--archive',type=Path); parser.add_argument('--sha256'); parser.add_argument('--commit'); parser.add_argument('--tree')
    args=parser.parse_args()
    if args.self_test:
        unittest.main(argv=['replay_preflight.py'],verbosity=2)
    else:
        if not all((args.archive,args.sha256,args.commit,args.tree)):
            parser.error('archive, sha256, commit and tree required')
        print(json.dumps(verify_archive(args.archive,args.sha256,args.commit,args.tree),indent=2))
