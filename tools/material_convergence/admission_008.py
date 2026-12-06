#!/usr/bin/env python3
"""Reconcile all original Material Renaissance requirements with Megaflora 008.

This is an evidence join, not a publisher. It keeps the original 45 verdicts
and their 37 mandatory flags byte-authenticated, retains the subsequent closure
003 record, and gives the current owner-authorised A/B contract a deliberately
narrow disposition. Missing evidence always remains incomplete.
"""
from __future__ import annotations

import argparse
from collections import Counter
from copy import deepcopy
import hashlib
import json
import math
from pathlib import Path
import re
import subprocess

import admission
import closure_register
import performance_closure_register

ROOT = Path(__file__).resolve().parents[2]
SCHEMA = 'cybersand.megaflora-008.complete-admission.v1'
ADOPTION_007_SOURCE = 'cb5faaec72ac93fe2afe8d0c8cda84f3988b829f'
ADOPTION_007_PATH = 'docs/operations/megaflora/living-landscapes-admission-007/admission-register.json'
ADOPTION_007_SHA256 = 'd23fc6020bc60dada3b057a4cf32ef8bbe564432ee43c34558e4974c410d95a4'
EXTRA_REQUIREMENTS = (
    'scientific-successor-a', 'scientific-successor-b',
    'linux-windows-scientific-parity', 'living-landscapes-linux-graphical',
    'living-landscapes-windows-graphical', 'portable-windows-producer',
    'portable-windows-independent-consumer', 'cumulative-adoption-manifest',
    'source-dependent-reciprocal-consumers',
    'prospective-predecessor-performance-contract',
)
SUCCESSORS = frozenset(EXTRA_REQUIREMENTS[:3])
PERFORMANCE_SUCCESSOR = 'prospective-predecessor-performance-contract'
PERFORMANCE_PROTOCOL = 'MEGAFLORA-008-PROSPECTIVE-PREDECESSOR-COST-001'
FOREST_REQUIREMENT = 'matched-botanical-forest-8192x1024'
FOREST_PROTOCOL = 'MEGAFLORA-008-LARGEST-FOREST-EXTENDED-CONTROL-001'
GRAPHICAL_REQUIREMENT = 'living-landscapes-windows-graphical'
GRAPHICAL_PROTOCOL = 'MEGAFLORA-008-SOURCE-MATCHED-PRESENTATION-SUPERSET-001'
GRAPHICAL_SOURCE = '7ce9fe403f50d1a7eab653d3e6c59ce74cf6cb11'
GRAPHICAL_NATIVE = 'f9e8bb36ef31be87a480fac106c476750591cda94fffa3ed91578c7ecf42032d'
GRAPHICAL_SCENES = dict(zip(('megaflora006-' + name for name in (
    'wetland-succession', 'alpine-conifers', 'fungal-underworld', 'mangrove-delta',
    'redwood-valley', 'riparian-woodland', 'redwood-ravine', 'epiphyte-canyon')),
    ((512, 512), (1024, 1024), (2048, 1024), (4096, 1024),
     (8192, 1024), (2048, 1024), (4096, 1024), (2048, 1024))))
GRAPHICAL_AUTHORITY = {
    'source': 'Owner message: MEGAFLORA-DEFINITIVE-COMPLETION-008, 6 December 2026, section 4',
    'instruction': 'Verify actual Workbench loading, growth, editing, cutting, Undo, save/reopen and continued biological evolution. Do not weaken graphical watchdogs, replace displayed execution with headless execution or disable visual effects merely to obtain a pass.',
    'scope': 'Only the actual R2 original Windows Living graphical failure can receive this disposition. Its failed raw observation remains failed. The exact selected source-matched policy archive must independently complete all eight original windows and deadlines, full editing/reopen/evolution and package custody, plus exact original pixels, lossless HDR and full matched ABBA proof.',
    'default_policy_failure_relabelled': False,
    'original_red_workflow_relabelled': False,
    'other_original_failures_waived': False,
}
FOREST_AUTHORITY = {
    'source': 'Owner message: MEGAFLORA-DEFINITIVE-COMPLETION-008, 6 December 2026, section 3',
    'instruction': 'Resolve the original largest forest 8192×1024 performance and predecessor-comparison obligations. Preserve original candidate deadlines, distinguish censored controls and retain separately registered extended control observations.',
    'scope': 'Only complete source-bound original and separately registered same-host extended ABBA observations can satisfy this composite. Original native-budget control censoring remains recorded; every candidate still has the original 600-second deadline. All four original worker populations remain mandatory.',
    'old_004_assumption_that_only_workers_1_and_2_can_be_censored_reused': False,
    'original_botanical_relative_speedup_threshold': None,
    'frozen_reader_adjudication_flag_rewritten': False,
    'current_008_direction_authorizes_separate_prospective_disposition': True,
}
PERFORMANCE_COST_PHASES = ('full', 'active', 'rest', 'pre_damage', 'pre_damage_active',
                           'matched_post_damage', 'matched_post_damage_active',
                           'full_post_damage', 'full_post_damage_active', 'verified_quiet_pre_cut')
