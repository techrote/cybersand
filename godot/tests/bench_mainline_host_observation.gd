extends SceneTree
# Read-only attribution. No production source, file, budget or cache is changed.
const Evidence = preload("res://scripts/liquid_host_evidence.gd")
const Contract = preload("res://scripts/microscenario_contract.gd")
const Host = preload("res://scripts/microscenario_host.gd")
const Runner = preload("res://tests/lcb_scenario_runner.gd")
const FIXTURE: String = "res://tests/fixtures/lcb/lcb.dam.water.freemass.reference.v1.json"
const NATIVE_ONLY_FIXTURE: String = "res://tests/fixtures/wb800_native_only_runtime_provenance.json"
var checks: int = 0
var failures: int = 0
var phases: Array[Dictionary] = []
var report: Dictionary = {}

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error("HOST_OBSERVATION_PHASES: "+label)
	return ok

func timed(name: String, sample: int, call: Callable) -> Variant:
	var start: int = Time.get_ticks_usec()
	var value: Variant = call.call()
	phases.append({"phase":name,"sample":sample,"duration_usec":Time.get_ticks_usec()-start})
	return value

func extension_observation() -> Dictionary:
	var config := ConfigFile.new()
	var result: Dictionary = {"path":Evidence.EXTENSION,"status":"unavailable"}
	if config.load(Evidence.EXTENSION) == OK:
		result = {"path":Evidence.EXTENSION,"sha256":FileAccess.get_sha256(Evidence.EXTENSION),
			"status":"observed","reloadable":bool(config.get_value("configuration","reloadable",false)),
			"entry_symbol":str(config.get_value("configuration","entry_symbol",""))}
	return result

func manifest_observation() -> Dictionary:
	var path: String = Evidence._manifest_path()
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null or file.get_length() > Evidence.MAX_MANIFEST_BYTES: return {}
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK or not parser.data is Dictionary: return {}
	return {"path":path,"manifest":parser.data,"sha256":FileAccess.get_sha256(path)}

func mutable_copy(value: Variant) -> Variant:
	if value is Dictionary:
		var out: Dictionary = {}
		for key: Variant in value: out[key] = mutable_copy(value[key])
		return out
	if value is Array:
		var out: Array = []
		for item: Variant in value: out.append(mutable_copy(item))
		return out
	return value

func freeze_value(value: Dictionary) -> bool:
	Evidence._freeze(value)
	return value.is_read_only()

