class_name CyberDepthLayerSurface
extends SubViewport

const Appearance = preload("res://scripts/material_appearance_lut.gd")
const DomainCertificate = preload("res://scripts/palette_material_domain_certificate.gd")
const NATIVE_SIZE: Vector2i = Vector2i(1024, 1024)
const MATERIAL_SURFACE_SIZE: Vector2i = Vector2i(640, 360)
const MAX_PATCHES: int = 4096
const MAX_PAYLOAD_BYTES: int = NATIVE_SIZE.x * NATIVE_SIZE.y * 2
const META_STRIDE: int = 6

var layer_id: String = ""
var reset_generation: int = -1
var layer_tick: int = 0
var last_serial: int = -1
var accepted_packets: int = 0
var rejected_packets: int = 0
var upload_count: int = 0
var uploaded_bytes: int = 0
var copied_patch_bytes: int = 0
var last_rejection: String = ""
var static_bake: bool = false
var material_surface_size: Vector2i = MATERIAL_SURFACE_SIZE
# Standalone depth tools retain their historical 1024-square backing. The
# Workbench adapter explicitly supplies its admitted native plane dimensions.
var native_size: Vector2i = NATIVE_SIZE
var render_enabled: bool = true
var bake_requests: int = 0
var _configured: bool = false
var _palette_driver_contract: String = ""
var _prepared_palette: Shader
var _prepared_palette_identity: Dictionary = {}
var _web_domain_requested: bool = false
var _web_domain_proof: RefCounted
# Web Workbench's frozen, tightly packed full-plane transport only. Desktop
# and generic patch publication retain the original implementation.
var _web_exact_packets: int = 0
var _web_exact_uploads_avoided: int = 0
var _web_exact_bytes_avoided: int = 0
var _web_exact_last_cpu_us: int = 0
var _web_exact_total_cpu_us: int = 0

var cell_image: Image
var cell_texture: ImageTexture
var _material_rect: TextureRect
var _material: ShaderMaterial

func configure(id: String, frozen: bool = false, authored_size: Vector2i = MATERIAL_SURFACE_SIZE,
		backing_size: Vector2i = NATIVE_SIZE, palette_driver: String = "", web_domain: bool = false) -> bool:
	if backing_size.x < 8 or backing_size.y < 8 or backing_size.x > 2048 or backing_size.y > 2048:
		return _reject("Material backing dimensions must be within 8..2048 cells on each axis")
	if (authored_size.x < 8 or authored_size.y < 8
			or authored_size.x > backing_size.x or authored_size.y > backing_size.y):
		return _reject("Material surface dimensions must be within the admitted backing")
	if _configured:
		return id == layer_id and frozen == static_bake and authored_size == material_surface_size \
			and backing_size == native_size and palette_driver == _palette_driver_contract \
			and web_domain == _web_domain_requested
	_configured = true
	_palette_driver_contract = palette_driver
	_web_domain_requested = web_domain
	layer_id = id
	static_bake = frozen
	material_surface_size = authored_size
	native_size = backing_size
	# Each material plane needs its own canvas; inherited World2D would draw
	# every sibling plane into all four viewport textures.
	world_2d = World2D.new()
	size = material_surface_size
	transparent_bg = true
	render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	render_enabled = not static_bake
	render_target_update_mode = SubViewport.UPDATE_ALWAYS if render_enabled else SubViewport.UPDATE_ONCE
	cell_image = Image.create(native_size.x, native_size.y, false, Image.FORMAT_RG8)
	cell_image.fill(Color(0.0, 0.0, 0.0, 1.0))
	# RenderingServer may retain this Image in its separate-owner queue.
	# Later packets mutate cell_image, so creation needs its own snapshot too.
	if web_domain and frozen and CyberPaletteShader.uses_bounded_crossfade(palette_driver):
		_web_domain_proof = DomainCertificate.new()
		cell_texture = _web_domain_proof.create_texture(cell_image)
		if cell_texture == null:
			_web_domain_proof.retire()
			_web_domain_proof = null
	if cell_texture == null:
		cell_texture = ImageTexture.create_from_image(cell_image.duplicate())

	_material_rect = TextureRect.new()
	_material_rect.name = "MaterialSurface"
	_material_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_material_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_material_rect.position = Vector2.ZERO
	_material_rect.size = Vector2(material_surface_size)
	_material_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material_rect.texture = cell_texture
	_material_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_material_rect)

	_material = ShaderMaterial.new()
	# Default callers retain the exact existing renderer/resource selection.
	# Workbench Web may explicitly pass its already frozen all-family contract.
	if palette_driver.is_empty():
		_material.shader = CyberPaletteShader.for_current_renderer(load("res://shaders/material_palette.gdshader"))
	else:
		_material.shader = CyberPaletteShader.palette_for_driver(load("res://shaders/material_palette.gdshader"), palette_driver)
	_prepared_palette = _material.shader
	if not palette_driver.is_empty():
		_prepared_palette_identity = {"requested_driver":palette_driver,
			"effective_driver":palette_driver,
			"actual_driver":RenderingServer.get_current_rendering_driver_name(),
			"palette":CyberPaletteShader.provenance(_prepared_palette),
			"scope":"Palette bytes measured once at preparation; bound_now checks retained material and shader objects without per-frame hashing."}
	_material_rect.material = _material
	_material.set_shader_parameter("world_size_px", Vector2(native_size))
	_material.set_shader_parameter("view_size_px", Vector2(material_surface_size))
	_material.set_shader_parameter("view_rect_uv", Vector4(0.0, 0.0, 1.0, 1.0))
	_material.set_shader_parameter("camera_origin_px", Vector2.ZERO)
	_material.set_shader_parameter("player_origin_px", Vector2(-4096, -4096))
	_material.set_shader_parameter("player_size_px", Vector2.ZERO)
	_material.set_shader_parameter("rigid_body_data_0", Vector4(-4096, -4096, 0, 0))
	_material.set_shader_parameter("rigid_body_data_1", Vector4(-4096, -4096, 0, 0))
	_material.set_shader_parameter("rigid_body_data_2", Vector4(-4096, -4096, 0, 0))
	_material.set_shader_parameter("current_world_texture", cell_texture)
	_material.set_shader_parameter("previous_world_texture", cell_texture)
	_material.set_shader_parameter("condition_projection_enabled", 0.0)
	_material.set_shader_parameter("snapshot_blend", 1.0)
	_material.set_shader_parameter("material_lut", _transparent_empty_lut())
	_material.set_shader_parameter("material_program_lut", Appearance.create_program_texture())
	_material.set_shader_parameter("material_lut_size", Vector2(Appearance.ATLAS_WIDTH, Appearance.ATLAS_HEIGHT))
	return true