PERFORMANCE_AUTHORITY = {
    'source': 'Owner message: MEGAFLORA-DEFINITIVE-COMPLETION-008, 6 December 2026, section 3',
    'instruction': 'Resolve the original largest forest 8192×1024 performance and predecessor-comparison obligations. Preserve original candidate deadlines, distinguish censored controls and retain separately registered extended control observations.',
    'contract_disposition_instruction': 'Where historical contract ambiguity remains, establish an explicit machine-readable disposition rather than silently replacing the requirement.',
    'scope': 'Only the fixed tick-8192 global-rest precondition inside the advisory predecessor-cost campaign receives a prospective disposition. Preserve its original FAIL and every original population. Require actual independently reduced predecessor costs and separately qualified A/B science. No throughput, tail, native deadline, largest-forest, worker, storage, graphical or publication requirement is waived.',
    'original_timing_classification': 'Sequential advisory native scale campaign; the registered 95% gate is separate.',
    'original_predecessor_ratio_threshold': None,
    'supersession_is_automatic_from_science_alone': False,
    'fixed_tick_32768_supplement_is_protocol_b': False,
    'fresh_owner_adjudication_required': False,
}
NATIVE_PATHS = ('native/include', 'native/src')
SCIENCE_PATHS = NATIVE_PATHS + (
    'native/bench/megaflora_scale.cpp',
    'native/bench/megaflora_recovery_admission_007.cpp',
)
NATIVE_REUSE = {
    **{key: SCIENCE_PATHS for key in SUCCESSORS},
    'ordinary-material-tail': NATIVE_PATHS + (
        'native/bench/material_renaissance.cpp',
        'tools/material_renaissance/benchmark.py',
    ),
}
AUTHORITY = {
    'source': 'Owner message: MEGAFLORA-DEFINITIVE-COMPLETION-008, 6 December 2026, section 4',
    'instruction': 'Preserve the qualified prospective scientific protocols: A — original-time disturbance while the ecosystem is still active. B — observation-derived sustained maturity, followed by the equivalent disturbance and matched recovery interval.',
    'scope': 'Prospective scientific admission only. Original fixed-time global-rest failures remain FAIL. No botanical cost, predecessor comparison, ordinary performance, graphical or delivery requirement is waived.',
    'prior_007_authority_record': 'docs/operations/megaflora/living-landscapes-admission-007/admission-register.json',
    'prior_007_record_claim': 'prospective replacement authorised in mission 007',
    'prior_007_direct_owner_statement_independently_recovered': False,
    'current_008_owner_direction_preserves_successor_contract': True,
}


def require(condition, message):
    if not condition:
        raise ValueError('Megaflora 008 admission: ' + message)


def pinned_graphical_json(repository, reference, row):
    require(isinstance(reference, dict) and set(reference) == {'path', 'sha256'}
            and reference in row.get('evidence', []), 'original graphical review must be pinned in failed-row evidence')
    path = Path(reference['path'])
    require(not path.is_absolute() and '..' not in path.parts and
            isinstance(reference['sha256'], str) and re.fullmatch(r'[0-9a-f]{64}', reference['sha256']),
            'original graphical review identity invalid')
    actual = repository / path
    require(actual.is_file() and not actual.is_symlink(), 'original graphical raw review is missing')
    raw = actual.read_bytes()
    require(hashlib.sha256(raw).hexdigest() == reference['sha256'], 'original graphical review bytes changed')
    return json.loads(raw)


