extends SceneTree

const Profile = preload("res://goblin/web_goblin_profile.gd")
var checks := 0
var failures := 0

func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok: failures += 1; push_error(reason)

func _initialize() -> void:
	var identity := {"source_commit":"1".repeat(40),"source_tree":"2".repeat(40),"source_dirty":false,
		"godot_sha256":"3".repeat(64),"native_sha256":"4".repeat(64),"rapier_sha256":"5".repeat(64),
		"application_inputs_sha256":"6".repeat(64),"platform":"web-compat"}
	var bootstrap := {"schema":Profile.BOOTSTRAP_SCHEMA,"isolated_memfs":true,"provenance":identity}
	var application := {"source_commit":identity.source_commit,"source_tree":identity.source_tree,
		"has_local_changes":false,"inputs_sha256":identity.application_inputs_sha256,"profile":"compat"}
	var native := {"sha256":identity.native_sha256,"profile":"compat"}
	var rapier := {"web_libraries":{"compat":{"sha256":identity.rapier_sha256}}}
	check(Profile.validate_bootstrap(bootstrap,application,native,rapier,"compat").has("provenance"),"Matching bounded provenance validates without claiming browser execution")
	for field: String in identity:
		var invalid: Dictionary = bootstrap.duplicate(true)
		invalid.provenance[field] = "mismatched"
		check(Profile.validate_bootstrap(invalid,application,native,rapier,"compat").has("error"),"Malformed or mismatched provenance refuses: " + field)
	var persistent := bootstrap.duplicate(true)
	persistent.isolated_memfs = false
	check(Profile.validate_bootstrap(persistent,application,native,rapier,"compat").has("error"),"Persistent bootstrap refuses")
	check(Profile.validate_bootstrap({},application,native,rapier,"compat").has("error"),"Missing bootstrap refuses")
	check(Profile.validate_bootstrap(bootstrap,application,native,rapier,"threaded").has("error"),"Compatibility bootstrap cannot impersonate threaded runtime")
	check(not Profile.verify().get("ok",false),"No native test can impersonate a prepared isolated browser profile")
	print("WEB_GOBLIN_PROFILE: %d checks, %d failures" % [checks,failures])
	quit(0 if failures == 0 else 1)
