extends RefCounted

# Versioned, qualified host observations. This foundation deliberately grants no
# complete host/mapped-module proof; owner integration and controlled publication
# must supply those bindings separately. Native outer receipt-v1 is unchanged.
const VERSION: int = 1
const MAX_MANIFEST_BYTES: int = 2 * 1024 * 1024
const MAX_SCRIPT_INPUTS: int = 1024
const MAX_CANONICAL_BYTES: int = 4 * 1024 * 1024
const MAX_CLAIM_VALUES: int = 131072
const MAX_CLAIM_TEXT_BYTES: int = 2 * 1024 * 1024
const EXTENSION: String = "res://addons/cybersand_native/cybersand_native.gdextension"
var _values: Dictionary = {}
var _bytes := PackedByteArray()
var _digest: String = ""

static func _manifest_path() -> String:
	if OS.has_feature("web"): return "res://addons/cybersand_native/runtime-provenance.web.json"
	return "res://addons/cybersand_native/runtime-provenance%s.json" % (".linux" if OS.get_name() == "Linux" else "")

static func runtime_observation(bridge: Variant) -> Dictionary:
	var result: Dictionary = {"schema_version":VERSION,"platform":OS.get_name(),
		"godot":Engine.get_version_info().get("string","unknown"),"editor_hint":Engine.is_editor_hint(),
		"mapped_module_binding":"unverified","source_execution_binding":"unverified"}
	result["path_file"] = (bridge.loaded_native_runtime_values().duplicate(true)
		if bridge != null and bridge.has_method(&"loaded_native_runtime_values")
		else {"status":"unavailable","detail":"Runtime has no path/file observation adapter"})
	var config := ConfigFile.new()
	result["extension_config"] = {"path":EXTENSION,"status":"unavailable"}
	if config.load(EXTENSION) == OK:
		result.extension_config = {"path":EXTENSION,"sha256":FileAccess.get_sha256(EXTENSION),
			"status":"observed","reloadable":bool(config.get_value("configuration","reloadable",false)),
			"entry_symbol":str(config.get_value("configuration","entry_symbol",""))}
	var path: String = _manifest_path()
	var manifest_values: Dictionary = {"path":path,"status":"unavailable","artifact_matches_current_path_file":false}
	result["publication_manifest"] = manifest_values
	if not FileAccess.file_exists(path): return result
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null or file.get_length() > MAX_MANIFEST_BYTES:
		manifest_values.status = "unreadable_or_capacity_refused"
		return result
	var text: String = file.get_as_text()
	var parser := JSON.new()
	if parser.parse(text) != OK or not parser.data is Dictionary:
		manifest_values.status = "invalid"
		return result
	var manifest: Dictionary = parser.data
	manifest_values.status = "observed"
	manifest_values["sha256"] = FileAccess.get_sha256(path)
	manifest_values["declared_artifact_sha256"] = str(manifest.get("sha256",""))
	manifest_values["declared_source_commit"] = str(manifest.get("source_commit",""))
	manifest_values["declared_source_tree"] = str(manifest.get("source_tree",""))
	manifest_values.artifact_matches_current_path_file = (result.path_file.get("status","") == "path_file_observed"
		and str(manifest.get("sha256","")).length() == 64
		and manifest.sha256 == result.path_file.get("current_file_sha256"))
	manifest_values.merge(resource_script_observations(manifest))
	return result

static func _hex_identity(value: Variant, length: int) -> bool:
	return value is String and value.length() == length and value.is_valid_hex_number(false)

