extends SceneTree

const Audition = preload("res://scripts/material_audition_controller.gd")
var checks := 0
var failures := 0

func check(value: bool, reason: String) -> void:
	checks += 1
	if not value: failures += 1; push_error(reason)

func _initialize() -> void:
	var digest := "a".repeat(64)
	var manifest := {"schema_version":2,"profile":"compat","sha256":digest}
	check(Audition.web_runtime_identity(manifest,"compat") == "web-native-wasm-sha256:compat:" + digest,"Qualified manifest supplies Web profile-specific identity")
	check(Audition.web_runtime_identity(manifest,"threaded").is_empty(),"Compatibility identity cannot qualify threaded profile")
	check(Audition.web_runtime_identity(manifest,"unknown").is_empty(),"Unknown runtime profile refuses")
	for invalid: Variant in [null,[],{}, {"schema_version":1,"profile":"compat","sha256":digest},
			{"schema_version":2,"profile":"compat","sha256":"g".repeat(64)},
			{"schema_version":2,"profile":"compat","sha256":"a".repeat(63)},
			{"schema_version":2,"profile":"compat","sha256":42}]:
		check(Audition.web_runtime_identity(invalid,"compat").is_empty(),"Missing or malformed provenance refuses without a desktop fallback")
	manifest.profile = "threaded"
	check(Audition.web_runtime_identity(manifest,"threaded") != Audition.web_runtime_identity({"schema_version":2,"profile":"compat","sha256":digest},"compat"),"Runtime profiles retain distinct identities even for equal digest fixtures")
	print("WEB_NATIVE_IDENTITY: %d checks, %d failures; pure manifest validation, not browser qualification" % [checks,failures])
	quit(0 if failures == 0 else 1)
