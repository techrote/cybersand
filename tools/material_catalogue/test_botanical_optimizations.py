"""Adversarial custody tests for exact botanical optimisation transitions."""
from __future__ import annotations

import copy
import hashlib
import json
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import compatibility as guard
import botanical_optimizations as optimization


class OptimizationCustody(unittest.TestCase):
    def git(self, *args):
        return subprocess.check_output(["git", "-c", "user.name=fixture", "-c",
            "user.email=fixture@example.invalid", *args], cwd=self.root,
            stderr=subprocess.STDOUT, text=True).strip()

    def write(self, name, data):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)

    def commit(self, message):
        self.git("add", ".")
        self.git("commit", "--quiet", "-m", message)
        return self.git("rev-parse", "HEAD")

    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="botanical-optimization-guard-")
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.git("init", "--quiet")
        self.path = "native/src/world.cpp"
        self.header = "native/include/cybersand/world.hpp"
        self.storage = "native/include/cybersand/precision_storage.hpp"
        self.catalogue = "materials/catalogue/catalogue.json"
        self.wave = "native/src/world_wave.inc"
        self.shader = "godot/shaders/material_palette.gdshader"
        self.before = {self.path: b"original scheduling\n", self.header: b"original World metadata\n",
                       self.storage: b"eight-byte cell\n", self.catalogue: b"unchanged descriptor rows\n",
                       "native/src/world_pressure.inc": b"original physical-state serialization\n",
                       self.wave: b"original Wave laws\n", self.shader: b"original material presentation\n"}
        for name, data in self.before.items():
            self.write(name, data)
        self.base = self.commit("frozen botanical control")
        self.route = {"source_commit": self.base,
                      "inputs_lf_sha256": {name: guard.sha(data) for name, data in self.before.items()
                                           if name != self.header}}
        patched = patch.object(optimization, "BASE_SOURCE", self.base)
        patched.start()
        self.addCleanup(patched.stop)
        self.write(self.path, b"reviewed equivalent scheduling\n")
        self.source = self.commit("exact scheduling candidate")
        self.entry = {"path": self.path, "source_commit": self.source,
                      "from_lf_sha256": guard.sha(self.before[self.path]),
                      "to_lf_sha256": guard.sha((self.root / self.path).read_bytes()),
                      "record": "docs/audits/fixture-optimization.md", "mission": optimization.MISSION}
        self.write(self.entry["record"], ("\n".join([optimization.MISSION, "Draft/HOLD", self.base,
            self.path, self.entry["from_lf_sha256"], self.entry["to_lf_sha256"], self.source]) + "\n").encode())
        self.commit("reviewed exact source registration")

    def check(self, entries=None):
        return optimization.admitted(self.root, self.root, self.route, guard,
                                     transitions=[self.entry] if entries is None else entries)

    def refuse(self, entries=None):
        with self.assertRaises(guard.CompatibilityError):
            self.check(entries)

    def test_authenticates_exact_committed_chain_without_execution_claim(self):
        result = self.check()
        self.assertEqual(result["source_commit"], self.source)
        self.assertEqual(result["mission"], optimization.MISSION)
        self.assertEqual(result["input_count"], len(self.before))
        self.assertFalse(result["runtime_execution"])

    def successor_entry(self, path=None, mission=optimization.CONVERGENCE_MISSION):
        path = path or self.path
        before = (self.root / path).read_bytes()
        self.write(path, before + b"further reviewed coordinator implementation\n")
        commit = self.commit("cumulative exact source")
        entry = {"path": path, "source_commit": commit,
                 "from_lf_sha256": guard.sha(before),
                 "to_lf_sha256": guard.sha((self.root / path).read_bytes()),
                 "record": "docs/audits/cumulative-" + commit + ".md", "mission": mission}
        self.write(entry["record"], ("\n".join([mission, "Draft/HOLD", self.base,
            path, entry["from_lf_sha256"], entry["to_lf_sha256"], commit]) + "\n").encode())
        self.commit("cumulative exact source registration")
        return entry

    def test_convergence_continues_exact_legacy_chain(self):
        successor = self.successor_entry()
        header = self.successor_entry(self.header)
        entries = [self.entry, successor, header]
        result = self.check(entries)
        self.assertEqual(result["source_commit"], header["source_commit"])
        self.assertEqual(result["mission"], optimization.CONVERGENCE_MISSION)
        self.assertEqual(result["transitions"], entries)
        self.assertEqual(result["transitions"][0]["mission"], optimization.MISSION)
        self.assertFalse(result["runtime_execution"])

    def test_convergence_cannot_reopen_other_legacy_paths(self):
        successor = self.successor_entry(self.wave)
        self.refuse([self.entry, successor])

    def test_convergence_record_must_name_its_own_mission(self):
        successor = self.successor_entry()
        record = self.root / successor["record"]
        self.write(successor["record"], record.read_bytes().replace(
            optimization.CONVERGENCE_MISSION.encode(), optimization.MISSION.encode()))
        self.commit("mislabelled review")
        self.refuse([self.entry, successor])

    def test_convergence_preserves_exact_hash_and_commit_requirements(self):
        successor = self.successor_entry()
        self.refuse([self.entry, {**successor, "from_lf_sha256": "0" * 64}])
        self.refuse([self.entry, {**successor, "to_lf_sha256": "0" * 64}])
        self.refuse([self.entry, {**successor, "source_commit": successor["source_commit"][:12]}])
        self.write(self.path, b"unreviewed cumulative drift\n")
        self.refuse([self.entry, successor])

    def test_legacy_mission_cannot_resume_after_convergence(self):
        successor = self.successor_entry()
        mislabelled = self.successor_entry(mission=optimization.MISSION)
        self.refuse([self.entry, successor, mislabelled])

    def test_performance_closure_admits_exact_existing_census_header_transition(self):
        original_census = self.added_header()
        convergence = self.successor_entry()
        updated_census = self.successor_entry(original_census["path"],
                                              mission=optimization.PERFORMANCE_CLOSURE_MISSION)
        entries = [self.entry, original_census, convergence, updated_census]
        result = self.check(entries)
        self.assertEqual(result["mission"], optimization.PERFORMANCE_CLOSURE_MISSION)
        self.assertFalse(result["runtime_execution"])
        self.refuse([*entries[:-1], {**updated_census, "from_lf_sha256": "0" * 64}])
        self.write(original_census["path"], b"unregistered replacement observer\n")
        self.refuse(entries)

    def test_performance_closure_does_not_reopen_wave_or_cache_representation(self):
        cache = self.added_header("native/include/cybersand/botanical_noop_cache.hpp",
                                  optimization.CONVERGENCE_MISSION)
        updated_cache = self.successor_entry(cache["path"],
                                            mission=optimization.PERFORMANCE_CLOSURE_MISSION)
        self.refuse([self.entry, cache, updated_cache])
        for name in (self.wave, self.storage, self.catalogue,
                     "native/include/cybersand/megaflora.hpp",
                     "native/src/world_megaflora.inc"):
            self.assertNotIn(name, optimization.MISSION_PATHS[optimization.PERFORMANCE_CLOSURE_MISSION])

    def test_old_missions_cannot_resume_after_performance_closure(self):
        closure = self.successor_entry(mission=optimization.PERFORMANCE_CLOSURE_MISSION)
        previous = self.successor_entry(self.header, mission=optimization.CONVERGENCE_MISSION)
        self.refuse([self.entry, closure, previous])
        self.refuse([self.entry, closure, {**previous, "mission": optimization.MISSION}])

    def test_no_transition_cannot_accept_changed_source(self):
        self.refuse([])

    def test_cumulative_missions_require_exact_ordered_bytes_without_broadening_old_scopes(self):
        native = self.successor_entry(mission=optimization.NATIVE_CONVERGENCE_MISSION)
        mechanical = self.successor_entry(self.header, mission=optimization.MECHANICAL_CONVERGENCE_MISSION)
        entries = [self.entry, native, mechanical]
        result = self.check(entries)
        self.assertEqual(result["mission"], optimization.MECHANICAL_CONVERGENCE_MISSION)
        self.assertFalse(result["runtime_execution"])
        self.refuse([self.entry, native, {**mechanical, "to_lf_sha256": "0" * 64}])
        for mission in (optimization.MISSION, optimization.CONVERGENCE_MISSION,
                        optimization.PERFORMANCE_CLOSURE_MISSION):
            self.assertTrue(optimization.CUMULATIVE_ONLY_PATHS.isdisjoint(optimization.MISSION_PATHS[mission]))
        self.assertNotIn(self.wave, optimization.MISSION_PATHS[optimization.MECHANICAL_CONVERGENCE_MISSION])
        for name in (self.storage, self.catalogue, "native/include/cybersand/megaflora.hpp"):
            self.assertNotIn(name, optimization.MISSION_PATHS[optimization.NATIVE_CONVERGENCE_MISSION])
            self.assertNotIn(name, optimization.MISSION_PATHS[optimization.MECHANICAL_CONVERGENCE_MISSION])
        prior_mission = self.successor_entry(mission=optimization.NATIVE_CONVERGENCE_MISSION)
        self.refuse([*entries, prior_mission])

    def test_admission_shader_route_is_exact_and_preserves_previous_mission_scopes(self):
        shader = self.successor_entry(self.shader, mission=optimization.ADMISSION_CLOSURE_MISSION)
        entries = [self.entry, shader]
        result = self.check(entries)
        self.assertEqual(result["mission"], optimization.ADMISSION_CLOSURE_MISSION)
        self.assertFalse(result["runtime_execution"])
        for mission, paths in optimization.MISSION_PATHS.items():
            if mission not in (optimization.ADMISSION_CLOSURE_MISSION,
                               optimization.FOUNDATION_PERFORMANCE_CLOSURE_MISSION,
                               optimization.FOUNDATION_DEFINITIVE_ADMISSION_MISSION,
                               optimization.ASTRA_PALETTE_COMPLETION_MISSION,
                               optimization.ASTRA_PALETTE_BACKEND_COMPLETION_MISSION,
                               optimization.STABILITY_CLOSURE_MISSION,
                               optimization.FEATURE_RECONCILIATION_MISSION):
                self.assertNotIn(self.shader, paths)
            if mission != optimization.ADMISSION_CLOSURE_MISSION:
                self.refuse([self.entry, {**shader, "mission": mission}])
        self.assertEqual(optimization.MISSION_PATHS[optimization.ADMISSION_CLOSURE_MISSION],
                         frozenset((self.shader,)))
        self.refuse([self.entry, {**shader, "from_lf_sha256": "0" * 64}])
        self.refuse([self.entry, {**shader, "to_lf_sha256": "0" * 64}])
        self.write(self.shader, b"unreviewed visual law change\n")
        self.refuse(entries)

    def test_admission_cannot_change_native_laws_or_resume_an_older_mission(self):
        self.refuse([{**self.entry, "mission": optimization.ADMISSION_CLOSURE_MISSION}])
        for name in (self.path, self.header, self.wave, self.storage, self.catalogue):
            self.assertNotIn(name, optimization.MISSION_PATHS[optimization.ADMISSION_CLOSURE_MISSION])
        shader = self.successor_entry(self.shader, mission=optimization.ADMISSION_CLOSURE_MISSION)
        old = self.successor_entry(mission=optimization.MECHANICAL_CONVERGENCE_MISSION)
        self.refuse([self.entry, shader, old])

    def test_foundation_presentation_admits_only_its_exact_retained_shader(self):
        mission = optimization.FOUNDATION_PERFORMANCE_CLOSURE_MISSION
        self.assertEqual(optimization.MISSION_PATHS[mission], frozenset((self.shader,)))
        shader = self.successor_entry(self.shader, mission=mission)
        entries = [self.entry, shader]
        result = self.check(entries)
        self.assertEqual(result["mission"], mission)
        self.assertFalse(result["runtime_execution"])
        self.refuse([self.entry, {**shader, "from_lf_sha256": "0" * 64}])
        self.refuse([self.entry, {**shader, "to_lf_sha256": "0" * 64}])
        self.write(self.shader, b"unreviewed presentation successor\n")
        self.refuse(entries)

    def test_foundation_presentation_cannot_admit_native_laws_or_resume_old_missions(self):
        mission = optimization.FOUNDATION_PERFORMANCE_CLOSURE_MISSION
        self.refuse([{**self.entry, "mission": mission}])
        shader = self.successor_entry(self.shader, mission=mission)
        old = self.successor_entry(self.header, mission=optimization.LIQUID_PREFLIGHT_MISSION)
        self.refuse([self.entry, shader, old])

    def test_definitive_admission_authenticates_only_exact_retained_palette_without_execution_claim(self):
        mission = optimization.FOUNDATION_DEFINITIVE_ADMISSION_MISSION
        self.assertEqual(optimization.MISSION_PATHS[mission], frozenset((self.shader,)))
        self.assertGreater(optimization.MISSION_ORDER[mission],
                           optimization.MISSION_ORDER[optimization.FOUNDATION_PERFORMANCE_CLOSURE_MISSION])
        shader = self.successor_entry(self.shader, mission=mission)
        entries = [self.entry, shader]
        result = self.check(entries)
        self.assertEqual(result["source_commit"], shader["source_commit"])
        self.assertEqual(result["mission"], mission)
        self.assertEqual(result["disposition"], "Draft/HOLD")
        self.assertFalse(result["runtime_execution"])
        for field in ("from_lf_sha256", "to_lf_sha256"):
            with self.subTest(field=field):
                self.refuse([self.entry, {**shader, field: "0" * 64}])
        self.refuse([self.entry, {**shader, "source_commit": shader["source_commit"][:12]}])
        self.write(self.shader, b"later unregistered palette bytes\n")
        with self.assertRaisesRegex(guard.CompatibilityError, "unreviewed source-byte drift"):
            self.check(entries)

    def test_definitive_admission_cannot_register_native_or_material_laws(self):
        mission = optimization.FOUNDATION_DEFINITIVE_ADMISSION_MISSION
        for name in (self.path, self.header, self.wave, self.storage, self.catalogue):
            with self.subTest(name=name):
                self.assertNotIn(name, optimization.MISSION_PATHS[mission])
                entry = self.successor_entry(name, mission=mission)
                with self.assertRaisesRegex(guard.CompatibilityError, "path is outside"):
                    self.check([self.entry, entry])

    def test_definitive_admission_cannot_resume_any_older_mission(self):
        shader = self.successor_entry(self.shader,
            mission=optimization.FOUNDATION_DEFINITIVE_ADMISSION_MISSION)
        previous = self.successor_entry(self.shader,
            mission=optimization.FOUNDATION_PERFORMANCE_CLOSURE_MISSION)
        with self.assertRaisesRegex(guard.CompatibilityError, "earlier mission cannot resume"):
            self.check([self.entry, shader, previous])
        for mission in optimization.MISSION_ORDER:
            if optimization.MISSION_ORDER[mission] >= optimization.MISSION_ORDER[optimization.FOUNDATION_DEFINITIVE_ADMISSION_MISSION]:
                continue
            name = self.path if self.path in optimization.MISSION_PATHS[mission] else self.shader
            # Scope checks precede ordering; choose an explicitly admitted path
            # so this assertion proves that the old programme cannot resume.
            old = {**previous, "path": name, "mission": mission}
            with self.subTest(mission=mission):
                with self.assertRaisesRegex(guard.CompatibilityError, "earlier mission cannot resume"):
                    self.check([self.entry, shader, old])

    def test_definitive_admission_requires_its_own_committed_mission_facts(self):
        mission = optimization.FOUNDATION_DEFINITIVE_ADMISSION_MISSION
        shader = self.successor_entry(self.shader, mission=mission)
        for other in ("unregistered programme", optimization.FOUNDATION_PERFORMANCE_CLOSURE_MISSION):
            with self.subTest(mission=other):
                self.refuse([self.entry, {**shader, "mission": other}])
        record = self.root / shader["record"]
        self.write(shader["record"], record.read_bytes().replace(mission.encode(),
            optimization.FOUNDATION_PERFORMANCE_CLOSURE_MISSION.encode()))
        self.commit("mislabelled definitive admission record")
        with self.assertRaisesRegex(guard.CompatibilityError, "record omits"):
            self.check([self.entry, shader])

    def test_astra_completion_admits_only_exact_copy_and_wave_after_retained_palette(self):
        mission = optimization.ASTRA_COMPLETION_MISSION
        self.assertEqual(optimization.MISSION_PATHS[mission], frozenset((self.path, self.wave)))
        self.assertGreater(optimization.MISSION_ORDER[mission],
                           optimization.MISSION_ORDER[optimization.FOUNDATION_DEFINITIVE_ADMISSION_MISSION])
        shader = self.successor_entry(self.shader, mission=optimization.FOUNDATION_DEFINITIVE_ADMISSION_MISSION)
        copy = self.successor_entry(self.path, mission=mission)
        wave = self.successor_entry(self.wave, mission=mission)
        entries = [self.entry, shader, copy, wave]
        result = self.check(entries)
        self.assertEqual(result["source_commit"], wave["source_commit"])
        self.assertEqual(result["mission"], mission)
        self.assertEqual(result["disposition"], "Draft/HOLD")
        self.assertFalse(result["runtime_execution"])
        self.assertEqual(optimization.MISSION_PATHS[optimization.FOUNDATION_DEFINITIVE_ADMISSION_MISSION],
                         frozenset((self.shader,)))
        for index in (2, 3):
            for field in ("from_lf_sha256", "to_lf_sha256"):
                altered = list(entries)
                altered[index] = {**altered[index], field: "0" * 64}
                with self.subTest(index=index, field=field):
                    self.refuse(altered)
        self.write(self.wave, b"unregistered next Wave source\n")
        with self.assertRaisesRegex(guard.CompatibilityError, "unreviewed source-byte drift"):
            self.check(entries)

    def test_astra_completion_refuses_other_sources_and_every_older_mission(self):
        mission = optimization.ASTRA_COMPLETION_MISSION
        for name in (self.shader, self.header, self.storage, self.catalogue,
                     "native/src/world_megaflora.inc", "native/src/world_pressure.inc"):
            self.assertNotIn(name, optimization.MISSION_PATHS[mission])
        current = self.successor_entry(self.path, mission=mission)
        old = self.successor_entry(self.path, mission=optimization.LIQUID_PREFLIGHT_MISSION)
        with self.assertRaisesRegex(guard.CompatibilityError, "earlier mission cannot resume"):
            self.check([self.entry, current, old])
        for earlier in optimization.MISSION_ORDER:
            if optimization.MISSION_ORDER[earlier] >= optimization.MISSION_ORDER[mission]:
                continue
            path = self.path if self.path in optimization.MISSION_PATHS[earlier] else self.shader
            with self.subTest(mission=earlier):
                with self.assertRaisesRegex(guard.CompatibilityError, "earlier mission cannot resume"):
                    self.check([self.entry, current, {**old, "path": path, "mission": earlier}])

    def test_astra_completion_requires_own_record_and_full_retained_commit(self):
        mission = optimization.ASTRA_COMPLETION_MISSION
        current = self.successor_entry(self.path, mission=mission)
        self.refuse([self.entry, {**current, "source_commit": current["source_commit"][:12]}])
        self.refuse([self.entry, {**current, "mission": optimization.FOUNDATION_DEFINITIVE_ADMISSION_MISSION}])
        path = self.root / current["record"]
        self.write(current["record"], path.read_bytes().replace(mission.encode(), b"unregistered programme"))
        self.commit("wrong current mission record")
        with self.assertRaisesRegex(guard.CompatibilityError, "record omits"):
            self.check([self.entry, current])

    def test_astra_completion_cannot_hide_a_bad_historical_wave_transition(self):
        bad_legacy = self.successor_entry(self.wave, mission=optimization.MISSION)
        current = self.successor_entry(self.path, mission=optimization.ASTRA_COMPLETION_MISSION)
        with self.assertRaisesRegex(guard.CompatibilityError, "exact coordinator botanical invalidation"):
            self.check([self.entry, bad_legacy, current])

    def test_column_successor_appends_after_frozen_astra_native_transitions(self):
        previous = optimization.ASTRA_COMPLETION_MISSION
        mission = optimization.ASTRA_COLUMN_SUCCESSOR_MISSION
        self.assertEqual(optimization.MISSION_PATHS[mission], frozenset((self.path, self.wave)))
        self.assertEqual(optimization.MISSION_PATHS[previous], frozenset((self.path, self.wave)))
        self.assertGreater(optimization.MISSION_ORDER[mission], optimization.MISSION_ORDER[previous])
        copy = self.successor_entry(self.path, mission=previous)
        wave = self.successor_entry(self.wave, mission=previous)
        frozen = copy.copy(), wave.copy()
        next_copy = self.successor_entry(self.path, mission=mission)
        next_wave = self.successor_entry(self.wave, mission=mission)
        entries = [self.entry, copy, wave, next_copy, next_wave]
        result = self.check(entries)
        self.assertEqual((result["transitions"][1], result["transitions"][2]), frozen)
        self.assertEqual(result["source_commit"], next_wave["source_commit"])
        self.assertEqual(result["mission"], mission)
        self.assertEqual(result["disposition"], "Draft/HOLD")
        self.assertFalse(result["runtime_execution"])
        self.refuse([self.entry, next_copy, next_wave])
        self.refuse([self.entry, copy, wave, {**next_copy, "from_lf_sha256": copy["from_lf_sha256"]}, next_wave])

    def test_column_successor_refuses_other_paths_and_every_prior_scope(self):
        mission = optimization.ASTRA_COLUMN_SUCCESSOR_MISSION
        for name in (self.shader, self.header, self.storage, self.catalogue,
                     "native/src/world_megaflora.inc", "native/src/world_pressure.inc"):
            self.assertNotIn(name, optimization.MISSION_PATHS[mission])
        current = self.successor_entry(self.path, mission=mission)
        later = self.successor_entry(self.wave, mission=mission)
        for earlier in optimization.MISSION_ORDER:
            if optimization.MISSION_ORDER[earlier] >= optimization.MISSION_ORDER[mission]:
                continue
            path = self.path if self.path in optimization.MISSION_PATHS[earlier] else self.shader
            with self.subTest(mission=earlier):
                with self.assertRaisesRegex(guard.CompatibilityError, "earlier mission cannot resume"):
                    self.check([self.entry, current, {**later, "path": path, "mission": earlier}])
        forbidden = self.successor_entry(self.header, mission=mission)
        with self.assertRaisesRegex(guard.CompatibilityError, "outside this mission's reviewed scope"):
            self.check([self.entry, current, later, forbidden])

    def test_column_successor_retains_exact_commit_record_and_drift_refusal(self):
        mission = optimization.ASTRA_COLUMN_SUCCESSOR_MISSION
        current = self.successor_entry(self.path, mission=mission)
        self.refuse([self.entry, {**current, "source_commit": current["source_commit"][:12]}])
        for field in ("from_lf_sha256", "to_lf_sha256"):
            self.refuse([self.entry, {**current, field: "0" * 64}])
        self.write(self.path, b"unregistered retained-column implementation\n")
        with self.assertRaisesRegex(guard.CompatibilityError, "unreviewed source-byte drift"):
            self.check([self.entry, current])
        self.git("checkout", "--", self.path)
        record = self.root / current["record"]
        self.write(current["record"], record.read_bytes().replace(mission.encode(),
            optimization.ASTRA_COMPLETION_MISSION.encode()))
        self.commit("mislabelled retained-column source record")
        with self.assertRaisesRegex(guard.CompatibilityError, "record omits"):
            self.check([self.entry, current])

    def test_column_successor_cannot_hide_a_bad_historical_wave_transition(self):
        bad = self.successor_entry(self.wave, mission=optimization.MISSION)
        accepted = self.successor_entry(self.path, mission=optimization.ASTRA_COMPLETION_MISSION)
        current = self.successor_entry(self.wave, mission=optimization.ASTRA_COLUMN_SUCCESSOR_MISSION)
        with self.assertRaisesRegex(guard.CompatibilityError, "exact coordinator botanical invalidation"):
            self.check([self.entry, bad, accepted, current])

    def test_palette_completion_is_palette_only_after_retained_native_columns(self):
        mission = optimization.ASTRA_PALETTE_COMPLETION_MISSION
        self.assertEqual(optimization.MISSION_PATHS[mission], frozenset((self.shader,)))
        self.assertGreater(optimization.MISSION_ORDER[mission],
                           optimization.MISSION_ORDER[optimization.ASTRA_COLUMN_SUCCESSOR_MISSION])
        columns = self.successor_entry(self.wave, mission=optimization.ASTRA_COLUMN_SUCCESSOR_MISSION)
        palette = self.successor_entry(self.shader, mission=mission)
        entries = [self.entry, columns, palette]
        result = self.check(entries)
        self.assertEqual(result["transitions"], entries)
        self.assertEqual(result["disposition"], "Draft/HOLD")
        self.assertFalse(result["runtime_execution"])
        for path in (self.path, self.wave, self.header):
            with self.subTest(path=path):
                with self.assertRaisesRegex(guard.CompatibilityError, "outside this mission's reviewed scope"):
                    self.check([self.entry, columns, {**palette, "path": path}])

    def test_palette_completion_cannot_resume_previous_missions(self):
        palette = self.successor_entry(self.shader,
            mission=optimization.ASTRA_PALETTE_COMPLETION_MISSION)
        native = self.successor_entry(self.path, mission=optimization.ASTRA_COLUMN_SUCCESSOR_MISSION)
        with self.assertRaisesRegex(guard.CompatibilityError, "earlier mission cannot resume"):
            self.check([self.entry, palette, native])

    def test_palette_completion_retains_source_record_and_drift_refusals(self):
        mission = optimization.ASTRA_PALETTE_COMPLETION_MISSION
        palette = self.successor_entry(self.shader, mission=mission)
        for field in ("from_lf_sha256", "to_lf_sha256"):
            self.refuse([self.entry, {**palette, field: "0" * 64}])
        self.refuse([self.entry, {**palette, "source_commit": palette["source_commit"][:12]}])
        self.write(self.shader, b"unreviewed palette shader\n")
        with self.assertRaisesRegex(guard.CompatibilityError, "unreviewed source-byte drift"):
            self.check([self.entry, palette])
        self.git("checkout", "--", self.shader)
        record = self.root / palette["record"]
        self.write(palette["record"], record.read_bytes().replace(mission.encode(), b"wrong mission"))
        self.commit("mislabelled palette review")
        with self.assertRaisesRegex(guard.CompatibilityError, "record omits"):
            self.check([self.entry, palette])

    def test_palette_backend_completion_has_only_ordered_palette_authority(self):
        mission = optimization.ASTRA_PALETTE_BACKEND_COMPLETION_MISSION
        self.assertEqual(optimization.MISSION_PATHS[mission], frozenset((self.shader,)))
        self.assertGreater(optimization.MISSION_ORDER[mission],
                           optimization.MISSION_ORDER[optimization.ASTRA_PALETTE_COMPLETION_MISSION])
        prior = self.successor_entry(self.shader, mission=optimization.ASTRA_PALETTE_COMPLETION_MISSION)
        current = self.successor_entry(self.shader, mission=mission)
        entries = [self.entry, prior, current]
        result = self.check(entries)
        self.assertEqual(result["transitions"], entries)
        self.assertEqual(result["disposition"], "Draft/HOLD")
        self.assertFalse(result["runtime_execution"])
        for path in (self.path, self.wave, self.header, self.storage, self.catalogue):
            self.assertNotIn(path, optimization.MISSION_PATHS[mission])
            self.refuse([self.entry, prior, {**current, "path": path}])
        resumed = self.successor_entry(self.shader, mission=optimization.ASTRA_PALETTE_COMPLETION_MISSION)
        with self.assertRaisesRegex(guard.CompatibilityError, "earlier mission cannot resume"):
            self.check([*entries, resumed])

    def test_palette_backend_completion_keeps_hash_record_and_drift_refusals(self):
        mission = optimization.ASTRA_PALETTE_BACKEND_COMPLETION_MISSION
        current = self.successor_entry(self.shader, mission=mission)
        for field in ("from_lf_sha256", "to_lf_sha256"):
            self.refuse([self.entry, {**current, field: "0" * 64}])
        self.refuse([self.entry, {**current, "source_commit": current["source_commit"][:12]}])
        self.write(self.shader, b"unreviewed endpoint change\n")
        with self.assertRaisesRegex(guard.CompatibilityError, "unreviewed source-byte drift"):
            self.check([self.entry, current])
        self.git("checkout", "--", self.shader)
        record = self.root / current["record"]
        self.write(current["record"], record.read_bytes().replace(mission.encode(), b"wrong mission"))
        self.commit("mislabelled endpoint source record")
        with self.assertRaisesRegex(guard.CompatibilityError, "record omits"):
            self.check([self.entry, current])

    def test_palette_backend_completion_requires_actual_implementation_ancestry(self):
        current = self.successor_entry(self.shader,
            mission=optimization.ASTRA_PALETTE_BACKEND_COMPLETION_MISSION)
        target = (self.root / self.shader).read_bytes()
        reviewed = self.git("rev-parse", "HEAD")
        self.git("checkout", "--quiet", "-b", "unrelated-endpoint", self.base)
        self.write(self.shader, target)
        unrelated = self.commit("identical endpoint on unrelated branch")
        self.git("checkout", "--quiet", reviewed)
        with self.assertRaisesRegex(guard.CompatibilityError, "outside ordered retained ancestry"):
            self.check([self.entry, {**current, "source_commit": unrelated}])

    def test_stability_closure_appends_two_exact_palette_transitions_only(self):
        mission = optimization.STABILITY_CLOSURE_MISSION
        self.assertEqual(optimization.MISSION_PATHS[mission], frozenset((self.shader,)))
        self.assertGreater(optimization.MISSION_ORDER[mission],
                           optimization.MISSION_ORDER[optimization.ASTRA_PALETTE_BACKEND_COMPLETION_MISSION])
        prior = self.successor_entry(self.shader, mission=optimization.ASTRA_PALETTE_BACKEND_COMPLETION_MISSION)
        rgba = self.successor_entry(self.shader, mission=mission)
        union = self.successor_entry(self.shader, mission=mission)
        entries = [self.entry, prior, rgba, union]
        result = self.check(entries)
        self.assertEqual(result["transitions"], entries)
        self.assertEqual(result["disposition"], "Draft/HOLD")
        self.assertFalse(result["runtime_execution"])
        for path in (self.path, self.wave, self.header, self.storage, self.catalogue):
            self.assertNotIn(path, optimization.MISSION_PATHS[mission])
            self.refuse([self.entry, prior, rgba, {**union, "path": path}])
        resumed = self.successor_entry(self.shader, mission=optimization.ASTRA_PALETTE_BACKEND_COMPLETION_MISSION)
        with self.assertRaisesRegex(guard.CompatibilityError, "earlier mission cannot resume"):
            self.check([*entries, resumed])

    def test_stability_closure_keeps_hash_record_and_drift_refusals(self):
        mission = optimization.STABILITY_CLOSURE_MISSION
        current = self.successor_entry(self.shader, mission=mission)
        for field in ("from_lf_sha256", "to_lf_sha256"):
            self.refuse([self.entry, {**current, field: "0" * 64}])
        self.refuse([self.entry, {**current, "source_commit": current["source_commit"][:12]}])
        self.write(self.shader, b"unreviewed optional renderer bytes\n")
        with self.assertRaisesRegex(guard.CompatibilityError, "unreviewed source-byte drift"):
            self.check([self.entry, current])
        self.git("checkout", "--", self.shader)
        record = self.root / current["record"]
        self.write(current["record"], record.read_bytes().replace(mission.encode(), b"wrong mission"))
        self.commit("mislabelled retained renderer record")
        with self.assertRaisesRegex(guard.CompatibilityError, "record omits"):
            self.check([self.entry, current])

    def test_stability_closure_requires_retained_implementation_ancestry(self):
        current = self.successor_entry(self.shader, mission=optimization.STABILITY_CLOSURE_MISSION)
        target = (self.root / self.shader).read_bytes()
        reviewed = self.git("rev-parse", "HEAD")
        self.git("checkout", "--quiet", "-b", "unrelated-retained-renderer", self.base)
        self.write(self.shader, target)
        unrelated = self.commit("identical optional renderer on unrelated branch")
        self.git("checkout", "--quiet", reviewed)
        with self.assertRaisesRegex(guard.CompatibilityError, "outside ordered retained ancestry"):
            self.check([self.entry, {**current, "source_commit": unrelated}])

    def test_feature_reconciliation_has_exact_closed_scope_after_stability(self):
        mission = optimization.FEATURE_RECONCILIATION_MISSION
        self.assertEqual(optimization.MISSION_PATHS[mission], frozenset((
            self.shader, self.header, self.path,
            "native/src/world_base_kernels.inc", "native/src/world_pair_reaction.inc",
            "native/src/world_pressure.inc", "native/src/world_rule_prelude.inc")))
        self.assertGreater(optimization.MISSION_ORDER[mission],
                           optimization.MISSION_ORDER[optimization.STABILITY_CLOSURE_MISSION])
        prior = self.successor_entry(self.shader, mission=optimization.STABILITY_CLOSURE_MISSION)
        native = self.successor_entry(self.path, mission=mission)
        palette = self.successor_entry(self.shader, mission=mission)
        entries = [self.entry, prior, native, palette]
        result = self.check(entries)
        self.assertEqual(result["transitions"], entries)
        self.assertEqual(result["disposition"], "Draft/HOLD")
        self.assertFalse(result["runtime_execution"])
        for path in (self.wave, self.storage, self.catalogue,
                     "native/src/world_megaflora.inc", "native/include/cybersand/megaflora.hpp"):
            self.assertNotIn(path, optimization.MISSION_PATHS[mission])
            self.refuse([self.entry, prior, native, {**palette, "path": path}])
        resumed = self.successor_entry(self.shader, mission=optimization.STABILITY_CLOSURE_MISSION)
        with self.assertRaisesRegex(guard.CompatibilityError, "earlier mission cannot resume"):
            self.check([*entries, resumed])

    def test_feature_reconciliation_preserves_hash_record_and_drift_refusals(self):
        mission = optimization.FEATURE_RECONCILIATION_MISSION
        current = self.successor_entry(self.header, mission=mission)
        for field in ("from_lf_sha256", "to_lf_sha256"):
            self.refuse([self.entry, {**current, field: "0" * 64}])
        self.refuse([self.entry, {**current, "source_commit": current["source_commit"][:12]}])
        self.write(self.header, b"unreviewed later integration bytes\n")
        with self.assertRaisesRegex(guard.CompatibilityError, "unreviewed source-byte drift"):
            self.check([self.entry, current])
        self.git("checkout", "--", self.header)
        record = self.root / current["record"]
        self.write(current["record"], record.read_bytes().replace(mission.encode(), b"wrong mission"))
        self.commit("mislabelled feature integration record")
        with self.assertRaisesRegex(guard.CompatibilityError, "record omits"):
            self.check([self.entry, current])

    def test_feature_reconciliation_refuses_same_bytes_outside_retained_ancestry(self):
        current = self.successor_entry(self.header, mission=optimization.FEATURE_RECONCILIATION_MISSION)
        target = (self.root / self.header).read_bytes()
        reviewed = self.git("rev-parse", "HEAD")
        self.git("checkout", "--quiet", "-b", "unrelated-feature-integration", self.base)
        self.write(self.header, target)
        unrelated = self.commit("identical integration bytes on unrelated branch")
        self.git("checkout", "--quiet", reviewed)
        with self.assertRaisesRegex(guard.CompatibilityError, "outside ordered retained ancestry"):
            self.check([self.entry, {**current, "source_commit": unrelated}])

    def test_objectshard_reconciliation_has_only_two_world_paths_after_features(self):
        mission = optimization.OBJECTSHARD_RECONCILIATION_MISSION
        self.assertEqual(optimization.MISSION_PATHS[mission], frozenset((self.header, self.path)))
        self.assertGreater(optimization.MISSION_ORDER[mission],
                           optimization.MISSION_ORDER[optimization.FEATURE_RECONCILIATION_MISSION])
        prior = self.successor_entry(self.path, mission=optimization.FEATURE_RECONCILIATION_MISSION)
        current = self.successor_entry(self.header, mission=mission)
        entries = [self.entry, prior, current]
        result = self.check(entries)
        self.assertEqual(result["transitions"], entries)
        self.assertEqual(result["disposition"], "Draft/HOLD")
        self.assertFalse(result["runtime_execution"])
        for path in (self.wave, self.shader, self.storage, self.catalogue,
                     "native/src/world_pressure.inc", "native/src/world_base_kernels.inc",
                     "native/src/world_megaflora.inc"):
            self.assertNotIn(path, optimization.MISSION_PATHS[mission])
            self.refuse([self.entry, prior, {**current, "path": path}])
        resumed = self.successor_entry(self.path, mission=optimization.FEATURE_RECONCILIATION_MISSION)
        with self.assertRaisesRegex(guard.CompatibilityError, "earlier mission cannot resume"):
            self.check([*entries, resumed])

    def test_development_baseline_retains_all_82_transitions_and_prior_scopes(self):
        def digest(value):
            return hashlib.sha256(json.dumps(value, sort_keys=True,
                separators=(",", ":")).encode()).hexdigest()
        mission = optimization.DEVELOPMENT_BASELINE_MISSION
        self.assertEqual(digest(optimization.TRANSITIONS[:82]),
                         "edcecba7218db98e7d450078c7124ec03d375c36d3906c16b9cccc57bef48a3a")
        self.assertEqual(digest(sorted(optimization.ALLOWED_PATHS)),
                         "f231331733a7dd0e0d4ca11fd2bf46bda8fdc091efd1c69d944b8cfad54d291c")
        self.assertEqual(digest({k: sorted(v) for k, v in optimization.MISSION_PATHS.items()
                                 if k not in (mission, optimization.WAVE_HYBRID_MISSION,
                                              optimization.WAVE_HYBRID_LEGACY_REFUSAL_MISSION,
                                              optimization.WAVE_DISCHARGE_MISSION,
                                              optimization.WAVE_DISCHARGE_HASH_MISSION)}),
                         "cf61ae154c64b2ea61856feb1b9eed462cd94d1fce47c635211d1c23e2a0d12f")
        self.assertEqual(digest({k: v for k, v in optimization.MISSION_ORDER.items()
                                 if k not in (mission, optimization.WAVE_HYBRID_MISSION,
                                              optimization.WAVE_HYBRID_LEGACY_REFUSAL_MISSION,
                                              optimization.WAVE_DISCHARGE_MISSION,
                                              optimization.WAVE_DISCHARGE_HASH_MISSION)}),
                         "ddc6cdc7def392ad93a82a851ff84132c051e33931769cecfb77f4bfb0d590af")
        selected = optimization.TRANSITIONS[82:86]
        self.assertEqual(len(selected), 4)
        self.assertEqual({row["mission"] for row in selected}, {mission})
        self.assertEqual({row["source_commit"] for row in selected},
                         {"83608c95362ca6bd174b482b0ef62c6ccf25acbb"})

    def test_wave_hybrid_adds_only_three_exact_records_and_retains_87(self):
        import hashlib
        import json
        prior = optimization.TRANSITIONS[:87]
        self.assertEqual(hashlib.sha256(json.dumps(prior[:86], sort_keys=True,
            separators=(",", ":")).encode()).hexdigest(),
            "0a08d24a9e68211dd5bf33182e7b37220379b9c78ed400ceef8ced8b0c9d354a")
        self.assertEqual(prior[86]["source_commit"], "ae8c4270592be3157af1d0d78b543e71eb26a4e8")
        mission = optimization.WAVE_HYBRID_MISSION
        self.assertEqual(optimization.MISSION_PATHS[mission], frozenset((self.header, self.path, self.wave)))
        self.assertGreater(optimization.MISSION_ORDER[mission],
                           optimization.MISSION_ORDER[optimization.DEVELOPMENT_BASELINE_MISSION])
        rows = optimization.TRANSITIONS[87:90]
        self.assertEqual(len(optimization.TRANSITIONS[:90]), 90)
        self.assertEqual({row["path"] for row in rows}, optimization.MISSION_PATHS[mission])
        self.assertEqual({row["source_commit"] for row in rows}, {"18acc5f91fa041535a58c5791b6ab36c5a58158e"})
        self.assertEqual({row["mission"] for row in rows}, {mission})
        self.assertEqual({row["record"] for row in rows}, {"docs/audits/2026-12-13-wave-hybrid-005-source-admission.md"})
        for row in rows:
            self.assertEqual(guard.sha(guard._retained_file(guard.ROOT, row["source_commit"], row["path"])),
                             row["to_lf_sha256"])
            self.assertEqual(guard.sha(guard._retained_file(guard.ROOT, "bd060b2c8da15a69c1f00b68fdb26e88c92591c5", row["path"])),
                             row["from_lf_sha256"])

    def test_wave_hybrid_rejects_out_of_scope_and_later_drift(self):
        mission = optimization.WAVE_HYBRID_MISSION
        entry = self.successor_entry(self.wave, mission=mission)
        self.assertEqual(self.check([self.entry, entry])["mission"], mission)
        for path in (self.shader, self.storage, self.catalogue, "native/src/world_pressure.inc"):
            self.refuse([self.entry, {**entry, "path": path}])
        for field in ("from_lf_sha256", "to_lf_sha256"):
            self.refuse([self.entry, {**entry, field: "0" * 64}])
        self.write(self.wave, b"unreviewed Wave drift\n")
        self.refuse([self.entry, entry])

    def test_hybrid_legacy_refusal_has_separate_one_path_scope(self):
        mission = optimization.WAVE_HYBRID_LEGACY_REFUSAL_MISSION
        pressure = "native/src/world_pressure.inc"
        self.assertEqual(optimization.MISSION_PATHS[mission], frozenset((pressure,)))
        self.assertGreater(optimization.MISSION_ORDER[mission],
                           optimization.MISSION_ORDER[optimization.WAVE_HYBRID_MISSION])
        entry = self.successor_entry(pressure, mission=mission)
        result = self.check([self.entry, entry])
        self.assertEqual(result["mission"], mission)
        self.assertEqual(result["disposition"], "Draft/HOLD")
        self.assertFalse(result["runtime_execution"])
        for path in (self.path, self.header, self.wave, self.shader, self.catalogue, self.storage):
            with self.subTest(path=path):
                self.refuse([self.entry, {**entry, "path": path}])
        for field in ("from_lf_sha256", "to_lf_sha256"):
            self.refuse([self.entry, {**entry, field: "0" * 64}])
        self.refuse([self.entry, {**entry, "record": "docs/audits/missing-refusal.md"}])
        self.write(pressure, b"later unregistered serialization drift\n")
        self.refuse([self.entry, entry])

    def test_discharge_two_path_scope_refuses_drift_and_earlier_mission_resume(self):
        mission=optimization.WAVE_DISCHARGE_MISSION
        self.assertEqual(optimization.MISSION_PATHS[mission],frozenset((self.header,self.wave)))
        header=self.successor_entry(self.header,mission=mission)
        wave=self.successor_entry(self.wave,mission=mission)
        entries=[self.entry,header,wave]
        self.assertEqual(self.check(entries)["mission"],mission)
        for path in (self.path,self.shader,self.catalogue,self.storage,"native/src/world_pressure.inc"):
            self.refuse([self.entry,header,{**wave,"path":path}])
        for field in ("from_lf_sha256","to_lf_sha256"):
            self.refuse([self.entry,header,{**wave,field:"0"*64}])
        self.refuse([self.entry,header,{**wave,"record":"docs/audits/missing-discharge.md"}])
        resumed=self.successor_entry(self.path,mission=optimization.WAVE_HYBRID_MISSION)
        self.refuse([*entries,resumed])
        self.write(self.wave,b"unregistered later drain-slot law\n")
        self.refuse(entries)

    def test_discharge_physical_hash_scope_cannot_resume_the_drain_mission(self):
        mission=optimization.WAVE_DISCHARGE_HASH_MISSION
        self.assertEqual(optimization.MISSION_PATHS[mission],frozenset(("native/src/world_pressure.inc",)))
        entry=self.successor_entry("native/src/world_pressure.inc",mission=mission)
        self.assertEqual(self.check([self.entry,entry])["mission"],mission)
        for path in (self.header,self.wave,self.path,self.storage,self.shader):
            self.refuse([self.entry,{**entry,"path":path}])
        for field in ("from_lf_sha256","to_lf_sha256"):
            self.refuse([self.entry,{**entry,field:"0"*64}])
        resumed=self.successor_entry(self.wave,mission=optimization.WAVE_DISCHARGE_MISSION)
        self.refuse([self.entry,entry,resumed])

    def test_hybrid_cannot_resume_after_legacy_refusal(self):
        entry = self.successor_entry("native/src/world_pressure.inc",
            mission=optimization.WAVE_HYBRID_LEGACY_REFUSAL_MISSION)
        resumed = self.successor_entry(self.wave, mission=optimization.WAVE_HYBRID_MISSION)
        with self.assertRaisesRegex(guard.CompatibilityError, "earlier mission cannot resume"):
            self.check([self.entry, entry, resumed])

    def test_development_baseline_has_exact_four_path_scope_and_cannot_reopen_m5(self):
        mission = optimization.DEVELOPMENT_BASELINE_MISSION
        self.assertEqual(optimization.MISSION_PATHS[mission], frozenset((
            self.header, self.path, self.wave, "native/src/world_pressure.inc")))
        self.assertGreater(optimization.MISSION_ORDER[mission],
                           optimization.MISSION_ORDER[optimization.OBJECTSHARD_RECONCILIATION_MISSION])
        prior = self.successor_entry(self.header,
            mission=optimization.OBJECTSHARD_RECONCILIATION_MISSION)
        current = self.successor_entry(self.wave, mission=mission)
        entries = [self.entry, prior, current]
        result = self.check(entries)
        self.assertEqual(result["transitions"], entries)
        self.assertEqual(result["disposition"], "Draft/HOLD")
        self.assertFalse(result["runtime_execution"])
        for path in (self.shader, self.storage, self.catalogue,
                     "native/src/world_quantity.inc", "native/src/world_base_kernels.inc",
                     "native/src/world_megaflora.inc", "native/include/cybersand/megaflora.hpp"):
            self.assertNotIn(path, optimization.MISSION_PATHS[mission])
            self.refuse([self.entry, prior, {**current, "path": path}])
        resumed = self.successor_entry(self.path,
            mission=optimization.OBJECTSHARD_RECONCILIATION_MISSION)
        with self.assertRaisesRegex(guard.CompatibilityError, "earlier mission cannot resume"):
            self.check([*entries, resumed])

    def test_development_baseline_refuses_forged_hashes_record_and_later_drift(self):
        mission = optimization.DEVELOPMENT_BASELINE_MISSION
        current = self.successor_entry(self.wave, mission=mission)
        for field in ("from_lf_sha256", "to_lf_sha256"):
            self.refuse([self.entry, {**current, field: "0" * 64}])
        self.refuse([self.entry, {**current, "source_commit": current["source_commit"][:12]}])
        self.refuse([self.entry, {**current, "record": "docs/audits/not-committed.md"}])
        self.write(self.wave, b"unreviewed later Wave source\n")
        with self.assertRaisesRegex(guard.CompatibilityError, "unreviewed source-byte drift"):
            self.check([self.entry, current])
        self.git("checkout", "--", self.wave)
        record = self.root / current["record"]
        self.write(current["record"], record.read_bytes().replace(mission.encode(), b"wrong mission"))
        self.commit("mislabelled development source review")
        with self.assertRaisesRegex(guard.CompatibilityError, "record omits"):
            self.check([self.entry, current])

    def test_development_baseline_refuses_identical_bytes_from_unrelated_history(self):
        current = self.successor_entry(self.wave,
            mission=optimization.DEVELOPMENT_BASELINE_MISSION)
        target = (self.root / self.wave).read_bytes()
        reviewed = self.git("rev-parse", "HEAD")
        self.git("checkout", "--quiet", "-b", "unrelated-development-source", self.base)
        self.write(self.wave, target)
        unrelated = self.commit("identical Wave bytes without retained integration ancestry")
        self.git("checkout", "--quiet", reviewed)
        with self.assertRaisesRegex(guard.CompatibilityError, "outside ordered retained ancestry"):
            self.check([self.entry, {**current, "source_commit": unrelated}])

    def test_objectshard_reconciliation_preserves_hash_record_and_drift_refusals(self):
        mission = optimization.OBJECTSHARD_RECONCILIATION_MISSION
        current = self.successor_entry(self.header, mission=mission)
        for field in ("from_lf_sha256", "to_lf_sha256"):
            self.refuse([self.entry, {**current, field: "0" * 64}])
        self.refuse([self.entry, {**current, "source_commit": current["source_commit"][:12]}])
        self.write(self.header, b"unreviewed later ObjectShard bytes\n")
        with self.assertRaisesRegex(guard.CompatibilityError, "unreviewed source-byte drift"):
            self.check([self.entry, current])
        self.git("checkout", "--", self.header)
        record = self.root / current["record"]
        self.write(current["record"], record.read_bytes().replace(mission.encode(), b"wrong mission"))
        self.commit("mislabelled ObjectShard integration record")
        with self.assertRaisesRegex(guard.CompatibilityError, "record omits"):
            self.check([self.entry, current])

    def test_objectshard_reconciliation_refuses_same_bytes_outside_retained_ancestry(self):
        current = self.successor_entry(self.header, mission=optimization.OBJECTSHARD_RECONCILIATION_MISSION)
        target = (self.root / self.header).read_bytes()
        reviewed = self.git("rev-parse", "HEAD")
        self.git("checkout", "--quiet", "-b", "unrelated-objectshard-integration", self.base)
        self.write(self.header, target)
        unrelated = self.commit("identical ObjectShard bytes on unrelated branch")
        self.git("checkout", "--quiet", reviewed)
        with self.assertRaisesRegex(guard.CompatibilityError, "outside ordered retained ancestry"):
            self.check([self.entry, {**current, "source_commit": unrelated}])

    def test_definitive_admission_rejects_same_bytes_outside_retained_ancestry(self):
        shader = self.successor_entry(self.shader,
            mission=optimization.FOUNDATION_DEFINITIVE_ADMISSION_MISSION)
        target = (self.root / self.shader).read_bytes()
        reviewed = self.git("rev-parse", "HEAD")
        self.git("checkout", "--quiet", "-b", "unrelated-palette", self.base)
        self.write(self.shader, target)
        unrelated = self.commit("identical palette on unrelated branch")
        self.git("checkout", "--quiet", reviewed)
        with self.assertRaisesRegex(guard.CompatibilityError, "outside ordered retained ancestry"):
            self.check([self.entry, {**shader, "source_commit": unrelated}])

    def test_definitive_admission_preserves_lf_normalization_without_accepting_new_bytes(self):
        shader = self.successor_entry(self.shader,
            mission=optimization.FOUNDATION_DEFINITIVE_ADMISSION_MISSION)
        entries = [self.entry, shader]
        target = (self.root / self.shader).read_bytes()
        self.write(self.shader, target.replace(b"\n", b"\r\n"))
        self.assertEqual(self.check(entries)["source_commit"], shader["source_commit"])
        self.write(self.shader, target + b"\r")
        with self.assertRaisesRegex(guard.CompatibilityError, "unreviewed source-byte drift"):
            self.check(entries)

    def test_cumulative_wave_registration_cannot_erase_a_bad_historical_wave_transition(self):
        bad_legacy = self.successor_entry(self.wave, mission=optimization.MISSION)
        native = self.successor_entry(mission=optimization.NATIVE_CONVERGENCE_MISSION)
        self.refuse([self.entry, bad_legacy, native])

    def test_cumulative_wave_uses_separate_exact_scope_and_refuses_unregistered_drift(self):
        native = self.successor_entry(self.wave, mission=optimization.NATIVE_CONVERGENCE_MISSION)
        self.assertEqual(self.check([self.entry, native])["source_commit"], native["source_commit"])
        self.write(self.wave, b"unregistered Wave mutation\n")
        self.refuse([self.entry, native])

    def test_uncommitted_candidate_drift_refused(self):
        self.write(self.path, b"same filename, different source\n")
        self.refuse()

    def test_storage_and_catalogue_are_immutable(self):
        for name in (self.storage, self.catalogue, self.wave):
            with self.subTest(name=name):
                self.write(name, b"unapproved identity or carrier change\n")
                self.refuse()
                self.write(name, self.before[name])

    def test_header_metadata_cannot_escape_registration(self):
        self.write(self.header, b"different persistent data layout\n")
        self.refuse()

    def test_illegal_transition_paths_refused(self):
        for name in (self.storage, self.catalogue, "native/src/world_wave.inc", "../world.cpp"):
            with self.subTest(name=name):
                entry = {**self.entry, "path": name}
                self.refuse([entry])

    def test_wrong_from_digest_or_forged_target_refused(self):
        for field in ("from_lf_sha256", "to_lf_sha256"):
            self.refuse([{**self.entry, field: "0" * 64}])

    def test_abbreviated_commit_and_nonancestor_refused(self):
        self.refuse([{**self.entry, "source_commit": self.source[:12]}])
        self.refuse([{**self.entry, "source_commit": self.base}])

    def test_uncommitted_or_incomplete_review_refused(self):
        self.refuse([{**self.entry, "record": "docs/audits/missing-review.md"}])
        self.write(self.entry["record"], b"This review omits the exact implementation.\n")
        self.commit("incomplete review")
        self.refuse()

    def test_mission_and_field_inventory_are_closed(self):
        self.refuse([{**self.entry, "mission": "different programme"}])
        self.refuse([{**self.entry, "automatic_accept": True}])
        entry = copy.deepcopy(self.entry)
        del entry["record"]
        self.refuse([entry])

    def test_regular_input_required(self):
        path = self.root / self.path
        original = path.with_name("copy.cpp")
        path.rename(original)
        path.symlink_to(original.name)
        self.refuse()

    def test_repeated_or_disconnected_chain_refused(self):
        self.refuse([self.entry, self.entry])

    def added_header(self, name="native/include/cybersand/megaflora_work_census.hpp",
                     mission=optimization.MISSION):
        self.write(name, b"optional bounded diagnostic counters\n")
        commit = self.commit("new optional instrumentation input")
        entry = {**self.entry, "path": name, "source_commit": commit,
                 "from_lf_sha256": optimization.ABSENT,
                 "to_lf_sha256": guard.sha((self.root / name).read_bytes()),
                 "record": "docs/audits/fixture-added-input.md", "mission": mission}
        self.write(entry["record"], ("\n".join([mission, "Draft/HOLD", self.base,
            name, entry["from_lf_sha256"], entry["to_lf_sha256"], commit]) + "\n").encode())
        self.commit("bind new instrumentation input")
        return entry

    def test_added_header_requires_explicit_committed_admission(self):
        entry = self.added_header()
        self.refuse()
        result = self.check([self.entry, entry])
        self.assertEqual(result["input_count"], len(self.before) + 1)
        self.assertIn(entry["path"], result["sources"])

    def test_added_header_only_drift_is_refused(self):
        entry = self.added_header()
        self.write(entry["path"], b"unreviewed replacement of included diagnostic header\n")
        self.refuse([self.entry, entry])

    def test_added_header_wrong_absence_or_repeated_addition_is_refused(self):
        entry = self.added_header()
        self.refuse([self.entry, {**entry, "from_lf_sha256": "1" * 64}])
        self.refuse([self.entry, entry, entry])

    def test_compact_cache_header_requires_exact_convergence_admission(self):
        entry = self.added_header("native/include/cybersand/botanical_noop_cache.hpp",
                                  optimization.CONVERGENCE_MISSION)
        self.refuse()
        value = self.check([self.entry, entry])
        self.assertEqual(value["mission"], optimization.CONVERGENCE_MISSION)
        self.assertIn(entry["path"], value["sources"])
        self.refuse([self.entry, {**entry, "mission": optimization.MISSION}])
        self.refuse([self.entry, {**entry, "from_lf_sha256": "1" * 64}])
        self.write(entry["path"], b"unreviewed compact cache\n")
        self.refuse([self.entry, entry])