def presentation_superset_review(repository, source, row, producer_row, consumer_row, context):
    """Apply a disposition only after the assembler's complete selected archive join.

    The CLI cannot manufacture this context from an observation flag. The
    assembler supplies the actual hash-pinned reports after its strict producer,
    consumer, policy, download and proof-artifact joins. This second check binds
    that qualified archive to the retained failed source lane and its full scope.
    """
    contract = row.get('presentation_superset_contract_review', {})
    require(contract.get('protocol') == GRAPHICAL_PROTOCOL and source == GRAPHICAL_SOURCE
            and all(key in contract for key in ('original_graphical_review', 'original_step_review'))
            and row.get('status') == 'failed' and row.get('executed_source_commit') == source
            and row.get('independent_complete_input_review') is True,
            'only the independently reviewed actual R2 graphical failure can receive this disposition')
    require(isinstance(context, dict) and all(key in context for key in
            ('selected', 'byte_review', 'consumer_review', 'presentation_review', 'verified_review_sha256')),
            'complete independently qualified selected portable context required')
    selected = context['selected']
    byte_review, consumer, proof = (context[name] for name in ('byte_review', 'consumer_review', 'presentation_review'))
    require(all(r.get('status') == 'passed' and r.get('executed_source_commit') == source
                and r.get('independent_complete_input_review') is True for r in (producer_row, consumer_row)),
            'both complete source-matched portable observations are required')
    require(selected.get('status') == 'qualified-selected'
            and selected.get('presentation_policy') == 'existing-absence-bounds-v1'
            and byte_review.get('presentation_policy', {}).get('id') == selected['presentation_policy']
            and consumer.get('execution', {}).get('presentation_policy') == selected['presentation_policy'],
            'only the exact qualified policy1 archive can satisfy the graphical superset')
    require(byte_review.get('status') == 'PASS-BYTE-CUSTODY-ONLY'
            and consumer.get('status') == 'PASS-EXTRACTED-GRAPHICAL-SCOPE'
            and isinstance(proof, dict) and proof.get('status') == 'passed-focused-presentation-proof',
            'complete portable custody, consumer and presentation proof required')
    require(all(r.get('source_commit') == source and r.get('native_sha256') == GRAPHICAL_NATIVE
                for r in (byte_review, consumer, proof)) and selected['native_sha256'] == GRAPHICAL_NATIVE,
            'graphical superset source or native runtime differs')
    require(byte_review['archive'] == consumer['package_identity']
            and byte_review['archive']['archive_sha256'] == selected['archive_sha256']
            and byte_review['archive']['manifest_sha256'] == selected['manifest_sha256']
            and proof['engine_sha256'] == byte_review['engine_sha256']['Godot_v4.7-stable_win64_console.exe'],
            'graphical superset belongs to another selected archive, manifest or engine')
    for field, owner in (('independent_byte_review', producer_row),
                          ('independent_consumer_review', consumer_row),
                          ('independent_presentation_review', consumer_row)):
        path, expected = selected[field], selected[field + '_sha256']
        require(context['verified_review_sha256'].get(path) == expected and
                {'path': path, 'sha256': expected} in owner['evidence'],
                'graphical superset is missing a complete pinned independent review')
    original = pinned_graphical_json(repository, contract['original_graphical_review'], row)
    step = pinned_graphical_json(repository, contract['original_step_review'], row)
    require(original.get('schema') == 'cybersand.megaflora008.source-graphical-review.v1'
            and original.get('status') == 'FAIL-SOURCE-LIVING-GRAPHICAL'
            and original.get('source_commit') == source and original.get('platform') == 'windows'
            and original.get('native_sha256') == GRAPHICAL_NATIVE
            and str(original.get('workflow_run')) == '47628568126',
            'complete actual original Windows raw failure required; an API-only observation cannot close it')
    original_artifacts = [e for e in row['evidence'] if e.get('artifact_id') == int(original['artifact_id'])]
    require(len(original_artifacts) == 1 and original_artifacts[0].get('sha256') == original['artifact_sha256']
            and original_artifacts[0].get('run_id') == 47628568126
            and original_artifacts[0].get('job_id') == 146018856932,
            'original failed workflow, job and actual raw artifact must remain explicit')
    require(step.get('source_commit') == source and step.get('workflow_run') == 47628568126
            and step.get('job_id') == 146018856932
            and any(s.get('name') == 'Actual native recipe and graphical application qualification'
                    and s.get('status') == 'completed' and s.get('conclusion') == 'failure'
                    for s in step.get('steps', [])), 'actual original failed step receipt is missing')
    lane = original['lanes']['frames']
    failed_scenes = lane.get('original_deadline_failures', [])
    require(lane.get('status') == 'FAIL-SOURCE-GRAPHICAL-LANE' and bool(failed_scenes)
            and len(failed_scenes) == len(set(failed_scenes)) and set(failed_scenes) <= set(GRAPHICAL_SCENES)
            and lane.get('source_identity', {}).get('source_sha') == source
            and lane.get('source_identity', {}).get('native_sha256') == GRAPHICAL_NATIVE
            and lane.get('log_sha256') == original.get('archive_member_sha256', {}).get('evidence/app.log')
            and 'evidence/frames/megaflora-app-readback.json' in original.get('archive_member_sha256', {}),
            'original graphical deadline failure must be independently bound to actual raw log and readback')
    require(all(isinstance(original['archive_member_sha256'].get(path), str)
                and re.fullmatch(r'[0-9a-f]{64}', original['archive_member_sha256'][path]) for path in
                ('evidence/app.log', 'evidence/frames/megaflora-app-readback.json')),
            'actual original raw log and readback hashes are required')
    allowed_assertions = {'all selected landscapes exercised through actual native Workbench',
                          'real before/after graphical frames retained for each selected landscape'}
    allowed_assertions |= {f'ordinary Play evolves {4096 if sid.endswith(("redwood-valley", "redwood-ravine")) else 2048} native ticks: {sid}'
                           for sid in failed_scenes}
    require(set(lane.get('source_assertion_failures', [])) <= allowed_assertions
            and all(line in {'ART_UNDO_CHECK ' + label + ' false' for label in allowed_assertions}
                    for line in lane.get('failed_log_assertions', [])),
            'an unrelated original source assertion cannot receive the presentation disposition')
    allowed_failures = {'Source assertions report failure', 'Actual landscape population differs',
                        'Raw source assertion failures are present'}
    allowed_failures |= {'Incomplete registered population: ' + field for field in
                         ('landscapes', 'frames', 'comparison_frames', 'workbench_frame_observations')}
    allowed_failures |= {'Original graphical deadline failed: ' + sid for sid in failed_scenes}
    require(set(lane.get('failures', [])) <= allowed_failures,
            'an unrelated original source or graphical failure cannot be silently waived')
    require(consumer.get('original_deadline_failures') == [] and consumer.get('failures') == []
            and consumer.get('display', '').lower() != 'headless' and consumer.get('native_backend') is True
            and len(consumer.get('verified_frames', [])) == 16,
            'full displayed consumer, sixteen captures and all original deadlines required')
    scenes = consumer.get('scenes', [])
    require(len(scenes) == 8 and {r.get('scene') for r in scenes} == set(GRAPHICAL_SCENES),
            'all eight distinct original Living Landscapes are required')
    windows = []
    for scene in scenes:
        sid, timing = scene['scene'], scene['timing']
        ticks = 4096 if sid.endswith(('redwood-valley', 'redwood-ravine')) else 2048
        deadline = 1200 if ticks == 4096 else 600
        elapsed = timing.get('elapsed_seconds')
        require(timing.get('completed_window') is True and type(timing.get('semantic_ticks')) is int
                and timing['semantic_ticks'] >= ticks and timing.get('target_semantic_ticks') == ticks
                and type(elapsed) in (int, float) and math.isfinite(elapsed) and 0 < elapsed <= deadline
                and timing.get('historical_deadline_seconds') == deadline
                and timing.get('historical_deadline_passed') is True
                and scene.get('original_deadline_seconds') == deadline
                and scene.get('original_deadline_passed') is True,
                'every complete original graphical window must retain its original deadline')
        cut, reopen, post = (scene.get(key, {}) for key in ('cut', 'authored_reopen', 'post_reopen_evolution'))
        require(cut.get('undo_restored_material') is True and type(cut.get('before_material')) is int
                and 167 <= cut['before_material'] <= 197 and cut.get('after_material') == 0,
                'meaningful botanical erasing and exact Undo required for every landscape')
        require(reopen.get('request_applied') is True and type(reopen.get('request_serial')) is int
                and reopen['request_serial'] > 0 and reopen['request_serial'] == reopen.get('applied_request_serial')
                and type(reopen.get('world_generation')) is int and reopen['world_generation'] > 0
                and reopen.get('native_tick') == 0 and post.get('world_generation') == reopen['world_generation']
                and post.get('native_backend') == 'CyberNativeCellWorld',
                'actual authored reopening and its native generation are required')
        require(post.get('requested_ticks') == 128 and type(post.get('first_tick')) is int
                and type(post.get('last_tick')) is int and post['last_tick'] - post['first_tick'] >= 128
                and post.get('watchdog_seconds') == 120 and type(post.get('elapsed_seconds')) in (int, float)
                and math.isfinite(post['elapsed_seconds']) and 0 < post['elapsed_seconds'] <= 120
                and post.get('biological_population_changed') is True
                and post.get('exact_live_state_continuation_claimed') is False,
                'all 128 actual native post-reopen updates and original watchdog are required')
        for census in (post['counts_before'], post['counts_after']):
            counts = census.get('counts', [])
            require(len(counts) == 198 and all(type(n) is int and n >= 0 for n in counts)
                    and sum(counts) == math.prod(GRAPHICAL_SCENES[sid])
                    and type(census.get('megaflora_cells')) is int
                    and sum(counts[167:198]) == census.get('megaflora_cells') > 0,
                    'complete native biological census required after authored reopening')
        require(post['counts_before']['counts'][167:198] != post['counts_after']['counts'][167:198],
                'post-reopen biology must actually change')
        windows.append({'scene': sid, 'semantic_ticks': timing['semantic_ticks'],
                        'elapsed_seconds': elapsed, 'original_deadline_seconds': deadline,
                        'post_reopen_ticks': post['last_tick'] - post['first_tick']})
    pixels, abba = proof.get('pixels', {}), proof.get('abba', {})
    require(pixels.get('status') == abba.get('status') == 'passed'
            and len(pixels.get('original_exact_raw_pairs', [])) == 19
            and len(pixels.get('original_exact_hdr_pairs', [])) == 7
            and pixels.get('lossless_observer_self_test', {}).get('ok') is True
            and pixels['lossless_observer_self_test'].get('pixels') == 10
            and pixels['lossless_observer_self_test'].get('differences') == []
            and pixels['lossless_observer_self_test'].get('error') == '',
            'all original pixel and lossless HDR proof populations are mandatory')
    runs = abba.get('runs', [])
    require(len(runs) == 4 and all(type(r.get('order')) is int for r in runs)
            and [(r.get('role'), r['order']) for r in runs] ==
            [('control', 0), ('candidate', 1), ('candidate', 2), ('control', 3)]
            and abba.get('candidate_deadline_outcomes') == [True, True]
            and all(type(v) is bool for v in abba['candidate_deadline_outcomes'])
            and abba.get('original_deadline_seconds') == 1200
            and type(abba.get('candidate_over_control_elapsed')) in (int, float)
            and 0 < abba['candidate_over_control_elapsed'] < 1,
            'complete actual original-deadline matched ABBA proof required')
    return {'protocol': GRAPHICAL_PROTOCOL, 'source_commit': source,
            'native_sha256': GRAPHICAL_NATIVE, 'presentation_policy': selected['presentation_policy'],
            'selected_archive_sha256': selected['archive_sha256'], 'selected_manifest_sha256': selected['manifest_sha256'],
            'original_raw_failure_artifact': original_artifacts[0],
            'original_deadline_failures': failed_scenes, 'qualified_windows': windows,
            'qualified_review_sha256': context['verified_review_sha256'],
            'producer_artifact': selected['producer_artifact'], 'consumer_artifact': selected['consumer_artifact'],
            'presentation_artifacts': selected['presentation_artifacts'],
            'original_status': 'failed', 'default_policy_declared_passed': False,
            'original_workflow_relabelled_as_success': False, 'other_requirement_waived': False}