static func _native_only_input_binding(manifest: Dictionary) -> bool:
	# Recognise the retained native-only publication schema by its internal
	# source/input binding. This is manifest consistency, never loaded-code proof.
	if manifest.get("kind") == "desktop-development":
		return _development_native_input_binding(manifest)
	if manifest.get("kind") == "source-matched-rapier-production-native-draft-runtime":
		return _production_native_input_binding(manifest)
	if manifest.get("kind") != "source-matched-pubpres-mainline-draft-runtime" or manifest.get("schema_version") != 1:
		return false
	for key: String in ["source_commit","source_tree","build_commit"]:
		if not _hex_identity(manifest.get(key),40): return false
	if manifest.build_commit != manifest.source_commit or not _hex_identity(manifest.get("sha256"),64): return false
	var inputs: Variant = manifest.get("source_inputs")
	var binding: Variant = manifest.get("native_input_binding")
	if not inputs is Dictionary or inputs.is_empty() or inputs.size() > MAX_SCRIPT_INPUTS or not binding is Dictionary:
		return false
	if binding.get("schema") != "pubpres-native-identical-input-reuse-v1" or binding.get("binary_sha256") != manifest.sha256 \
			or binding.get("dependency_builder_commit") != manifest.build_commit \
			or binding.get("production_runtime_promotion") != false or not _hex_identity(binding.get("original_manifest_sha256"),64):
		return false
	var original: Variant = binding.get("original_build")
	var application: Variant = binding.get("application")
	var complete: Variant = binding.get("build_inputs_sha256")
	if not original is Dictionary or original.get("source_commit") != manifest.source_commit or original.get("source_tree") != manifest.source_tree \
			or not application is Dictionary or not _hex_identity(application.get("source_commit"),40) \
			or not _hex_identity(application.get("source_tree"),40) or not complete is Dictionary \
			or complete.is_empty() or complete.size() > MAX_SCRIPT_INPUTS:
		return false
	for map: Dictionary in [inputs,complete]:
		for key: Variant in map:
			if not key is String or key.is_empty() or key.length() > 256 or key.ends_with(".gd") \
					or key.begins_with("/") or key.contains(":") or key.simplify_path() != key or not _hex_identity(map[key],64):
				return false
	for key: String in inputs:
		if complete.get(key) != inputs[key]: return false
	return true

static func _native_candidate_inputs_match(manifest: Dictionary) -> bool:
	for key: String in ["source_commit","source_tree","build_commit"]:
		if not _hex_identity(manifest.get(key),40): return false
	if manifest.build_commit != manifest.source_commit or not _hex_identity(manifest.get("sha256"),64): return false
	var inputs: Variant = manifest.get("source_inputs")
	var record: Variant = manifest.get("build_record")
	if not inputs is Dictionary or inputs.is_empty() or inputs.size() > MAX_SCRIPT_INPUTS \
			or not record is Dictionary:
		return false
	if record.get("schema") != "cybersand.rapier-production.native-candidate.v1" \
			or record.get("source_commit") != manifest.source_commit or record.get("source_tree") != manifest.source_tree \
			or record.get("sha256") != manifest.sha256 or record.get("size") != manifest.get("size") \
			or record.get("platform") != manifest.get("platform") or record.get("accepted_runtime_publication") != false:
		return false
	var complete: Variant = record.get("build_inputs")
	if record.get("source_inputs") != inputs or not complete is Dictionary \
			or complete.is_empty() or complete.size() > MAX_SCRIPT_INPUTS:
		return false
	for map: Dictionary in [inputs,complete]:
		for key: Variant in map:
			if not key is String or key.is_empty() or key.length() > 256 or key.ends_with(".gd") \
					or key.begins_with("/") or key.begins_with("../") or key == ".." or key.contains(":") \
					or key.simplify_path() != key or not _hex_identity(map[key],64):
				return false
	return true


static func _development_native_input_binding(manifest: Dictionary) -> bool:
	# The checkout verifier owns compiler and Git checks. This observation
	# records why no script inputs are declared, without granting qualification.
	if manifest.get("schema") != "cybersand.stockworks.desktop-development.v1" \
			or manifest.get("application_qualified") != false or manifest.get("accepted_runtime_publication") != false \
			or manifest.get("owner_physical_acceptance",false) != false or manifest.get("mainline_promotion",false) != false \
			or not _native_candidate_inputs_match(manifest):
		return false
	var platform: Variant = manifest.get("platform")
	if platform not in ["linux","windows"] or platform != manifest.get("validated_platform"): return false
	var binary := "cybersand_native.windows.x86_64.dll" if platform == "windows" else "libcybersand_native.linux.x86_64.so"
	var size: Variant = manifest.get("size")
	var record: Dictionary = manifest.build_record
	var toolchain: Variant = record.get("toolchain")
	return manifest.get("artifact") == "godot/addons/cybersand_native/bin/"+binary and record.get("artifact") == binary \
		and (size is int or size is float) and is_finite(size) and size > 0 and floor(size) == size \
		and toolchain is Dictionary and toolchain.get("platform") == platform and toolchain.get("toolchain_drift") == false \
		and _hex_identity(toolchain.get("godot_cpp_commit"),40) and _hex_identity(toolchain.get("godot_cpp_library_sha256"),64)


