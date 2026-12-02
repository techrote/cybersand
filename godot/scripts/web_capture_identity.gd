extends RefCounted

## Small provenance envelope for owner-created browser diagnostic captures.
## The manifests declare source/artifact identities; this does not hash the
## executing module or read the complete application during measurement.
const MAX_MANIFEST_BYTES := 1024 * 1024
const NativeIdentity = preload("res://scripts/material_audition_controller.gd")


static func _hex(value: Variant, length: int) -> bool:
	if not value is String or value.length() != length: return false
	for character: String in value:
		if character not in "0123456789abcdef": return false
	return true


static func from_manifests(native: Variant, application: Variant, profile: String,
		godot_runtime: String) -> Dictionary:
	var result := {"schema":"cybersand-web-capture-identity-v1","status":"unavailable",
		"profile":profile,"godot_runtime":godot_runtime,
		"scope":"Packaged manifest declarations. Executing WASM and application bytes are not independently rehashed by this capture."}
	if profile not in ["compat","threaded"]:
		result["reason"] = "Unsupported Web runtime profile."
		return result
	var native_identity: String = NativeIdentity.web_runtime_identity(native,profile)
	if not native_identity.is_empty():
		result["native"] = {"identity":native_identity,"wasm_sha256":native.sha256,
			"profile":profile,"godot_export":native.get("godot","unknown"),
			"emscripten":native.get("emscripten","unknown")}
		if _hex(native.get("compiled_source_commit"),40):
			result.native["compiled_source_commit"] = native.compiled_source_commit
	if application is Dictionary and application.get("schema_version") == 1 \
			and application.get("profile") == profile and _hex(application.get("inputs_sha256"),64) \
			and _hex(application.get("source_commit"),40):
		result["application"] = {"inputs_sha256":application.inputs_sha256,
			"source_commit":application.source_commit,
			"source_tree":application.source_tree if _hex(application.get("source_tree"),40) else null,
			"source_identity_kind":application.get("source_identity_kind","unknown"),
			"has_local_changes":application.has_local_changes if application.get("has_local_changes") is bool else null}
	if result.has("native") and result.has("application"): result.status = "manifest-declared"
	elif result.has("native") or result.has("application"): result.status = "partial"
	else: result["reason"] = "Bounded source/runtime manifests are missing, malformed or belong to another profile."
	return result


static func _read_manifest(path: String) -> Variant:
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null: return null
	if file.get_length() <= 0 or file.get_length() > MAX_MANIFEST_BYTES:
		file.close()
		return null
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	return parsed


static func read() -> Dictionary:
	return from_manifests(_read_manifest("res://addons/cybersand_native/runtime-provenance.web.json"),
		_read_manifest("res://web-application-source.json"),"threaded" if OS.has_feature("threads") else "compat",
		str(Engine.get_version_info().get("string","unknown")))
