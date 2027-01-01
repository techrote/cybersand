"""Bounded custody controls; these do not simulate or qualify Windows execution."""
from __future__ import annotations

import copy
import os
from pathlib import Path
import stat
import struct
import subprocess
import sys
import tempfile
import unittest
import zipfile

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(Path(__file__).resolve().parent))
import package_mainline_feature as package
import qualify_portable
import run_interactions
import water_contract

GENERATED_TEXTURE = """[remap]

importer="texture"
type="CompressedTexture2D"
uid="uid://abc123"
path="res://.godot/imported/alpha-cutout.png-e55300f0a143bde734085e86b9d9e06e.ctex"
metadata={
"vram_texture": false
}

[deps]

source_file="res://data/strata2/imports/alpha-cutout.png"
dest_files=["res://.godot/imported/alpha-cutout.png-e55300f0a143bde734085e86b9d9e06e.ctex"]

[params]

compress/mode=0
compress/high_quality=false
compress/lossy_quality=0.7
compress/uastc_level=0
compress/rdo_quality_loss=0.0
compress/hdr_compression=1
compress/normal_map=0
compress/channel_pack=0
mipmaps/generate=false
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/channel_remap/red=0
process/channel_remap/green=1
process/channel_remap/blue=2
process/channel_remap/alpha=3
process/fix_alpha_border=true
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=1
"""
TEXTURE = "godot/data/strata2/imports/alpha-cutout.png"
AUTHORED_IMPORT = "godot/addons/godot-rapier2d/Radial2D.svg.import"