func run() -> void:
	report = {"schema":"mainline-host-observation-phases/v1",
		"scope":"actual collector components with the installed owner's normalized pure claims; not complete Workbench admission",
		"source_revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"platform":OS.get_name(),
		"godot":Engine.get_version_info().get("string",""),"script_input_bound":Evidence.MAX_SCRIPT_INPUTS,
		"production_collector_sha256":FileAccess.get_sha256("res://scripts/liquid_host_evidence.gd"),
		"probe_sha256":FileAccess.get_sha256("res://tests/bench_mainline_host_observation.gd")}
	var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
	var world: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
	if not expect(bridge != null and world != null and bridge.has_method(&"loaded_native_runtime_values"),"actual native runtime required"):
		finish();return
	var source: Dictionary = Runner.read_text(FIXTURE)
	var checked: Dictionary = Contract.parse(source.text)
	var host := Host.new()
	if not expect(checked.ok and host.install(world,checked.definition,"Benchmark",true,bridge.default_liquid_policy(),
			{"normalization":"water-normalize-v1"}),"real controlled receipt and owner observation required"):
		finish();return
	var receipt: Dictionary = world.get_applied_liquid_construction_receipt()
	var owner_record: Dictionary = host.liquid_host_observation_record()
	if not expect(not owner_record.is_empty(),"actual installed owner record required"):
		finish();return
	var claims: Dictionary = owner_record.values.host_claims.values.duplicate(true)
	var physical_before: String = world.get_physical_state_hash()
	report["physical_state_hash"] = physical_before
	report["native_receipt_canonical_sha256"] = JSON.stringify(receipt,"",true,true).sha256_text()
	var historical: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(NATIVE_ONLY_FIXTURE))
	report["historical_native_only_fixture_sha256"] = FileAccess.get_sha256(NATIVE_ONLY_FIXTURE)
	for sample: int in range(3):
		var native_file: Dictionary = timed("fresh_native_path_file",sample,func(): return bridge.loaded_native_runtime_values())
		var extension: Dictionary = timed("extension_config_and_hash",sample,extension_observation)
		var manifest_read: Dictionary = timed("manifest_read_parse_and_hash",sample,manifest_observation)
		if not expect(not manifest_read.is_empty(),"actual manifest readable"): finish();return
		var manifest: Dictionary = manifest_read.manifest
		var scripts: Dictionary = timed("actual_resource_script_observations",sample,
			func(): return Evidence.resource_script_observations(manifest))
		var historical_scripts: Dictionary = timed("historical_native_only_script_scope",sample,
			func(): return Evidence.resource_script_observations(historical))
		expect(historical_scripts.script_status == "not_declared_native_only" and
			historical_scripts.resource_script_observations.is_empty(),"historical fixture retains native-only scope")
		var collected: Dictionary = timed("actual_full_collect",sample,func(): return Evidence.collect(bridge,receipt,claims))
		if not expect(collected.ok,"actual collector completed"): finish();return
		var evidence: RefCounted = collected.evidence
		var values: Dictionary = timed("actual_record_snapshot_copy",sample,func(): return evidence.snapshot())
		expect(values.runtime.path_file == native_file and values.runtime.extension_config == extension and
			values.runtime.publication_manifest.sha256 == manifest_read.sha256 and
			values.runtime.publication_manifest.resource_script_observations == scripts.resource_script_observations and
			values.runtime.publication_manifest.script_status == scripts.script_status,
			"isolated components equal actual collector observations")
		var bytes: PackedByteArray = timed("canonical_json_and_utf8",sample,
			func(): return JSON.stringify(values,"",true,true).to_utf8_buffer())
		var digest: String = timed("canonical_record_sha256",sample,
			func(): return bytes.get_string_from_utf8().sha256_text())
		expect(bytes == evidence.canonical_bytes() and digest == evidence.digest() and
			bytes.hex_encode() == owner_record.canonical_bytes_hex,"actual owner record remains byte-exact")
		var mutable: Dictionary = mutable_copy(values)
		expect(timed("recursive_freeze",sample,func(): return freeze_value(mutable)),"same pure values freeze")
		expect(JSON.stringify(mutable,"",true,true).to_utf8_buffer() == bytes,"freezing preserves canonical bytes")
		if sample == 0:
			var declared_scripts: int = 0
			for key: Variant in manifest.get("build_inputs",{}):
				if key is String and key.begins_with("godot/") and key.ends_with(".gd"): declared_scripts += 1
			report["runtime_file"] = native_file
			report["manifest"] = {"path":manifest_read.path,"sha256":manifest_read.sha256,
				"source_commit":manifest.get("source_commit",""),"source_tree":manifest.get("source_tree",""),
				"declared_script_count":declared_scripts,"observed_script_count":scripts.resource_script_observations.size(),
				"script_status":scripts.script_status}
			report["canonical_record_bytes"] = bytes.size()
			report["canonical_record_sha256"] = digest
	expect(world.get_physical_state_hash() == physical_before and world.get_applied_liquid_construction_receipt() == receipt,
		"profiling leaves actual World and receipt unchanged")
	host.clear()
	world = null
	finish()

func finish() -> void:
	report["checks"] = checks
	report["failures"] = failures
	report["phases"] = phases
	report["completed"] = failures == 0 and phases.size() == 30
	var output: String = OS.get_environment("MAINLINE_HOST_PHASE_OUTPUT")
	if output.is_empty():
		var directory: String = OS.get_environment("CYBERSAND_TEST_ARTIFACT_DIR")
		if not directory.is_empty(): output = directory.path_join("host-observation-phases.json")
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output.get_base_dir())
		var file := FileAccess.open(output,FileAccess.WRITE)
		if file == null:
			failures += 1
			report.failures = failures
			report.completed = false
		else:
			file.store_string(JSON.stringify(report,"\t"))
			file.close()
	print("MAINLINE_HOST_OBSERVATION_PHASES ",JSON.stringify(report))
	print("MAINLINE_HOST_OBSERVATION_PHASES_RESULT: %d checks; %d failures; completed=%s" % [checks,failures,str(report.completed)])
	quit(0 if report.completed else 1)
