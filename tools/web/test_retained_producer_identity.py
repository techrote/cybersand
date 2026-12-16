import unittest
from retained_producer_identity import artifact_name, chooser_variants


class RetainedProducerIdentityTests(unittest.TestCase):
    def test_exact_original_and_cumulative_producers_have_separate_artifact_names(self):
        for workflow, prefix in [
            ('web-post976-renaissance.yml', 'cybersand-web-post976-'),
            ('web-cumulative-qualification-004.yml', 'cybersand-web-cumulative-004-'),
        ]:
            for profile in ('compat', 'threaded'):
                producer = {'head_sha': 'a' * 40, 'repository': {'full_name': 'techrote/cybersand'},
                            'path': '.github/workflows/' + workflow + '@refs/heads/codex/recover-web'}
                self.assertEqual(artifact_name(producer, 'a' * 40, profile), prefix + profile + '-' + 'a' * 40)

    def test_wrong_repository_head_workflow_or_profile_refuses(self):
        original = {'head_sha': 'a' * 40, 'repository': {'full_name': 'techrote/cybersand'},
                    'path': '.github/workflows/web-cumulative-qualification-004.yml'}
        for changed in [dict(original, head_sha='b' * 40), dict(original, repository={'full_name': 'fork/cybersand'}),
                        dict(original, path='.github/workflows/another.yml'), {}]:
            with self.assertRaises(ValueError):
                artifact_name(changed, 'a' * 40, 'compat')
        for commit, profile in [('a' * 7, 'compat'), ('a' * 40, 'unknown')]:
            with self.assertRaises(ValueError):
                artifact_name(original, commit, profile)

    def test_paired_chooser_diagnostic_is_exactly_original_materials_then_early(self):
        self.assertEqual(chooser_variants(['cellular-materials'], '0', True), [('control', '0'), ('early', '1')])
        self.assertEqual(chooser_variants(['workbench', 'catalogue'], '0', False), [('', '0')])
        self.assertEqual(chooser_variants(['cellular-materials'], '1', False), [('', '1')])
        for cases, early, compare in [(['workbench'], '0', True),
                                      (['cellular-materials'], '1', True),
                                      (['cellular-materials', 'workbench'], '0', True),
                                      (['cellular-materials'], 'invalid', False)]:
            with self.assertRaises(ValueError):
                chooser_variants(cases, early, compare)


if __name__ == '__main__':
    unittest.main()
