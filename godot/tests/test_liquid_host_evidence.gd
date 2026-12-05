extends SceneTree

const Watchdogs = preload("res://tests/support/ci_execution_policy.gd")

const Evidence = preload("res://scripts/liquid_host_evidence.gd")
const Contract = preload("res://scripts/microscenario_contract.gd")
const Host = preload("res://scripts/microscenario_host.gd")
const Runner = preload("res://tests/lcb_scenario_runner.gd")
const PATH: String = "res://tests/fixtures/lcb/lcb.dam.water.freemass.reference.v1.json"
# Immutable native-only schema fixture from accepted main 7b991938a2b66e3d82e062873eac654eada02282.
# This historical declaration is test data, never the current runtime manifest.
const NATIVE_ONLY_MANIFEST_PATH: String = "res://tests/fixtures/liquid_host_native_only_manifest.json"
const NATIVE_ONLY_MANIFEST_GIT_SHA256: String = "d042a3b60ff0b70d37ec27c3456eb499db0b2518738e23cbba2010d28ad2da4e"
var assertions: int = 0
var failures: int = 0

class FixturePathBridge extends RefCounted:
	var values: Dictionary
	func loaded_native_runtime_values() -> Dictionary:
		return values.duplicate(true)

func _initialize() -> void:
	run.call_deferred()

func expect(value: bool, message: String) -> void:
	assertions += 1
	if not value:
		failures += 1;push_error("LIQUID_HOST_EVIDENCE: "+message)

