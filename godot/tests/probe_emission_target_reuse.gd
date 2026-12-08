extends SceneTree
## Additive correctness only: exact returned HDR pixels and lifetime refusal.
## This is not an original Mature workload, frame benchmark or physical gate.
const Reuse = preload("res://scripts/emission_presentation_reuse.gd")
const Certificate = preload("res://scripts/palette_material_domain_certificate.gd")
const Appearance = preload("res://scripts/material_appearance_lut.gd")
const Emission = preload("res://shaders/material_emission.gdshader")
const HdrReadback = preload("res://tests/hdr_framebuffer_readback.gd")
const WORLD := Vector2i(64, 32)
const OUTPUT := Vector2i(32, 16)
const SHADER_SHA := "35935a4e0d3793abc5e04bfa9b93eafb8f1e33a6ed55d178ee502ebf770fd62d"
const ROWS := ["static_nonzero", "second_texture_consumer", "consumer_detached",
	"wrapped_texture_callback", "wrapped_callback_detached", "time_only", "owned_current_publication", "previous_only_127",
	"previous_restored", "live_hdr_owned_program", "projection_zero", "projection_one",
	"camera_and_radius", "program_in_place", "wrong_size_program", "program_recreated", "animated_flair",
	"animated_zero_colour", "animated_127", "static_restored", "foreign_texture_callback",
	"callback_disconnected", "foreign_frame_callback", "frame_callback_disconnected",
	"resized", "resize_restored", "cull_hidden", "cull_restored", "source_layer_hidden",
	"source_layer_restored", "geometry_changed", "geometry_restored", "foreign_shader",
	"shader_restored", "inactive_nonfinite_program", "invalid_curve_program",
	"program_restored", "disabled", "disabled_publication", "reenabled", "certificate_retired", "target_recreated"]
var failures := 0
var checks := 0
var rows := 0
var current_format := Image.FORMAT_RG8
var helper: RefCounted
var certificate: RefCounted
var current: ImageTexture
var previous: ImageTexture
var current_plane: Image
var previous_plane: Image
var program: ImageTexture
var program_plane: Image
var candidate: Dictionary = {}
var reference: Dictionary = {}
var hdr = HdrReadback.new()
var encoding := false
var requested_enabled := true
var actual_consumer: TextureRect
var forced_callback_seen := false
var forced_callback_refused := false
var frame_callback_seen := false
var baseline_hash := ""
var baseline_hdr_hash := ""
var output := ""

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, message: String) -> bool:
	checks += 1
	if not value:
		failures += 1
		push_error("EMISSION_TARGET_REUSE: " + message)
	return value

func digest(bytes: PackedByteArray) -> String:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	return hash.finish().hex_encode()

func plane(kind: String = "static", phase: int = 0) -> Image:
	var image := Image.create(WORLD.x, WORLD.y, false, current_format)
	image.fill(Color(0, 0, 0, 1))
	image.fill_rect(Rect2i(4, 4, 12, 20), Color(166.0 / 255.0, 0.5, 0, 1))
	image.fill_rect(Rect2i(24 + phase * 8, 8, 12, 12), Color(172.0 / 255.0, 0.75, 0, 1))
	if kind == "animated":
		image.fill_rect(Rect2i(1, 1, 8, 8), Color(127.0 / 255.0, 0.4, 0, 1))
	return image

func literal_target() -> Dictionary:
	var viewport := SubViewport.new()
	viewport.size = OUTPUT
	viewport.disable_3d = true
	viewport.transparent_bg = true
	viewport.use_hdr_2d = true
	viewport.world_2d = World2D.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var shader := Shader.new()
	shader.code = Emission.code
	var material := ShaderMaterial.new()
	material.shader = shader
	var drawable := ColorRect.new()
	drawable.size = Vector2(OUTPUT)
	drawable.material = material
	viewport.add_child(drawable)
	return {"viewport":viewport, "source":drawable, "material":material}

func parameter(name: String, value: Variant) -> void:
	candidate.material.set_shader_parameter(name, value)
	reference.material.set_shader_parameter(name, value)

func owned_program(image: Image) -> void:
	program_plane = image
	program = helper.create_program_texture(image)
	check(program != null, "private program factory returned an actual texture")
	parameter("material_program_lut", program)

