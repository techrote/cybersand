extends SceneTree

const Identity = preload("res://scripts/web_capture_identity.gd")
const PoseTrace = preload("res://scripts/workbench_pose_trace.gd")
var checks := 0
var failures: Array[String] = []


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error(label)


func _pose_header_cases(declared: Dictionary) -> void:
	var old_settings := {"source_commit":"8".repeat(40),"native_sha256":"9".repeat(64),
		"fixed_physics_delta":1.0/60.0,"diagnostic":{"mode":"manual"}}
	var header := Identity.pose_trace_settings(old_settings,declared)
	check(header.source_commit == declared.application.source_commit \
		and header.native_sha256 == declared.native.wasm_sha256,
		"Web pose header identifies application and native WASM declarations")
	check(header.identity_status == "manifest-declared" \
		and "manifest declarations" in header.identity_scope \
		and "executing WASM" in header.identity_scope,
		"Web pose provenance cannot imply hashing executing bytes")
	check(header.fixed_physics_delta == old_settings.fixed_physics_delta \
		and header.diagnostic == old_settings.diagnostic,
		"provenance adaptation preserves fixed quanta and diagnostic settings")
	header.diagnostic.mode = "changed-copy"
	check(old_settings.diagnostic.mode == "manual" and old_settings.native_sha256 == "9".repeat(64),
		"provenance adaptation does not mutate caller settings")
	header.web_capture_identity.native.wasm_sha256 = "f".repeat(64)
	check(declared.native.wasm_sha256 == "a".repeat(64),
		"pose header retains a private copy of the packaged envelope")
	var native_only: Dictionary = declared.duplicate(true)
	native_only.status = "partial"; native_only.erase("application")
	var partial := Identity.pose_trace_settings(old_settings,native_only)
	check(partial.source_commit.is_empty() and partial.native_sha256 == declared.native.wasm_sha256,
		"missing Web source cannot inherit a desktop environment commit")
	var source_only: Dictionary = declared.duplicate(true)
	source_only.status = "partial"; source_only.erase("native")
	partial = Identity.pose_trace_settings(old_settings,source_only)
	check(partial.native_sha256.is_empty() and partial.source_commit == declared.application.source_commit,
		"missing Web native declaration cannot inherit a desktop library digest")
	var absent := Identity.pose_trace_settings(old_settings,{})
	check(absent.native_sha256.is_empty() and absent.source_commit.is_empty() \
		and absent.identity_status == "unavailable","absent declarations remain explicitly unavailable")
	var malformed: Dictionary = declared.duplicate(true)
	malformed.native.wasm_sha256 = "not-a-digest"
	malformed.application.source_commit = "not-a-commit"
	var refused := Identity.pose_trace_settings(old_settings,malformed)
	check(refused.native_sha256.is_empty() and refused.source_commit.is_empty(),
		"malformed generic pose identities remain empty")
	var wrong_profile: Dictionary = declared.duplicate(true)
	wrong_profile.native.profile = "threaded"
	check(Identity.pose_trace_settings(old_settings,wrong_profile).native_sha256.is_empty(),
		"cross-profile native pose identity is refused")
	var trace := PoseTrace.new()
	var expected := Identity.pose_trace_settings(old_settings,declared)
	check(trace.begin(expected),"original pose writer admits adapted header")
	var saved: Dictionary = trace.finish()
	check(saved.status == "saved","original pose writer saves adapted header")
	if saved.status == "saved":
		var line: String = FileAccess.get_file_as_string(saved.path).get_slice("\n",0)
		var original: Variant = JSON.parse_string(line)
		check(original is Dictionary and original.type == "header" \
			and original.settings.native_sha256 == declared.native.wasm_sha256 \
			and original.settings.source_commit == declared.application.source_commit \
			and original.settings.web_capture_identity == JSON.parse_string(JSON.stringify(declared)),
			"downloadable original JSONL header retains exact Web provenance")
		DirAccess.remove_absolute(saved.path)


func _initialize() -> void:
	var native := {"schema_version":2,"profile":"compat","sha256":"a".repeat(64),
		"compiled_source_commit":"b".repeat(40),"godot":"4.7","emscripten":"4.0.20"}
	var application := {"schema_version":1,"profile":"compat","inputs_sha256":"c".repeat(64),
		"source_commit":"d".repeat(40),"source_tree":"e".repeat(40),
		"source_identity_kind":"git-checkout-with-content-manifest","has_local_changes":false}
	var result := Identity.from_manifests(native,application,"compat","4.7.fixture")
	check(result.status == "manifest-declared","complete declarations retain honest scope")
	_pose_header_cases(result)
	check(result.native.wasm_sha256 == native.sha256 and result.application.inputs_sha256 == application.inputs_sha256,
		"native WASM and application input digests remain distinct declared values")
	check(result.native.compiled_source_commit != result.application.source_commit,
		"compiled native base is not substituted for application source")
	check(result.godot_runtime == "4.7.fixture" and result.application.has_local_changes == false,
		"runtime version and known clean application preserved")
	application.has_local_changes = true
	check(Identity.from_manifests(native,application,"compat","4.7.fixture").application.has_local_changes,
		"dirty application is never promoted to a clean source commit")
	application.erase("has_local_changes")
	check(Identity.from_manifests(native,application,"compat","4.7.fixture").application.has_local_changes == null,
		"unknown clean/dirty state stays unknown")
	var partial := Identity.from_manifests(native,null,"compat","4.7.fixture")
	check(partial.status == "partial" and not partial.has("application"),"missing source remains explicit")
	partial = Identity.from_manifests(null,application,"compat","4.7.fixture")
	check(partial.status == "partial" and not partial.has("native"),"missing runtime is not replaced by a manifest-file hash")
	for invalid: Variant in [null,[],{}, {"schema_version":1,"profile":"compat","inputs_sha256":"z".repeat(64),"source_commit":"d".repeat(40)}]:
		check(not Identity.from_manifests(native,invalid,"compat","4.7.fixture").has("application"),
			"malformed source cannot supply an application identity")
	check(Identity.from_manifests(native,application,"threaded","4.7.fixture").status == "unavailable",
		"compatibility declarations cannot identify threaded execution")
	check(Identity.from_manifests(native,application,"unknown","4.7.fixture").status == "unavailable",
		"unknown platform profile stays unavailable")
	print("WEB_CAPTURE_IDENTITY ",JSON.stringify({"checks":checks,"failures":failures,
		"scope":"Provenance declarations and original pose JSONL header; no browser execution or benchmark measurement"}))
	quit(0 if failures.is_empty() else 1)
