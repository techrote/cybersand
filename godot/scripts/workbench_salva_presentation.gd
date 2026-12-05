extends Control

# Presentation only. Detached positions belong to the ordinary Workbench
# mechanical owner; this node has no World2D, timer or particle scene objects.
const MAX_PRESENTED := 8192
var host: Control
var inspect_particles := false
var last_render_usec := 0
var upload_count := 0
var presented_count := 0
var _mesh := MultiMesh.new()
var _instances := MultiMeshInstance2D.new()
var _surface_texture: ImageTexture
var _inspection_texture: ImageTexture
var _frontier: Array = []
# Salva core (2026-12-05): one interpolated pixel surface. Particles add soft
# kernels into a world-pixel field (one texel per cell); a threshold shader
# draws every texel above half density as Water, with a lighter band along
# the top free surface. Big particles then read as one body of pixel
# Water, not discs. Inspection keeps the original per-particle discs.
const FIELD_SHADER := """shader_type canvas_item;
uniform vec4 water : source_color = vec4(0.212, 0.498, 0.757, 1.0);
uniform vec4 crest : source_color = vec4(0.42, 0.68, 0.92, 1.0);
uniform float threshold = 0.5;
uniform float band_cells = 2.0;
// Native material image (R = material id) and a 256-entry solid mask: the
// liquid is never drawn over hard terrain or packed powder.
uniform sampler2D world_cells : filter_nearest;
uniform sampler2D solid_mask : filter_nearest;
uniform vec2 world_origin = vec2(0.0);
uniform vec2 field_size = vec2(1.0);
uniform bool clip_to_terrain = false;
void fragment() {
	float f = texture(TEXTURE, UV).r;
	if (f < threshold) discard;
	if (clip_to_terrain) {
		ivec2 cell = ivec2(world_origin + floor(UV * field_size));
		ivec2 bounds = textureSize(world_cells, 0);
		if (all(greaterThanEqual(cell, ivec2(0))) && all(lessThan(cell, bounds))) {
			int id = int(floor(texelFetch(world_cells, cell, 0).r * 255.0 + 0.5));
			if (texelFetch(solid_mask, ivec2(id, 0), 0).r > 0.5) discard;
		}
	}
	// A lighter top surface where the cell band_cells above is dry, like the
	// native Water's free surface; low spots inside the body stay Water.
	float above = texture(TEXTURE, UV - vec2(0.0, band_cells * TEXTURE_PIXEL_SIZE.y)).r;
	COLOR = above < threshold ? crest : water;
}
"""
var _field_viewport := SubViewport.new()
var _field_mesh := MultiMesh.new()
var _field_instances := MultiMeshInstance2D.new()
var _field_rect := TextureRect.new()
# Allocated once at MAX_PRESENTED: resizing a MultiMesh every frame left the
# field SubViewport drawing an empty buffer under the Compatibility renderer
# (the reallocation is uploaded after the sub-viewport has drawn). Only the
# visible count and the buffer contents change per frame.
var _field_buffer := PackedFloat32Array()
# Native hard-surface and granular-support ids (material_capabilities.hpp,
# 2026-12-05): the surface is clipped to them, so it can be drawn fuller.
const SOLID_IDS := [1, 5, 7, 9, 28, 31, 35] + [2, 13, 14, 19, 23, 25, 26, 27, 29]
var _solid_mask: ImageTexture
# Body, crest and particle-inspection colours (Water by default).
var _palette: Array[Color] = [Color(0.212, 0.498, 0.757), Color(0.42, 0.68, 0.92), Color("83cff3"), Color("367fc1")]