func fresh_lifetime() -> void:
	requested_enabled = true
	helper = Reuse.new()
	certificate = Certificate.new()
	current_plane = plane()
	previous_plane = plane()
	current = certificate.create_texture(current_plane)
	previous = certificate.create_texture(previous_plane)
	check(current != null and previous != null, "original immutable material factories")
	actual_consumer = TextureRect.new()
	actual_consumer.visible = false
	actual_consumer.texture = current
	root.add_child(actual_consumer)
	candidate = helper.create_target(Emission)
	check(not candidate.is_empty(), "private sole-drawable target factory")
	if candidate.is_empty(): return
	candidate.viewport.size = OUTPUT
	candidate.source.size = Vector2(OUTPUT)
	root.add_child(candidate.viewport)
	reference = literal_target()
	owned_program(Appearance.create_program_image())
	parameter("world_texture", current)
	parameter("world_size_px", Vector2(WORLD))
	parameter("view_size_px", Vector2(WORLD))
	parameter("camera_origin_px", Vector2.ZERO)
	parameter("condition_projection_enabled", 1.0 if current_format == Image.FORMAT_RG8 else 0.0)
	parameter("presentation_time_override", 1.25)
	parameter("ambient_sources_absent", false)
	parameter("ambient_bounds_valid", false)
	# Intentionally leave sample_radius_px unset: the literal default is4.0.
	helper.set_enabled(true)

func retire_lifetime() -> void:
	if helper != null:
		helper.retire()
		var terminal: Dictionary = helper.status().duplicate(true)
		check(bool(terminal.retired) and terminal.reason == "retired" and not bool(terminal.active),
			"retirement is a terminal consumer state")
		helper.refuse("material_domain_revoked")
		helper.set_enabled(true)
		helper._program_changed()
		helper._shader_changed()
		helper._target_changed()
		helper._returned()
		helper.guard(certificate, current, previous, true, true, self, null, actual_consumer)
		check(helper.create_target(Emission).is_empty(), "retired target factory cannot reacquire resources")
		check(helper.create_program_texture(Appearance.create_program_image()) == null,
			"retired program factory cannot reacquire resources")
		helper.retire()
		check(helper.status() == terminal, "late callbacks and repeated retirement preserve terminal state")
		check(not RenderingServer.frame_post_draw.is_connected(Callable(helper, "_returned")),
			"retirement disconnects the actual returned-frame observer")
	if is_instance_valid(actual_consumer):
		actual_consumer.texture = null
		actual_consumer.queue_free()
	actual_consumer = null
	if certificate != null: certificate.retire()
	if not candidate.is_empty() and is_instance_valid(candidate.viewport): candidate.viewport.queue_free()
	if not reference.is_empty() and is_instance_valid(reference.viewport): reference.viewport.queue_free()
	candidate = {}
	reference = {}
	current = null
	previous = null
	await process_frame

func _guard_palette_material_domain() -> void:
	if encoding or helper == null or candidate.is_empty(): return
	helper.guard(certificate, current, previous, requested_enabled, true, self, null, actual_consumer)

func _foreign_texture_changed() -> void:
	if forced_callback_seen: return
	forced_callback_seen = true
	# This actual draw must execute the normal pre-draw guard while the
	# immutable publication is active and the unowned observer is connected.
	RenderingServer.force_draw(false)
	forced_callback_refused = not bool(helper.status().active) \
		and candidate.viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS

func _foreign_frame_draw() -> void:
	if encoding or frame_callback_seen: return
	frame_callback_seen = true
	parameter("camera_origin_px", Vector2(-1.25, 0.375))

func save_frame(name: String, arm: String, stage: String, image: Image) -> Dictionary:
	if image == null or image.is_empty():
		check(false, "actual HDR frame missing: " + name + "/" + arm + "/" + stage)
		return {}
	var raw := image.get_data()
	var finite := true
	var positive := false
	var hdr_value := false
	for offset: int in range(0, raw.size(), 4):
		var scalar := raw.decode_float(offset)
		finite = finite and is_finite(scalar)
		positive = positive or scalar > 0.0
		hdr_value = hdr_value or scalar > 1.0
	check(finite, "all actual retained HDR components finite: " + name)
	var relative := "%d-%s-%s-%s.rgbaf" % [current_format, name, arm, stage]
	var file := FileAccess.open(output.path_join(relative), FileAccess.WRITE)
	check(file != null, "raw HDR receipt opens: " + relative)
	if file != null:
		file.store_buffer(raw)
		file.close()
		check(FileAccess.get_file_as_bytes(output.path_join(relative)) == raw,
			"raw HDR receipt readback: " + relative)
	return {"file":relative, "sha256":digest(raw), "bytes":raw.size(),
		"size":[image.get_width(),image.get_height()], "format":image.get_format(),
		"finite":finite, "positive":positive, "hdr":hdr_value}