def performance_contract_review(value):
    """Join actual full-cost evidence without relabelling the red original job.

    The independent raw reducers supply the observations; this admission join
    verifies complete populations and keeps fixed delayed timing separate from
    observation-derived scientific protocol B.
    """
    require(isinstance(value, dict) and value.get('protocol') == PERFORMANCE_PROTOCOL,
            'explicit prospective predecessor cost registration required')
    exact = {
        'original_requirement_outcome': 'FAIL', 'original_process_receipts': 47,
        'original_native_processes': 42, 'original_scale_windows_complete': 25,
        'original_wake_observer_windows_complete': 1, 'original_complete_predecessor_pairs': 6,
        'original_predecessor_rested_windows_complete': 2,
        'original_candidate_executable_evidence_scope': 'producer build and execution receipts; executable bytes not retained',
        'original_candidate_native_budget_seconds': 600, 'original_predecessor_native_budget_seconds': 600,
        'cost_control_source': '19f98ffbfe9d7c3d4678943a64269ac4a0f7d31d',
        'cost_workers': [1, 4], 'cost_full_updates': 49152, 'cost_fixed_cut_before_tick': 32768,
        'cost_matched_recovery_updates': 8193, 'cost_timing_processes': 8, 'cost_witness_processes': 4,
        'literal_quiet_updates_per_witness': 256, 'cost_candidate_native_budget_seconds': 600,
        'cost_predecessor_native_budget_seconds': 600, 'cost_cut_selection': 'registered-fixed-delay',
        'cost_is_observation_derived_protocol_b': False, 'cost_primary_timing_contains_literal_witness': False,
        'cost_all_growth_quiet_and_recovery_intervals_retained': True,
        'same_authored_recipe_and_requested_windows_verified': True,
        'cost_actual_source_binary_and_raw_input_custody_verified': True,
        'same_source_timing_witness_and_worker_semantics_exact': True,
        'all_unfavorable_cost_ratios_retained': True, 'new_predecessor_numeric_threshold': None,
        'other_original_failures_waived': False, 'biology_changed_for_qualification': False,
    }
    for key, expected in exact.items():
        observed = value.get(key)
        require(key in value and type(observed) is type(expected) and observed == expected,
                'prospective predecessor cost predicate differs: ' + key)
    refusals = value.get('original_fixed_time_refusals', [])
    require(isinstance(refusals, list) and all(isinstance(r, dict) for r in refusals)
            and [r.get('workers') for r in refusals] == [1, 4],
            'both original predecessor refusals must remain')
    for refusal in refusals:
        require(refusal.get('completed_updates') == 8191 and refusal.get('cut_events') == 0
                and type(refusal.get('active_blocks_after')) is int and refusal['active_blocks_after'] > 0
                and refusal.get('message') == 'MEGAFLORA_SCALE_FAIL rested cut fixture has not reached sleep',
                'only the actual fixed-time rest refusal can receive this disposition')
    costs = value.get('reported_costs', [])
    require(isinstance(costs, list) and all(isinstance(r, dict) for r in costs)
            and [r.get('workers') for r in costs] == [1, 4], 'both actual predecessor cost populations are required')
    for row in costs:
        require(isinstance(row.get('phases'), dict) and set(row['phases']) == set(PERFORMANCE_COST_PHASES),
                'complete elapsed, active, quiet and recovery cost phases required')
        for phase in row['phases'].values():
            require(isinstance(phase, dict), 'reported cost phase must be an object')
            for key in ('candidate_over_predecessor_elapsed', 'candidate_over_predecessor_p99'):
                ratio = phase.get(key)
                require(type(ratio) in (int, float) and math.isfinite(ratio) and ratio > 0,
                        'actual favorable and unfavorable predecessor ratios must be reported')