static func _production_native_input_binding(manifest: Dictionary) -> bool:
	# Production publication already retains the original complete build record
	# and its bytes. Observe that native-only view without interpreting the
	# historical application registry as a promise to rehash live scripts here.
	# The separate publication verifier owns Git/archive/execution qualification.
	if manifest.get("schema") != "cybersand.rapier-production.runtime-provenance.v1" \
			or manifest.get("schema_version") != 1 or manifest.get("disposition") != "Draft/HOLD" \
			or manifest.get("owner_physical_acceptance") != false or manifest.get("mainline_promotion") != false:
		return false
	if not _native_candidate_inputs_match(manifest): return false
	var record: Dictionary = manifest.build_record
	var custody: Variant = manifest.get("build_custody")
	if not custody is Dictionary: return false
	var original: Variant = custody.get("original_manifest_text")
	var original_hash: Variant = custody.get("original_manifest_sha256")
	var original_member: Variant = custody.get("original_manifest_member")
	var files: Variant = custody.get("files_sha256")
	if not original is String or original.is_empty() or original.to_utf8_buffer().size() > MAX_MANIFEST_BYTES \
			or not _hex_identity(original_hash,64) or original.sha256_text() != original_hash \
			or not original_member is String or not files is Dictionary or files.get(original_member) != original_hash:
		return false
	var parser := JSON.new()
	return parser.parse(original) == OK and parser.data is Dictionary and parser.data == record

static func resource_script_observations(manifest: Dictionary) -> Dictionary:
	# Read only the manifest's bounded in-project resource-script subset. These
	# are current file observations, not proof of mapped/compiled script bytes.
	var build_inputs: Variant = manifest.get("build_inputs")
	var result: Dictionary = {}
	var scripts: Array[Dictionary] = []
	result["resource_script_observations"] = scripts
	result["resource_script_scope"] = "Manifest-listed current .gd files; executed-script binding remains unverified"
	if not manifest.has("build_inputs"):
		result["script_status"] = "not_declared_native_only" if _native_only_input_binding(manifest) else "missing_or_invalid_input_map"
		return result
	if not build_inputs is Dictionary:
		result["script_status"] = "invalid_input_map"
		return result
	for key: Variant in build_inputs:
		if not key is String or not _hex_identity(build_inputs[key],64):
			result["script_status"] = "invalid_input_map"
			return result
	var keys: Array = build_inputs.keys();keys.sort()
	for value: String in keys:
		var source: String = value
		if not source.begins_with("godot/") or not source.ends_with(".gd"): continue
		if source.length() > 256 or source.simplify_path() != source or source.contains(":"):
			result["script_status"] = "invalid_resource_path"
			return result
		if scripts.size() == MAX_SCRIPT_INPUTS:
			result["script_status"] = "capacity_refused"
			return result
		var resource: String = "res://"+source.trim_prefix("godot/")
		var observed: Dictionary = {"path":source,"declared_sha256":str(build_inputs[value]),"status":"unavailable"}
		if FileAccess.file_exists(resource):
			var script_file := FileAccess.open(resource,FileAccess.READ)
			if script_file != null and script_file.get_length() <= MAX_MANIFEST_BYTES:
				observed.status = "observed"
				observed["raw_file_sha256"] = FileAccess.get_sha256(resource)
				observed["git_text_sha256"] = script_file.get_as_text().replace("\r\n","\n").sha256_text()
				observed["matches_declared_git_text"] = observed.git_text_sha256 == observed.declared_sha256
			else: observed.status = "unreadable_or_capacity_refused"
		scripts.append(observed)
	result["script_status"] = "observed" if not scripts.is_empty() else "no_resource_scripts_listed"
	return result

static func _claims(value: Variant, depth: int, budget: Array[int]) -> Dictionary:
	budget[0] -= 1
	if depth > 24 or budget[0] < 0: return {"ok":false}
	if value is String:
		if value.length() > budget[1]: return {"ok":false}
		budget[1] -= value.to_utf8_buffer().size()
		return {"ok":budget[1] >= 0,"value":value}
	if value == null or value is bool: return {"ok":true,"value":value}
	# Preserve full signed identities across JSON's numeric round trip.
	if value is int: return {"ok":true,"value":{"integer_decimal":str(value)}}
	if value is float:
		return {"ok":is_finite(value),"value":value}
	if value is Array or value is Dictionary:
		if value.size() > 32768: return {"ok":false}
		var converted: Variant = [] if value is Array else {}
		for key: Variant in range(value.size()) if value is Array else value.keys():
			if value is Dictionary:
				if not key is String or key.length() > 256: return {"ok":false}
				budget[1] -= key.to_utf8_buffer().size()
				if budget[1] < 0: return {"ok":false}
			var item: Dictionary = _claims(value[key],depth+1,budget)
			if not item.ok: return {"ok":false}
			if value is Array: converted.append(item.value)
			else: converted[key] = item.value
		return {"ok":true,"value":converted}
	return {"ok":false}