func capture_pair(name: String, stage: String) -> Dictionary:
	await RenderingServer.frame_post_draw
	# The helper may have connected after this await. Resume on the next main
	# process boundary, after every observer of the returned frame has run.
	await process_frame
	var mode: int = candidate.viewport.render_target_update_mode
	var reference_mode: int = reference.viewport.render_target_update_mode
	var status: Dictionary = helper.status().duplicate(true)
	encoding = true
	candidate.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	reference.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var reference_image: Image = await hdr.read(reference.viewport.get_texture(), reference.viewport.size)
	var candidate_image: Image = await hdr.read(candidate.viewport.get_texture(), candidate.viewport.size)
	var a := save_frame(name, "literal", stage, reference_image)
	var b := save_frame(name, "reuse", stage, candidate_image)
	var equal: bool = not a.is_empty() and not b.is_empty() and a.sha256 == b.sha256 \
		and a.bytes == b.bytes and a.size == b.size
	check(equal, "exact first/steady returned HDR equality: " + name + "/" + stage)
	candidate.viewport.render_target_update_mode = mode
	reference.viewport.render_target_update_mode = reference_mode
	encoding = false
	return {"literal":a, "reuse":b, "exact":equal, "candidate_status":status, "candidate_mode":mode}

func row(name: String, expect_reuse: bool, visible_changed: bool = false, require_hdr: bool = false) -> void:
	check(name in ROWS, "fixed additive row inventory: " + name)
	var first := await capture_pair(name, "first")
	var before: int = int(helper.status().guarded_reuses)
	var steady := await capture_pair(name, "steady")
	var status: Dictionary = helper.status()
	var actual_reuse: bool = int(status.guarded_reuses) > before
	check(actual_reuse == expect_reuse, "actual returned reuse/refusal: " + name + " " + str(status))
	if expect_reuse:
		check(bool(status.active) and candidate.viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED,
			"only returned immutable target freezes: " + name)
	else:
		check(not bool(status.active) and candidate.viewport.render_target_update_mode == (
			SubViewport.UPDATE_ALWAYS if requested_enabled else SubViewport.UPDATE_DISABLED),
			"literal scheduling or explicit disabled control restored before draw: " + name)
	if visible_changed and not baseline_hash.is_empty():
		check(first.literal.sha256 != baseline_hash, "visible fixture adversary: " + name)
	if require_hdr:
		check(first.literal.hdr and steady.literal.hdr, "actual nonclamped HDR adversary: " + name)
	if name == "static_nonzero":
		baseline_hash = first.literal.sha256
		check(first.literal.positive, "Mature-family172 actually emits nonzero light")
	if name == "live_hdr_owned_program": baseline_hdr_hash = first.literal.sha256
	if name == "time_only":
		check(first.literal.sha256 == baseline_hash, "only static-domain TIME change is immaterial")
	if name == "foreign_texture_callback":
		check(forced_callback_seen and forced_callback_refused, "nested actual draw saw foreign-publication refusal")
	if name == "foreign_frame_callback": check(frame_callback_seen, "actual unknown pre-draw mutator ran")
	rows += 1
	print("EMISSION_TARGET_REUSE_ROW ", JSON.stringify({"name":name, "image_format":current_format,
		"expected_reuse":expect_reuse, "observed_returned_reuse":actual_reuse, "enabled":requested_enabled,
		"foreign_texture_callback_seen":forced_callback_seen, "foreign_texture_callback_refused":forced_callback_refused,
		"foreign_frame_callback_seen":frame_callback_seen,
		"first":first, "steady":steady, "publication_count":certificate.publication_count,
		"current_plane_sha256":digest(current_plane.get_data()),
		"previous_plane_sha256":digest(previous_plane.get_data()),
		"program_plane_sha256":digest(program_plane.get_data()),
		"current_rid":current.get_rid().get_id(), "previous_rid":previous.get_rid().get_id(),
		"target_rid":candidate.viewport.get_texture().get_rid().get_id(),
		"shader_sha256":Emission.code.sha256_text(), "status":status}))

