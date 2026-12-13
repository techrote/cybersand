#!/usr/bin/env python3
"""Compare unchanged lexical retrieval with the source-bound adapter.

Current, historical and retained ULTIMA development fixtures are reported as
separate populations. Canonical recall never establishes factual correctness.
"""
from __future__ import annotations

import argparse
import contextlib
import hashlib
import io
import json
from pathlib import Path
import subprocess
import tempfile
import time

try:
    from . import retrieval_eval as baseline, knowledge_retrieval as proposed
except ImportError:
    import retrieval_eval as baseline
    import knowledge_retrieval as proposed

SUITES = {
    'current': ('docs/reference/retrieval-questions.json', False, 'current-development'),
    'challenges': ('docs/reference/retrieval-challenges.json', False, 'current-development'),
    'owner-intent': ('docs/reference/owner-intent-retrieval-questions.json', False, 'current-development'),
    'historical': ('docs/history/engineering/retrieval-questions.json', True, 'historical-development'),
    'ultima-frozen32': ('tools/docs/fixtures/ultima_frozen32.json', False, 'legacy-development'),
    'ultima-development36': ('tools/docs/fixtures/ultima_development36.json', False, 'legacy-development'),
}
LEGACY_SEALS = {
    'ultima-frozen32': '21f22c828f89e422722527cbdff0132d7871815783ed8a25a101f4f8fbfbee3f',
    'ultima-development36': 'cc3d38409ea132abc1e695830c5a9289badb5cc140fc423a144da53ffaaf084f',
}


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def metrics(rows):
    ranks = [r['canonical_rank'] for r in rows]
    return {'questions': len(rows), 'top1': sum(r == 1 for r in ranks),
            'top3': sum(r is not None and r <= 3 for r in ranks),
            'top5': sum(r is not None and r <= 5 for r in ranks),
            'mrr_at_5': round(sum(1/r if r else 0 for r in ranks)/len(ranks), 4) if ranks else 0.0}


def compact_hit(hit):
    return {key: hit[key] for key in ('rank', 'score', 'path', 'heading', 'part', 'authority', 'source_reference') if key in hit} | {
        'context_sha256': hit.get('context_sha256') or hashlib.sha256(hit['text'].encode()).hexdigest()}


def validate_questions(questions, *, require_scope=False):
    if not isinstance(questions, list) or not questions or not all(isinstance(q, dict) for q in questions):
        raise ValueError('Questions must be a nonempty array')
    ids = [q.get('id') for q in questions]
    if any(not isinstance(i, str) or not i for i in ids) or len(ids) != len(set(ids)):
        raise ValueError('Question IDs must be nonempty and unique')
    for row in questions:
        for key in ('canonical', 'facts'):
            if not isinstance(row.get(key), list) or not row[key] or not all(isinstance(v, str) and v for v in row[key]):
                raise ValueError('Each question requires nonempty ' + key + ' strings')
        if not isinstance(row.get('query'), str) or not row['query'].strip():
            raise ValueError('Each question requires a nonempty query')
        if require_scope and type(row.get('historical')) is not bool:
            raise ValueError('Every holdout question requires explicit historical scope')


