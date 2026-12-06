#!/usr/bin/env python3
"""Publication admission controls. Synthetic bytes are never executed as physics."""
import copy
import io
import json
from pathlib import Path
import unittest
import zipfile

import runtime_publication as publication
import test_native_admission
import test_candidate_admission


def metadata(source, digest='e' * 64, size=100, identity=7):
    url = 'https://api.github.com/repos/techrote/cybersand/actions/artifacts/' + str(identity)
    return {'id': identity, 'name': 'synthetic-publication-admission-control', 'size_in_bytes': size,
        'digest': 'sha256:' + digest, 'expired': False, 'url': url, 'archive_download_url': url + '/zip',
        'workflow_run': {'id': 8, 'head_sha': source}}


class CompactManifestControls(unittest.TestCase):
    def test_complete_values_and_original_embedded_text_are_preserved(self):
        manifest = {'build_custody': {'original_manifest_text': '{\n  "x": "\\\\n"\n}\n'},
                    'integer': 9223372036854775807, 'nested': [None, False, 1.25, 'a b'],
                    'source_inputs': {'p': '0' * 64}}
        raw = publication.compact_manifest_bytes(manifest)
        self.assertEqual(publication.payload(raw), manifest)
        self.assertEqual(raw, publication.canonical(manifest) + b'\n')
        self.assertLess(len(raw), len(json.dumps(manifest, indent=2).encode()))

    def test_exact_observer_bound_and_one_byte_overflow(self):
        base = len(publication.compact_manifest_bytes({'x': ''}))
        n = publication.MAX_MANIFEST_BYTES - base
        self.assertEqual(len(publication.compact_manifest_bytes({'x': 'a' * n})),
                         publication.MAX_MANIFEST_BYTES)
        with self.assertRaisesRegex(ValueError, 'observer byte capacity'):
            publication.compact_manifest_bytes({'x': 'a' * (n + 1)})

    def test_nonfinite_provenance_cannot_be_serialized(self):
        with self.assertRaises(ValueError):
            publication.compact_manifest_bytes({'bad': float('nan')})


class RuntimeSelectionControls(unittest.TestCase):
    def setUp(self):
        self.fixture = test_native_admission.NativeAdmission()
        self.fixture.setUp()
        self.addCleanup(self.fixture.doCleanups)
        self.root, self.git = self.fixture.root, self.fixture.git
        source = self.git('rev-parse', 'HEAD')
        self.metadata = metadata(source, identity=93)
        row = {'source': source, 'run_id': 8, 'artifact_id': 93,
               'artifact_name': self.metadata['name'], 'zip_sha256': 'e' * 64,
               'manifest_member': 'native-candidate.json'}
        self.selection = {'schema': 'cybersand.rapier-production.runtime-selection.v1',
                          'disposition': 'Draft/HOLD', 'owner_physical_acceptance': False,
                          'platforms': {'linux': {'native': row, 'backend': row}}}
        self.path = 'tools/cumulative_mechanical/runtime-selection.json'
        for path, content in ((self.path, self.selection), (publication.DEFAULT_SELECTION,
                              {**self.selection, 'scope': 'different retained programme'})):
            target = self.root / path
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_text(json.dumps(content) + '\n')
        self.git('add', 'tools')
        self.git('commit', '-qm', 'exact source selection control')
        self.source = self.git('rev-parse', 'HEAD')
        self.binding = {'path': self.path, 'sha256': publication.admission.digest(self.root / self.path)}
        self.custody = {'original_artifact': self.metadata, 'original_manifest_member': 'native-candidate.json'}

    def check(self):
        publication.verify_selection_binding(self.root, self.source, self.binding, 'linux', 'native', self.custody)

    def test_cumulative_selection_binds_original_artifact_and_preserves_legacy_default(self):
        self.check()
        self.assertEqual(publication.DEFAULT_SELECTION, 'tools/rapier_production/runtime-selection.json')
        self.assertEqual(publication.source_selection(self.root, self.source, self.path,
                         self.binding['sha256']), self.selection)

    def test_path_substitution_wrong_digest_and_unreviewed_paths_refused(self):
        for path in (publication.DEFAULT_SELECTION, '../runtime-selection.json', 'tools/other/selection.json'):
            with self.subTest(path=path), self.assertRaises(ValueError):
                publication.source_selection(self.root, self.source, path, self.binding['sha256'])
        with self.assertRaises(ValueError):
            publication.source_selection(self.root, self.source, self.path, '0' * 64)

    def test_source_selection_reads_committed_bytes_and_rejects_swapped_runtime_custody(self):
        (self.root / self.path).write_text('{"local": "unqualified replacement"}')
        self.check()  # Historical committed selection remains authoritative.
        self.custody['original_manifest_member'] = 'research/native-candidate.json'
        with self.assertRaisesRegex(ValueError, 'source-selected member'):
            self.check()
        self.custody['original_manifest_member'] = 'native-candidate.json'
        self.custody['original_artifact']['id'] = 94
        with self.assertRaisesRegex(ValueError, 'source-selected artifact'):
            self.check()


