#!/usr/bin/env python3
"""Evaluate an independently sealed mixed-scope fixture without retuning it.

Current and historical questions use distinct source corpora. A valid seal proves
input identity, not independent authorship, unseen questions or answer accuracy.
"""
from __future__ import annotations

import argparse
import contextlib
import io
import json
from pathlib import Path
import re
import subprocess
import tempfile
import time

try:
    from . import retrieval_eval as baseline, knowledge_retrieval as reference
    from .evaluate_knowledge import metrics, sha, validate_questions
except ImportError:
    import retrieval_eval as baseline
    import knowledge_retrieval as reference
    from evaluate_knowledge import metrics, sha, validate_questions


def run(root: Path, fixture: Path, expected_fixture_sha256: str, method: str,
        output: Path, contexts=False) -> dict:
    root, fixture = root.resolve(), fixture.resolve()
    reference.validate_output_path(root, output, fixture)
    if contexts:
        reference.validate_output_path(root, output.with_suffix('.contexts.json'), fixture)
    if not re.fullmatch(r'[0-9a-f]{64}', expected_fixture_sha256) or sha(fixture) != expected_fixture_sha256:
        raise ValueError('Sealed fixture bytes differ from the independently supplied hash')
    if method not in {'lexical', 'reference'}:
        raise ValueError('Unknown holdout retrieval method')
    questions = reference.read_json(fixture)['questions']
    validate_questions(questions, require_scope=True)
    rows, identities = [], []
    started = time.perf_counter()
    with tempfile.TemporaryDirectory(prefix='sealed-holdout-') as temporary:
        for historical in (False, True):
            selected = [row for row in questions if row['historical'] == historical]
            if not selected:
                continue
            question_path, result_path = Path(temporary)/'questions.json', Path(temporary)/'result.json'
            question_path.write_text(json.dumps({'questions': selected}), encoding='utf-8')
            with contextlib.redirect_stdout(io.StringIO()):
                if method == 'reference':
                    retriever = reference.Retriever(root, historical=historical)
                    reference.evaluate(retriever, question_path, result_path, 5, True)
                    available = set(retriever.documents)
                else:
                    baseline.evaluate(root, question_path, result_path, 5, 420, historical)
                    available = {reference.relative_path(p, root) for p in baseline.selected_paths(root, historical)}
            report = reference.read_json(result_path)
            identities.append({key: value for key, value in report.items() if key not in {'results', 'summary'}})
            for row in report['results']:
                row['unavailable_canonical_routes'] = [p for p in row['canonical'] if p not in available]
            rows.extend(report['results'])
    by_id = {row['id']: row for row in rows}
    rows = [by_id[question['id']] for question in questions]
    authority_errors = []
    for row in rows:
        allowed = {'historical-non-authoritative'} if row['historical'] else {'current-documentation', 'owner-confirmed-intent'}
        for hit in row['hits']:
            if hit['authority'] not in allowed:
                authority_errors.append({'id': row['id'], 'path': hit['path'], 'authority': hit['authority']})
            hit['context_sha256'] = reference.digest(hit['text'].encode())
    if sha(fixture) != expected_fixture_sha256:
        raise ValueError('Sealed fixture changed during evaluation; results refused')
    result = {'schema': 2, 'status': 'completed' if not authority_errors else 'failed-authority',
              'scope': 'Actual retrieval only; source/context applicability and answer sufficiency need independent review.',
              'fixture_sha256': sha(fixture), 'method': method, 'runner_sha256': sha(__file__),
              'evaluator_sha256': sha(baseline.__file__),
              'policy_sha256': sha(Path(baseline.__file__).with_name('retrieval_policy.py')),
              'reference_sha256': sha(reference.__file__) if method == 'reference' else None,
              'seconds': time.perf_counter()-started, 'metrics': metrics(rows),
              'current_metrics': metrics([r for r in rows if not r['historical']]),
              'historical_metrics': metrics([r for r in rows if r['historical']]),
              'authority_errors': authority_errors, 'identities': identities, 'results': rows,
              'answer_accuracy': 'Not inferred from canonical recall or lexical scores.'}
    output.parent.mkdir(parents=True, exist_ok=True)
    if contexts:
        output.with_suffix('.contexts.json').write_text(json.dumps(result, indent=2)+'\n', encoding='utf-8')
    for row in rows:
        for hit in row['hits']:
            del hit['text']
    output.write_text(json.dumps(result, indent=2)+'\n', encoding='utf-8')
    return result


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, required=True)
    parser.add_argument('--fixture', type=Path, required=True)
    parser.add_argument('--expected-fixture-sha256', required=True)
    parser.add_argument('--method', choices=('lexical', 'reference'), required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--contexts', action='store_true')
    args = parser.parse_args()
    try:
        result = run(args.root, args.fixture, args.expected_fixture_sha256, args.method, args.output, args.contexts)
    except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as exc:
        print(json.dumps({'status': 'refused', 'error': str(exc)}))
        return 2
    print(json.dumps({key: result[key] for key in ('status', 'method', 'metrics', 'authority_errors')}))
    return int(bool(result['authority_errors']))


if __name__ == '__main__':
    raise SystemExit(main())