func run() -> void:
	var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
	expect(bridge.has_method(&"loaded_native_runtime_values"),"fresh runtime provides its own Godot API path observation")
	if not bridge.has_method(&"loaded_native_runtime_values"): finish();return
	var observed: Dictionary = bridge.loaded_native_runtime_values()
	expect(observed.schema_version == 1 and observed.observation_source == "godot_library_path_current_file_v1",
		"native observation has a distinct versioned scope")
	var path: String = observed.api_reported_library_path
	expect(observed.status == "path_file_observed" and path.is_absolute_path() and FileAccess.file_exists(path),
		"actual native API reports an accessible absolute path")
	var actual_file := FileAccess.open(path,FileAccess.READ)
	expect(observed.current_file_sha256 == FileAccess.get_sha256(path) and observed.current_file_size == actual_file.get_length(),
		"native observation matches the current bytes at the reported path")
	expect(observed.mapped_module_binding == "unverified","path and file observation does not imply mapped-module binding")
	var runtime: Dictionary = Evidence.runtime_observation(bridge)
	expect(runtime.editor_hint == Engine.is_editor_hint() and runtime.platform == OS.get_name(),"host collects actual execution mode")
	expect(runtime.path_file == observed and runtime.extension_config.status == "observed" and not runtime.extension_config.reloadable,
		"host retains native values and actual extension configuration")
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(runtime.publication_manifest.path))
	var declared_hash: String = str(manifest.get("sha256",""))
	expect(runtime.publication_manifest.status == "observed" and declared_hash.length() == 64
		and runtime.publication_manifest.declared_artifact_sha256 == declared_hash
		and runtime.publication_manifest.artifact_matches_current_path_file == (declared_hash == FileAccess.get_sha256(path)),
		"publication match follows independently read manifest and actual current path bytes")
	# Both publication states are valid observations. Neither grants loaded-module
	# or executed-script identity; fixtures alter only the copied path observation.
	var fixture := FixturePathBridge.new()
	fixture.values = observed.duplicate(true)
	fixture.values.current_file_sha256 = declared_hash
	var matching: Dictionary = Evidence.runtime_observation(fixture)
	expect(matching.publication_manifest.artifact_matches_current_path_file
		and matching.mapped_module_binding == "unverified" and matching.source_execution_binding == "unverified",
		"matching path publication never upgrades loaded-module or executed-script binding")
	fixture.values.current_file_sha256 = ("0" if declared_hash != "0".repeat(64) else "1").repeat(64)
	var mismatching: Dictionary = Evidence.runtime_observation(fixture)
	expect(not mismatching.publication_manifest.artifact_matches_current_path_file
		and mismatching.mapped_module_binding == "unverified" and mismatching.source_execution_binding == "unverified",
		"mismatching path publication retains the same explicit binding qualifications")
	fixture.values.status = "unavailable"
	fixture.values.current_file_sha256 = declared_hash
	expect(not Evidence.runtime_observation(fixture).publication_manifest.artifact_matches_current_path_file,
		"a matching hash without a current path-file observation cannot qualify publication match")
	var declared_scripts: Dictionary = Evidence.resource_script_observations(manifest)
	expect(runtime.publication_manifest.script_status == declared_scripts.script_status
		and runtime.publication_manifest.resource_script_observations == declared_scripts.resource_script_observations,
		"actual manifest determines bounded script observations without inventing an absent input map")
	if manifest.get("kind") == "source-matched-pubpres-mainline-draft-runtime":
		expect(manifest.get("schema_version") == 1 and not manifest.has("build_inputs")
			and manifest.get("source_inputs") is Dictionary and not manifest.source_inputs.is_empty()
			and manifest.get("native_input_binding",{}).get("schema") == "pubpres-native-identical-input-reuse-v1"
			and runtime.publication_manifest.script_status == "not_declared_native_only"
			and runtime.publication_manifest.resource_script_observations.is_empty(),
			"actual retained PUBPRES native-only publication has explicit qualified absence, never helper-to-helper agreement alone")
	else:
		var resource_paths: Array[String] = []
		for key: Variant in manifest.get("build_inputs",{}):
			if key is String and key.begins_with("godot/") and key.ends_with(".gd"): resource_paths.append(key)
		var expected_script_count: int = mini(resource_paths.size(),Evidence.MAX_SCRIPT_INPUTS)
		var expected_script_status: String = "capacity_refused" if resource_paths.size() > Evidence.MAX_SCRIPT_INPUTS else "observed"
		expect(not resource_paths.is_empty() and runtime.publication_manifest.script_status == expected_script_status
			and runtime.publication_manifest.resource_script_observations.size() == expected_script_count,
			"script-promising publication observes its declared resources up to the unchanged bound and refuses overflow")
		for item: Dictionary in runtime.publication_manifest.resource_script_observations:
			expect(item.status == "observed" and item.declared_sha256 == manifest.build_inputs.get(item.path)
				and item.raw_file_sha256 == FileAccess.get_sha256("res://"+item.path.trim_prefix("godot/")),
				"actual declared resource records its independent current-file hash without executed-script authority")
	var script_path: String = "godot/tests/test_liquid_host_evidence.gd"
	var script_hash: String = FileAccess.get_file_as_string("res://tests/test_liquid_host_evidence.gd").replace("\r\n","\n").sha256_text()
	var listed: Dictionary = Evidence.resource_script_observations({"build_inputs":{script_path:script_hash}})
	expect(listed.script_status == "observed" and listed.resource_script_observations.size() == 1
		and listed.resource_script_observations[0].status == "observed"
		and listed.resource_script_observations[0].matches_declared_git_text,
		"a declared current script has its actual bounded file hash")
	var native_only_text: String = FileAccess.get_file_as_string(NATIVE_ONLY_MANIFEST_PATH)
	var native_only_pinned: bool = native_only_text.replace("\r\n","\n").sha256_text() == NATIVE_ONLY_MANIFEST_GIT_SHA256
	expect(native_only_pinned,"historical native-only fixture retains its exact accepted-main Git blob identity")
	if not native_only_pinned: finish();return
	var native_only_value: Variant = JSON.parse_string(native_only_text)
	expect(native_only_value is Dictionary,"historical native-only fixture is a complete manifest object")
	if not native_only_value is Dictionary: finish();return
	var native_only: Dictionary = native_only_value
	var absent: Dictionary = Evidence.resource_script_observations(native_only)
	expect(absent.script_status == "not_declared_native_only" and absent.resource_script_observations.is_empty(),
		"known internally source-bound native-only publication declares no script-file identity")
	expect(Evidence.resource_script_observations({}).script_status == "missing_or_invalid_input_map",
		"unknown publication cannot silently omit its promised input map")
	var copied: Dictionary = {"kind":"source-matched-pubpres-mainline-draft-runtime","schema_version":1}
	expect(Evidence.resource_script_observations(copied).script_status == "missing_or_invalid_input_map",
		"copied kind without source/input binding cannot claim native-only absence")
	var promised: Dictionary = {"kind":"source-matched-native-runtime","build_inputs":{script_path:script_hash}}
	promised.erase("build_inputs")
	expect(Evidence.resource_script_observations(promised).script_status == "missing_or_invalid_input_map",
		"deleting a script-promising input map refuses observation")
	for mutation: String in ["source","binary","input_hash","input_type","missing_inputs","script_input","missing_binding","promised_type"]:
		var malformed: Dictionary = native_only.duplicate(true)
		match mutation:
			"source": malformed.source_commit = "1".repeat(40)
			"binary": malformed.native_input_binding.binary_sha256 = "1".repeat(64)
			"input_hash": malformed.source_inputs[malformed.source_inputs.keys()[0]] = "1".repeat(64)
			"input_type": malformed.source_inputs = []
			"missing_inputs": malformed.erase("source_inputs")
			"script_input": malformed.source_inputs[script_path] = script_hash
			"missing_binding": malformed.erase("native_input_binding")
			"promised_type": malformed.build_inputs = null
		expect(Evidence.resource_script_observations(malformed).script_status in ["missing_or_invalid_input_map","invalid_input_map"],
			"malformed or unrelated native-only binding refuses: "+mutation)
	expect(Evidence.resource_script_observations({"build_inputs":{script_path:"not-a-digest"}}).script_status == "invalid_input_map",
		"promised script hash must be a complete SHA-256 identity")
	expect(Evidence.resource_script_observations({"build_inputs":{}}).script_status == "no_resource_scripts_listed",
		"an explicitly empty input map is not reported as observed scripts")
	expect(Evidence.resource_script_observations({"build_inputs":[]}).script_status == "invalid_input_map",
		"a malformed script-input map refuses observation")
	expect(Evidence.resource_script_observations({"build_inputs":{"godot/../outside.gd":script_hash}}).script_status == "invalid_resource_path",
		"a declared script cannot escape the project resource path")
	var full: Dictionary = {}
	for i: int in range(Evidence.MAX_SCRIPT_INPUTS): full["godot/tests/missing_%04d.gd"%i] = script_hash
	expect(Evidence.resource_script_observations({"build_inputs":full}).script_status == "observed",
		"the exact script-input bound is admitted")
	full["godot/tests/missing_overflow.gd"] = script_hash
	var overflow: Dictionary = Evidence.resource_script_observations({"build_inputs":full})
	expect(overflow.script_status == "capacity_refused" and overflow.resource_script_observations.size() == Evidence.MAX_SCRIPT_INPUTS,
		"one additional script refuses at the unchanged bound")
	expect(runtime.source_execution_binding == "unverified" and runtime.mapped_module_binding == "unverified",
		"current files do not assert executed script or mapped library identity")
	var source: Dictionary = Runner.read_text(PATH)
	var checked: Dictionary = Contract.parse(source.text)
	var world: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
	var host := Host.new()
	expect(checked.ok and host.install(world,checked.definition,"Benchmark",true,bridge.default_liquid_policy(),
		{"normalization":"water-normalize-v1"}),"real controlled native construction supplies a typed receipt")
	var receipt: Dictionary = world.get_applied_liquid_construction_receipt()
	fixture.values.status = "path_file_observed"
	var matching_record: Dictionary = Evidence.collect(fixture,receipt)
	expect(matching_record.ok and matching_record.evidence.snapshot().runtime.publication_manifest.artifact_matches_current_path_file
		and not matching_record.evidence.snapshot().host_eligible_for_full_matched_evidence,
		"even a matching publication record cannot grant full-host evidence")
	var native_bytes: PackedByteArray = receipt.canonical_bytes.duplicate()
	expect(receipt.qualifications == 15 and not receipt.eligible_for_full_matched_evidence,"native outer-v1 remains frozen and qualified")
	var claims: Dictionary = {"runtime_hash":"pretend-matched","eligible_for_full_matched_evidence":true,
		"generation":-9223372036854775807,"complete_setup":true,"nested":[1,"actual claim",false]}
	var result: Dictionary = Evidence.collect(bridge,receipt,claims)
	expect(result.ok,"qualified evidence collects real native bytes and actual runtime observations")
	if not result.ok: finish();return
	var evidence: RefCounted = result.evidence
	var snapshot: Dictionary = evidence.snapshot()
	expect(snapshot.kind == "qualified_liquid_host_observation" and snapshot.schema_version == 1,
		"host record is separately versioned from the native receipt")
	expect(not snapshot.host_eligible_for_full_matched_evidence and snapshot.host_claims.status == "unverified",
		"caller completeness or eligibility claims cannot grant matched evidence")
	expect(snapshot.runtime == runtime and snapshot.runtime.path_file.current_file_sha256 != claims.runtime_hash,
		"caller runtime identity cannot replace actual adapter observations")
	expect(snapshot.host_claims.values.generation.integer_decimal == "-9223372036854775807",
		"signed 64-bit claim identities survive canonical JSON without floating-point loss")
	expect(snapshot.native_applied_run.canonical_bytes_hex == native_bytes.hex_encode()
		and snapshot.native_applied_run.receipt_hash == receipt.receipt_hash
		and snapshot.native_applied_run.qualifications == 15
		and not snapshot.native_applied_run.native_eligible_for_full_matched_evidence,
		"host value copies actual native receipt bytes, digest and qualifications without re-encoding native state")
	var bytes: PackedByteArray = evidence.canonical_bytes()
	expect(bytes.get_string_from_utf8().sha256_text() == evidence.digest(),"canonical host bytes have a stable SHA-256")
	var parser := JSON.new()
	expect(parser.parse(bytes.get_string_from_utf8()) == OK
		and parser.data.host_claims.values.generation.integer_decimal == "-9223372036854775807",
		"canonical record round trips exact signed identity")
	var repeated: Dictionary = Evidence.collect(bridge,receipt,claims)
	expect(repeated.ok and repeated.evidence.canonical_bytes() == bytes and repeated.evidence.digest() == evidence.digest(),
		"same observed inputs produce byte-identical host records")
	# Returned dictionaries and packed bytes are copies, even when deep-duplicate
	# retains a read-only flag: changing an independently rebuilt copy is safe.
	var changed: Dictionary = JSON.parse_string(JSON.stringify(snapshot))
	changed.runtime.path_file.current_file_sha256 = "changed"
	bytes[0] = 0
	claims.nested[1] = "changed caller"
	expect(evidence.snapshot().runtime.path_file.current_file_sha256 == observed.current_file_sha256
		and evidence.snapshot().host_claims.values.nested[1] == "actual claim"
		and evidence.canonical_bytes()[0] != 0,"collected values and canonical bytes remain immutable across caller changes")
	expect(world.get_applied_liquid_construction_receipt().canonical_bytes == native_bytes,
		"host observation leaves authoritative native receipt unchanged")
	expect(not Evidence.collect(bridge,{}).ok,"missing typed receipt refuses cleanly")
	var corrupt: Dictionary = receipt.duplicate(true);corrupt.receipt_hash = "0".repeat(64)
	expect(not Evidence.collect(bridge,corrupt).ok,"copied native bytes with a mismatched digest refuse cleanly")
	corrupt = receipt.duplicate(true);corrupt.erase("qualifications")
	expect(not Evidence.collect(bridge,corrupt).ok,"missing native qualifications refuse cleanly")
	corrupt = receipt.duplicate(true);corrupt.eligible_for_full_matched_evidence = true
	expect(not Evidence.collect(bridge,corrupt).ok,"changed native-v1 eligibility metadata cannot upgrade the frozen contract")
	corrupt = receipt.duplicate(true);corrupt.qualifications = 0
	expect(not Evidence.collect(bridge,corrupt).ok,"changed native-v1 qualification metadata cannot upgrade the frozen contract")
	expect(not Evidence.collect(bridge,receipt,{"object":RefCounted.new()}).ok,"object-bearing claims refuse cleanly")
	expect(not Evidence.collect(bridge,receipt,{"float":INF}).ok,"non-finite claims refuse cleanly")
	expect(not Evidence.collect(bridge,receipt,{1:"non-string key"}).ok,"non-string claim keys refuse cleanly")
	var nested: Dictionary = {"value":1}
	for i: int in range(25): nested = {"nested":nested}
	expect(not Evidence.collect(bridge,receipt,nested).ok,"excess depth refuses before canonicalization")
	expect(not Evidence.collect(bridge,receipt,{"text":"x".repeat(Evidence.MAX_CLAIM_TEXT_BYTES+1)}).ok,
		"explicit text capacity refuses cleanly")
	var many: Array = [];many.resize(32769)
	expect(not Evidence.collect(bridge,receipt,{"values":many}).ok,"explicit container capacity refuses cleanly")
	await controlled_probe(runtime,evidence)
	finish()