def forest_control_review(value, source, evidence):
    """Keep original censoring while admitting fully observed matched controls."""
    require(isinstance(value, dict) and value.get('protocol') == FOREST_PROTOCOL,
            'explicit largest-forest extended-control registration required')
    exact = {
        'candidate_source': source, 'control_source': '867b31fcb3bee9a7b092e74641e30053fe1bb27a',
        'original_requirement_outcome': 'FAIL', 'case': 'botanical-forest-8192x1024',
        'width': 8192, 'height': 1024, 'planned_updates': 32768, 'workers': [1, 2, 4, 6],
        'original_native_budget_seconds': 600, 'extended_control_native_budget_seconds': 3600,
        'candidate_native_deadline_seconds': 600, 'original_native_processes': 16,
        'extended_native_processes': 16, 'same_host_within_each_extended_abba': True,
        'all_actual_source_controller_and_raw_inputs_authenticated': True,
        'original_binary_evidence_scope': 'producer build and execution receipts; executable bytes not retained',
        'extended_actual_binary_bytes_authenticated': True,
        'complete_semantics_recipe_census_events_and_state_equal': True,
        'original_candidate_and_control_prefixes_linked_to_extended_signatures': True,
        'original_censored_durations_used_as_completed_runtimes': False,
        'original_600_second_control_results_replaced': False,
        'frozen_extended_reader_owner_adjudication_required': True,
        'all_host_provenance_and_unfavorable_ratios_retained': True,
        'native_timer_or_biology_changed': False, 'new_relative_speedup_threshold': None,
        'other_original_failures_waived': False,
    }
    for key, expected in exact.items():
        observed = value.get(key)
        require(key in value and type(observed) is type(expected) and observed == expected,
                'largest-forest predicate differs: ' + key)
    require(all(type(worker) is int for worker in value['workers']),
            'largest-forest worker identities must be integers')
    original_id = value.get('original_artifact_id')
    groups = value.get('extended_groups', [])
    require(type(original_id) is int and original_id > 0 and isinstance(groups, list)
            and all(isinstance(g, dict) and type(g.get('workers')) is int for g in groups)
            and [g.get('workers') for g in groups] == [1, 2, 4, 6],
            'all four extended worker cohorts must be retained')
    artifact_ids = [original_id] + [g.get('artifact_id') for g in groups]
    require(all(type(i) is int and i > 0 for i in artifact_ids)
            and len(set(artifact_ids)) == 5
            and all(any(e.get('artifact_id') == i for e in evidence) for i in artifact_ids),
            'original and all four extended artifacts require authenticated evidence')
    order = ['control', 'candidate', 'candidate', 'control']
    originals = value.get('original_windows', [])
    require(isinstance(originals, list) and all(isinstance(r, dict)
            and type(r.get('workers')) is int and type(r.get('sequence')) is int for r in originals)
            and [(r.get('workers'), r.get('sequence'), r.get('role')) for r in originals] ==
            [(w, i, role) for w in (1, 2, 4, 6) for i, role in enumerate(order)],
            'complete original sixteen-window ABBA population required')
    censored = 0
    for row in originals:
        seconds, ticks = row.get('native_seconds'), row.get('completed_updates')
        require(type(seconds) in (int, float) and math.isfinite(seconds) and seconds > 0
                and type(ticks) is int and 0 < ticks <= 32768
                and type(row.get('process_returncode')) is int
                and row.get('process_returncode') in (0, 2)
                and row.get('timed_out') is False,
                'original actual interval or natural process observation missing')
        if row.get('censored') is True:
            require(row['role'] == 'control' and ticks < 32768 and seconds >= 600
                    and row.get('censoring_reason') == 'native-budget-exhausted'
                    and row['process_returncode'] == 2,
                    'only original native-budget control censoring can be supplemented')
            censored += 1
        else:
            require(row.get('censored') is False and ticks == 32768 and seconds <= 600
                    and row['process_returncode'] == 0,
                    'every original candidate must complete within its unchanged deadline')
    require(censored > 0, 'a failed original row needs its actual censored control observations')
    for group in groups:
        require(isinstance(group.get('hardware'), dict) and bool(group['hardware'])
                and isinstance(group.get('windows'), list) and len(group['windows']) == 4
                and all(isinstance(r, dict) and type(r.get('sequence')) is int for r in group['windows'])
                and [(r.get('sequence'), r.get('role')) for r in group['windows']] == list(enumerate(order)),
                'each extended cohort needs its same-host complete ABBA observation')
        for row in group['windows']:
            seconds = row.get('native_seconds')
            require(type(seconds) in (int, float) and math.isfinite(seconds) and seconds > 0
                    and seconds <= (600 if row['role'] == 'candidate' else 3600)
                    and row.get('completed_updates') == 32768 and row.get('censored') is False
                    and type(row.get('process_returncode')) is int and row.get('process_returncode') == 0
                    and row.get('timed_out') is False,
                    'extended controls must complete and candidates must retain the original deadline')
        phases = group.get('reported_costs', {})
        require(isinstance(phases, dict) and set(phases) == {'full', 'active', 'rest'},
                'all full, active and resting extended costs must remain visible')
        for phase in phases.values():
            require(isinstance(phase, dict), 'extended phase costs must be an object')
            for key in ('candidate_over_control_elapsed', 'candidate_over_control_p99'):
                ratio = phase.get(key)
                require(type(ratio) in (int, float) and math.isfinite(ratio) and ratio > 0,
                        'retain actual favorable and unfavorable extended ratios')
        elapsed = {role: sum(r['native_seconds'] for r in group['windows'] if r['role'] == role)
                   for role in ('control', 'candidate')}
        require(math.isclose(phases['full']['candidate_over_control_elapsed'],
                             elapsed['candidate'] / elapsed['control'], rel_tol=1e-9),
                'reported full extended ratio differs from actual paired elapsed observations')


