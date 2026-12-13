extends SceneTree

const Certificate = preload("res://scripts/palette_material_domain_certificate.gd")
const Companion = preload("res://scripts/vapour_source_certificate.gd")
var checks := 0
var failures := 0
var observations: Array[Dictionary] = []

func _init() -> void:
	_run.call_deferred()

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("PUBLICATION_BOUNDARY_PROFILE: " + message)

func _run() -> void:
	var original := OS.get_environment("CYBERSAND_PROFILE_PRESENTATION_BOUNDARIES")
	for side: int in [64, 1024]:
		for arm: int in [0, 1, 1, 0]:
			OS.set_environment("CYBERSAND_PROFILE_PRESENTATION_BOUNDARIES", str(arm))
			var certificate := Certificate.new()
			var companion := Companion.new()
			var bytes := PackedByteArray()
			bytes.resize(side * side * 2)
			bytes.fill(2)
			var source := Image.create_from_data(side, side, false, Image.FORMAT_RG8, bytes)
			companion.classify_full(source, source.get_size(), true)
			var texture := certificate.create_texture(source, companion)
			check(texture != null, "original exact texture creation")
			for sample in 20:
				var started := Time.get_ticks_usec()
				var accepted: bool = certificate.publish(texture, source, companion)
				var elapsed := Time.get_ticks_usec() - started
				var profile: Dictionary = certificate.publication_boundary_profile()
				var status: Dictionary = certificate.status()
				check(accepted and companion.certified_for(texture, source), "original publication and companion proof remain accepted")
				check(source.get_data() == bytes, "profiling does not mutate the source plane")
				if arm == 0:
					check(profile.is_empty(), "OFF records no publication counters")
					check(not status.has("publication_boundaries"), "OFF does not expand Main publication status")
				else:
					check(status.get("publication_boundaries", {}) == profile, "existing Main status exposes exact scalar profile")
					check(profile.get("complete", false) and profile.get("accepted", false)
						and not profile.get("initializing", true), "ON records this completed update")
					check(profile.publication_count == sample + 2, "profile joins exact publication count")
					check(profile.domain_callback_count == 1 and profile.companion_callback_count == 1,
						"each original synchronous observer counted once")
					check(profile.publication_call_kind == ("exact_notify" if certificate.last_exact_upload_reused else "update"),
						"literal ImageTexture call and exact reuse notification remain distinct")
					check(profile.image_texture_update_usec == (0 if certificate.last_exact_upload_reused else profile.texture_call_inclusive_usec),
						"exact reuse cannot be reported as ImageTexture.update time")
					for key: String in ["preflight_usec", "payload_duplicate_usec", "domain_classification_usec",
						"region_capture_usec", "retain_binding_precheck_usec", "retirement_and_invalidation_usec",
						"companion_begin_usec", "texture_call_inclusive_usec", "domain_callback_usec",
						"companion_callback_usec", "companion_finish_usec", "postcheck_and_retention_usec", "total_usec"]:
						check(profile.has(key) and int(profile[key]) >= 0, "nonnegative bounded scalar " + key)
					check(profile.total_usec >= profile.texture_call_inclusive_usec and elapsed >= profile.total_usec,
						"nested wall-call intervals fit the measured outer publication")
				if sample >= 4:
					observations.append({"side":side, "profile_enabled":arm == 1, "sample":sample,
						"elapsed_usec":elapsed, "profile":profile})
			certificate.retire()
			companion.retire()
	OS.set_environment("CYBERSAND_PROFILE_PRESENTATION_BOUNDARIES", original)
	var report := {"schema":"CYBERSAND-007-PUBLICATION-BOUNDARY-CONTROL-V1", "checks":checks,
		"failures":failures, "observations":observations, "godot":Engine.get_version_info(),
		"display_server":DisplayServer.get_name(), "driver":RenderingServer.get_current_rendering_driver_name(),
		"scope":"Direct exact certificate transaction and timer-overhead control; no Main shader admission, rendering workload, native simulation or GPU execution measurement.",
		"certificate_sha256":FileAccess.get_sha256("res://scripts/palette_material_domain_certificate.gd"),
		"companion_sha256":FileAccess.get_sha256("res://scripts/vapour_source_certificate.gd"),
		"probe_sha256":FileAccess.get_sha256("res://tests/test_publication_boundary_profile.gd")}
	var path := OS.get_environment("CYBERSAND_007_PUBLICATION_PROFILE_CONTROL_OUTPUT")
	if not path.is_empty():
		var file := FileAccess.open(path, FileAccess.WRITE)
		check(file != null, "explicit output opens")
		if file != null:
			report.checks = checks
			report.failures = failures
			file.store_string(JSON.stringify(report, "\t"))
			file.close()
	print("PUBLICATION_BOUNDARY_PROFILE: %d checks, %d failures" % [checks, failures])
	quit(failures)