def run(root: Path, output: Path, contexts=False, suites=None):
    root, output = root.resolve(), output.resolve()
    proposed.validate_output_path(root, output)
    output.mkdir(parents=True, exist_ok=True)
    reports, identities, retrievers = [], {}, {}
    for name in suites or list(SUITES):
        relative, historical, population = SUITES[name]
        fixture = root/relative
        if not fixture.is_file():
            reports.append({'suite': name, 'fixture': relative, 'population': population,
                            'status': 'unavailable', 'reason': 'fixture-not-present', 'metrics': None})
            continue
        if name in LEGACY_SEALS and sha(fixture) != LEGACY_SEALS[name]:
            raise ValueError('Retained ULTIMA fixture bytes changed: ' + name)
        questions = proposed.read_json(fixture)['questions']
        validate_questions(questions)
        if historical not in retrievers:
            retrievers[historical] = proposed.Retriever(root, historical=historical)
        retriever = retrievers[historical]
        identities['historical' if historical else 'current'] = retriever.identity
        with tempfile.TemporaryDirectory(prefix='knowledge-eval-') as temporary:
            raw, candidate_path = Path(temporary)/'lexical.json', Path(temporary)/'reference.json'
            started = time.perf_counter()
            with contextlib.redirect_stdout(io.StringIO()):
                baseline.evaluate(root, fixture, raw, 5, 420, historical)
            elapsed = time.perf_counter()-started
            original = proposed.read_json(raw)
            proposed.evaluate(retriever, fixture, candidate_path, 5, True)
            candidate = proposed.read_json(candidate_path)
            if contexts:
                for target in [output/(name+'-lexical.json'), output/(name+'-lexical.contexts.md'), output/(name+'-reference.json')]:
                    proposed.validate_output_path(root, target, fixture)
                (output/(name+'-lexical.json')).write_bytes(raw.read_bytes())
                (output/(name+'-lexical.contexts.md')).write_bytes(raw.with_suffix('.contexts.md').read_bytes())
                (output/(name+'-reference.json')).write_bytes(candidate_path.read_bytes())
            if [r['id'] for r in original['results']] != [r['id'] for r in candidate['results']]:
                raise ValueError('Evaluation changed question order or population')
            rows = [{'id': old['id'], 'original_rank': old['canonical_rank'], 'reference_rank': new['canonical_rank'],
                     'unavailable_canonical_routes': [p for p in old['canonical'] if p not in retriever.documents],
                     'original_hits': [compact_hit(h) for h in old['hits']],
                     'reference_hits': [compact_hit(h) for h in new['hits']]}
                    for old, new in zip(original['results'], candidate['results'])]
            report = {'suite': name, 'fixture': relative, 'fixture_sha256': sha(fixture),
                      'population': population, 'historical_opt_in': historical, 'status': 'completed',
                      'original_method': original['method'], 'reference_method': proposed.METHOD,
                      'original_metrics': metrics(original['results']), 'reference_metrics': metrics(candidate['results']),
                      'original_total_seconds': round(elapsed, 6), 'reference_startup_seconds': retriever.startup_seconds,
                      'reference_mean_query_ms': candidate['summary']['mean_query_ms'],
                      'source_fingerprint': retriever.identity['source_fingerprint'],
                      'authority_violations': candidate['summary']['historical_authority_violations'], 'rows': rows}
            reports.append(report)
            print(name, report['original_metrics'], '->', report['reference_metrics'], flush=True)
    result = {'schema': 2, 'runner_sha256': sha(__file__), 'identities': identities, 'reports': reports,
              'scope': 'Both methods on the same selected source corpus with unchanged question bytes. Missing canonical routes remain in their original denominator.',
              'answer_accuracy': 'Not measured. Ranking and authority checks are distinct from independent factual sufficiency review.',
              'legacy_holdout': 'The original sealed ULTIMA 60-question payload is unavailable; these development populations do not replace it.'}
    proposed.validate_output_path(root, output/'comparison.json')
    (output/'comparison.json').write_text(json.dumps(result, indent=2)+'\n', encoding='utf-8')
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=Path(__file__).resolve().parents[2])
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--contexts', action='store_true')
    parser.add_argument('--suite', action='append', choices=tuple(SUITES))
    args = parser.parse_args()
    try:
        result = run(args.root, args.output, args.contexts, args.suite)
    except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as exc:
        print(json.dumps({'status': 'refused', 'error': str(exc)}))
        return 2
    return int(any(r['status'] != 'completed' or r.get('authority_violations') for r in result['reports']))


if __name__ == '__main__':
    raise SystemExit(main())
