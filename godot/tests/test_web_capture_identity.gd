extends SceneTree

const Identity = preload("res://scripts/web_capture_identity.gd")
var checks := 0
var failures: Array[String] = []


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error(label)


func _initialize() -> void:
	var native := {"schema_version":2,"profile":"compat","sha256":"a".repeat(64),
		"compiled_source_commit":"b".repeat(40),"godot":"4.7","emscripten":"4.0.20"}
	var application := {"schema_version":1,"profile":"compat","inputs_sha256":"c".repeat(64),
		"source_commit":"d".repeat(40),"source_tree":"e".repeat(40),
		"source_identity_kind":"git-checkout-with-content-manifest","has_local_changes":false}
	var result := Identity.from_manifests(native,application,"compat","4.7.fixture")
	check(result.status == "manifest-declared","complete declarations retain honest scope")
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
		"scope":"Provenance declaration validation only; no browser execution or benchmark measurement"}))
	quit(0 if failures.is_empty() else 1)