func set_source_texture(texture: Texture2D) -> void:
	if _web_domain_proof != null and texture != cell_texture:
		_web_domain_proof.refuse("foreign_decorative_sampler")
	_material_rect.texture = texture
	_material.set_shader_parameter("current_world_texture", texture)
	_material.set_shader_parameter("previous_world_texture", texture)

func freeze_material_time(value: float) -> bool:
	if _material == null or not is_finite(value) or value < 0.0:
		return _reject("A frozen material presentation time must be finite and nonnegative")
	_material.set_shader_parameter("presentation_time_override", value)
	return true

func apply_packet(packet: Dictionary, exact_static_full: bool = false) -> bool:
	var error: String = _validate_packet(packet)
	if not error.is_empty():
		return _reject(error)
	var rectangles: PackedInt32Array = packet["rectangles"]
	var cells: PackedByteArray = packet["cells"]
	# The generic validator has already checked bounds, serial/generation and
	# full-refresh coverage. Only a complete, tightly packed frozen plane can
	# take this path; partial or padded publications retain the old transaction.
	if exact_static_full and static_bake and bool(packet.get("full_refresh", false)) \
			and rectangles.size() == META_STRIDE and rectangles[4] == 0 \
			and rectangles[5] == native_size.x * 2 and cells.size() == native_size.x * native_size.y * 2:
		return _apply_exact_static_full_packet(packet, cells)
	var images: Array[Image] = []
	var locations: Array[Vector2i] = []
	var compacted_bytes: int = 0
	for offset: int in range(0, rectangles.size(), META_STRIDE):
		var width: int = rectangles[offset + 2]
		var height: int = rectangles[offset + 3]
		var data_offset: int = rectangles[offset + 4]
		var stride: int = rectangles[offset + 5]
		var row_bytes: int = width * 2
		var compact := PackedByteArray()
		if stride == row_bytes:
			compact = cells.slice(data_offset, data_offset + row_bytes * height)
		else:
			compact.resize(row_bytes * height)
			for row: int in range(height):
				for byte_index: int in range(row_bytes):
					compact[row * row_bytes + byte_index] = cells[data_offset + row * stride + byte_index]
		var patch: Image = Image.create_from_data(width, height, false, Image.FORMAT_RG8, compact)
		if patch == null or patch.is_empty():
			return _reject("Image construction rejected an otherwise bounded patch")
		images.append(patch)
		locations.append(Vector2i(rectangles[offset], rectangles[offset + 1]))
		compacted_bytes += compact.size()
	for index: int in range(images.size()):
		cell_image.blit_rect(
			images[index],
			Rect2i(Vector2i.ZERO, images[index].get_size()),
			locations[index]
		)
	if not images.is_empty():
		# The mutable CPU atlas is reused by the next packet. Preserve the
		# exact bytes of this accepted upload until the rendering owner consumes it.
		_publish_owned_image(cell_image)
		set_source_texture(cell_texture)
		if not render_enabled: render_target_update_mode = SubViewport.UPDATE_ONCE
		upload_count += 1
		# ImageTexture.update uploads the complete backing image.
		uploaded_bytes += native_size.x * native_size.y * 2
		copied_patch_bytes += compacted_bytes
	if static_bake and not images.is_empty():
		bake_requests += 1
	_accept_packet_identity(packet)
	_refresh_owned_domain()
	return true