static func collect(bridge: Variant, native_receipt: Dictionary, host_claims: Dictionary = {}) -> Dictionary:
	# The exclusive owner supplies copied native readback. Digest equality is a
	# consistency check, not an independent GDScript decoder of the native codec.
	var native_bytes: Variant = native_receipt.get("canonical_bytes")
	if native_receipt.get("kind","") != "applied_run" or native_receipt.get("schema_version",0) != 1 \
		or not native_bytes is PackedByteArray or native_bytes.is_empty():
		return {"ok":false,"error":"A typed native applied-run receipt is required"}
	if not native_receipt.get("qualifications") is int \
		or not native_receipt.get("eligible_for_full_matched_evidence") is bool:
		return {"ok":false,"error":"Native receipt qualification metadata is required"}
	# This version understands only the frozen qualified native outer-v1.
	if native_receipt.qualifications != 15 or native_receipt.eligible_for_full_matched_evidence:
		return {"ok":false,"error":"Native outer-v1 qualification metadata disagrees with its frozen contract"}
	var hash := HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(native_bytes)
	if hash.finish().hex_encode() != native_receipt.get("receipt_hash",""):
		return {"ok":false,"error":"Native copied bytes and declared digest disagree"}
	var claims: Dictionary = _claims(host_claims,0,[MAX_CLAIM_VALUES,MAX_CLAIM_TEXT_BYTES])
	if not claims.ok: return {"ok":false,"error":"Host claims exceed the pure value/depth/capacity contract"}
	var values: Dictionary = {"schema_version":VERSION,"kind":"qualified_liquid_host_observation",
		"native_applied_run":{"schema_version":1,"canonical_bytes_hex":native_bytes.hex_encode(),
			"receipt_hash":native_receipt.receipt_hash,"qualifications":int(native_receipt.qualifications),
			"native_eligible_for_full_matched_evidence":bool(native_receipt.eligible_for_full_matched_evidence),
			"session_generation_decimal":str(native_receipt.get("session_generation","unavailable"))},
		"runtime":runtime_observation(bridge),"host_claims":{"status":"unverified","values":claims.value},
		"qualifications":["native_outer_receipt_qualifications_retained","mapped_module_binding_unverified",
			"executed_script_binding_unverified","complete_setup_actor_execution_binding_unverified"],
		"host_eligible_for_full_matched_evidence":false}
	var bytes: PackedByteArray = JSON.stringify(values,"",true,true).to_utf8_buffer()
	if bytes.size() > MAX_CANONICAL_BYTES: return {"ok":false,"error":"Host observation byte capacity exceeded"}
	var evidence = load("res://scripts/liquid_host_evidence.gd").new()
	evidence._values = values;evidence._bytes = bytes;evidence._digest = bytes.get_string_from_utf8().sha256_text()
	_freeze(values)
	return {"ok":true,"evidence":evidence}

static func _freeze(value: Variant) -> void:
	if value is Dictionary or value is Array:
		for nested: Variant in value.values() if value is Dictionary else value: _freeze(nested)
		value.make_read_only()