def git(repository, *args):
    return subprocess.check_output(['git', *args], cwd=repository)


def read_tracked(repository, path):
    """Sparse checkout does not remove a retained historical obligation."""
    return git(repository, 'show', 'HEAD:' + path)


def source_binding(repository, source, row):
    executed = row.get('executed_source_commit')
    require(isinstance(executed, str) and admission.SHA.fullmatch(executed),
            row['id'] + ' needs the actual executed implementation source')
    if executed == source:
        return {'kind': 'exact-source', 'executed_source_commit': executed,
                'evaluated_source_commit': source}
    paths = NATIVE_REUSE.get(row['id'])
    require(paths is not None, row['id'] + ' cannot inherit a differently sourced pass')
    require(row.get('independent_complete_input_review') is True,
            'native reuse needs an independent review of all actual execution inputs')
    identities = {}
    for path in paths:
        left = git(repository, 'rev-parse', executed + ':' + path).decode().strip()
        right = git(repository, 'rev-parse', source + ':' + path).decode().strip()
        require(left == right, 'affected input changed: ' + path)
        identities[path] = left
    return {'kind': 'identical-relevant-native-inputs', 'executed_source_commit': executed,
            'evaluated_source_commit': source, 'git_input_identities': identities,
            'execution_relabelled': False,
            'apparatus_custody': 'The cited independent review retains the original apparatus, compiler and raw input hashes.'}


def observation(repository, source, value):
    row = deepcopy(value)
    require(isinstance(row, dict) and isinstance(row.get('id'), str), 'typed requirement identity required')
    require(row.get('status') in admission.STATES, 'unknown current observation state')
    require(isinstance(row.get('reason'), str) and row['reason'], 'actual finding reason required')
    evidence = row.get('evidence', [])
    require(isinstance(evidence, list), 'evidence must be a list')
    executed_failure = row['status'] == 'failed' and row.get('executed_source_commit') is not None
    if row['status'] == 'passed' or executed_failure:
        require(evidence, 'a pass or executed failure requires explicit independently reviewed evidence')
        for item in evidence:
            require(isinstance(item, dict) and isinstance(item.get('sha256'), str)
                    and re.fullmatch(r'[0-9a-f]{64}', item['sha256'])
                    and any(isinstance(item.get(key), str) and item[key].strip() for key in ('url', 'path')),
                    'evidence identity or digest missing')
            for key in ('artifact_id', 'run_id', 'run_attempt', 'job_id'):
                require(key not in item or type(item[key]) is int and item[key] > 0,
                        'evidence execution identity invalid: ' + key)
    if row['status'] == 'passed':
        require(not (row['id'] == GRAPHICAL_REQUIREMENT and source == GRAPHICAL_SOURCE),
                'the actual R2 original Windows graphical failure must remain failed; use its qualified presentation disposition')
        row['source_binding'] = source_binding(repository, source, row)
        if row['id'] == PERFORMANCE_SUCCESSOR:
            require(row.get('independent_complete_input_review') is True,
                    'prospective performance admission needs independent complete input review')
            performance_contract_review(row.get('contract_review'))
    elif row.get('executed_source_commit') is not None:
        # Old failures remain in their own evidence population; they must not be
        # presented as newly executed source results after an implementation fix.
        row['source_binding'] = source_binding(repository, source, row)
    if row['id'] == FOREST_REQUIREMENT and 'extended_control_contract_review' in row:
        require(row['status'] == 'failed' and row.get('executed_source_commit') == source
                and row.get('independent_complete_input_review') is True
                and row.get('source_binding', {}).get('kind') == 'exact-source',
                'original largest-forest failure must remain independently evidenced at the final source')
        forest_control_review(row['extended_control_contract_review'], source, evidence)
    row['evaluated_source_commit'] = source
    return row


