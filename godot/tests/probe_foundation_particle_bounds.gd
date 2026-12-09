extends "res://tests/probe_foundation_palette_prepass.gd"
## Actual native classification, current-publication lifecycle and live pixels.
const Bounds = preload("res://scripts/presentation_particle_bounds.gd")

func particle_fixture(kind: String, condition: int = 0) -> Image:
	var plane := Image.create(WORLD.x, WORLD.y, false, Image.FORMAT_RG8)
	plane.fill(Color(0, 0, 0, 1))
	if kind == "architecture": return fixture("architecture")
	if kind == "botanical":
		plane.fill_rect(Rect2i(0, 80, WORLD.x, 16), Color(56.0 / 255.0, 0, 0, 1))
		for x: int in range(4, WORLD.x - 4, 5):
			plane.fill_rect(Rect2i(x, 15 + x % 17, 3, 62 - x % 17),
				Color(float(167 + x % 31) / 255.0, float(condition) / 255.0, 0, 1))
	elif kind == "sources" or kind == "threshold":
		var ids: Array[int] = [6, 8, 34, 36, 11, 18, 97, 12, 32, 68, 69, 17, 7, 16, 27, 46, 47, 81, 96]
		if kind == "threshold": ids.assign([7, 16, 27, 46, 47, 81, 17])
		for index: int in range(ids.size()):
			plane.fill_rect(Rect2i(20 + (index % 10) * 12, 32 + (index / 10) * 28, 3, 3),
				Color(float(ids[index]) / 255.0, float(condition) / 255.0, 0, 1))
	return plane