class PortableControls(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix="cybersand-portable-")
        self.root = Path(self.temporary.name)

    def tearDown(self):
        self.temporary.cleanup()

    def archive(self, rows):
        target = self.root / "candidate.zip"
        with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED) as archive:
            for name, data in rows:
                archive.writestr(name, data)
        return target

    def test_measured_process_helpers_are_in_committed_payload(self):
        run_interactions.support_modules(ROOT)
        selected = set(subprocess.check_output(
            ["git", "-C", str(ROOT), "ls-files", "-z", "--", *package.ARCHIVE_SCOPES],
            timeout=60).decode().split("\0"))
        measured = set()
        for module in tuple(sys.modules.values()):
            filename = getattr(module, "__file__", None)
            if filename:
                path = Path(filename).resolve()
                if path.is_relative_to(ROOT) and path.suffix == ".py":
                    measured.add(path.relative_to(ROOT).as_posix())
        self.assertIn("tools/water_dynamics/application_contract.py", measured)
        self.assertEqual(sorted(measured - selected), [],
                         "The independent portable verifier requires these exact helper bytes")

    def test_pristine_archive_round_trip_and_unknown_file(self):
        archive = self.archive([("godot/project.godot", b"application"), ("candidate-manifest.json", b"{}")])
        ledger = package.inspect_zip(archive, package.sha(archive))
        target = self.root / "path with spaces"
        package.extract_zip(archive, target, ledger)
        self.assertEqual(package.files(target, omit_manifest=False), ledger)
        (target / "extra.txt").write_text("not admitted")
        self.assertNotEqual(package.files(target, omit_manifest=False), ledger)

    def test_corrupt_archive_digest_refused(self):
        archive = self.archive([("ok.txt", b"ok")])
        with self.assertRaisesRegex(ValueError, "SHA-256"):
            package.inspect_zip(archive, "0" * 64)

    def test_case_alias_refused(self):
        archive = self.archive([("Godot.exe", b"a"), ("godot.exe", b"b")])
        with self.assertRaisesRegex(ValueError, "Duplicate"):
            package.inspect_zip(archive)

    def test_unsafe_windows_paths_refused(self):
        for name in (".", "../escape", "/absolute", "C:/drive", "path\\alias", "nul.txt", "a/COM1", "trailing.", "a//b"):
            with self.subTest(name=name), self.assertRaises(ValueError):
                package.safe(name)

    def test_linked_zip_member_refused(self):
        archive = self.root / "candidate.zip"
        member = zipfile.ZipInfo("redirect")
        member.create_system = 3
        member.external_attr = (stat.S_IFLNK | 0o777) << 16
        with zipfile.ZipFile(archive, "w") as bundle:
            bundle.writestr(member, "elsewhere")
        with self.assertRaisesRegex(ValueError, "linked"):
            package.inspect_zip(archive)

    def test_extraction_never_reuses_existing_directory(self):
        archive = self.archive([("a", b"a")])
        target = self.root / "existing"
        target.mkdir()
        (target / "owner-save").write_text("preserve")
        with self.assertRaisesRegex(ValueError, "absent"):
            package.extract_zip(archive, target, package.inspect_zip(archive))
        self.assertEqual((target / "owner-save").read_text(), "preserve")

    def imported_fixture(self):
        root = self.root / "runtime"
        (root / "godot").mkdir(parents=True)
        (root / "godot/a.gd").write_text("extends Node\n")
        for name in (TEXTURE, AUTHORED_IMPORT, AUTHORED_IMPORT.removesuffix(".import")):
            path = root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes((ROOT / name).read_bytes())
        before = package.files(root, omit_manifest=False)
        return root, before

    def test_import_metadata_is_bounded(self):
        root, before = self.imported_fixture()
        (root / "godot/a.gd.uid").write_text("uid://abc123\n")
        authored = root / AUTHORED_IMPORT
        authored.write_bytes(authored.read_bytes().replace(b"\n", b"\r\n"))
        (root / (TEXTURE + ".import")).write_bytes(GENERATED_TEXTURE.replace("\n", "\r\n").encode())
        (root / "godot/.godot").mkdir()
        (root / "godot/.godot/cache").write_bytes(b"runtime cache")
        after = qualify_portable.verify_import_delta(root, before)
        self.assertIn("godot/a.gd.uid", after)
        self.assertIn(TEXTURE + ".import", after)
        self.assertNotIn("godot/.godot/cache", after)

    def test_authored_import_settings_and_uid_cannot_change(self):
        root, before = self.imported_fixture()
        path = root / AUTHORED_IMPORT
        original = path.read_bytes()
        for replacement in (b"regenerated descriptor",
                            original.replace(b"compress/mode=0", b"compress/mode=1"),
                            original.replace(b"uid://cho3shol3rky2", b"uid://replacement"),
                            original.replace(b"res://addons/", b"res://different/")):
            with self.subTest(replacement=replacement[:40]):
                path.write_bytes(replacement)
                with self.assertRaisesRegex(ValueError, "immutable source"):
                    qualify_portable.verify_import_delta(root, before)

    def test_generated_import_cannot_change_settings_or_redirect_resources(self):
        root, before = self.imported_fixture()
        path = root / (TEXTURE + ".import")
        replacements = (
            "arbitrary descriptor",
            GENERATED_TEXTURE.replace("compress/mode=0", "compress/mode=1"),
            GENERATED_TEXTURE.replace('source_file="res://data/', 'source_file="res://other/'),
            GENERATED_TEXTURE.replace('path="res://.godot/imported/', 'path="res://scripts/'),
            GENERATED_TEXTURE.replace('uid="uid://abc123"', 'uid="invalid"'),
            GENERATED_TEXTURE.replace('uid="uid://abc123"', 'uid="uid://abc123"\nuid="uid://duplicate"'),
            GENERATED_TEXTURE + 'script="res://extra.gd"\n',
        )
        for replacement in replacements:
            with self.subTest(replacement=replacement[:40]):
                path.write_text(replacement)
                with self.assertRaisesRegex(ValueError, "unregistered execution"):
                    qualify_portable.verify_import_delta(root, before)

    def test_unreviewed_new_import_descriptor_refused(self):
        root, before = self.imported_fixture()
        (root / "godot/other.png").write_bytes((root / TEXTURE).read_bytes())
        before = package.files(root, omit_manifest=False)
        (root / "godot/other.png.import").write_text(GENERATED_TEXTURE)
        with self.assertRaisesRegex(ValueError, "unregistered execution"):
            qualify_portable.verify_import_delta(root, before)

    def test_generated_import_requires_pinned_source_artwork(self):
        root, before = self.imported_fixture()
        (root / TEXTURE).write_bytes(b"changed image")
        before = package.files(root, omit_manifest=False)
        (root / (TEXTURE + ".import")).write_text(GENERATED_TEXTURE)
        with self.assertRaisesRegex(ValueError, "unregistered execution"):
            qualify_portable.verify_import_delta(root, before)

    def test_import_source_replacement_refused(self):
        root, before = self.imported_fixture()
        (root / "godot/a.gd").write_text("changed executable source")
        with self.assertRaisesRegex(ValueError, "immutable source"):
            qualify_portable.verify_import_delta(root, before)

    def test_import_extra_executable_refused(self):
        root, before = self.imported_fixture()
        (root / "godot/unlisted.dll").write_bytes(b"runtime")
        with self.assertRaisesRegex(ValueError, "unregistered execution"):
            qualify_portable.verify_import_delta(root, before)

    def test_interaction_include_custody(self):
        root = self.root.resolve()
        for name in (*run_interactions.SCRIPTS.values(), "godot/mask.gdshaderinc"):
            path = root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text("// fixture")
        (root / ".gitignore").write_text("hidden.gdshaderinc")
        for args in (["init", "-q"], ["add", "."], ["-c", "user.name=fixture", "-c",
                     "user.email=fixture@example.invalid", "commit", "-qm", "fixture"]):
            subprocess.run(["git", *args], cwd=root, check=True)
        def snapshot():
            return run_interactions.source_identity(root, "", lambda *_: False)
        uid = root / "godot/mask.gdshaderinc.uid"
        uid.write_text("uid://abc123")
        result = snapshot()
        self.assertIn("godot/mask.gdshaderinc", result["files_sha256"])
        self.assertIn("godot/mask.gdshaderinc.uid", result["generated_metadata_sha256"])
        uid.write_text("malformed")
        with self.assertRaisesRegex(RuntimeError, "Untracked execution input"):
            snapshot()
        uid.unlink()
        (root / "godot/hidden.gdshaderinc").write_text("// ignored")
        with self.assertRaisesRegex(RuntimeError, "Unrecorded Godot execution input"):
            snapshot()

    def test_shader_include_import_requires_known_source_and_valid_uid(self):
        root, before = self.imported_fixture()
        source = root / "godot/mask.gdshaderinc"
        uid = source.with_suffix(".gdshaderinc.uid")
        uid.write_text("uid://abc123")
        with self.assertRaisesRegex(ValueError, "unregistered execution"):
            qualify_portable.verify_import_delta(root, before)
        uid.unlink()
        source.write_text("float mask() { return 1.0; }")
        with self.assertRaisesRegex(ValueError, "unregistered execution"):
            qualify_portable.verify_import_delta(root, before)
        before = package.files(root, omit_manifest=False)
        uid.write_text("malformed")
        with self.assertRaisesRegex(ValueError, "unregistered execution"):
            qualify_portable.verify_import_delta(root, before)
        uid.write_text("uid://abc123")
        self.assertIn("godot/mask.gdshaderinc.uid", qualify_portable.verify_import_delta(root, before))

    def test_import_invalid_uid_refused(self):
        root, before = self.imported_fixture()
        (root / "godot/a.gd.uid").write_text("not a generated UID")
        with self.assertRaisesRegex(ValueError, "unregistered execution"):
            qualify_portable.verify_import_delta(root, before)

    def test_build_log_retention_copies_and_accepts_same_resolved_path(self):
        source = self.root / "producer.log"
        source.write_text("Pinned godot-cpp windows build command: actual retained output\n")
        expected = {"sha256": package.sha(source), "bytes": source.stat().st_size}
        candidate = self.root / "candidate"
        candidate.mkdir()
        target = candidate / "godot-cpp-build.log"
        package.retain_build_log(source, target, expected)
        package.retain_build_log(target.parent / "." / target.name, target, expected)
        self.assertEqual(package.sha(target), expected["sha256"])
        self.assertEqual(target.stat().st_size, expected["bytes"])

    def test_changed_attested_build_log_refused_before_copy(self):
        source = self.root / "producer.log"
        source.write_text("original build output\n")
        expected = {"sha256": package.sha(source), "bytes": source.stat().st_size}
        source.write_text("changed build output\n")
        target = self.root / "godot-cpp-build.log"
        with self.assertRaisesRegex(ValueError, "changed before retention"):
            package.retain_build_log(source, target, expected)
        self.assertFalse(target.exists())
        with self.assertRaisesRegex(ValueError, "changed before retention"):
            package.retain_build_log(source, source, expected)

    def test_zero_exit_engine_errors_are_refused(self):
        for index, message in enumerate(("ERROR: native engine failure", "SCRIPT ERROR: script failure",
                                         "Parse Error: parse failure", "Compile Error: compile failure",
                                         "Failed to load script resource")):
            folder = self.root / ("error-" + str(index))
            with self.subTest(message=message), self.assertRaisesRegex(ValueError, "Engine or script failure"):
                qualify_portable.process([sys.executable, "-c", "print(" + repr(message) + ")"], folder,
                                         cwd=self.root, env=os.environ.copy(), timeout=10)
            record = package.read(folder / "process.json")
            self.assertEqual(record["exit_code"], 0)
            self.assertTrue(record["natural_exit"])
            self.assertFalse(record["timed_out"])

    def test_clean_natural_process_is_accepted(self):
        record = qualify_portable.process([sys.executable, "-c", "print('ordinary completion')"], self.root / "clean",
                                          cwd=self.root, env=os.environ.copy(), timeout=10)
        self.assertTrue(record["natural_exit"])

    def test_vc_runtime_stager_returns_exact_dll_digest_and_refuses_mutation(self):
        source, target = self.root / "vc", self.root / "package"
        source.mkdir()
        target.mkdir()
        fixture = bytearray(70)
        fixture[:2] = b"MZ"
        struct.pack_into("<I", fixture, 0x3C, 64)
        fixture[64:] = b"PE\0\0\x64\x86"
        (source / "vcruntime140.dll").write_bytes(fixture)
        for name in package.retained.VC_RUNTIME_FILES - {"vcruntime140.dll"}:
            (source / name).write_bytes(b"licence custody fixture")
        package.write(source / "vc-runtime-provenance.json", {
            "schema": 1, "files_sha256": {name: package.sha(source / name) for name in package.retained.VC_RUNTIME_FILES}})
        digest = package.retained.stage_vc_runtime(source, target)
        self.assertIsInstance(digest, str)
        self.assertRegex(digest, r"^[0-9a-f]{64}$")
        self.assertEqual(digest, package.sha(target / "vcruntime140.dll"))
        self.assertEqual(digest, package.retained.verify_vc_runtime(target)["files_sha256"]["vcruntime140.dll"])
        (target / "vcruntime140.dll").write_bytes(fixture + b"unattested")
        with self.assertRaisesRegex(ValueError, "hash mismatch"):
            package.retained.verify_vc_runtime(target)
        (source / "vcruntime140.dll").write_bytes(fixture + b"unattested")
        with self.assertRaisesRegex(ValueError, "hash mismatch"):
            package.retained.stage_vc_runtime(source, self.root / "rejected")

    def test_exact_source_and_production_pins_required(self):
        pins = package.locked_dependencies()
        source = {"source_commit": "a" * 40, "source_tree": "b" * 40, "source_inputs": {"source.cpp": "c" * 64},
                  "sha256": "d" * 64, "size": 1024}
        runtime = {"schema": "cybersand-mainline-native-candidate-v1", "source_commit": source["source_commit"],
                   "source_tree": source["source_tree"], "source_inputs": source["source_inputs"], "target": "windows",
                   "artifact": package.native.NATIVE, "sha256": source["sha256"], "size": source["size"],
                   "production_promotion": False, "toolchain_lock_sha256": package.sha(ROOT / "third_party/native-toolchain.lock.json"),
                   "compiler": {"path": "compiler", "version": "clang version 23.1.0", "sha256": "e" * 64},
                   "godot_cpp": {"commit": pins["godot-cpp"]["version"], "static_library_sha256": "f" * 64}}
        receipt = {"schema": package.BUILD_SCHEMA, "complete": True, "toolchain_drift": False,
                   "source_commit": source["source_commit"], "source_tree": source["source_tree"],
                   "native_sha256": source["sha256"], "toolchain_lock_sha256": runtime["toolchain_lock_sha256"],
                   "compiler": runtime["compiler"], "godot_cpp": runtime["godot_cpp"],
                   "llvm_mingw_archive_sha256": pins["llvm-mingw"]["sha256"],
                   "scons_wheel_sha256": pins["SCons"]["sha256"], "scons_version": pins["SCons"]["version"],
                   "build_scripts": {name: package.sha(ROOT / name) for name in package.BUILD_SCRIPTS},
                   "build_logs": {label: {"sha256": "1" * 64, "bytes": 10} for label in ("godot-cpp", "extension")}}
        package.validate_build(source, runtime, receipt)
        changes = [("source_commit", "0" * 40), ("source_tree", "0" * 40), ("native_sha256", "0" * 64),
                   ("toolchain_drift", True), ("llvm_mingw_archive_sha256", "0" * 64), ("scons_version", "unqualified")]
        for key, value in changes:
            altered = copy.deepcopy(receipt)
            altered[key] = value
            with self.subTest(field=key), self.assertRaises(ValueError):
                package.validate_build(source, runtime, altered)

    def path_reports(self):
        identity = {"source_commit": "a" * 40, "source_tree": "b" * 40, "outer_archive_sha256": "c" * 64,
                    "inner_archive_sha256": "d" * 64, "native_sha256": "e" * 64,
                    "manifest_sha256": "f" * 64, "assembly_sha256": "1" * 64}
        reports = {}
        for label, path in (("short", r"C:\cs-mf"), ("spaced", r"C:\CyberSand Feature Evaluation")):
            launch = {"schema": "mainline-feature-owner-launch-v1", "mode": "scalar", "action": "Smoke",
                      "natural_exit": True, "payload_unchanged": True,
                      "source_commit": identity["source_commit"], "source_tree": identity["source_tree"],
                      "native_sha256": identity["native_sha256"],
                      "ready": {"ok": True, "workbench_installed": True, "first_requested_world_drawn": True,
                                "scene_path": "res://main.tscn", "source": identity["source_commit"],
                                "world_generation": 2, "launch_arguments": ["--workbench"],
                                "native_water": self.native_water_observation()}}
            reports[label] = dict(identity, schema="mainline-feature-portable-qualification-v1", status="scope-passed",
                completed=True, path_mode=label, requested_paths=[label], portable_qualification_complete=False,
                expected_graphical_interaction_processes=10, expected_ordinary_launcher_processes=1,
                graphical_interaction_processes=10, ordinary_launcher_processes=1, published_archives_unchanged=True,
                disposition="Experimental / Draft / HOLD", errors=[], physical_owner_acceptance=False,
                extractions=[{"label": label, "path": path, "status": "passed", "ordinary_launch": launch,
                              "graphical_processes": 10, "ordinary_launcher_processes": 1,
                              "immutable_payload_unchanged": True, "interaction_register_sha256": "2" * 64,
                              "runtime_after_import_sha256": "3" * 64}])
        return reports

    def reduce_fixture(self, reports):
        return qualify_portable.reduce_reports(reports, expected_source="a" * 40, expected_tree="b" * 40, artifact_sha256="c" * 64)

    @staticmethod
    def native_water_observation():
        return {"schema": "mainline-feature-native-water-observation-v1",
                "world_generation": 2, "snapshot_serial": 4, "native_tick": 0,
                "policy": {"session_generation": 3, "envelope": [1, 2, 3], "policy_hash": "4" * 64,
                           "maximum_rule_radius": 2,
                           "assignments": [{"material": 3, "applied_family": "pressure_flow_v1",
                                            "applied_variant": "cached_dormant"}]},
                "status": {"session_generation": 3, "healthy": True, "enabled": False,
                           "construction_options": {"pressure_bulk_transport": True,
                                                    "pressure_bulk_ballistic_pour": 8,
                                                    "pressure_bulk_inertia": True,
                                                    "workbench_ballistic": True}}}

    @classmethod
    def customized_standard_observation(cls):
        observation = cls.native_water_observation()
        observation["policy"]["envelope"] = [1, 2, 4]
        observation["policy"]["policy_hash"] = "5" * 64
        observation["policy"]["assignments"][0]["applied_variant"] = "cached"
        observation["status"]["construction_options"] = {
            "pressure_bulk_transport": False, "pressure_bulk_ballistic_pour": 0,
            "pressure_bulk_inertia": False, "workbench_ballistic": False}
        return observation

    def test_primary_launch_requires_actual_native_defaults(self):
        water_contract.primary_defaults(self.native_water_observation())
        changes = (
            (("status", "enabled"), True), (("status", "healthy"), False),
            (("status", "session_generation"), 4), (("policy", "maximum_rule_radius"), 3),
            (("status", "construction_options", "pressure_bulk_transport"), False),
            (("status", "construction_options", "pressure_bulk_ballistic_pour"), 0),
            (("status", "construction_options", "pressure_bulk_inertia"), False),
            (("status", "construction_options", "workbench_ballistic"), False),
            (("policy", "assignments", 0, "applied_family"), "freemass_v1"),
            (("policy", "assignments", 0, "applied_variant"), "cached"))
        for keys, value in changes:
            observed = self.native_water_observation()
            target = observed
            for key in keys[:-1]:
                target = target[key]
            target[keys[-1]] = value
            with self.subTest(keys=keys), self.assertRaises(ValueError):
                water_contract.primary_defaults(observed)
        observed = self.native_water_observation()
        observed["requested_options"] = observed["status"].pop("construction_options")
        with self.assertRaisesRegex(ValueError, "actual native construction"):
            water_contract.primary_defaults(observed)

    def test_launch_readiness_requires_primary_policy_and_same_owner(self):
        for field, value in (("native_water", None), ("launch_arguments", []),
                             ("launch_arguments", ["--workbench", "--other"]), ("world_generation", 9)):
            reports = self.path_reports()
            reports["short"]["extractions"][0]["ordinary_launch"]["ready"][field] = value
            with self.subTest(field=field, value=value), self.assertRaises(ValueError):
                self.reduce_fixture(reports)

    def test_customized_pf_standard_requires_actual_native_application(self):
        observation = self.customized_standard_observation()
        water_contract.standard_profile(observation, expected_variant="cached")
        for variant in ("cached_dormant", "reference"):
            altered = copy.deepcopy(observation)
            altered["policy"]["assignments"][0]["applied_variant"] = variant
            with self.subTest(variant=variant), self.assertRaises(ValueError):
                water_contract.standard_profile(altered, expected_variant="cached")
        observation["status"]["construction_options"] = self.native_water_observation()["status"]["construction_options"]
        with self.assertRaisesRegex(ValueError, "not actually applied"):
            water_contract.standard_profile(observation, expected_variant="cached")

    def test_saved_policy_binds_changed_policy_but_excludes_session_tuning(self):
        observation = self.customized_standard_observation()
        saved = {"envelope": [1, 2, 4], "policy_hash": "5" * 64, "rule_radius": 2, "normalize": False}
        water_contract.saved_policy(saved, observation, expected_variant="cached")
        # Setup v2 persists the policy but deliberately does not serialize
        # workbench_water_options. Different construction settings are honest.
        observation["status"]["construction_options"] = self.native_water_observation()["status"]["construction_options"]
        water_contract.saved_policy(saved, observation, expected_variant="cached")
        for field, value in (("envelope", [1, 2, 3]), ("policy_hash", "4" * 64),
                             ("rule_radius", 3), ("normalize", "false")):
            altered = dict(saved, **{field: value})
            with self.subTest(field=field), self.assertRaises(ValueError):
                water_contract.saved_policy(altered, observation, expected_variant="cached")
        with self.assertRaises(ValueError):
            water_contract.saved_policy(saved, self.native_water_observation(), expected_variant="cached")

    def test_windows_launcher_command_has_one_cmd_quoting_pass(self):
        launcher = r"C:\CyberSand Feature Evaluation\Open CyberSand.cmd"
        evidence = r"D:\evidence\spaced path execution\ordinary-launch"
        command = qualify_portable.launcher_command(launcher, evidence, command_processor=r"C:\Windows\System32\cmd.exe")
        self.assertEqual(command, r'"C:\Windows\System32\cmd.exe" /d /s /c ""C:\CyberSand Feature Evaluation\Open CyberSand.cmd" -Action Smoke -EvidenceRoot "D:\evidence\spaced path execution\ordinary-launch""')
        self.assertNotIn(r'\"', command)
        # This is a construction control, not Windows execution. The separate
        # test_windows_launcher.py executes this exact path through the real CMD.
        for path in ('C:\\bad"path', "C:\\bad\npath", "C:\\%EXPANSION%\\candidate", "C:\\!EXPANSION!\\candidate"):
            with self.subTest(path=path), self.assertRaises(ValueError):
                qualify_portable.launcher_command(path, evidence, command_processor="cmd.exe")

    def test_delivered_cmd_template_retains_exact_existing_forwarding(self):
        expected = ('@echo off\nsetlocal\n'
            '"%SystemRoot%\\System32\\WindowsPowerShell\\v1.0\\powershell.exe" -NoLogo -NoProfile -ExecutionPolicy Bypass '
            '-File "%~dp0Run-CyberSand.ps1" -ExpectedSource ' + "a" * 40 + ' -Mode scalar %*\n'
            'set "feature_exit=%errorlevel%"\nif not "%feature_exit%"=="0" echo CyberSand failed. See adjacent CyberSand-Runs diagnostics.\n'
            'exit /b %feature_exit%\n')
        self.assertEqual(package.windows_launcher_cmd("a" * 40, "scalar"), expected)
        for source, mode in (("short", "scalar"), ("a" * 40, "unapproved-default")):
            with self.subTest(source=source, mode=mode), self.assertRaises(ValueError):
                package.windows_launcher_cmd(source, mode)

    @staticmethod
    def water_inventory_scope():
        return {"persistence_scope": "Water scope: authored saves store the applied material law "
                "(including PF gas on/off), rule radius and starting normalization. Wave/tuning/spill, "
                "native workers, PF 2048/Fast PF gas/bulk/pour/inertia, "
                "Ballistic Water/Face release/IN signed/Fine cores and live spray are session-only; "
                "reapply after reopening. FreeMass files use this session's Wave selection.",
                "compact_persistence_scope": {"desktop": [1024, 768], "window": "(942, 706)",
                                             "notice": "[P: (12.0, 613.0), S: (918.0, 81.0)]"}}

    def test_water_control_inventory_requires_exact_retained_and_extended_population(self):
        inventory = {"tabs": 5, "new_scenes": 11, "legacy_scenes": 4, "owner_scenes": 1,
                     "hybrid_scenes": 1, "character_scenes": 6, "total_scenes": 23,
                     "profiles": 14}
        run_interactions.water_control_inventory(inventory)
        for key, value in inventory.items():
            for replacement in (None, value - 1, value + 1, float(value), str(value)):
                altered = dict(inventory)
                if replacement is None:
                    del altered[key]
                else:
                    altered[key] = replacement
                with self.subTest(key=key, replacement=replacement), self.assertRaisesRegex(
                        RuntimeError, "Water controls were lost"):
                    run_interactions.water_control_inventory(altered)

    def test_water_persistence_scope_requires_explicit_session_boundary(self):
        inventory = self.water_inventory_scope()
        run_interactions.water_persistence_inventory(inventory)
        for missing in ("Wave/tuning/spill", "native workers", "PF 2048/Fast PF gas/bulk/pour/inertia",
                        "including PF gas on/off", "Ballistic Water/Face release/IN signed/Fine cores",
                        "live spray", "session-only; reapply after reopening", "applied material law",
                        "rule radius", "starting normalization", "FreeMass files use this session's Wave selection."):
            altered = copy.deepcopy(inventory)
            altered["persistence_scope"] = altered["persistence_scope"].replace(missing, "")
            with self.subTest(missing=missing), self.assertRaises(RuntimeError):
                run_interactions.water_persistence_inventory(altered)

    def test_water_persistence_scope_requires_unclipped_compact_geometry(self):
        for field, value in (("desktop", [1920, 1080]), ("window", "(1200, 706)"),
                             ("window", "(942, 800)"), ("window", "unknown"),
                             ("notice", "[P: (12.0, 680.0), S: (918.0, 81.0)]"),
                             ("notice", "[P: (-1.0, 613.0), S: (918.0, 81.0)]"),
                             ("notice", "[P: (12.0, 613.0), S: (918.0, 0.0)]"),
                             ("notice", "[P: (12.0, 613.0), S: (NaN, 81.0)]"),
                             ("notice", None)):
            inventory = self.water_inventory_scope()
            inventory["compact_persistence_scope"][field] = value
            with self.subTest(field=field, value=value), self.assertRaises(RuntimeError):
                run_interactions.water_persistence_inventory(inventory)

    def test_path_modes_retain_both_complete_extractions(self):
        short, spaced = self.root / "short", self.root / "spaced path"
        output = self.root / "output"
        for mode, roots, expected in (("both", (short, spaced), ["short", "spaced"]),
                                      ("short", (short, None), ["short"]), ("spaced", (None, spaced), ["spaced"])):
            with self.subTest(mode=mode):
                selected = qualify_portable.select_extractions(mode, *roots, output)
                self.assertEqual([label for label, path in selected], expected)

    def test_path_modes_refuse_missing_or_mislabelled_paths(self):
        short, spaced = self.root / "short", self.root / "spaced path"
        for mode, roots in (("both", (short, None)), ("short", (None, spaced)), ("short", (spaced, None)),
                            ("spaced", (None, short)), ("unreviewed", (short, spaced))):
            with self.subTest(mode=mode, roots=roots), self.assertRaises(ValueError):
                qualify_portable.select_extractions(mode, *roots, self.root / "output")

    def test_portable_reduction_requires_both_complete_scopes(self):
        result = self.reduce_fixture(self.path_reports())
        self.assertEqual(result["status"], "passed")
        self.assertTrue(result["completed"])
        self.assertTrue(result["portable_qualification_complete"])
        self.assertEqual(result["graphical_interaction_processes"], 20)
        self.assertEqual(result["ordinary_launcher_processes"], 2)
        self.assertEqual([entry["label"] for entry in result["extractions"]], ["short", "spaced"])
        self.assertFalse(result["physical_owner_acceptance"])

    def test_portable_reduction_refuses_missing_duplicate_or_extra_scopes(self):
        reports = self.path_reports()
        for altered in ({"short": reports["short"]},
                        {"short": reports["short"], "spaced": reports["short"]},
                        dict(reports, extra=reports["spaced"])):
            with self.subTest(scopes=list(altered)), self.assertRaises(ValueError):
                self.reduce_fixture(altered)

    def test_portable_reduction_refuses_mixed_source_or_delivered_bytes(self):
        for field in ("source_commit", "source_tree", "outer_archive_sha256", "inner_archive_sha256",
                      "native_sha256", "manifest_sha256", "assembly_sha256"):
            altered = self.path_reports()
            altered["spaced"][field] = "9" * len(altered["spaced"][field])
            with self.subTest(field=field), self.assertRaises(ValueError):
                self.reduce_fixture(altered)
        altered = self.path_reports()
        for report in altered.values():
            report["source_commit"] = "9" * 40
        with self.assertRaisesRegex(ValueError, "expected custody"):
            self.reduce_fixture(altered)

    def test_portable_reduction_refuses_incomplete_or_overclaimed_reports(self):
        changes = (("status", "passed"), ("completed", False), ("portable_qualification_complete", True),
                   ("errors", ["adverse result"]), ("published_archives_unchanged", False),
                   ("physical_owner_acceptance", True), ("disposition", "Ready"),
                   ("graphical_interaction_processes", 9), ("ordinary_launcher_processes", 0),
                   ("ordinary_launcher_processes", True), ("expected_graphical_interaction_processes", 9),
                   ("expected_ordinary_launcher_processes", 0), ("extractions", []))
        for field, value in changes:
            altered = self.path_reports()
            altered["short"][field] = value
            with self.subTest(field=field, value=value), self.assertRaises(ValueError):
                self.reduce_fixture(altered)
        for field, value in (("immutable_payload_unchanged", False), ("graphical_processes", 9),
                             ("ordinary_launcher_processes", True), ("path", "C:\\path with spaces"),
                             ("interaction_register_sha256", "missing"), ("runtime_after_import_sha256", None)):
            altered = self.path_reports()
            altered["short"]["extractions"][0][field] = value
            with self.subTest(extraction_field=field), self.assertRaises(ValueError):
                self.reduce_fixture(altered)

    def test_portable_reduction_refuses_failed_ordinary_launch_or_readiness(self):
        for field, value in (("natural_exit", False), ("payload_unchanged", False), ("mode", "native-burst"),
                             ("action", "Open"), ("source_commit", "9" * 40)):
            altered = self.path_reports()
            altered["spaced"]["extractions"][0]["ordinary_launch"][field] = value
            with self.subTest(field=field), self.assertRaises(ValueError):
                self.reduce_fixture(altered)
        for field in ("ok", "workbench_installed", "first_requested_world_drawn"):
            altered = self.path_reports()
            altered["spaced"]["extractions"][0]["ordinary_launch"]["ready"][field] = False
            with self.subTest(readiness=field), self.assertRaises(ValueError):
                self.reduce_fixture(altered)

    def test_portable_reduction_cli_retains_report_hashes_and_refuses_missing_arm(self):
        paths = {label: self.root / (label + ".json") for label in ("short", "spaced")}
        for label, report in self.path_reports().items():
            package.write(paths[label], report)
        output = self.root / "reduced.json"
        command = [sys.executable, str(ROOT / "tools/mainline_feature/qualify_portable.py"), "reduce",
                   "--short-report", str(paths["short"]), "--spaced-report", str(paths["spaced"]),
                   "--expected-source", "a" * 40, "--expected-tree", "b" * 40, "--artifact-sha256", "c" * 64,
                   "--output", str(output)]
        result = subprocess.run(command, capture_output=True, text=True, timeout=30)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        report = package.read(output)
        self.assertTrue(report["portable_qualification_complete"])
        self.assertEqual({label: row["sha256"] for label, row in report["source_reports"].items()},
                         {label: package.sha(path) for label, path in paths.items()})
        paths["spaced"].unlink()
        command[-1] = str(self.root / "refused.json")
        result = subprocess.run(command, capture_output=True, text=True, timeout=30)
        self.assertNotEqual(result.returncode, 0)
        failed = package.read(self.root / "refused.json")
        self.assertEqual(failed["status"], "failed")
        self.assertFalse(failed["completed"])
        self.assertFalse(failed["portable_qualification_complete"])
        self.assertTrue(failed["errors"])


if __name__ == "__main__":
    unittest.main()