func controlled_probe(runtime: Dictionary, evidence: RefCounted) -> void:
	# An external test launcher supplies a process barrier, observes this exact
	# process's OS modules, then releases it. This never upgrades the host value.
	var folder: String = OS.get_environment("CYBERSAND_LCB_HOST_PROBE_DIR")
	if folder.is_empty(): return
	var file := FileAccess.open(folder.path_join("ready.json"),FileAccess.WRITE)
	if file == null: expect(false,"external controlled-launch probe directory is writable");return
	file.store_string(JSON.stringify({"pid":OS.get_process_id(),"runtime":runtime,
		"host_digest":evidence.digest(),"host_eligible":evidence.snapshot().host_eligible_for_full_matched_evidence},"",true,true))
	file.close()
	var marker := FileAccess.open(folder.path_join("ready.complete"),FileAccess.WRITE)
	if marker == null: expect(false,"external probe completion marker is writable");return
	marker.store_string("ready");marker.close()
	var deadline: int = Time.get_ticks_msec()+Watchdogs.milliseconds("operation_seconds")
	while not FileAccess.file_exists(folder.path_join("release")) and Time.get_ticks_msec() < deadline:
		await process_frame
	expect(FileAccess.file_exists(folder.path_join("release")),"external module observation completed at the explicit process barrier")

func finish() -> void:
	print("LIQUID_HOST_EVIDENCE: %d assertions, %d failures" % [assertions,failures])
	if Engine.is_editor_hint():
		var deadline: int = Time.get_ticks_msec()+Watchdogs.milliseconds("godot_import_seconds")
		while EditorInterface.get_resource_filesystem().is_scanning() and Time.get_ticks_msec() < deadline:
			await process_frame
	quit(1 if failures else 0)