class WavePublicationBoundary(unittest.TestCase):
    def setUp(self):
        root = Path(__file__).resolve().parents[2]
        name = "native/src/world_wave.inc"
        self.original = subprocess.check_output(["git", "show", optimization.BASE_SOURCE + ":" + name], cwd=root)
        # This predicate belongs to the original botanical transition. The
        # later cumulative Wave directory implementation has its own exact
        # source admission and must not be treated as that old one-line edit.
        self.candidate = subprocess.check_output(["git", "show",
            "26ba0c255afd4d41de4c2cb9d94543e49ad6e3c1:" + name], cwd=root)
        self.cumulative = (root / name).read_bytes()

    def test_only_reviewed_coordinator_invalidation_is_admitted(self):
        self.assertTrue(optimization.wave_invalidation_only(self.original, self.candidate))
        self.assertTrue(optimization.wave_invalidation_only(self.original, self.candidate.replace(b"\n", b"\r\n")))

    def test_unrelated_law_byte_or_unguarded_invalidation_is_refused(self):
        for candidate in (self.candidate + b"\n// unrelated Wave change\n",
                          self.candidate.replace(b"invalidate_botanical_noops(", b"different_operation(", 1),
                          self.candidate.replace(b"#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE)\n", b"", 1)):
            with self.subTest(candidate=candidate[-40:]):
                self.assertFalse(optimization.wave_invalidation_only(self.original, candidate))

    def test_missing_or_ambiguous_original_publication_site_is_refused(self):
        self.assertFalse(optimization.wave_invalidation_only(self.original + self.original, self.candidate))
        self.assertFalse(optimization.wave_invalidation_only(b"another Wave implementation", self.candidate))

    def test_cumulative_wave_is_not_misclassified_as_the_original_botanical_edit(self):
        self.assertFalse(optimization.wave_invalidation_only(self.original, self.cumulative))


if __name__ == "__main__":
    unittest.main()