func mount(owner: Control) -> void:
	host = owner
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_mesh.transform_format = MultiMesh.TRANSFORM_2D
	_mesh.mesh = quad
	_mesh.custom_aabb = AABB(Vector3(-1.0e6, -1.0e6, -1.0), Vector3(2.0e6, 2.0e6, 2.0))
	_instances.multimesh = _mesh
	_instances.modulate = Color("367fc1")
	add_child(_instances)
	var image := Image.create(17,17,false,Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	for y: int in 17:
		for x: int in 17:
			if Vector2(x-8,y-8).length_squared() <= 64.0:
				image.set_pixel(x,y,Color.WHITE)
	_surface_texture = ImageTexture.create_from_image(image)
	image = Image.create(1,1,false,Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	_inspection_texture = ImageTexture.create_from_image(image)
	_instances.texture = _surface_texture
	# Soft kernel (1 - d^2)^2 in RGB; additive blending sums neighbouring kernels.
	var kernel := Image.create(64,64,false,Image.FORMAT_RGBA8)
	for y: int in 64:
		for x: int in 64:
			var d2 := Vector2((x+0.5-32.0)/32.0,(y+0.5-32.0)/32.0).length_squared()
			var k := 0.0 if d2 >= 1.0 else (1.0-d2)*(1.0-d2)
			kernel.set_pixel(x,y,Color(k,k,k,1.0))
	_field_viewport.transparent_bg = true
	_field_viewport.disable_3d = true
	_field_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_field_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	_field_viewport.size = Vector2i(2,2)
	add_child(_field_viewport)
	var field_quad := QuadMesh.new()
	field_quad.size = Vector2.ONE
	_field_mesh.transform_format = MultiMesh.TRANSFORM_2D
	_field_mesh.mesh = field_quad
	_field_mesh.instance_count = MAX_PRESENTED*2
	# Never culled: the multimesh bounds are not recomputed as instances move,
	# and with the camera offset a stale box fell outside the field viewport.
	_field_mesh.custom_aabb = AABB(Vector3(-1.0e6, -1.0e6, -1.0), Vector3(2.0e6, 2.0e6, 2.0))
	_field_mesh.visible_instance_count = 0
	_field_buffer.resize(MAX_PRESENTED*16)
	_field_instances.multimesh = _field_mesh
	_field_instances.texture = ImageTexture.create_from_image(kernel)
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_field_instances.material = additive
	_field_viewport.add_child(_field_instances)
	_field_rect.texture = _field_viewport.get_texture()
	_field_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_field_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_field_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var threshold := ShaderMaterial.new()
	threshold.shader = Shader.new()
	threshold.shader.code = FIELD_SHADER
	var mask := Image.create(256, 1, false, Image.FORMAT_R8)
	for id: int in 256:
		var solid: bool = id in SOLID_IDS or (id >= 38 and id <= 131)
		mask.set_pixel(id, 0, Color(1, 0, 0) if solid else Color(0, 0, 0))
	_solid_mask = ImageTexture.create_from_image(mask)
	threshold.set_shader_parameter("solid_mask", _solid_mask)
	threshold.set_shader_parameter("threshold", 0.3)
	_field_rect.material = threshold
	add_child(_field_rect)
	_instances.visible = false

func set_inspection(enabled: bool) -> void:
	if inspect_particles == enabled: return
	inspect_particles = enabled
	_instances.texture = _inspection_texture if enabled else _surface_texture
	_instances.visible = enabled
	_field_rect.visible = not enabled
	_instances.modulate = _palette[2] if enabled else _palette[3]
	_frontier.clear()

# Another particle liquid (Salva Oil) reuses this presentation in its own colours.
func set_palette(body: Color, crest_colour: Color, inspection: Color) -> void:
	_palette = [body, crest_colour, inspection, body]
	var material := _field_rect.material as ShaderMaterial
	if material != null:
		material.set_shader_parameter("water", body)
		material.set_shader_parameter("crest", crest_colour)
	_instances.modulate = _palette[2] if inspect_particles else _palette[3]
	_frontier.clear()

func present(snapshot: Dictionary) -> void:
	if host == null: return
	var content: Rect2 = host.view_content_rect()
	var extent: Vector2i = host.current_view_size
	if not content.has_area() or extent.x <= 0 or extent.y <= 0:
		hide()
		return
	var scale_value := content.size / Vector2(extent)
	var origin := Vector2(host.camera_origin).floor()
	_instances.transform = Transform2D(Vector2(scale_value.x,0),Vector2(0,scale_value.y),content.position-origin*scale_value)
	# The field covers exactly the visible world rectangle, one texel per cell.
	var field_size := Vector2i(clampi(extent.x,1,4096),clampi(extent.y,1,4096))
	if _field_viewport.size != field_size: _field_viewport.size = field_size
	_field_instances.transform = Transform2D(Vector2(1,0),Vector2(0,1),-origin)
	_field_rect.position = content.position
	_field_rect.size = content.size
	# The world image changes object as it is republished: rebind every frame.
	var shader := _field_rect.material as ShaderMaterial
	var world_texture: Texture2D = host.get("texture")
	shader.set_shader_parameter("clip_to_terrain", world_texture != null)
	if world_texture != null:
		shader.set_shader_parameter("world_cells", world_texture)
		shader.set_shader_parameter("world_origin", origin)
		shader.set_shader_parameter("field_size", Vector2(field_size))
	var positions: PackedVector2Array = snapshot.get("positions",PackedVector2Array())
	var frontier := [snapshot.get("generation",-1),snapshot.get("population_revision",-1),
		snapshot.get("steps",-1),positions.size(),inspect_particles]
	# Camera transforms do not reupload an unchanged detached population.
	if frontier == _frontier:
		visible = presented_count > 0
		return
	_frontier = frontier
	var started := Time.get_ticks_usec()
	var radius_value := maxf(0.25,float(snapshot.get("radius",1.0)))
	presented_count = mini(positions.size(),MAX_PRESENTED)
	_mesh.instance_count = presented_count
	var buffer := PackedFloat32Array()
	buffer.resize(presented_count*8)
	var diameter := maxf(1.0,radius_value*(0.7 if inspect_particles else 2.4))
	for index: int in presented_count:
		var point := positions[index]
		# Quantization is presentation-only; physics remains continuous.
		if not inspect_particles: point = point.floor()+Vector2(0.5,0.5)
		var at := index*8
		buffer[at] = diameter
		buffer[at+3] = point.x
		buffer[at+5] = diameter
		buffer[at+7] = point.y
	_mesh.buffer = buffer
	# Kernel reach 2.4r: neighbours on the 2r particle lattice overlap well, so
	# the interior stays above threshold and a free surface sits a little more
	# than r outside the outermost particle centres.
	var reach := radius_value*4.8
	# Particles rest about a radius above the coarse boundary and bodies float
	# about two radii above particle centres. A fuller field (threshold 0.3,
	# reach 2.64r) reaches the ground and the floating bodies; the shader clips
	# it against native terrain so it never covers walls or Sand.
	# A second "skirt" kernel per particle, one radius lower, fills the band
	# between resting particles and the ground (big particles rest two or more
	# radii up) without raising the free surface; terrain clipping stops it.
	reach *= 1.1
	var skirt := radius_value*1.2
	for index: int in presented_count:
		var point := positions[index]
		var at := index*16
		_field_buffer[at] = reach
		_field_buffer[at+3] = point.x
		_field_buffer[at+5] = reach
		_field_buffer[at+7] = point.y
		_field_buffer[at+8] = reach
		_field_buffer[at+11] = point.x
		_field_buffer[at+13] = reach
		_field_buffer[at+15] = point.y + skirt
	_field_mesh.buffer = _field_buffer
	_field_mesh.visible_instance_count = presented_count*2
	upload_count += 1
	visible = presented_count > 0
	last_render_usec = Time.get_ticks_usec()-started

func clear() -> void:
	_frontier.clear()
	presented_count = 0
	_mesh.instance_count = 0
	_field_mesh.visible_instance_count = 0
	hide()

func world_to_local(point: Vector2) -> Vector2:
	return _instances.transform * point