func run() -> void:
	if DisplayServer.get_name() == "headless" or not ClassDB.class_has_method("CyberNativeCellWorld", "presentation_particle_bounds"):
		check(false, "graphical renderer and source-built native classifier required")
		quit(1)
		return
	hdr_readback.initialize(root)
	var readback_control: Dictionary = await hdr_readback.self_test()
	print("FOUNDATION_HDR_READBACK_CONTROL ", JSON.stringify(readback_control))
	check(readback_control.ok, "lossless HDR readback round trip")
	if not readback_control.ok:
		quit(1)
		return
	var smoke: bool = "--foundation-particle-smoke" in OS.get_cmdline_user_args()
	current = ImageTexture.create_from_image(particle_fixture("botanical"))
	previous = ImageTexture.create_from_image(fixture("catalogue", 1))
	lut = Appearance.create_texture()
	lut_image = lut.get_image()
	program_image = Appearance.create_program_image()
	program = ImageTexture.create_from_image(program_image)
	var trail_image := Image.create(WORLD.x, WORLD.y, false, Image.FORMAT_RGH)
	for y: int in range(WORLD.y):
		for x: int in range(WORLD.x):
			trail_image.set_pixel(x, y, Color(float((x * 13 + y * 7) % 23) / 31.0,
				float((x * 3 + y * 17) % 29) / 41.0, 0, 1))
	trail = ImageTexture.create_from_image(trail_image)
	var direct := make_target()
	var certified := make_target()
	var reference_cache := Cache.new()
	var certified_cache := Cache.new()
	reference_cache.initialize(direct.viewport)
	certified_cache.initialize(certified.viewport)
	var proof := Bounds.new()
	var cases: Array[Dictionary] = [
		{"name": "botanical_no_sources", "kind": "botanical", "condition": 255, "absent": true},
		{"name": "active_sources", "kind": "sources", "condition": 255, "absent": false},
		{"name": "below_fuel_threshold", "kind": "threshold", "condition": 0, "absent": true},
	]
	if not smoke:
		cases.append_array([
			{"name": "architecture_full_effects", "kind": "architecture", "absent": true},
			{"name": "rocket_threshold", "kind": "threshold", "condition": 1, "absent": false},
			{"name": "fuel_below_threshold", "kind": "threshold", "condition": 5, "absent": false},
			{"name": "fuel_threshold", "kind": "threshold", "condition": 6, "absent": false},
			{"name": "live_program_and_history", "kind": "botanical", "condition": 143, "absent": true,
				"edit_lut": true, "blend": 0.375, "time": 3.125, "water": 2.0,
				"camera": Vector2(-0.375, 0.625), "native_mapping": true},
			{"name": "patch_source_added", "kind": "empty", "patch": true, "absent": false},
			{"name": "patch_source_erased", "kind": "empty", "patch": true, "erase": true, "absent": false},
			{"name": "unknown_boundary", "kind": "empty", "unknown": true, "absent": false},
			{"name": "r8_missing_condition", "kind": "threshold", "condition": 255, "r8": true, "absent": true},
			{"name": "unsupported_format_fallback", "kind": "botanical", "invalid": true},
			{"name": "outside_patch_fallback", "kind": "empty", "outside": true},
			{"name": "dynamic_control_disabled", "kind": "sources", "disabled": true},
		])
	for cached: bool in [false, true]:
		for row: Dictionary in cases:
			var plane := particle_fixture(row.kind, int(row.get("condition", 0)))
			if row.get("r8", false): plane.convert(Image.FORMAT_R8)
			proof.requested = not row.get("disabled", false)
			proof.reset(plane)
			if row.get("patch", false):
				var patch := Image.create(1, 1, false, Image.FORMAT_RG8)
				patch.set_pixel(0, 0, Color(6.0 / 255.0, 0, 0, 1))
				proof.patch(patch, Rect2i(7, 5, 1, 1))
				plane.blit_rect(patch, Rect2i(0, 0, 1, 1), Vector2i(7, 5))
				if row.get("erase", false):
					patch.fill(Color(0, 0, 0, 1))
					proof.patch(patch, Rect2i(7, 5, 1, 1))
					plane.blit_rect(patch, Rect2i(0, 0, 1, 1), Vector2i(7, 5))
			if row.get("unknown", false):
				var patch := Image.create(1, 1, false, Image.FORMAT_RG8)
				patch.set_pixel(0, 0, Color(1, 1, 0, 1))
				proof.patch(patch, Rect2i(WORLD.x - 1, WORLD.y - 1, 1, 1))
				plane.blit_rect(patch, Rect2i(0, 0, 1, 1), WORLD - Vector2i.ONE)
			if row.get("invalid", false): proof.reset(Image.create(2, 2, false, Image.FORMAT_RGB8))
			if row.get("outside", false): proof.patch(plane, Rect2i(Vector2i.ONE, WORLD))
			if row.has("absent"):
				check(proof.valid and (not proof.sources.has_area()) == row.absent, "native proof: " + str(row.name))
			else:
				check(not proof.valid, "unknown/disabled input keeps full shader: " + str(row.name))
			current = ImageTexture.create_from_image(plane)
			var edited_program := program_image.duplicate()
			var edited_lut := lut_image.duplicate()
			if row.get("edit_lut", false):
				edited_program.set_pixel(3, 0, Color(2.75, 1.25, 0.5, 11.0))
				for x: int in range(64): edited_lut.set_pixel(x, 173, Color(0.2, 0.7, 0.4, 0.375))
			program.update(edited_program)
			lut.update(edited_lut)
			configure(direct, row)
			configure(certified, row)
			proof.bind(certified.material)
			direct.material.set_shader_parameter("particle_sources_absent", false)
			direct.material.set_shader_parameter("particle_bounds_valid", false)
			reference_cache.update(direct.material, current, Vector2(WORLD), row.get("camera", Vector2.ZERO), Vector2(OUTPUT), cached)
			certified_cache.update(certified.material, current, Vector2(WORLD), row.get("camera", Vector2.ZERO), Vector2(OUTPUT), cached)
			var first: Dictionary = await capture_first_pair(direct, certified, str(row.name) + "-" + str(cached))
			check(first.get("exact", false), "first drawn particle proof: " + str(row.name))
			certified_cache.disable("reference_arm")
			var before: Dictionary = await capture(direct, 1 if smoke else 9)
			reference_cache.disable("certified_arm")
			certified_cache.update(certified.material, current, Vector2(WORLD), row.get("camera", Vector2.ZERO), Vector2(OUTPUT), cached)
			var after: Dictionary = await capture(certified, 1 if smoke else 9)
			var metrics := difference(before.image, after.image)
			metrics.merge({"name": row.name, "cached": cached, "native_valid": proof.valid,
				"source_bounds": str(proof.sources), "first_draw_after_change": first,
				"reference_draw_sync_usec": before.draw_sync_usec,
				"certified_draw_sync_usec": after.draw_sync_usec}, true)
			check(metrics.get("exact", false), "steady particle proof: " + str(row.name))
			print("FOUNDATION_PARTICLE_BOUNDS_ROW ", JSON.stringify(metrics))
			rows += 1
			reference_cache.disable("row_completed")
			certified_cache.disable("row_completed")
	print("FOUNDATION_PARTICLE_BOUNDS ", JSON.stringify({"failures": failures, "rows": rows,
		"smoke_only": smoke, "renderer": RenderingServer.get_video_adapter_name(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"shader_sha256": Palette.code.sha256_text(),
		"readback": "lossless_rgba16f_via_packed_rgba8",
		"scope": "Actual native classification, first/steady shader frames and detached-byte patch lifecycle"}))
	quit(0 if failures == 0 else 1)