# GEN-006 continuation has nonzero native clocks and a different authority from
# a tick-zero construction receipt. The ordinary collect() contract remains
# strict. Construction is retained as source provenance, never relabelled as
# proof of the reconstructed dynamic state or of the mapped runtime module.
static func collect_continuation(bridge: Variant, receipt: Dictionary, host_claims: Dictionary = {}) -> Dictionary:
	var raw: Variant = receipt.get("canonical_bytes")
	if receipt.get("kind","") != "workbench_continuation" or receipt.get("schema_version",0) != 1 \
			or not raw is PackedByteArray or raw.is_empty() or raw.size() > MAX_CANONICAL_BYTES \
			or not receipt.get("qualifications") is int or receipt.qualifications != 15 \
			or not receipt.get("eligible_for_full_matched_evidence") is bool or receipt.eligible_for_full_matched_evidence:
		return {"ok":false,"error":"A qualified typed native Workbench continuation receipt is required"}
	for key: String in ["receipt_hash","source_checkpoint_sha256","checkpoint_sha256","authored_source_sha256","policy_hash"]:
		var digest: Variant = receipt.get(key)
		if not digest is String or digest.length() != 64 or not digest.is_valid_hex_number(false):
			return {"ok":false,"error":"Continuation receipt has an invalid " + key}
	for key: String in ["session_generation","completed_tick","source_completed_tick","advanced_native_ticks"]:
		if not receipt.get(key) is int or int(receipt[key]) < 0:
			return {"ok":false,"error":"Continuation receipt has an invalid " + key}
	if receipt.completed_tick < receipt.source_completed_tick \
			or receipt.completed_tick-receipt.source_completed_tick != receipt.advanced_native_ticks \
			or receipt.get("physical_state_hash_version",0) != 2 or receipt.get("physical_state_format_version",0) != 2 \
			or not receipt.get("physical_state_hash",null) is String \
			or str(receipt.physical_state_hash).length() != 16 or not str(receipt.physical_state_hash).is_valid_hex_number(false):
		return {"ok":false,"error":"Continuation receipt state and completed-time contract disagrees"}
	var identity: Variant = receipt.get("continuation_identity")
	if not identity is Dictionary or identity.size() != 4 or not identity.get("generation") is int or identity.generation < 1:
		return {"ok":false,"error":"Continuation receipt identity is incomplete"}
	for key: String in ["session_id","area_id","operation_id"]:
		if not identity.get(key) is String or identity[key].is_empty() or identity[key].length() > 128:
			return {"ok":false,"error":"Continuation receipt identity is invalid"}
	var hash := HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(raw)
	if hash.finish().hex_encode() != receipt.receipt_hash:
		return {"ok":false,"error":"Continuation copied bytes and declared digest disagree"}
	var provenance: Dictionary = collect(bridge,receipt.get("source_construction_receipt",{}))
	if not provenance.ok: return {"ok":false,"error":"Continuation source construction provenance is invalid: "+str(provenance.error)}
	var claims: Dictionary = _claims(host_claims,0,[MAX_CLAIM_VALUES,MAX_CLAIM_TEXT_BYTES])
	if not claims.ok: return {"ok":false,"error":"Host claims exceed the pure value/depth/capacity contract"}
	var source_values: Dictionary = provenance.evidence.snapshot()
	var values: Dictionary = {"schema_version":VERSION,"kind":"qualified_workbench_continuation_host_observation",
		"native_continuation":{"schema_version":1,"canonical_bytes_hex":raw.hex_encode(),
			"receipt_hash":receipt.receipt_hash,"qualifications":15,"native_eligible_for_full_matched_evidence":false,
			"session_generation_decimal":str(receipt.session_generation),"completed_tick_decimal":str(receipt.completed_tick),
			"source_checkpoint_sha256":receipt.source_checkpoint_sha256,"checkpoint_sha256":receipt.checkpoint_sha256,
			"physical_state_hash":receipt.physical_state_hash},
		"source_construction_provenance":source_values.native_applied_run,
		"runtime":source_values.runtime,"host_claims":{"status":"unverified","values":claims.value},
		"qualifications":["native_continuation_qualifications_retained","source_construction_is_provenance_only",
			"mapped_module_binding_unverified","executed_script_binding_unverified","complete_host_binding_unverified"],
		"host_eligible_for_full_matched_evidence":false}
	var bytes: PackedByteArray = JSON.stringify(values,"",true,true).to_utf8_buffer()
	if bytes.size() > MAX_CANONICAL_BYTES: return {"ok":false,"error":"Host continuation observation byte capacity exceeded"}
	var evidence = load("res://scripts/liquid_host_evidence.gd").new()
	evidence._values = values;evidence._bytes = bytes;evidence._digest = bytes.get_string_from_utf8().sha256_text()
	_freeze(values)
	return {"ok":true,"evidence":evidence}

func snapshot() -> Dictionary:
	return _values.duplicate(true)

func canonical_bytes() -> PackedByteArray:
	return _bytes.duplicate()

func digest() -> String:
	return _digest