class PublicationControls(unittest.TestCase):
    def setUp(self):
        self.native = test_native_admission.NativeAdmission()
        self.native.setUp()
        self.addCleanup(self.native.doCleanups)
        self.root, self.git, self.record = self.native.root, self.native.git, self.native.record
        self.plan = [['one', 'test_one.gd', 'ONE', False], ['two', 'test_two.gd', 'TWO', True],
                     ['scene', 'entry.tscn', 'SCENE_READY', True]]
        path = self.root / publication.APPLICATION
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text('CASES = ' + repr(self.plan) + '\n')
        for row in self.plan:
            path = self.root / ('godot' if row[1].endswith('.tscn') else 'godot/tests') / row[1]
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text('# Synthetic receipt control; never executed\n')
        self.runtime = self.root / publication.RUNTIMES['native']['linux']
        self.runtime.parent.mkdir(parents=True, exist_ok=True)
        self.pointer = ('version https://git-lfs.github.com/spec/v1\noid sha256:' + self.record['sha256']
                        + '\nsize ' + str(self.record['size']) + '\n')
        # LFS identity is defined by literal LF bytes, including on Windows.
        self.runtime.write_bytes(self.pointer.encode('utf-8'))
        self.git('add', 'tools/rapier_production', 'godot')
        self.git('commit', '-qm', 'synthetic application source identity')
        self.source = self.git('rev-parse', 'HEAD')
        self.tree = self.git('rev-parse', 'HEAD^{tree}')
        self.runtime.write_bytes(self.native.library.read_bytes())
        rows, files = [], {}
        for index, label in enumerate(['import', 'one', 'two', 'scene']):
            command = ['synthetic-never-executed-engine', '--path', 'synthetic-project', '--audio-driver', 'Dummy', '--headless']
            if not index:
                command += ['--editor', '--quit']
            else:
                entry = self.plan[index - 1][1]
                command += (['res://' + entry, '--quit-after', '6'] if entry.endswith('.tscn')
                            else ['--script', 'res://tests/' + entry])
                if self.plan[index - 1][3]: command += ['--', '--rapier-production-owned']
            row = {'label': label, 'command': command, 'status': 'pass', 'returncode': 0, 'joined': True,
                'marker_present': True, 'diagnostics': [], 'log_sha256': 'a' * 64}
            artifact = {'process_sha256': 'b' * 64, 'log_sha256': row['log_sha256']}
            if index:
                row['terminal_report'] = {'ok': True, 'failures': []}
                artifact.update(script_sha256=publication.admission.digest(self.root /
                    ('godot' if self.plan[index - 1][1].endswith('.tscn') else 'godot/tests') / self.plan[index - 1][1]),
                    terminal_sha256=publication.json_hash(row['terminal_report']))
            rows.append(row); files[label] = artifact
        self.qualified = {'schema': 'cybersand.rapier-production.application-publication-evidence.v1',
            'source': self.source, 'tree': self.tree, 'platform': 'linux', 'host': 'Linux-synthetic-control',
            'ok': True, 'complete': True, 'complete_case_registry': True, 'immutable_project_unchanged': True,
            'owner_physical_acceptance': False, 'disposition': 'Draft/HOLD', 'actual_web_execution': False,
            'engine': {'version': publication.GODOT, 'sha256': 'c' * 64}, 'original_artifact': metadata(self.source),
            'application_manifest_sha256': 'd' * 64, 'source_custody_sha256': 'd' * 64,
            'project_inventory_sha256': 'd' * 64, 'plan': self.plan, 'rows': rows, 'row_artifacts': files, 'runtimes': {}}
        raw = json.dumps(self.record, indent=2) + '\n'
        manifest_hash = publication.admission.sha(raw.encode())
        for kind in ('backend', 'native'):
            self.qualified['runtimes'][kind] = {'artifact': publication.RUNTIMES[kind]['linux'],
                'size': self.record['size'], 'sha256': self.record['sha256'], 'build_manifest_sha256': manifest_hash,
                'build_source': self.record['source_commit'], 'build_tree': self.record['source_tree']}
        self.manifest = {'schema': publication.SCHEMA, 'schema_version': 1, 'kind': publication.KINDS['native'],
            'platform': 'linux', 'disposition': 'Draft/HOLD', 'owner_physical_acceptance': False, 'mainline_promotion': False,
            'artifact': publication.RUNTIMES['native']['linux'], 'sha256': self.record['sha256'], 'size': self.record['size'],
            'source_commit': self.record['source_commit'], 'build_commit': self.record['source_commit'],
            'source_tree': self.record['source_tree'], 'source_inputs': self.record['source_inputs'],
            'build_record': self.record, 'build_record_canonical_sha256': publication.json_hash(self.record),
            'build_custody': {'original_artifact': metadata(self.record['source_commit']),
                'original_manifest_member': 'native-candidate.json', 'original_manifest_sha256': manifest_hash,
                'original_manifest_text': raw, 'files_sha256': {'native-candidate.json': manifest_hash,
                    self.record['artifact']: self.record['sha256']}},
            'application_qualification': self.qualified, 'godot_version': publication.GODOT,
            'godot_sha256': 'c' * 64, 'preparation_frontier': publication.publication_frontier(self.root, self.source)}

    def verify(self):
        return publication.verify_native_provenance(self.root, self.manifest, 'linux')

    def test_complete_source_and_actual_materialized_identity(self):
        result = self.verify()
        self.assertTrue(result['application_qualification_matches_current'])
        self.assertFalse(result['owner_physical_acceptance'])

    def test_publication_refuses_valid_cross_platform_compiler_receipt(self):
        record=copy.deepcopy(self.record)
        record['toolchain'].update(platform='windows',
            compiler='clang version 23.1.0 (synthetic admission fixture)\nTarget: x86_64-w64-windows-gnu\n',
            windows_toolchain_archive_sha256='cee8d2ce3da5145ce4dc882e70d0b0719a783d53a99752c60948fc0659975a65')
        publication.native_runtime.verify_toolchain(record['toolchain'],'windows')
        with self.assertRaisesRegex(ValueError,'toolchain scope'):
            publication.verify_native_record(self.root,record,record['source_inputs'],'linux')

    def test_native_development_alias_does_not_confer_owner_acceptance(self):
        self.manifest['status'] = 'validated-development-runtime'
        self.assertFalse(self.verify()['owner_physical_acceptance'])
        self.manifest['owner_physical_acceptance'] = True
        with self.assertRaisesRegex(ValueError, 'disposition'): self.verify()

    def test_wrong_native_development_alias_is_refused(self):
        self.manifest['status'] = 'owner-accepted-production-runtime'
        with self.assertRaisesRegex(ValueError, 'qualification status'): self.verify()

    def test_exact_unmaterialized_pointer_is_bound_without_execution_claim(self):
        self.runtime.write_bytes(self.pointer.encode('utf-8'))
        self.assertIn('pinned LFS identity', self.verify()['materialization'])

    def test_crlf_pointer_is_not_silently_normalized_into_lf_identity(self):
        self.runtime.write_bytes(self.pointer.replace('\n', '\r\n').encode('utf-8'))
        with self.assertRaisesRegex(ValueError, 'tested bytes'):
            self.verify()

    def test_missing_runtime_is_refused(self):
        self.runtime.unlink()
        with self.assertRaisesRegex(ValueError, 'missing'): self.verify()

    def test_wrong_runtime_hash_is_refused(self):
        self.runtime.write_bytes(self.native.library.read_bytes() + b'changed')
        with self.assertRaisesRegex(ValueError, 'tested bytes'): self.verify()

    def test_wrong_lfs_pointer_is_refused(self):
        self.runtime.write_bytes(self.pointer.replace(self.record['sha256'], '0' * 64).encode('utf-8'))
        with self.assertRaisesRegex(ValueError, 'LFS identity'): self.verify()

    def test_wrong_source_tree_is_refused(self):
        self.manifest['build_record']['source_tree'] = '0' * 40
        with self.assertRaisesRegex(ValueError, 'tree mismatch'): self.verify()

    def test_partial_process_registry_is_refused_even_if_ok_true(self):
        self.qualified['rows'].pop()
        with self.assertRaisesRegex(ValueError, 'partial application process registry'): self.verify()

    def test_narrowed_registry_cannot_forge_full_application_pass(self):
        self.qualified['rows'].pop(); self.qualified['plan'] = self.plan[:1]
        self.qualified['row_artifacts'].pop('two')
        with self.assertRaisesRegex(ValueError, 'registry does not match'): self.verify()

    def test_forged_pass_on_failed_terminal_is_refused(self):
        self.qualified['rows'][1]['terminal_report']['failures'] = ['deliberate mechanical failure']
        self.qualified['row_artifacts']['one']['terminal_sha256'] = publication.json_hash(self.qualified['rows'][1]['terminal_report'])
        with self.assertRaisesRegex(ValueError, 'Forged PASS'): self.verify()

    def test_forged_pass_on_unjoined_process_is_refused(self):
        self.qualified['rows'][1]['joined'] = False
        with self.assertRaisesRegex(ValueError, 'Unsuccessful actual application'): self.verify()

    def test_missing_physical_terminal_is_refused(self):
        del self.qualified['rows'][1]['terminal_report']
        with self.assertRaisesRegex(ValueError, 'Forged PASS'): self.verify()

    def test_wrong_ownership_route_is_refused(self):
        self.qualified['rows'][2]['command'].remove('--rapier-production-owned')
        with self.assertRaisesRegex(ValueError, 'ownership route'): self.verify()

    def test_wrong_test_script_binding_is_refused(self):
        self.qualified['row_artifacts']['one']['script_sha256'] = '0' * 64
        with self.assertRaisesRegex(ValueError, 'test source differs'): self.verify()

    def test_wrong_scene_entry_is_refused(self):
        row = self.qualified['rows'][3]
        row['command'][row['command'].index('res://entry.tscn')] = 'res://other.tscn'
        with self.assertRaisesRegex(ValueError, 'process or ownership route'): self.verify()

    def test_scene_script_substitution_is_refused(self):
        command = self.qualified['rows'][3]['command']
        command.insert(command.index('res://entry.tscn'), '--script')
        with self.assertRaisesRegex(ValueError, 'process or ownership route'): self.verify()

    def test_scene_completed_frame_bound_is_not_shortened(self):
        command = self.qualified['rows'][3]['command']
        command[command.index('--quit-after') + 1] = '1'
        with self.assertRaisesRegex(ValueError, 'process or ownership route'): self.verify()

    def test_scene_cannot_hide_another_entry_before_its_tail(self):
        command = self.qualified['rows'][3]['command']
        command[1:1] = ['--script', 'res://tests/test_one.gd']
        with self.assertRaisesRegex(ValueError, 'process or ownership route'): self.verify()

    def test_scene_source_bytes_remain_bound(self):
        self.qualified['row_artifacts']['scene']['script_sha256'] = '0' * 64
        with self.assertRaisesRegex(ValueError, 'test source differs'): self.verify()

    def test_wrong_artifact_repository_is_refused(self):
        self.manifest['build_custody']['original_artifact']['url'] = 'https://example.invalid/artifact'
        with self.assertRaisesRegex(ValueError, 'repository identity'): self.verify()

    def test_changed_original_build_manifest_bytes_are_refused(self):
        self.manifest['build_custody']['original_manifest_text'] += '\n'
        with self.assertRaisesRegex(ValueError, 'manifest bytes'): self.verify()

    def test_owner_acceptance_cannot_be_invented(self):
        self.manifest['owner_physical_acceptance'] = True
        with self.assertRaisesRegex(ValueError, 'disposition'): self.verify()

    def test_later_application_edit_does_not_freeze_repository_or_inherit_qualification(self):
        (self.root / 'godot/tests/test_one.gd').write_text('# changed application source\n')
        self.git('add', 'godot/tests/test_one.gd'); self.git('commit', '-qm', 'later application edit')
        self.assertFalse(self.verify()['application_qualification_matches_current'])
        with self.assertRaisesRegex(ValueError, 'source changed before publication'):
            publication.publication_frontier(self.root, self.source)

    def test_later_compiled_native_edit_invalidates_publication(self):
        (self.root / 'native/src/witness.cpp').write_text('// changed compiled input\n')
        self.git('add', 'native/src/witness.cpp'); self.git('commit', '-qm', 'compiled source changed')
        with self.assertRaisesRegex(ValueError, 'Native compiled source'): self.verify()

    def test_preparation_refuses_untracked_source(self):
        (self.root / 'godot/tests/untracked.gd').write_text('# untracked executable source\n')
        with self.assertRaisesRegex(ValueError, 'Untracked application'):
            publication.publication_frontier(self.root, self.source)

    def test_malformed_records_raise_consistent_refusal(self):
        for malformed in ({}, None, {'schema': publication.SCHEMA, 'schema_version': 1}):
            with self.subTest(malformed=malformed), self.assertRaises(ValueError):
                publication.verify_native_provenance(self.root, malformed, 'linux')

    def test_original_archive_digest_and_duplicate_members(self):
        stream = io.BytesIO()
        with zipfile.ZipFile(stream, 'w') as archive: archive.writestr('original.txt', 'source exact')
        raw = stream.getvalue()
        m = metadata(self.source, publication.admission.sha(raw), len(raw))
        publication.archive_metadata_bytes(raw, m, self.source)
        with self.assertRaisesRegex(ValueError, 'bytes differ'):
            publication.archive_metadata_bytes(raw + b'changed', m, self.source)
        original = publication.OriginalArchive(io.BytesIO(raw))
        self.assertEqual(original.read('original.txt'), b'source exact')
        with self.assertRaisesRegex(ValueError, 'Missing original evidence'):
            original.read('missing.txt')
        stream = io.BytesIO()
        with zipfile.ZipFile(stream, 'w') as archive:
            archive.writestr('Original.txt', 'one'); archive.writestr('original.txt', 'two')
        with self.assertRaisesRegex(ValueError, 'Duplicate original archive'):
            publication.OriginalArchive(io.BytesIO(stream.getvalue()))

    def test_original_manifest_uses_actual_admitted_digest_and_refuses_duplicate_matches(self):
        selected, control = b'{"scope":"qualified production"}', b'{"scope":"unselected research"}'
        digest = publication.admission.sha(selected)
        stream = io.BytesIO()
        with zipfile.ZipFile(stream, 'w') as archive:
            archive.writestr('backend/rapier-build.json', selected)
            archive.writestr('contact-space-isolation/rapier-build.json', control)
        original = publication.OriginalArchive(io.BytesIO(stream.getvalue()))
        with self.assertRaisesRegex(ValueError, 'ambiguous'):
            original.unique('rapier-build.json')
        self.assertEqual(original.unique('rapier-build.json', digest), 'backend/rapier-build.json')
        with self.assertRaisesRegex(ValueError, 'missing or ambiguous'):
            original.unique('rapier-build.json', '0' * 64)
        with self.assertRaisesRegex(ValueError, 'qualified original manifest'):
            original.unique('rapier-build.json', 'not-a-digest')
        original.zip.close()
        with zipfile.ZipFile(stream, 'a') as archive:
            archive.writestr('duplicate/rapier-build.json', selected)
        duplicate = publication.OriginalArchive(io.BytesIO(stream.getvalue()))
        with self.assertRaisesRegex(ValueError, 'ambiguous'):
            duplicate.unique('rapier-build.json', digest)
        duplicate.zip.close()

    def test_source_pinned_manifest_requires_the_qualified_acquisition_path(self):
        raw = b'{"scope":"identical retained production reference"}'
        digest = publication.admission.sha(raw)
        stream = io.BytesIO()
        with zipfile.ZipFile(stream, 'w') as bundle:
            bundle.writestr('backend/rapier-build.json', raw)
            bundle.writestr('contact-space-isolation/rapier-build.json', raw)
        archive = publication.OriginalArchive(io.BytesIO(stream.getvalue()))
        library = Path(publication.RUNTIMES['backend']['windows']).name
        admitted = {'manifest_sha256':digest,
                    'library':'D:\\checkout\\build\\rapier-production-app\\candidates\\backend\\backend\\'+library}
        pin = {'manifest_member':'backend/rapier-build.json'}
        self.assertEqual(publication.qualified_manifest_member(archive,pin,admitted,'backend','windows'),
                         'backend/rapier-build.json')
        for wrong_pin, wrong_admitted in (
            ({},admitted),
            ({'manifest_member':'contact-space-isolation/rapier-build.json'},admitted),
            ({'manifest_member':'../backend/rapier-build.json'},admitted),
            (pin,{**admitted,'manifest_sha256':'0'*64}),
            (pin,{**admitted,'library':'D:\\elsewhere\\'+library})):
            with self.subTest(pin=wrong_pin,admitted=wrong_admitted), self.assertRaises(ValueError):
                publication.qualified_manifest_member(archive,wrong_pin,wrong_admitted,'backend','windows')
        archive.zip.close()


