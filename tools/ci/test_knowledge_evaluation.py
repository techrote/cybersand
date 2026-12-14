"""Sealed population and actual two-corpus evaluator controls (no model calls)."""
from __future__ import annotations

import hashlib
import json
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]/'docs'))
import evaluate_holdout as holdout
import evaluate_knowledge as paired
import knowledge_retrieval as reference


class HoldoutEvaluationTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix='knowledge-holdout-')
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)/'source'
        self.root.mkdir()
        self.write('docs/systems/current.md', '---\ntitle: Current byte custody\nstatus: Current\n'
                   'document-kind: contract\nscope: Staged replacement fixture\ncanonical-for: [byte-custody]\n'
                   'last-reviewed: 2026-12-13\nrelated-documents: []\n---\n'
                   '# Current byte custody\nValidate all staged bytes before replacing a target.\n')
        self.write('docs/history/engineering/old.md', '---\nstatus: Approved\n---\n'
                   '# Old research\nThe historical projector was rejected after a parity mismatch.\n')
        self.write('docs/reference/retrieval-corpus.json', json.dumps({'documents': ['systems/current.md']}))
        self.write('docs/history/engineering/retrieval-corpus.json', json.dumps({'documents': ['history/engineering/old.md']}))
        self.questions = [
            {'id':'C1','historical':False,'query':'How are staged bytes validated before target replacement?',
             'canonical':['systems/current.md'],'facts':['Validate all staged bytes.']},
            {'id':'H1','historical':True,'query':'Why was the historical projector rejected?',
             'canonical':['history/engineering/old.md'],'facts':['Historical parity mismatch.']},
        ]
        self.fixture = Path(self.temporary.name)/'fixture.json'
        self.output = Path(self.temporary.name)/'result.json'
        self.seal()

    def write(self, path, text):
        target = self.root/path
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(text, encoding='utf-8')

    def seal(self):
        self.fixture.write_text(json.dumps({'questions':self.questions}), encoding='utf-8')
        self.digest = hashlib.sha256(self.fixture.read_bytes()).hexdigest()

    def test_both_methods_execute_full_population_with_separate_authority(self):
        for method in ['lexical','reference']:
            with self.subTest(method=method):
                result = holdout.run(self.root,self.fixture,self.digest,method,self.output,True)
                self.assertEqual(result['metrics']['questions'],2)
                self.assertEqual(result['metrics']['top1'],2)
                self.assertEqual(result['authority_errors'],[])
                self.assertEqual([r['id'] for r in result['results']],['C1','H1'])
                contexts=json.loads(self.output.with_suffix('.contexts.json').read_text())
                current,historical=contexts['results']
                self.assertNotIn('historical projector',current['hits'][0]['text'])
                self.assertEqual(historical['hits'][0]['authority'],'historical-non-authoritative')
                self.assertIn('NOT current instructions',historical['hits'][0]['text'])

    def test_wrong_seal_preserves_existing_output(self):
        self.output.write_text('Existing result')
        with self.assertRaisesRegex(ValueError,'Sealed fixture bytes differ'):
            holdout.run(self.root,self.fixture,'0'*64,'reference',self.output)
        self.assertEqual(self.output.read_text(),'Existing result')

    def test_output_and_context_paths_cannot_overwrite_the_sealed_fixture(self):
        before=self.fixture.read_bytes()
        for output,contexts in [(self.fixture,False),(self.fixture.with_name('fixture.contexts.json'),False)]:
            if output != self.fixture:
                output.symlink_to(self.fixture)
            with self.subTest(output=output), self.assertRaisesRegex(ValueError,'protected input'):
                holdout.run(self.root,self.fixture,self.digest,'reference',output,contexts)
        self.assertEqual(self.fixture.read_bytes(),before)
        context_fixture=self.fixture.with_name('sealed.contexts.json')
        context_fixture.write_bytes(before)
        with self.assertRaisesRegex(ValueError,'protected input'):
            holdout.run(self.root,context_fixture,self.digest,'reference',self.fixture.with_name('sealed.json'),True)
        self.assertEqual(context_fixture.read_bytes(),before)

    def test_query_and_evaluation_reports_cannot_replace_source(self):
        target=self.root/'docs/systems/current.md'
        before=target.read_bytes()
        for output in [target,self.root/'new-result.json']:
            with self.subTest(output=output), self.assertRaisesRegex(ValueError,'Output must be outside'):
                holdout.run(self.root,self.fixture,self.digest,'reference',output)
        with self.assertRaisesRegex(ValueError,'Output must be outside'):
            reference.evaluate(reference.Retriever(self.root),self.fixture,target)
        with self.assertRaisesRegex(ValueError,'Output must be outside'):
            paired.run(self.root,self.root/'reports')
        self.assertEqual(target.read_bytes(),before)

    def test_reworded_or_truncated_questions_fail_original_seal(self):
        for value in ['{"questions":[]}', '{"questions":']:
            self.fixture.write_text(value)
            with self.assertRaisesRegex(ValueError,'Sealed fixture bytes differ'):
                holdout.run(self.root,self.fixture,self.digest,'reference',self.output)

    def test_unique_ids_and_explicit_boolean_scope_are_required(self):
        self.questions[1]['id']='C1'
        self.seal()
        with self.assertRaisesRegex(ValueError,'unique'):
            holdout.run(self.root,self.fixture,self.digest,'reference',self.output)
        self.questions[1]['id']='H1'
        for scope in ['false',0,None]:
            self.questions[0]['historical']=scope
            self.seal()
            with self.assertRaisesRegex(ValueError,'explicit historical scope'):
                holdout.run(self.root,self.fixture,self.digest,'reference',self.output)

    def test_missing_canonical_route_is_retained_as_a_miss(self):
        self.questions[0]['canonical']=['systems/missing.md']
        self.seal()
        result=holdout.run(self.root,self.fixture,self.digest,'reference',self.output)
        self.assertEqual(result['metrics']['questions'],2)
        self.assertEqual(result['metrics']['top5'],1)
        self.assertEqual(result['results'][0]['unavailable_canonical_routes'],['systems/missing.md'])
        self.assertIsNone(result['results'][0]['canonical_rank'])

    def test_duplicate_fixture_keys_cannot_silently_replace_population(self):
        self.fixture.write_text('{"questions":[],"questions":'+json.dumps(self.questions)+'}')
        digest=hashlib.sha256(self.fixture.read_bytes()).hexdigest()
        with self.assertRaisesRegex(ValueError,'Duplicate JSON key'):
            holdout.run(self.root,self.fixture,digest,'reference',self.output)

    def test_empty_or_unsupported_fixture_is_refused(self):
        for questions in [[],[{'id':'x','historical':False,'query':'q','facts':[],'canonical':[]}]]:
            self.questions=questions
            self.seal()
            with self.assertRaises(ValueError):
                holdout.run(self.root,self.fixture,self.digest,'reference',self.output)

    def test_unmatched_query_abstains_without_a_false_zero_score_match(self):
        self.questions[0]['query']='glorplexyzquxx'
        self.seal()
        result=holdout.run(self.root,self.fixture,self.digest,'reference',self.output)
        self.assertEqual(result['results'][0]['hits'],[])
        self.assertTrue(result['results'][0]['abstention'])

    def test_warning_vocabulary_does_not_create_lexical_hits(self):
        # These terms exist only in the adapter's added claim-scope sentence.
        result=reference.Retriever(self.root).query('runtime results')
        self.assertTrue(result['abstention'])

    def test_retained_legacy_development_bytes_keep_original_seals(self):
        source=Path(__file__).resolve().parents[2]
        for suite,digest in paired.LEGACY_SEALS.items():
            path=source/paired.SUITES[suite][0]
            self.assertEqual(hashlib.sha256(path.read_bytes()).hexdigest(),digest)


if __name__=='__main__':
    unittest.main()