func exercise() -> void:
	fresh_lifetime()
	if candidate.is_empty(): return
	baseline_hash = ""
	await row("static_nonzero", true)
	var second_consumer := TextureRect.new()
	second_consumer.texture = current
	second_consumer.visible = false
	root.add_child(second_consumer)
	await row("second_texture_consumer", false)
	second_consumer.texture = null
	second_consumer.queue_free()
	await row("consumer_detached", true)
	var native_callback := Callable()
	for connection: Dictionary in current.changed.get_connections():
		var callback: Callable = connection.get("callable", Callable())
		if callback.is_custom() and callback.get_object() == actual_consumer \
				and callback.get_method() == &"TextureRect::_texture_changed": native_callback = callback
	check(native_callback.is_valid(), "actual current TextureRect listener exists")
	var wrapped_callback := native_callback.unbind(1)
	# Signal uniqueness uses the unwrapped base comparator. Replace the actual
	# native observer instead of attempting a second equal-base connection.
	current.changed.disconnect(native_callback)
	check(current.changed.connect(wrapped_callback) == OK, "actual wrapped native listener installed")
	var wrapped_observed := false
	for connection: Dictionary in current.changed.get_connections():
		var callback: Callable = connection.get("callable", Callable())
		if callback.get_object() == actual_consumer \
				and callback.get_method() == &"TextureRect::_texture_changed" \
				and callback.get_unbound_arguments_count() == 1:
			wrapped_observed = true
	check(wrapped_observed, "actual signal stores the unbound native wrapper")
	await row("wrapped_texture_callback", false)
	current.changed.disconnect(wrapped_callback)
	check(current.changed.connect(native_callback) == OK, "original native listener restored")
	await row("wrapped_callback_detached", true)
	parameter("presentation_time_override", 18.375)
	await row("time_only", true)
	current_plane = plane("static", 1)
	check(certificate.publish(current, current_plane), "owned changed material publication")
	await row("owned_current_publication", true, true)
	previous_plane = plane("animated")
	check(certificate.publish(previous, previous_plane), "previous-only animated publication")
	await row("previous_only_127", false)
	previous_plane = plane()
	check(certificate.publish(previous, previous_plane), "previous history restored through actual publisher")
	await row("previous_restored", true)
	var edited: Image = Appearance.create_program_image()
	edited.set_pixel(1, 172, Color(0, 1, 1, 1))
	edited.set_pixel(2, 172, Color(1, 1, 0.25, 1.5))
	edited.set_pixel(3, 172, Color(3.5, 2.0, 4.0, 0))
	owned_program(edited)
	await row("live_hdr_owned_program", true, true, current_format == Image.FORMAT_RG8)
	parameter("condition_projection_enabled", 0.0)
	await row("projection_zero", true)
	parameter("condition_projection_enabled", 1.0 if current_format == Image.FORMAT_RG8 else 0.0)
	await row("projection_one", true)
	parameter("camera_origin_px", Vector2(-1.25, 0.375))
	parameter("sample_radius_px", 3.0)
	await row("camera_and_radius", true, true)
	edited = edited.duplicate()
	edited.set_pixel(3, 172, Color(2.5, 1.0, 3.0, 0))
	program_plane = edited
	program.update(edited)
	await row("program_in_place", false, true)
	var wide := Image.create(8,512,false,Image.FORMAT_RGBAH)
	for y: int in range(512):
		for x: int in range(8): wide.set_pixel(x,y,edited.get_pixel(x / 2,y / 2))
	program_plane = wide
	program.set_image(wide)
	await row("wrong_size_program", false)
	owned_program(edited)
	await row("program_recreated", true)
	edited = edited.duplicate()
	edited.set_pixel(3, 172, Color(2.5, 1.0, 3.0, 27))
	owned_program(edited)
	await row("animated_flair", false)
	edited = edited.duplicate()
	edited.set_pixel(3, 172, Color(0, 0, 0, 27))
	owned_program(edited)
	await row("animated_zero_colour", false)
	owned_program(Appearance.create_program_image())
	current_plane = plane("animated")
	check(certificate.publish(current, current_plane), "actual phosphor material publication")
	await row("animated_127", false)
	current_plane = plane()
	check(certificate.publish(current, current_plane), "static material restored")
	parameter("camera_origin_px", Vector2.ZERO)
	parameter("sample_radius_px", null)
	await row("static_restored", true)
	forced_callback_seen = false
	forced_callback_refused = false
	current.changed.connect(_foreign_texture_changed)
	current_plane = plane("static", 1)
	check(certificate.publish(current, current_plane), "real update under foreign synchronous texture observer")
	await row("foreign_texture_callback", false)
	current.changed.disconnect(_foreign_texture_changed)
	await row("callback_disconnected", true)
	frame_callback_seen = false
	RenderingServer.frame_pre_draw.connect(_foreign_frame_draw)
	await row("foreign_frame_callback", false)
	RenderingServer.frame_pre_draw.disconnect(_foreign_frame_draw)
	await row("frame_callback_disconnected", true)
	reference.viewport.size = Vector2i(36, 18)
	reference.source.size = Vector2(36, 18)
	candidate.viewport.size = Vector2i(36, 18)
	candidate.source.size = Vector2(36, 18)
	await row("resized", true)
	reference.viewport.size = OUTPUT
	reference.source.size = Vector2(OUTPUT)
	candidate.viewport.size = OUTPUT
	candidate.source.size = Vector2(OUTPUT)
	await row("resize_restored", true)
	candidate.viewport.canvas_cull_mask = 0
	reference.viewport.canvas_cull_mask = 0
	await row("cull_hidden", true)
	candidate.viewport.canvas_cull_mask = 0xfffff
	reference.viewport.canvas_cull_mask = 0xfffff
	await row("cull_restored", true)
	candidate.source.visibility_layer = 0
	reference.source.visibility_layer = 0
	await row("source_layer_hidden", true)
	candidate.source.visibility_layer = 1
	reference.source.visibility_layer = 1
	await row("source_layer_restored", true)
	candidate.source.scale = Vector2(0.75, 1)
	reference.source.scale = Vector2(0.75, 1)
	await row("geometry_changed", false)
	candidate.source.scale = Vector2.ONE
	reference.source.scale = Vector2.ONE
	await row("geometry_restored", true)
	var foreign := Shader.new()
	foreign.code = Emission.code
	candidate.material.shader = foreign
	await row("foreign_shader", false)
	candidate.material.shader = Emission
	await row("shader_restored", true)
	edited = Appearance.create_program_image()
	edited.set_pixel(0, 200, Color(INF, 0, 0, 0))
	owned_program(edited)
	await row("inactive_nonfinite_program", false)
	edited = Appearance.create_program_image()
	edited.set_pixel(1, 200, Color(0.5, 0.5, 1, 1))
	owned_program(edited)
	await row("invalid_curve_program", false)
	owned_program(Appearance.create_program_image())
	await row("program_restored", true)
	requested_enabled = false
	helper.set_enabled(false)
	reference.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	await row("disabled", false)
	current_plane = plane("static",1)
	check(certificate.publish(current,current_plane), "ordinary material publication while effect disabled")
	await row("disabled_publication", false)
	requested_enabled = true
	helper.set_enabled(true)
	reference.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	await row("reenabled", true)
	certificate.retire()
	await row("certificate_retired", false)
	await retire_lifetime()
	fresh_lifetime()
	await row("target_recreated", true)
	await retire_lifetime()