class BackendPublicationControls(unittest.TestCase):
    def setUp(self):
        self.fixture = test_candidate_admission.AdmissionTests()
        self.fixture.setUp(); self.addCleanup(self.fixture.doCleanups)
        f = self.fixture
        f.lock.update(addon_tag='v0.35.2', crate_version='0.35.1', rust_toolchain='1.98.0')
        apparatus = publication.admission.APPARATUS
        production = {'patches': ['production.patch'], 'patch_sha256': {'production.patch': publication.admission.sha(b'production correction\n')},
            'addon_sources': {'src/body.rs': '3' * 40}}
        files = {publication.admission.LOCK: json.dumps(f.lock),
            apparatus + '/patches/production.patch': 'production correction\n',
            apparatus + '/production-applicability.json': json.dumps(production),
            apparatus + '/patch-applicability.json': json.dumps({'patches': f.boundary_names,
                'addon_sources': {'src/query.rs': '1' * 40}, 'core_tag_sources': {'src/ccd.rs': '2' * 40}})}
        # The declared patch digest above authenticates LF bytes. Text-mode
        # Windows newline translation would corrupt this synthetic positive.
        for name, raw in files.items(): (f.root / name).write_bytes(raw.encode('utf-8'))
        f.git('add', 'third_party', 'research'); f.git('commit', '-qm', 'synthetic cumulative backend input')
        source = f.git('rev-parse', 'HEAD')
        self.inputs = publication.source_hashes(f.root, source, publication.admission.source_inputs(f.root, source, True))
        self.record = copy.deepcopy(f.manifest)
        self.record.update(source_sha=source, source_tree=f.git('rev-parse', 'HEAD^{tree}'), variant='production-repair',
            production_patches_applied=True, core_probe_variant='boundary-repair', build_inputs=f.lock,
            build_lock_sha256=self.inputs[publication.admission.LOCK],
            production_applicability_sha256=self.inputs[apparatus + '/production-applicability.json'],
            production_patch_sha256=production['patch_sha256'], production_addon_result_sha256={'src/body.rs': '4' * 64},
            boundary_addon_result_sha256={'src/query.rs': '5' * 64}, boundary_core_result_sha256={'src/ccd.rs': '6' * 64})
        self.record.update(addon_base_source_blob='eb098da26fbeb7df3960926cfe734342b0fa686b',
            retirement_base_source_blob='3bda2d705f0d8e81101e5d043f7465189ce12f0a',
            addon_result_source_sha256='8' * 64, retirement_result_source_sha256='9' * 64)
        for key, name in [('addon_patch_blob', 'addon-0.35.2-shape-replacement-ownership.patch'),
                          ('retirement_patch_blob', 'addon-0.35.2-retired-object-shape-owners.patch')]:
            data = (f.root / apparatus / 'patches' / name).read_bytes()
            self.record[key] = publication.hashlib.sha1(b'blob ' + str(len(data)).encode() + b'\0' + data).hexdigest()
        for name in f.boundary_names + production['patches'] + [
                'addon-0.35.2-shape-replacement-ownership.patch', 'addon-0.35.2-retired-object-shape-owners.patch']:
            self.record['artifacts'][name] = self.inputs[apparatus + '/patches/' + name]
        for name in ('join-regression.log', 'core-boundary.json', 'core-boundary.log'):
            self.record['artifacts'][name] = '7' * 64

    def verify(self):
        return publication.verify_backend_record(self.fixture.root, self.record, self.inputs, self.fixture.platform)

    def test_complete_cumulative_record(self):
        self.assertEqual(self.verify(), self.record['source_sha'])

    def test_selected_or_experimental_variant_cannot_publish_as_cumulative(self):
        for variant in ('selected-control', 'boundary-repair', 'experimental-translated-ccd'):
            self.record['variant'] = variant
            with self.subTest(variant=variant), self.assertRaisesRegex(ValueError, 'Cumulative production'):
                self.verify()

    def test_missing_production_patch_is_refused(self):
        self.record['production_patch_sha256'].clear()
        with self.assertRaisesRegex(ValueError, 'production patch map'): self.verify()

    def test_partial_result_source_map_is_refused(self):
        self.record['production_addon_result_sha256'].clear()
        with self.assertRaisesRegex(ValueError, 'Incomplete result source map'): self.verify()

    def test_failed_join_cannot_be_relabelled_success(self):
        self.record['join_regression_exit'] = 1
        with self.assertRaisesRegex(ValueError, 'join result'): self.verify()

    def test_wrong_compiler_cannot_pass_matching_runtime_hash(self):
        self.record['rustc'] = 'rustc other\nrelease: 1.99.0\n'
        with self.assertRaisesRegex(ValueError, 'compiler identity'): self.verify()

    def test_uncommitted_compiled_backend_input_is_refused(self):
        (self.fixture.root / publication.admission.APPARATUS / 'build.py').write_text('# changed compiler input\n')
        with self.assertRaisesRegex(ValueError, 'Current compiled backend input'): self.verify()


if __name__ == '__main__':
    unittest.main()