func _apply_exact_static_full_packet(packet: Dictionary, cells: PackedByteArray) -> bool:
	var started: int = Time.get_ticks_usec()
	# Exact full-byte comparison, including the condition channel. No hash,
	# material-ID-only test, resolution reduction or approximate dirty mask.
	var changed: bool = cell_image.get_data() != cells \
		or (_web_domain_proof != null and _web_domain_proof.pair_domain(cell_texture, cell_texture).is_empty())
	var first: bool = accepted_packets == 0
	if changed:
		# A complete publication needs neither a compacted subimage nor a blit
		# into the old atlas. Keep the existing immutable upload snapshot rule.
		var fresh: Image = Image.create_from_data(native_size.x, native_size.y, false, Image.FORMAT_RG8, cells)
		if fresh == null or fresh.is_empty():
			return _reject("Image construction rejected an otherwise bounded full plane")
		_publish_owned_image(fresh)
		cell_image = fresh
		upload_count += 1
		uploaded_bytes += cells.size()
		copied_patch_bytes += cells.size()
	else:
		_web_exact_uploads_avoided += 1
		_web_exact_bytes_avoided += cells.size()
	# The Workbench normally retains the same private source texture. Preserve
	# correctness even if a caller has explicitly rebound the surface.
	var rebound: bool = _material_rect.texture != cell_texture \
		or _material.get_shader_parameter("current_world_texture") != cell_texture \
		or _material.get_shader_parameter("previous_world_texture") != cell_texture
	if changed or rebound:
		set_source_texture(cell_texture)
	# The first accepted packet must still bake, even if it matches the
	# initial zero atlas. Never pretend an unrendered viewport is ready.
	if first or changed or rebound:
		render_target_update_mode = SubViewport.UPDATE_ONCE
		bake_requests += 1
	_accept_packet_identity(packet)
	_refresh_owned_domain()
	_web_exact_packets += 1
	_web_exact_last_cpu_us = Time.get_ticks_usec() - started
	_web_exact_total_cpu_us += _web_exact_last_cpu_us
	return true

func _publish_owned_image(value: Image) -> void:
	if _web_domain_proof != null:
		if _web_domain_proof.publish(cell_texture, value): return
		_web_domain_proof.retire()
		_web_domain_proof = null
	cell_texture.update(value.duplicate())


func _refresh_owned_domain() -> void:
	if _web_domain_proof == null: return
	# The presenter already checked the native owner, generation, revision,
	# extent and serial. This certificate sees only THIS surface's own complete
	# immutable texture upload; no other layer or Main supplies its mask.
	_web_domain_proof.bind(_material, _material_rect, cell_texture, cell_texture,
		_palette_driver_contract, "all")
	if _prepared_palette != _material.shader:
		_prepared_palette = _material.shader
		_prepared_palette_identity["palette"] = CyberPaletteShader.provenance(_prepared_palette)


func _accept_packet_identity(packet: Dictionary) -> void:
	var incoming_generation: int = int(packet["reset_generation"])
	if incoming_generation != reset_generation:
		last_serial = -1
	reset_generation = incoming_generation
	layer_tick = int(packet["layer_tick"])
	last_serial = maxi(last_serial, int(packet.get("serial", 0)))
	accepted_packets += 1
	last_rejection = ""

func web_static_transport_observation() -> Dictionary:
	return {"exact_full_packets":_web_exact_packets,
		"exact_uploads_avoided":_web_exact_uploads_avoided,
		"exact_bytes_avoided":_web_exact_bytes_avoided,
		"last_full_packet_cpu_us":_web_exact_last_cpu_us,
		"total_full_packet_cpu_us":_web_exact_total_cpu_us,
		"full_uploads":upload_count,"full_uploaded_bytes":uploaded_bytes,
		"bake_requests":bake_requests,"viewport_update_mode":render_target_update_mode}

func set_render_enabled(enabled: bool) -> void:
	render_enabled = enabled and not static_bake
	# Pausing before the first draw must still bake the latest admitted packet.
	render_target_update_mode = SubViewport.UPDATE_ALWAYS if render_enabled else SubViewport.UPDATE_ONCE

