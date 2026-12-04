"""Synthetic custody controls; none of these fixtures claim native execution."""
from copy import deepcopy
import hashlib
import json
from pathlib import Path
import struct
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import delivery_contract as contract


class DeliveryCustody(unittest.TestCase):
    def git(self, *args):
        return subprocess.check_output(["git", "-c", "user.name=fixture", "-c",
            "user.email=fixture@example.invalid", *args], cwd=self.root, stderr=subprocess.STDOUT).decode().strip()

    def write(self, name, value):
        path = self.root / name; path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(value); return path

    def commit(self, message):
        self.git("add", "."); self.git("commit", "--quiet", "-m", message)
        return self.git("rev-parse", "HEAD")

    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="performance-delivery-contract-")
        self.addCleanup(temporary.cleanup); self.root = Path(temporary.name)
        self.git("init", "--quiet")
        self.write("native/include/cybersand/world.hpp", b"fixture header\n")
        self.write("native/src/world.cpp", b"original native fixture\n")
        self.write(contract.SCALE, b"unchanged original scale fixture\n")
        self.base = self.commit("frozen control fixture")
        self.write("native/src/world.cpp", b"exact optimization fixture\n")
        self.write(contract.PROBE, b"shared exact probe fixture\n")
        self.candidate = self.commit("candidate fixture")
        patched = patch.object(contract, "BASE", self.base); patched.start(); self.addCleanup(patched.stop)

    def identities(self, apparatus, static=False):
        digest = hashlib.sha256((self.root / apparatus).read_bytes()).hexdigest()
        sources = dict(apparatus_path=apparatus, apparatus_sha256=digest)
        builds = {}
        for role, commit in (("control", self.base), ("candidate", self.candidate)):
            inputs = contract.committed_inputs(self.root, commit)
            sources[role] = dict(commit=commit, tree=self.git("rev-parse", commit + "^{tree}"), dirty=False,
                inputs=inputs, native_inputs_sha256=hashlib.sha256(json.dumps(inputs, sort_keys=True).encode()).hexdigest())
            builds[role] = dict(source=deepcopy(sources[role]), apparatus=apparatus, apparatus_sha256=digest,
                compiler="Microsoft (R) C/C++ Optimizing Compiler synthetic fixture, never executed",
                flags=contract.compare.compiler_flags(True, False, [], static), sanitizers=False,
                static_msvc_runtime=static, binary_sha256="1" * 64,
                processes=[dict(returncode=0, log_sha256="0" * 64) for _ in range(5)])
        return sources, builds

    def report(self):
        sources, builds = self.identities(contract.PROBE)
        rows, processes, parity = [], [], []
        witness = dict(passed=True, observations=84, snapshot_files=27,
                       semantic_mismatches=[], byte_mismatches=[])
        for scene, workers, chunk in contract.compare.matrix(False, None, None):
            case = f"{scene}-c{chunk}-w{workers}"
            rows.append(dict(witness, case=case))
            for role in ("control", "candidate"):
                processes.append(dict(role=role, case=case, returncode=0, log_sha256="0" * 64,
                    command=[r"C:\owned build\trajectory.exe", r"C:\evidence\run", "--scenario", scene,
                             "--workers", str(workers), "--chunk-size", str(chunk), "--ticks", "1024",
                             "--trace-every", "16"]))
                if workers != 1:
                    parity.append(dict(witness, role=role, scenario=scene, chunk_size=chunk, workers=[1, workers]))
        return dict(schema="cybersand.megaflora-performance.comparison.v1", status="passed",
            platform="Windows-11", physical_owner_acceptance=False, sanitizers=False, development_subset=False,
            registered_95_percent_gate_evaluated=False, inherited_botanical_campaign_replaced=False,
            full_matrix=False, source_inputs=sources, builds=builds, comparisons=rows,
            worker_parity=parity, processes=processes)

    def validate(self, value):
        return contract.validate_exact_report(value, self.root, self.candidate)

    def test_complete_summary_bound_to_committed_source_is_admitted(self):
        self.validate(self.report())

    def test_duplicate_cases_cannot_replace_coverage(self):
        value = self.report(); value["comparisons"][0] = deepcopy(value["comparisons"][1])
        with self.assertRaisesRegex(ValueError, "cases are missing, duplicated"):
            self.validate(value)

    def test_duplicate_worker_pairs_cannot_replace_coverage(self):
        value = self.report(); value["worker_parity"][0] = deepcopy(value["worker_parity"][1])
        with self.assertRaisesRegex(ValueError, "worker parity"):
            self.validate(value)

    def test_summary_status_cannot_hide_failed_original_process(self):
        value = self.report(); value["processes"][0]["returncode"] = 1
        with self.assertRaisesRegex(ValueError, "processes are missing or failed"):
            self.validate(value)

    def test_shorter_horizon_cannot_supply_full_qualification(self):
        value = self.report(); value["processes"][0]["command"][9] = "512"
        with self.assertRaisesRegex(ValueError, "horizon or workload"):
            self.validate(value)

    def test_linux_execution_cannot_supply_windows_qualification(self):
        value = self.report(); value["platform"] = "Linux-x86_64"
        with self.assertRaisesRegex(ValueError, "actual Windows"):
            self.validate(value)

    def test_gcc_build_cannot_supply_msvc_qualification(self):
        value = self.report(); value["builds"]["candidate"]["compiler"] = "GCC"
        with self.assertRaisesRegex(ValueError, "MSVC"):
            self.validate(value)

    def test_source_drift_cannot_be_hidden_by_consistent_summary_digests(self):
        value = self.report()
        for source in (value["source_inputs"]["candidate"], value["builds"]["candidate"]["source"]):
            source["inputs"]["native/src/world.cpp"] = "f" * 64
            source["native_inputs_sha256"] = hashlib.sha256(json.dumps(source["inputs"], sort_keys=True).encode()).hexdigest()
        with self.assertRaisesRegex(ValueError, "native source inventory differs"):
            self.validate(value)

    def test_build_source_cannot_disagree_with_top_level_source(self):
        value = self.report(); value["builds"]["candidate"]["source"]["commit"] = self.base
        with self.assertRaisesRegex(ValueError, "build belongs to another source"):
            self.validate(value)

    def test_empty_byte_observations_are_refused(self):
        value = self.report(); value["comparisons"][0]["snapshot_files"] = 0
        with self.assertRaisesRegex(ValueError, "cases are missing, duplicated or incomplete"):
            self.validate(value)

    def bundle(self):
        sources, builds = self.identities(contract.SCALE, True)
        manifest = dict(schema="cybersand.megaflora-performance.portable-native.v1",
                        source_inputs=sources, builds=builds, binaries={})
        binaries = {}
        # A deliberately inert header-only format fixture, never launched.
        header = bytearray(154); header[:2] = b"MZ"
        struct.pack_into("<I", header, 60, 128); header[128:132] = b"PE\0\0"
        struct.pack_into("<H", header, 132, 0x8664)
        struct.pack_into("<H", header, 150, 2); struct.pack_into("<H", header, 152, 0x20B)
        for role in ("control", "candidate"):
            path = self.write(role + "-megaflora-scale.exe", bytes(header))
            binaries[role] = path; digest = contract.compare.digest(path)
            manifest["binaries"][role] = dict(file=path.name, sha256=digest)
            builds[role]["binary_sha256"] = digest
        return manifest, binaries

    def test_complete_static_runtime_bundle_custody_is_admitted(self):
        bundle, binaries = self.bundle()
        contract.validate_native_bundle(bundle, binaries, self.root, self.candidate)

    def test_dynamic_runtime_cannot_be_delivered_as_static_bundle(self):
        bundle, binaries = self.bundle()
        bundle["builds"]["candidate"]["flags"] = contract.compare.compiler_flags(True, False, [])
        bundle["builds"]["candidate"]["static_msvc_runtime"] = False
        with self.assertRaisesRegex(ValueError, "compiler/runtime configuration differs"):
            contract.validate_native_bundle(bundle, binaries, self.root, self.candidate)

    def test_renamed_nonwindows_binary_cannot_pass_matching_hashes(self):
        bundle, binaries = self.bundle(); path = binaries["candidate"]
        path.write_bytes(b"\x7fELF" + b"inert format fixture" * 4)
        digest = contract.compare.digest(path)
        bundle["binaries"]["candidate"]["sha256"] = bundle["builds"]["candidate"]["binary_sha256"] = digest
        with self.assertRaisesRegex(ValueError, "not Windows PE"):
            contract.validate_native_bundle(bundle, binaries, self.root, self.candidate)

    def test_changed_binary_cannot_reuse_build_identity(self):
        bundle, binaries = self.bundle(); path = binaries["candidate"]
        path.write_bytes(path.read_bytes() + b"changed")
        with self.assertRaisesRegex(ValueError, "binary bytes differ"):
            contract.validate_native_bundle(bundle, binaries, self.root, self.candidate)

    def test_altered_apparatus_cannot_relabel_original_workloads(self):
        bundle, binaries = self.bundle()
        bundle["source_inputs"]["apparatus_sha256"] = "f" * 64
        for role in ("control", "candidate"):
            bundle["builds"][role]["apparatus_sha256"] = "f" * 64
        with self.assertRaisesRegex(ValueError, "apparatus differs from committed"):
            contract.validate_native_bundle(bundle, binaries, self.root, self.candidate)


if __name__ == "__main__":
    unittest.main()