func run() -> void:
	output = OS.get_environment("CYBERSAND_EMISSION_REUSE_OUTPUT")
	if not check(DisplayServer.get_name() != "headless" and not output.is_empty(),
			"actual graphical runtime and raw-output directory required"):
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(output)
	check(Emission.code.sha256_text() == SHADER_SHA, "literal original emission shader is fixed")
	check(ClassDB.class_exists("CyberNativeCellWorld"), "actual native classifier loaded")
	check(OS.get_thread_caller_id() == OS.get_main_thread_id() and RenderingServer.is_on_render_thread(),
		"actual pinned synchronous rendering route")
	hdr.initialize(root)
	var readback: Dictionary = await hdr.self_test()
	print("EMISSION_TARGET_REUSE_HDR_CONTROL ", JSON.stringify(readback))
	if not check(readback.get("ok", false), "original exact HDR transport self-test"):
		quit(1)
		return
	RenderingServer.frame_pre_draw.connect(_guard_palette_material_domain)
	for format: int in [Image.FORMAT_R8, Image.FORMAT_RG8]:
		current_format = format
		await exercise()
	RenderingServer.frame_pre_draw.disconnect(_guard_palette_material_domain)
	check(rows == ROWS.size() * 2, "complete fixed two-history-channel row population")
	print("EMISSION_TARGET_REUSE ", JSON.stringify({"schema":"cybersand.emission-target-reuse.correctness.v1",
		"checks":checks, "failures":failures, "rows":rows, "row_names":ROWS,
		"shader_sha256":Emission.code.sha256_text(), "helper_sha256":FileAccess.get_sha256("res://scripts/emission_presentation_reuse.gd"),
		"fixture_sha256":FileAccess.get_sha256("res://tests/probe_emission_target_reuse.gd"),
		"readback_helper_sha256":FileAccess.get_sha256("res://tests/hdr_framebuffer_readback.gd"),
		"engine":Engine.get_version_info(), "driver":RenderingServer.get_current_rendering_driver_name(),
		"renderer":RenderingServer.get_video_adapter_name(), "synchronous_renderer":RenderingServer.is_on_render_thread(),
		"natural_shutdown":true, "original_mature_qualification":false, "performance_qualification":false,
		"scope":"fixed live-input/refusal adversaries and exact first/steady nonzero HDR target pixels"}))
	quit(0 if failures == 0 else 1)