func palette_contract_observation() -> Dictionary:
	var result: Dictionary = _prepared_palette_identity.duplicate(true)
	if _web_domain_requested:
		result["domain_certificate"] = _web_domain_proof.status() if _web_domain_proof != null else {}
		result["publication"] = {"layer_id":layer_id, "generation":reset_generation, "serial":last_serial}
	result["bound_now"] = _material != null and _material_rect != null \
		and _material_rect.material == _material and _material.shader == _prepared_palette
	return result


func diagnostics() -> Dictionary:
	return {
		"layer_id": layer_id,
		"reset_generation": reset_generation,
		"layer_tick": layer_tick,
		"accepted_packets": accepted_packets,
		"rejected_packets": rejected_packets,
		"upload_count": upload_count,
		"uploaded_bytes": uploaded_bytes,
		"copied_patch_bytes": copied_patch_bytes,
		"last_rejection": last_rejection,
		"native_texture_size": native_size,
		"material_surface_size": size,
		"static_bake": static_bake,
		"render_enabled": render_enabled,
		"bake_requests": bake_requests,
		"viewport_update_mode": render_target_update_mode,
	}

func _validate_packet(packet: Dictionary) -> String:
	if bool(packet.get("failed", false)):
		return "native packet is failed"
	if str(packet.get("layer_id", "")) != layer_id:
		return "packet layer identity mismatch"
	if not packet.has("reset_generation") or typeof(packet["reset_generation"]) != TYPE_INT:
		return "packet reset generation is missing or non-integer"
	if not packet.has("layer_tick") or typeof(packet["layer_tick"]) != TYPE_INT:
		return "packet layer tick is missing or non-integer"
	if int(packet["reset_generation"]) < 0 or int(packet["layer_tick"]) < 0:
		return "packet generation/tick cannot be negative"
	if int(packet["reset_generation"]) < reset_generation:
		return "packet reset generation moved backwards"
	if int(packet.get("channels", 0)) != 2:
		return "depth surface requires RG8 packets"
	if not packet.has("serial") or typeof(packet["serial"]) != TYPE_INT:
		return "packet serial must be an integer"
	var serial: int = int(packet["serial"])
	if serial < 0:
		return "packet serial cannot be negative"
	if int(packet["reset_generation"]) == reset_generation and serial < last_serial:
		return "packet serial moved backwards"
	if not packet.get("rectangles") is PackedInt32Array or not packet.get("cells") is PackedByteArray:
		return "packet payload types are invalid"
	var rectangles: PackedInt32Array = packet["rectangles"]
	var cells: PackedByteArray = packet["cells"]
	if rectangles.size() % META_STRIDE != 0:
		return "patch metadata stride is malformed"
	if rectangles.size() / META_STRIDE > MAX_PATCHES:
		return "patch count exceeds bounded capacity"
	if cells.size() > native_size.x * native_size.y * 2:
		return "patch payload exceeds RG8 backing capacity"
	if rectangles.is_empty():
		if not cells.is_empty():
			return "payload bytes exist without rectangles"
		return ""
	if cells.is_empty():
		return "patch payload is empty"
	var staged_area: int = 0
	for offset: int in range(0, rectangles.size(), META_STRIDE):
		var x: int = rectangles[offset]
		var y: int = rectangles[offset + 1]
		var width: int = rectangles[offset + 2]
		var height: int = rectangles[offset + 3]
		var data_offset: int = rectangles[offset + 4]
		var stride: int = rectangles[offset + 5]
		if width <= 0 or height <= 0:
			return "patch dimensions must be positive"
		if x < 0 or y < 0 or x + width > native_size.x or y + height > native_size.y:
			return "patch rectangle exceeds native backing"
		if data_offset < 0 or stride < width * 2:
			return "patch payload offset/stride is invalid"
		var required_end: int = data_offset + (height - 1) * stride + width * 2
		if required_end > cells.size():
			return "patch requires payload bytes outside supplied buffer"
		staged_area += width * height
		if staged_area > native_size.x * native_size.y:
			return "cumulative staged patch area exceeds one backing image"
	if bool(packet.get("full_refresh", false)):
		if rectangles.size() != META_STRIDE:
			return "full refresh must contain exactly one rectangle"
		if rectangles[0] != 0 or rectangles[1] != 0 or rectangles[2] != native_size.x or rectangles[3] != native_size.y:
			return "full refresh does not cover the native backing"
	return ""

func _reject(error: String) -> bool:
	rejected_packets += 1
	last_rejection = error
	return false

func _transparent_empty_lut() -> ImageTexture:
	var source: ImageTexture = Appearance.create_texture()
	var image: Image = source.get_image()
	for x: int in range(Appearance.ATLAS_WIDTH):
		var colour: Color = image.get_pixel(x, 0)
		colour.a = 0.0
		image.set_pixel(x, 0, colour)
	return ImageTexture.create_from_image(image)
