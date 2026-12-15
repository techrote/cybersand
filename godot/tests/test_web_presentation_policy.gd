extends SceneTree

const Policy = preload("res://scripts/web_presentation_policy.gd")
var checks := 0
var failures: Array[String] = []

func expect(ok: bool, reason: String) -> void:
	checks += 1
	if not ok: failures.append(reason)

func _init() -> void:
	var requests: Array = [Policy.REFERENCE, Policy.DESKTOP_ANGLE, "angle", 1, null, {}]
	var drivers: Array[String] = ["opengl3", "opengl3_angle", "vulkan", "unavailable"]
	for actual: String in drivers:
		for requested: Variant in requests:
			var native: Dictionary = Policy.select(false, requested, actual)
			expect(native.actual_driver == actual and native.effective_driver == actual,
				"desktop driver must remain exact for every Web request")
			expect(native.selected_contract == "native" and not native.experimental,
				"a persisted Web request cannot change desktop presentation")
			var web: Dictionary = Policy.select(true, requested, actual)
			expect(web.actual_driver == actual, "presentation choice must preserve actual observed driver")
			if requested is String and requested == Policy.DESKTOP_ANGLE:
				expect(web.experimental and web.effective_driver == Policy.ANGLE_DRIVER,
					"exact explicit experiment selects existing contract")
				expect(web.certificate_policy == "measured" and web.request_accepted,
					"experiment requests only existing measured certificate policy")
			else:
				expect(not web.experimental and web.effective_driver == actual and web.selected_contract == Policy.REFERENCE,
					"reference and malformed requests cannot infer a backend or enable the experiment")
				expect(web.request_accepted == (requested is String and requested == Policy.REFERENCE),
					"malformed requests remain visible as unaccepted")
	ProjectSettings.set_setting(Policy.SETTING, Policy.DESKTOP_ANGLE)
	var captured: Dictionary = Policy.capture()
	expect(captured.is_read_only(), "captured session route is read-only")
	expect(captured.selected_contract == "native" and captured.effective_driver == RenderingServer.get_current_rendering_driver_name(),
		"actual native capture ignores Web presentation setting")
	expect(not captured.has("actual_graphics"), "native capture does not fabricate a WebGL report")
	print("WEB_PRESENTATION_ROUTE_REVIEW ", JSON.stringify({"checks":checks,"failures":failures,
		"scope":"policy and native-isolation controls only; no browser execution or rendered-pixel qualification"}))
	quit(0 if failures.is_empty() else 1)
