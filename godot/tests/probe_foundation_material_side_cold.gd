extends "res://tests/probe_foundation_palette_prepass.gd"
## One material_colour call, outside any loop; previous/current varies by texel.
## Compiler discriminator only, not ordinary Main or full-history acceptance.
const SideReference = preload("res://tests/full_crossfade_reference.gd")

func draw_target(target: Dictionary) -> Dictionary:
	var before: int = Engine.get_frames_drawn()
	var submitted: int = Time.get_ticks_usec()
	target.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	await RenderingServer.frame_post_draw
	RenderingServer.force_sync()
	var returned: int = Time.get_ticks_usec()
	target.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	return {"submitted_usec": submitted, "returned_usec": returned,
		"draw_usec": returned - submitted, "natural_delta": Engine.get_frames_drawn() - before}

func run() -> void:
	var started: int = Time.get_ticks_usec()
	if DisplayServer.get_name() == "headless":
		check(false, "actual renderer required")
		quit(1)
		return
	var generated: Dictionary = SideReference.interleaved_candidate(Palette.code)
	check(generated.error.is_empty(), generated.error)
	if failures != 0:
		quit(1)
		return
	hdr_readback.initialize(root)
	var control: Dictionary = await hdr_readback.self_test()
	print("FOUNDATION_HDR_READBACK_CONTROL ", JSON.stringify(control))
	check(control.ok, "lossless HDR readback control")
	if not control.ok:
		quit(1)
		return
	var side_shader := Shader.new()
	side_shader.code = generated.side
	var side := make_target()
	side.viewport.size = Vector2i(OUTPUT.x * 8, OUTPUT.y)
	side.drawable.size = Vector2(side.viewport.size)
	side.material.shader = side_shader
	side.material.set_shader_parameter("oracle_output_size", Vector2(OUTPUT))
	var decode_shader := Shader.new()
	decode_shader.code = "shader_type canvas_item;\nrender_mode unshaded, blend_disabled;\n" + SideReference.RESOLVE_PREFIX + """
uniform bool inspect_previous = false;
void fragment() {
	ivec2 pixel = ivec2(floor(UV * oracle_output_size));
	COLOR = oracle_colour(oracle_current_side, ivec2(pixel.x * 2 + int(inspect_previous), pixel.y));
}
"""
	var decoded := make_target()
	decoded.material.shader = decode_shader
	decoded.material.set_shader_parameter("oracle_output_size", Vector2(OUTPUT))
	current = ImageTexture.create_from_image(fixture("architecture"))
	previous = ImageTexture.create_from_image(fixture("architecture"))
	decoded.drawable.texture = current
	lut = Appearance.create_texture()
	program_image = Appearance.create_program_image()
	program = ImageTexture.create_from_image(program_image)
	var trail_image := Image.create(WORLD.x, WORLD.y, false, Image.FORMAT_RGH)
	trail_image.fill(Color(0, 0, 0, 1))
	trail = ImageTexture.create_from_image(trail_image)
	var cases: Array[Dictionary] = [
		{"name": "ordinary_architecture", "kind": "architecture"},
		{"name": "current_catalogue", "kind": "catalogue", "water": 2.0},
		{"name": "previous_catalogue", "kind": "catalogue", "water": 2.0, "previous": true},
		{"name": "previous_live_program", "kind": "catalogue", "water": 2.0, "previous": true, "edit": true},
	]
	var hashes: Array[String] = []
	var first_return := -1
	for row: Dictionary in cases:
		current.update(fixture(row.kind))
		previous.update(fixture(row.kind, 1))
		if row.get("edit", false):
			var edited := program_image.duplicate()
			edited.set_pixel(2, 28, Color(0.25, 0.75, 0.2, 1.4))
			program.update(edited)
		row["native_mapping"] = true
		row["camera"] = Vector2(-0.375, 0.625)
		configure(side, row)
		print("FOUNDATION_FULL_SIDE_COLD_SUBMIT ", JSON.stringify({
			"name": row.name, "probe_elapsed_usec": Time.get_ticks_usec() - started}))
		var side_draw: Dictionary = await draw_target(side)
		if first_return < 0: first_return = side_draw.returned_usec - started
		decoded.material.set_shader_parameter("oracle_current_side", side.viewport.get_texture())
		decoded.material.set_shader_parameter("inspect_previous", row.get("previous", false))
		var decode_draw: Dictionary = await draw_target(decoded)
		var frame: Image = await hdr_readback.read(decoded.viewport.get_texture(), OUTPUT)
		check(frame != null and not frame.is_empty(), "decoded side framebuffer")
		check(side_draw.natural_delta > 0 and decode_draw.natural_delta > 0, "natural side/resolve draws")
		var finite := frame != null
		if frame != null:
			for y: int in range(0, OUTPUT.y, 31):
				for x: int in range(0, OUTPUT.x, 37):
					var value: Color = frame.get_pixel(x, y)
					finite = finite and absf(value.r) <= 1024.0 and absf(value.g) <= 1024.0 \
						and absf(value.b) <= 1024.0 and absf(value.a) <= 1024.0
		check(finite, "decoded material values must be finite; rejects texture/error fallbacks")
		var hash := digest(frame) if frame != null else ""
		hashes.append(hash)
		print("FOUNDATION_FULL_SIDE_COLD_ROW ", JSON.stringify({
			"name": row.name, "side": side_draw, "decode": decode_draw,
			"finite": finite, "frame_sha256": hash}))
	check(first_return >= 0 and first_return <= 90000000, "side first return within90seconds")
	check(hashes.size() == 4 and hashes[0] != hashes[1] and hashes[1] != hashes[2]
		and hashes[2] != hashes[3], "current/previous/live-program changes must be visible")
	print("FOUNDATION_FULL_SIDE_COLD ", JSON.stringify({
		"failures": failures, "rows": hashes.size(), "first_return_usec": first_return,
		"source_sha256": Palette.code.sha256_text(), "side_shader_sha256": side_shader.code.sha256_text(),
		"decode_shader_sha256": decode_shader.code.sha256_text(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"renderer": RenderingServer.get_video_adapter_name(),
		"readback": "lossless_rgba16f_via_packed_rgba8",
		"scope": "One-call interleaved side compiler discriminator; no Main or full-history acceptance"}))
	quit(0 if failures == 0 else 1)