def build(repository, source, observed, historical_bytes=None, previous_bytes=None, adoption_bytes=None,
          qualified_portable_context=None):
    require(isinstance(source, str) and admission.SHA.fullmatch(source), 'full selected source required')
    require(git(repository, 'cat-file', '-t', source).strip() == b'commit', 'selected source is not a commit')
    if historical_bytes is None:
        historical_bytes = read_tracked(repository,
            'docs/audits/material-renaissance-admission-closure-003/historical-admission-register.json')
    if previous_bytes is None:
        previous_bytes = read_tracked(repository,
            'docs/audits/material-renaissance-admission-closure-003/final-qualification-register.json')
    require(hashlib.sha256(historical_bytes).hexdigest() == closure_register.HISTORICAL_SHA256,
            'original historical register bytes changed')
    require(hashlib.sha256(previous_bytes).hexdigest() == performance_closure_register.PREVIOUS_SHA256,
            'closure 003 final register bytes changed')
    if adoption_bytes is None:
        adoption_bytes = git(repository, 'show', ADOPTION_007_SOURCE + ':' + ADOPTION_007_PATH)
    require(hashlib.sha256(adoption_bytes).hexdigest() == ADOPTION_007_SHA256,
            'retained Megaflora 007 admission register bytes changed')
    adoption = json.loads(adoption_bytes)
    historical, previous = json.loads(historical_bytes), json.loads(previous_bytes)
    originals = historical['requirements']
    require(len(originals) == len({r['id'] for r in originals}) == 45,
            'all 45 unique original identities are required')
    require(sum(r['required_for_hosted_admission'] for r in originals) == 37,
            'all 37 original mandatory requirements are required')
    prior = {r['id']: r for r in previous['requirements']}
    require(set(prior) == {r['id'] for r in originals}, 'closure 003 omitted an original requirement')
    allowed = set(prior) | set(EXTRA_REQUIREMENTS)
    fresh = {}
    for value in observed:
        row = observation(repository, source, value)
        require(row['id'] in allowed and row['id'] not in fresh,
                'unknown or duplicate observation: ' + row['id'])
        if 'required_for_hosted_admission' in row:
            required = prior.get(row['id'], {}).get('required_for_hosted_admission', True)
            require(row['required_for_hosted_admission'] == required, 'mandatory scope changed')
        if row['id'] == 'original-early-cut-rest-precondition':
            require(row['status'] != 'passed',
                    'original fixed-time global-rest failure cannot be relabelled; use the prospective successor disposition')
        fresh[row['id']] = row

    def current(identity):
        return fresh.get(identity, {'id': identity, 'status': 'incomplete',
            'reason': 'No complete current-source observation supplied; previous outcomes are retained without transfer.',
            'evaluated_source_commit': source, 'executed_source_commit': None, 'evidence': []})

    extras = [dict(current(identity), required_for_hosted_admission=True,
                   admission_disposition='satisfied' if current(identity)['status'] == 'passed' else 'unresolved')
              for identity in EXTRA_REQUIREMENTS]
    graphical = next(row for row in extras if row['id'] == GRAPHICAL_REQUIREMENT)
    if 'presentation_superset_contract_review' in graphical:
        require(graphical['status'] == 'failed' and graphical.get('executed_source_commit') == GRAPHICAL_SOURCE
                and graphical.get('independent_complete_input_review') is True,
                'a presentation disposition must retain the independently reviewed actual source failure')
        if qualified_portable_context is not None:
            graphical['qualified_presentation_superset'] = presentation_superset_review(
                repository, source, graphical, current('portable-windows-producer'),
                current('portable-windows-independent-consumer'), qualified_portable_context)
            graphical['admission_disposition'] = 'satisfied-by-qualified-source-matched-presentation-superset'
            graphical['original_workflow_relabelled_as_success'] = False
            graphical['default_presentation_policy_pass_claimed'] = False
    successors_complete = all(current(identity)['status'] == 'passed' for identity in SUCCESSORS)
    performance_complete = successors_complete and current(PERFORMANCE_SUCCESSOR)['status'] == 'passed'
    rows = []
    for original in originals:
        require(prior[original['id']]['historical_requirement'] == original,
                'historical verdict differs between preserved registers')
        row = dict(current(original['id']), required_for_hosted_admission=original['required_for_hosted_admission'],
                   historical_requirement=deepcopy(original),
                   previous_closure_requirement=deepcopy(prior[original['id']]))
        row['admission_disposition'] = 'satisfied' if row['status'] == 'passed' else 'unresolved'
        if original['id'] == 'original-early-cut-rest-precondition' and successors_complete:
            row['status'] = 'failed'
            row['admission_disposition'] = 'satisfied-by-authorized-prospective-successors'
            row['reason'] = 'Original fixed-time global-rest requirement remains FAIL; current-source A/B and cross-platform parity separately satisfy the owner-preserved prospective contract.'
            row['prospective_successor_ids'] = sorted(SUCCESSORS)
            row['historical_failure_relabelled'] = False
        if original['id'] == 'botanical-original-costs' and performance_complete:
            require(row['status'] == 'failed' and row.get('executed_source_commit') == source
                    and row.get('independent_complete_input_review') is True
                    and row.get('source_binding', {}).get('kind') == 'exact-source'
                    and bool(row.get('evidence')),
                    'actual final-source original cost failure must remain independently evidenced')
            row['admission_disposition'] = 'satisfied-by-authorized-prospective-performance-contract'
            row['reason'] = 'Original complete cost campaign remains FAIL only at its recorded fixed-time rest precondition. The explicitly registered 008 performance disposition separately requires complete original populations, actual full-cost predecessor measurements and independently qualified scientific A/B maturity.'
            row['prospective_performance_successor_id'] = PERFORMANCE_SUCCESSOR
            row['prospective_performance_protocol'] = PERFORMANCE_PROTOCOL
            row['historical_failure_relabelled'] = False
            row['original_workflow_relabelled_as_success'] = False
        if original['id'] == FOREST_REQUIREMENT and 'extended_control_contract_review' in row:
            row['admission_disposition'] = 'satisfied-by-authorized-extended-control-composite'
            row['reason'] = 'Original largest-forest control censoring and the failed job remain unchanged. All sixteen original windows and all sixteen separately registered matched extended windows are authenticated; every candidate completes all 32768 updates within the original 600-second deadline.'
            row['historical_failure_relabelled'] = False
            row['original_workflow_relabelled_as_success'] = False
            row['prospective_extended_control_protocol'] = FOREST_PROTOCOL
        if original['id'] == 'final-runtime-lfs-publication' and row['status'] != 'passed':
            row['publication_stage_disposition'] = 'not-executed-under-explicit-draft-hold-and-no-production-pointer-change-direction'
            row['original_mandatory_requirement_remains_unfinished'] = True
            row['implementation_regression_claimed'] = False
            row['runtime_publication_authorized'] = False
        rows.append(row)
    blocked = [r['id'] for r in rows if r['required_for_hosted_admission'] and r['admission_disposition'] == 'unresolved']
    blocked += [r['id'] for r in extras if r['admission_disposition'] == 'unresolved']
    current_stage_blocked = [identity for identity in blocked if identity != 'final-runtime-lfs-publication']
    runtime_ids = ('windows-build', 'linux-build', 'windows-msvc', 'native-exactness',
                   'source-bound-desktop-runtime-custody', 'linux-application', 'windows-application',
                   'linux-legacy-application', 'windows-legacy-application', 'windows-package',
                   'windows-assembly', 'windows-independent-extraction',
                   'independent-desktop-application-byte-review', 'independent-sealed-owner-archive-byte-review',
                   'frozen-publication-source-contract', 'source-dependent-reciprocal-consumers',
                   'portable-windows-producer', 'portable-windows-independent-consumer',
                   'living-landscapes-linux-graphical', 'living-landscapes-windows-graphical')
    runtime_rows = {identity: current(identity)['status'] for identity in runtime_ids}
    dispositions = {r['id']: r['admission_disposition'] for r in rows + extras}
    runtime_dispositions = {identity: dispositions[identity] for identity in runtime_ids}
    return {
        'schema': SCHEMA, 'mission': 'MEGAFLORA-DEFINITIVE-COMPLETION-008',
        'source_commit': source, 'source_tree': git(repository, 'rev-parse', source + '^{tree}').decode().strip(),
        'disposition': 'Draft/HOLD', 'requirements': rows, 'additional_requirements': extras,
        'original_requirement_count': 45, 'original_mandatory_requirement_count': 37,
        'additional_mandatory_requirement_count': len(extras),
        'historical_register_sha256': closure_register.HISTORICAL_SHA256,
        'previous_closure_register_sha256': performance_closure_register.PREVIOUS_SHA256,
        'retained_megaflora_007_register': {
            'source_commit': ADOPTION_007_SOURCE, 'path': ADOPTION_007_PATH,
            'sha256': ADOPTION_007_SHA256, 'record': adoption,
            'scope': 'Immutable earlier register, including then-current unfinished outcomes and rejected candidates. Current 008 status is determined separately.',
        },
        'megaflora_007_requirement_mapping': {
            'successors.A': 'scientific-successor-a',
            'successors.B': 'scientific-successor-b',
            'scientific_acceptance': 'linux-windows-scientific-parity',
            'current_ordinary_tail': 'ordinary-material-tail',
            'unrelated_gates.windows_graphical': 'living-landscapes-windows-graphical',
            'unrelated_gates.portable_windows': ['portable-windows-producer', 'portable-windows-independent-consumer'],
        },
        'status_counts': dict(sorted(Counter(r['status'] for r in rows + extras).items())),
        'blocking_requirements': blocked, 'mandatory_requirements_satisfied': not blocked,
        'current_requested_draft_stage_blocking_requirements': current_stage_blocked,
        'current_requested_draft_stage_requirements_satisfied': not current_stage_blocked,
        'deferred_runtime_publication': {
            'original_requirement_id': 'final-runtime-lfs-publication',
            'required_for_original_hosted_admission': True,
            'current_instruction': 'Do not merge, mark Ready, alter production runtime pointers without authorisation or claim physical owner acceptance.',
            'actual_publication_claimed': current('final-runtime-lfs-publication')['status'] == 'passed',
            'authorized_by_current_mandate': False,
            'candidate_runtime_evidence_prerequisites': runtime_rows,
            'candidate_runtime_evidence_prerequisite_dispositions': runtime_dispositions,
            'candidate_runtime_evidence_prerequisites_satisfied': all(v != 'unresolved' for v in runtime_dispositions.values()),
            'candidate_evidence_is_runtime_pointer_publication': False,
            'other_admission_blockers_remain_separate': True,
        },
        'prospective_scientific_authority': deepcopy(AUTHORITY),
        'prospective_performance_authority': deepcopy(PERFORMANCE_AUTHORITY),
        'prospective_largest_forest_authority': deepcopy(FOREST_AUTHORITY),
        'source_matched_graphical_superset_authority': deepcopy(GRAPHICAL_AUTHORITY),
        'historical_outcomes_rewritten': False, 'physical_owner_acceptance': False,
        'production_runtime_publication_authorized': False, 'automatic_merge_authorized': False,
        'ready_promotion_authorized': False,
        'scope': 'All original 45 requirements remain. Fixed-time global-rest science uses the authorised A/B disposition. The advisory predecessor-cost precondition requires its separate complete original/full-cost disposition; science alone cannot close it. Original largest-forest control censoring remains failed and can receive a separate authenticated all-worker extended-control composite while every candidate retains 600 seconds. The actual R2 original Windows graphical failure remains failed; its same-source selected presentation archive can satisfy a separate complete eight-scene/pixel/HDR/ABBA superset. No numeric performance, candidate deadline, graphical population, portable or publication failure is waived.',
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--repository', type=Path, default=ROOT)
    parser.add_argument('--source', required=True)
    parser.add_argument('--observations', type=Path)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--enforce', action='store_true')
    args = parser.parse_args()
    require(not args.output.exists(), 'choose a new output; preserve earlier snapshots')
    observed = json.loads(args.observations.read_text()) if args.observations else []
    result = build(args.repository, args.source, observed)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2) + '\n', encoding='utf-8')
    print(json.dumps({k: result[k] for k in ('source_commit', 'original_requirement_count',
        'original_mandatory_requirement_count', 'blocking_requirements')}))
    if args.enforce and not result['mandatory_requirements_satisfied']:
        raise SystemExit(1)


if __name__ == '__main__':
    main()
