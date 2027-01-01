class_name CyberMaterialRelief
extends ColorRect

## Opt-in material relief and local light, Vulkan only. It adds one compute pass and one drawable over the
## finished World picture. Off by default; turning it off removes it. The Compatibility renderer has no
## RenderingDevice. Web offers a separate opt-in preview of authored fixtures
## using the same packing and view. Desktop Compatibility remains unchanged.
const SOURCE := "res://shaders/material_relief.compute.txt"
const MARGIN := 80                         # cells beyond the view, so light arrives from just off screen
const MAX_CELLS := 2100000                 # 1920 x 1080 cells: one pixel each on a full HD screen
const TILES := 512                         # 8192 cells at 16 a tile, the longest canvas there is
var host: Node
var settings := {"relief":1.0,"light":1.0,"shadow":0.0,"torch":0.0,"ambient":1.0,"mirror":0.0,"foliage":0.0,"surface":0.0,"lamps":0.0,"still":0.0,"placed":1.0,"quality":1.0,"bloom":0.0,"glow_from":0.42,"exposure":1.0,"contrast":1.0,"colour":1.0,"haze":0.0,"shafts":0.6,"flame":1.0,
	"area":0.0,"bounce":0.0,"living":1.0,"motes":0.0,"sky":0.5,"actor":1.0,"show":0.0,"carry":1.0,"soft":1.0,"air":0.0,"aim":0.7,"depth":0.0,"ground":0.0,"rim":0.0,"layers":0.0,"cast":0.0,"shape":0.0,"gloss":0.0,"wet":0.0,"damp":0.0,"reflect":0.0,"touch":0.0,"trails":0.0,"cues":0.0,"mode":0.0,"select":0.0,"style":0.0,"volume":1.0,"steady":0.6,"far":1.0,"fine":true,"drift":0.7,"settle":0.5,"tint_r":0.10,"tint_g":0.15,"tint_b":0.20}         # still: freeze every moving effect, for photographs and tests
var error := ""
var pass_ms := 0.0
var _preview := false
var preview_points := 0
var _preview_rows := PackedVector4Array()
# Extra GPU timestamps need separate compute lists. Keep normal captures on one list.
var _profile_pass := OS.get_environment("LEDGER") == "1"
# A large GPU waits for the longest thread of a small dispatch, and its time then hides how much there was to do. The same dispatch
# so many times over, side by side, shows the work itself: LEDGER_REPEAT=9 with depth.py times, less what one of them takes.
var _again := maxi(int(OS.get_environment("LEDGER_REPEAT")),1) if _profile_pass else 1
var pass_breakdown := {}
var frames := 0
var _tile_world := -1 # render thread, identity of the submitted light field
var _tile_preview := 0
var _device: RenderingDevice
var _shader: RID
var _pipelines: Array[RID] = []            # one a stage, see ONLY in the shader
var _sampler: RID
var _kinds: RID
var _blank: RID
var _carried: RID                          # storage buffer: lamps carried by machines
const MAX_CARRIED := 12
const MOST_BEAMS := 6                      # headlamps with rays of their own
const Fixtures = preload("res://scripts/light_fixtures.gd")
const Emitters = preload("res://scripts/light_emitters.gd")
const RAYS := "res://shaders/fixture_shadow.compute.txt"
const AWAKE := "res://shaders/light_awake.compute.txt"
const NO_CALLS := [64,0,1,0]
const STAGES := 8
const BINS := [1024,2048,4096]             # rays round each placed light, by quality
const PICTURES := ["cue","lit","way","wall","skin","wall_skin","beam","aux","lean_a","lean_b","gloss","film","sheen"]
var loose_pieces: Control                  # who draws the loose pieces, and knows their outlines
var fixtures: Variant = null               # a list of lights to use instead of the map's own, for photographs and tests
var _rays: RID
var _rays_pipeline: RID
var _awake: RID                            # lists the blocks that the light stage is started for
var _awake_pipeline: RID
var _calls: RID                            # how many groups of them, as an indirect dispatch wants it
var _list: RID
var _gone: RID                             # the lamps of the frame before
var _placed: RID                           # storage buffer: the placed lights
var _more: RID                             # storage buffer: what the push constant has no room for
var _surfaces: RID                         # how rough, bright and metallic each stock and finish is
var emitters: CyberLightEmitters           # this frame's lamps, for tests and the panel
var pilot_light: CyberPilotLight           # none in the web preview
var _bins := 0
# Render-thread cache of the rows actually submitted to this atlas. Stats are
# counts of scheduled work and never require reading back a GPU texture.
var _shadow_before: CyberLightEmitters
var _shadow_world: Array = []
var _shadow_shapes: RID
var _prior_motion: Array[Rect2i] = []
var shadow_rows := 0
var shadow_mask := 0
var shadow_slots := 0
var shadow_total := 0
var shadow_counts := PackedInt64Array()
var _standing: Array = []
var _wall_stood := Vector2i.ZERO
var _clear: RID                            # one empty texel in float, where a map is not there
var _post: Node2D
var _targets := {}
var _views := {}
var _window := Vector2i.ZERO
var _tiles_ready := false
var _light := {}
## What blocks a player and what only looks as if it might, from the published colliders. See depth_field.gd.
var depth := CyberDepthField.new()
var _field := CyberRadianceField.new()
var _air := CyberDepthAir.new()
var _rear_field := CyberRadianceField.new()   # lamps of the rear layers, one step coarser
var actors := CyberActorShadows.new()
var _outline_view := Texture2DRD.new()
var _round := {}                           # render thread: the coarse medium about the window
var _round_size := Vector2i.ZERO
var _air_view := Texture2DRD.new()
var _sight_view := Texture2DRD.new()
var _look_key := []                        # render thread: what the picture of solid ground was last worked out for
var _look_moved := false
var _lit_origin := Vector2i.ZERO            # render thread: the window the present light was worked out for
var _rear: SubViewport                     # outlines of loose parts of the rear layers, made when the first one falls

# Air fades to what was asked for instead of jumping. The map may keep its own, with zones; the player may prefer theirs.
const FADE := 0.55                         # seconds to go two thirds of the way
var follow := true
var atmosphere := true                     # false takes haze, dust and distance away and leaves the light
var _goal := {}
var _snap := true


## Settings from the panel, a map or a tool. Air is faded to unless `at_once`.
func take(values: Dictionary, at_once: bool = false) -> void:
	for key: String in values:
		if key == "follow": follow = bool(values[key])
		elif key == "atmosphere": atmosphere = bool(values[key])
		elif key == "surfaces": _own_surfaces = values[key]
		elif key == "flash_key": pass
		elif key == "ambient" or CyberAirPresets.RANGES.has(key): _goal[key] = float(values[key])
		else: settings[key] = values[key]
	if pilot_light != null: pilot_light.take(values)
	_snap = _snap or at_once or frames < 2 or float(settings.still) > 0.0


## The cell in the middle of the view: where a map's zones are asked.
func middle() -> Vector2:
	var world: ShaderMaterial = host.world_shader
	return Vector2(world.get_shader_parameter("camera_origin_px"))+Vector2(world.get_shader_parameter("view_size_px"))*0.5


## The look asked for here, before the atmosphere switch: the map's own while it is followed, otherwise the player's.
func wanted() -> Dictionary:
	var own := map_air() if follow else {}
	return CyberAirPresets.at(own,middle(),float(_goal.get("ambient",settings.ambient))) if not own.is_empty() else _goal


func map_air() -> Dictionary:
	var bench: Variant = host.shared_workbench
	return bench.strata.air() if bench != null and is_instance_valid(bench.strata) else {}


func _fade_air(delta: float, middle: Vector2) -> void:
	var own := map_air() if follow else {}
	var goal := CyberAirPresets.at(own,middle,float(_goal.get("ambient",settings.ambient))) if not own.is_empty() else _goal
	if not atmosphere: goal = CyberAirPresets.without_atmosphere(goal)
	var share := 1.0 if _snap else 1.0-exp(-delta/FADE)
	_snap = false
	for key: String in goal:
		var now := lerpf(float(settings[key]),float(goal[key]),share)
		settings[key] = float(goal[key]) if absf(now-float(goal[key])) < 0.002 else now


static func available() -> String:
	if RenderingServer.get_rendering_device() == null: return "Material relief needs the Mobile or Forward+ renderer (Vulkan). Compatibility is unchanged."
	return ""

func mount(owner_host: Node) -> bool:
	host = owner_host
	_preview = OS.has_feature("web")
	if not _preview:
		error = available()
		if not error.is_empty(): return false
	name = "MaterialRelief"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	material = ShaderMaterial.new()
	if _preview:
		material.shader = preload("res://shaders/fixture_preview.gdshader")
		host.world_view.add_child(self)
		return true
	material.shader = load("res://shaders/material_relief.gdshader")
	material.set_shader_parameter("shading",ImageTexture.create_from_image(CyberMaterialShading.create_image()))
	for name_: String in PICTURES: _views[name_] = Texture2DRD.new()
	material.set_shader_parameter("surfaces",ImageTexture.create_from_image(CyberMaterialSurface.create_image()))
	pilot_light = CyberPilotLight.new()
	pilot_light.host = host
	pilot_light.name = "PilotLight"
	add_child(pilot_light)
	host.world_view.add_child(self)
	_post = preload("res://scripts/picture_finish.gd").new()
	add_child(_post)
	_post.mount()
	_post.material_.set_shader_parameter("shading",material.get_shader_parameter("shading"))
	# The host puts it over the World, its rear planes and its glow, and under every actor and label.
	RenderingServer.call_on_render_thread(_build)
	return true

## What the machines may read of this pass: the lamp colour and direction arriving at each cell of the lit window.
func arriving_light() -> Dictionary:
	return _light

# Headlamps, engine glow and charge light of the painted machines, nearest the view first come first served.
func _machine_lamps() -> PackedFloat32Array:
	var rows := PackedFloat32Array([0,0,0,0])
	var strength := float(settings.lamps)
	var overlay: Control = host.physical_actor_overlay
	if strength <= 0.0 or overlay == null or overlay.art == null or not overlay.art.visible: return rows
	for lamp: Dictionary in overlay.art.lamps:
		if rows[0] >= MAX_CARRIED: break
		if float(settings.shape) > 0.0 and (float(lamp.cone) > -1.0 or float(settings.area) > 0.0): continue      # see _worn() and _glows()
		var colour: Color = lamp.colour*strength*float(lamp.power)
		rows.append_array([lamp.at.x,lamp.at.y,lamp.reach,lamp.cone,lamp.aim.x,lamp.aim.y,lamp.soft,0,colour.r,colour.g,colour.b,0])
		rows[0] += 1
	return rows

# Headlamps, and the pilot's torch, as lamps like any an author places: each with rays of its own, and blocked by every actor but
# the one that wears it. The nearest to the view come first when there are too many.
func _worn(casters: Array, middle: Vector2) -> Array:
	var out: Array = []
	var torch_ := pilot_light.row(casters)
	if float(settings.shape) <= 0.0: return out
	if not torch_.is_empty(): out.append(torch_)
	var strength := float(settings.lamps)
	var overlay: Control = host.physical_actor_overlay
	if strength <= 0.0 or overlay == null or overlay.art == null or not overlay.art.visible: return out
	var places := {}
	for i: int in casters.size(): if casters[i].get("body",true): places[casters[i].id] = i+1
	var beams: Array = overlay.art.lamps.filter(func(lamp: Dictionary) -> bool: return float(lamp.cone) > -1.0)
	beams.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at.distance_squared_to(middle) < b.at.distance_squared_to(middle))
	for lamp: Dictionary in beams.slice(0,MOST_BEAMS):
		var colour: Color = lamp.colour*strength*float(lamp.power)
		out.append({"at":lamp.at,"aim":lamp.aim,"reach":lamp.reach,"cone":lamp.cone,"edge":0.85,"source":0.10,"colour":colour,"falloff":0.06*float(lamp.reach)*float(lamp.reach)/1500.0,
			"profile":0.0,"owner":places.get(lamp.actor,0),"shadows":true})
	return out


func _build() -> void:
	_device = RenderingServer.get_rendering_device()
	shadow_counts.resize(Emitters.STATIONS)
	var source := RDShaderSource.new()
	source.language = RenderingDevice.SHADER_LANGUAGE_GLSL
	source.source_compute = FileAccess.get_file_as_string(SOURCE)
	var spirv := _device.shader_compile_spirv_from_source(source)
	if not spirv.compile_error_compute.is_empty():
		error = "Relief compute shader: "+spirv.compile_error_compute
		push_error(error)
		return
	_shader = _device.shader_create_from_spirv(spirv)
	for stage: int in STAGES:
		var only := RDPipelineSpecializationConstant.new()
		only.constant_id = 0
		only.value = stage
		_pipelines.append(_device.compute_pipeline_create(_shader,[only]))
	source.source_compute = FileAccess.get_file_as_string(RAYS)
	spirv = _device.shader_compile_spirv_from_source(source)
	if not spirv.compile_error_compute.is_empty():
		error = "Placed light shader: "+spirv.compile_error_compute
		push_error(error)
		return
	_rays = _device.shader_create_from_spirv(spirv)
	source.source_compute = FileAccess.get_file_as_string(AWAKE)
	spirv = _device.shader_compile_spirv_from_source(source)
	if not spirv.compile_error_compute.is_empty():
		error = "Light list shader: "+spirv.compile_error_compute
		push_error(error)
		return
	_awake = _device.shader_create_from_spirv(spirv)
	_awake_pipeline = _device.compute_pipeline_create(_awake)
	_gone = _device.storage_buffer_create(Emitters.LAMPS*Emitters.ROWS*16)
	_calls = _device.storage_buffer_create(16,PackedInt32Array(NO_CALLS).to_byte_array(),RenderingDevice.STORAGE_BUFFER_USAGE_DISPATCH_INDIRECT)
	if not _air.build(_device):
		error = _air.error
		return
	if not actors.build(_device):
		error = actors.error
		return
	_rays_pipeline = _device.compute_pipeline_create(_rays)
	var unlit := PackedByteArray()
	unlit.resize(Emitters.SIZE)
	_placed = _device.storage_buffer_create(unlit.size(),unlit)
	var clear_ := PackedByteArray()
	clear_.resize(16)
	_clear = _texture(Vector2i.ONE,RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT,clear_)
	_sampler = _device.sampler_create(RDSamplerState.new())
	if not _field.build(_device,_sampler):
		error = _field.error
		return
	_rear_field.build(_device,_sampler)
	var table := CyberMaterialShading.create_image()
	_kinds = _texture(table.get_size(),RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT,table.get_data())
	table = CyberMaterialSurface.create_image(_tuned)
	_surfaces = _texture(table.get_size(),RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT,table.get_data())
	var nothing := PackedByteArray()
	nothing.resize(80)
	_more = _device.storage_buffer_create(nothing.size(),nothing)
	var none := PackedByteArray()
	none.resize(1)
	var dark := PackedByteArray()
	dark.resize(16+MAX_CARRIED*48)
	_carried = _device.storage_buffer_create(dark.size(),dark)
	_blank = _texture(Vector2i.ONE,RenderingDevice.DATA_FORMAT_R8_UNORM,none)

func _texture(size_: Vector2i, format: int, data := PackedByteArray()) -> RID:
	var f := RDTextureFormat.new()
	f.width = size_.x; f.height = size_.y; f.format = format
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	if data.is_empty(): f.usage_bits |= RenderingDevice.TEXTURE_USAGE_STORAGE_BIT
	return _device.texture_create(f,RDTextureView.new(),[data] if not data.is_empty() else [])

func _exit_tree() -> void:
	if _preview: return
	for view: Texture2DRD in _views.values()+[_air_view,_sight_view,_outline_view]: view.texture_rd_rid = RID()
	depth.retire()
	RenderingServer.call_on_render_thread(_field.free_all)
	RenderingServer.call_on_render_thread(_rear_field.free_all)
	RenderingServer.call_on_render_thread(actors.free_all)
	RenderingServer.call_on_render_thread(func() -> void: for rid: RID in _round.values(): _device.free_rid(rid))
	RenderingServer.call_on_render_thread(_air.free_all)
	RenderingServer.call_on_render_thread(_free.bind(_targets.values()+[_kinds,_surfaces,_more,_blank,_clear,_carried,_placed,_sampler]+_pipelines+[_shader,_rays_pipeline,_rays,_awake_pipeline,_awake,_calls,_list,_gone]))

func _placed_lights() -> Array:
	if fixtures is Array: return fixtures
	var bench: Variant = host.shared_workbench
	return bench.strata.placed_lights() if bench != null and is_instance_valid(bench.strata) else []

# Everything of the actors that stands in the light or gives some: bodies first, then the small lamps they wear and the lines
# of light that tools and aims draw.
func _casters(window: Rect2) -> Array:
	var overlay: Control = host.physical_actor_overlay
	if not is_instance_valid(overlay) or float(settings.cast) <= 0.0: return []
	return overlay.casters(window)


# What shines on and about the actors and stops no light: small lamps on machines, tools at work, the line of an aim.
func _glows(window: Rect2) -> Array:
	var overlay: Control = host.physical_actor_overlay
	if not is_instance_valid(overlay) or float(settings.cast) <= 0.0 or float(settings.shape) <= 0.0 or float(settings.area) <= 0.0: return []
	var streaks: Array = []
	if float(settings.lamps) > 0.0 and overlay.art != null and overlay.art.visible:
		for lamp: Dictionary in overlay.art.lamps:
			if float(lamp.cone) > -1.0: continue
			# A small lamp gives about as much light as it did when it had a light of its own: the wider it reached, the more.
			streaks.append(CyberActorShadows.streak(lamp.at,lamp.at,1.6,lamp.colour,float(lamp.power)*float(settings.lamps)*float(lamp.reach)*0.055))
	streaks.append_array(overlay.cue_light(float(settings.cues),depth.solid if depth.source != "none" else null))
	return streaks.filter(func(row: Dictionary) -> bool: return row.box.intersects(window)).slice(0,CyberActorShadows.STREAKS)


var _own_surfaces := {}                    # the player's
var _tuned: Array = []                     # an author's and then the player's own surfaces, see CyberMaterialSurface

## Other numbers for what highlights find. Shown from the next frame on.
func tune_surfaces(sets: Array) -> void:
	if sets == _tuned: return
	_tuned = sets.duplicate(true)
	var table := CyberMaterialSurface.create_image(_tuned)
	material.set_shader_parameter("surfaces",ImageTexture.create_from_image(table))
	RenderingServer.call_on_render_thread(func() -> void: if _surfaces.is_valid(): _device.texture_update(_surfaces,0,table.get_data()))


func _clock() -> float:
	return 1.0 if float(settings.still) > 0.0 else fmod(Time.get_ticks_msec()/1000.0,3600.0)

func _free(rids: Array) -> void:
	for rid: RID in rids:
		if rid.is_valid(): _device.free_rid(rid)

# Filter only fixtures whose entire beam misses the current camera. The
# desktop per-point allocation and 24-slot limit still apply before culling.
static func preview_rows(lights: Array, window: Rect2, clock: float, power: float) -> PackedVector4Array:
	var packed := Fixtures.pack(lights, window, clock, power)
	var rows := PackedVector4Array()
	for i: int in int(packed[0]):
		if (int(packed[2]) & (1 << i)) == 0: continue
		for row: int in 4:
			var j := 4 + i * 16 + row * 4
			rows.append(Vector4(packed[j],packed[j+1],packed[j+2],packed[j+3]))
	return rows


func _preview_frame(camera: Vector2, cells: Vector2, torch: Vector2) -> void:
	var rows := preview_rows(_placed_lights(), Rect2(camera,cells), _clock(), float(settings.placed))
	if rows != _preview_rows:
		_preview_rows = rows
		preview_points = rows.size() / 4
		material.set_shader_parameter("point_count", preview_points)
		if preview_points > 0:
			var uniforms := rows.duplicate()
			uniforms.resize(Fixtures.SLOTS * 4)
			material.set_shader_parameter("rows", uniforms)
	material.set_shader_parameter("cursor_light", Vector3(torch.x,torch.y,float(settings.torch)))
	visible = preview_points > 0 or float(settings.torch) > 0.0 or float(settings.ambient) != 1.0
	frames += 1


func _process(delta: float) -> void:
	var world: ShaderMaterial = host.world_shader
	if world == null or not error.is_empty(): visible = false; return
	var extent := Vector2i(world.get_shader_parameter("world_size_px"))
	var cells := Vector2(world.get_shader_parameter("view_size_px"))
	var camera: Vector2 = world.get_shader_parameter("camera_origin_px")
	var source: Texture2D = world.get_shader_parameter("current_world_texture")
	if source == null or cells.x <= 0.0 or cells.y <= 0.0:
		visible = false
		return
	material.set_shader_parameter("view_rect_uv",world.get_shader_parameter("view_rect_uv"))
	material.set_shader_parameter("camera",camera)
	material.set_shader_parameter("view_cells",cells)
	for key: String in ["native_pixel_mapping_enabled","content_screen_origin","content_screen_size","world_zero_screen","world_units_per_screen_pixel"]:
		material.set_shader_parameter(key,world.get_shader_parameter(key))
	material.set_shader_parameter("ambient",float(settings.ambient))
	var torch := Vector2.ZERO
	if float(settings.torch) > 0.0: torch = camera+(host.world_view.get_local_mouse_position()-host.view_content_rect().position)/host.view_content_rect().size*cells
	if _preview:
		_preview_frame(camera,cells,torch)
		return
	var looks: Texture2D = world.get_shader_parameter("finish_texture")
	var lut: Texture2D = world.get_shader_parameter("finish_lut")
	visible = source != null and lut != null and cells.x*cells.y <= MAX_CELLS and maxi(extent.x,extent.y) <= TILES*16
	if not visible: return
	var origin := (Vector2i(camera.floor())-Vector2i.ONE*MARGIN).max(Vector2i.ZERO)/16*16
	var size_ := (Vector2i(cells.ceil())+Vector2i.ONE*(MARGIN*2+32)).min(extent-origin)
	var dressed := bool(world.get_shader_parameter("finish_enabled")) and looks != null
	material.set_shader_parameter("player_origin",world.get_shader_parameter("player_origin_px"))
	material.set_shader_parameter("player_size",world.get_shader_parameter("player_size_px"))
	material.set_shader_parameter("window_origin",Vector2(origin))
	material.set_shader_parameter("window_size",Vector2(size_))
	material.set_shader_parameter("relief",float(settings.relief))
	material.set_shader_parameter("surface",float(settings.surface))
	material.set_shader_parameter("light",float(settings.light))
	material.set_shader_parameter("mirror",float(settings.mirror))
	material.set_shader_parameter("sky",float(settings.sky))
	material.set_shader_parameter("motes",float(settings.motes))
	material.set_shader_parameter("show",int(settings.show))
	material.set_shader_parameter("foliage",float(settings.foliage))
	material.set_shader_parameter("clock",_clock())
	material.set_shader_parameter("flame",float(settings.flame))
	for key: String in ["gloss","reflect","touch","damp"]: material.set_shader_parameter("how_"+key,float(settings[key]))
	# Far out, a cell is hardly a pixel. Fine grain and the densest light samples would be averaged away again.
	var wide: float = host.view_content_rect().size.x/cells.x
	settings.fine = float(settings.far) > 1.5 or (float(settings.far) > 0.5 and wide >= 1.5)
	material.set_shader_parameter("fine",settings.fine)
	# The rear planes, when a layered map is open: dressing and walls, each with its own parallax shift.
	var planes: Dictionary = host.shared_workbench.strata.presenter.relief_planes() if host.shared_workbench != null and is_instance_valid(host.shared_workbench.strata) and is_instance_valid(host.shared_workbench.strata.presenter) else {}
	var rear: Array = [RID(),RID(),RID(),RID()]
	var layers := int(dressed)
	# Both ordinary dabs and art proposals install temporary textures. The
	# ordinary World itself swaps GPU slots on every accepted publication.
	var play_preview := source.get_instance_id() if source != host.texture else 0
	var preview := play_preview
	var shift := Vector2.ZERO
	var dress := Vector2.ZERO
	for i: int in 2:
		var plane: Dictionary = planes.get(["scripted","effects"][i],{})
		if plane.is_empty(): continue
		rear[i*2] = plane.cells.get_rid()
		if plane.cells.has_meta(&"workbench_art_preview"): preview = plane.cells.get_instance_id()
		layers |= 2 if i == 0 else 8
		if plane.looks != null:
			rear[i*2+1] = plane.looks.get_rid()
			layers |= 4 if i == 0 else 16
		if i == 1: shift = plane.shift
		else: dress = plane.shift
	# In steps of 16 cells, like the window itself, so that a wall sliding by keeps what was worked out for it.
	var wall_origin := Vector2i(((Vector2(origin)-shift-Vector2.ONE)/16.0).floor())*16
	material.set_shader_parameter("wall_shift",shift)
	material.set_shader_parameter("dress_shift",dress)
	material.set_shader_parameter("wall_origin",Vector2(wall_origin))
	material.set_shader_parameter("wall_shown",(layers & 8) != 0)
	_light = {"lit":_views.lit,"way":_views.way,"window_origin":Vector2(origin),"window_size":Vector2(size_),"lean_a":_views.lean_a,"lean_b":_views.lean_b,"gloss":float(settings.gloss),"reflect":float(settings.reflect)*float(settings.mirror),"ambient":float(settings.ambient),"actor":float(settings.actor),"seen":float(int(settings.show) not in [2,4]),"cast":float(settings.cast),"clock":_clock()} if float(settings.light) > 0.0 and frames > 1 else {}
	if not _light.is_empty() and uses_air(settings) and int(settings.show) not in [2,4]:
		_light.merge({"air":_air_view,"air_cells":Vector2(_air.size())*_air.grain,"air_thick":float(settings.air),"rim":float(settings.rim)})
	if host.physical_actor_overlay != null and host.physical_actor_overlay.art != null: host.physical_actor_overlay.art.trails = float(settings.trails) > 0.0
	if host.physical_actor_overlay != null: host.physical_actor_overlay.receive_light(_light)      # this frame's window, not the last one's
	_fade_air(delta,camera+cells*0.5)
	var level := clampi(int(settings.quality),0,2)
	var window := Rect2(origin,size_)
	var casters := _casters(window)
	var middle := camera+cells*0.5
	var placed := Emitters.pack(_placed_lights(),_worn(casters,middle),window,_clock(),float(settings.placed),BINS[level],level,float(settings.shape) > 0.0)
	casters.append_array(_glows(window))      # drawn with them, and in the way of nothing
	emitters = placed
	var bench: Variant = host.shared_workbench
	tune_surfaces([bench.strata.surfaces() if bench != null and is_instance_valid(bench.strata) else {},_own_surfaces])
	if is_instance_valid(host.get("usable_overlay")):
		host.usable_overlay.aim_light = float(settings.cues) if float(settings.shape) > 0.0 else 0.0
		host.usable_overlay.solid = depth.solid if depth.source != "none" else null
	var outlines: Texture2D = loose_pieces.silhouettes(extent) if is_instance_valid(loose_pieces) and (placed.rays != 0 or float(settings.shadow) > 0.0) else null
	var changes: Array[Rect2i] = host.material_shadow_changes()
	var motion: Array[Rect2i] = []
	if is_instance_valid(loose_pieces): motion = loose_pieces.take_shadow_changes()
	depth.sync(host)
	depth.send()
	_show_depth(planes)
	var torn: Array[Node2D] = []
	if is_instance_valid(loose_pieces): torn = loose_pieces.rear_sections
	var falling := false
	if not torn.is_empty():
		if _rear == null:
			_rear = preload("res://scripts/depth/rear_outlines.gd").new()
			add_child(_rear)
			material.set_shader_parameter("rear_map",_rear.get_texture())
		falling = _rear.follow(torn,origin,size_)
	material.set_shader_parameter("rear_on",falling)
	_post.show_frame(self,cells,placed.lamp_count() > 0)
	# How a look leans toward the edge of the view, so that highlights slide a little over what they lie on as the camera moves.
	var extra := PackedFloat32Array([shift.x,shift.y,0,0,middle.x,middle.y,0.42/maxf(cells.y*0.5,1.0),float(settings.relief),float(settings.gloss),float(settings.wet),
		0.0 if bool(host.get("paused")) or float(settings.still) > 0.0 else minf(delta,0.1),float(settings.shape),float(settings.damp),_clock(),1.0 if float(settings.shape) > 0.0 else 0.0,0.0])
	RenderingServer.call_on_render_thread(_compute.bind(source.get_rid(),looks.get_rid() if dressed else RID(),lut.get_rid(),rear,origin,size_,extent,layers,wall_origin,Vector2i((dress+Vector2.ONE*0.5).floor()),torch,settings.duplicate(),_machine_lamps(),host.last_uploaded_world_generation,preview,placed,outlines.get_rid() if outlines != null else RID(),level,changes,motion,play_preview,depth.passage_texture().get_rid(),depth.serial,casters,CyberActorArt._sheet.get_rid() if CyberActorArt._sheet != null else RID(),CyberActorArt._detail.get_rid() if CyberActorArt._detail != null else RID(),extra))
	frames += 1

func _compute(source: RID, looks: RID, lut: RID, rear: Array, origin: Vector2i, size_: Vector2i, extent: Vector2i, layers: int, wall_origin: Vector2i, dress: Vector2i, torch: Vector2, how: Dictionary, carried: PackedFloat32Array, generation: int, preview: int, placed: CyberLightEmitters, outlines: RID, level: int, changes: Array[Rect2i], motion: Array[Rect2i], play_preview: int, passage: RID, ground_serial: int, casters: Array, sheet: RID, detail: RID, extra: PackedFloat32Array) -> void:
	if _pipelines.size() < STAGES or not _rays_pipeline.is_valid(): return
	var need := Vector2i(maxi(size_.x,_window.x),maxi(size_.y,_window.y))
	if need != _window or _targets.is_empty():
		_standing = []
		for key: String in PICTURES+["seen","wall_seen","sheen_before"]:
			var old: RID = _targets.get(key,RID())
			_targets[key] = _texture(need+Vector2i.ONE*20 if key.begins_with("wall") else need,RenderingDevice.DATA_FORMAT_R32_UINT if key.ends_with("seen") else RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT if key in ["wall","way"] else RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT)
			if key.ends_with("seen") or key == "sheen_before":
				if old.is_valid(): _device.free_rid(old)
				if key == "sheen_before": _device.texture_clear(_targets[key],Color(0,0,0,0),0,1,0,1)
				continue
			_views[key].texture_rd_rid = _targets[key]
			if old.is_valid(): _device.free_rid(old)          # after the view has let go of it
			material.set_shader_parameter(key,_views[key])
			_post.material_.set_shader_parameter(key,_views[key])
		if _targets.has("kept"): _device.free_rid(_targets.kept)
		_targets.kept = _texture(need/8+Vector2i.ONE,RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT)
		_device.texture_clear(_targets.kept,Color(0,0,0,0),0,1,0,1)
		if _list.is_valid(): _device.free_rid(_list)
		_list = _device.storage_buffer_create(16+(need.x+7)/8*((need.y+7)/8)*8)
		_window = need
	if not _tiles_ready:
		for key: String in ["tile_colour","tile_place"]:
			_targets[key] = _texture(Vector2i(TILES,TILES),RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT)
	# Keep easing while playing or panning. A different proposal (or a return
	# to Current) must not inherit another picture's lamps, even off-camera.
	var reset := not _tiles_ready or _tile_world != generation or _tile_preview != preview
	if reset:
		for key: String in ["tile_colour","tile_place"]:
			_device.texture_clear(_targets[key],Color(0,0,0,0),0,1,0,1)
		_tile_world = generation
		_tile_preview = preview
		_tiles_ready = true
	var area_on := float(how.area) > 0.0
	var tier := clampi(int(how.volume)-int(not how.fine),0,2)
	# The coarse textures are bound even while nothing uses them, so that one shader serves every setting.
	_field.fit(_window,tier)
	if _air.outgrown(_window,tier):
		_air_view.texture_rd_rid = RID()
		_sight_view.texture_rd_rid = RID()
		_air.fit(_window,tier)
		_air_view.texture_rd_rid = _air.air()
		_sight_view.texture_rd_rid = _air.sight()
		_look_key = []
	var layered := area_on and float(how.layers) > 0.0
	_rear_field.fit(_window,maxi(tier-1,0))
	if actors.outgrown(_window) or actors._bins != BINS[level]:
		if actors.outgrown(_window): _outline_view.texture_rd_rid = RID()
		actors.fit(_window,BINS[level],Emitters.STATIONS)
		_outline_view.texture_rd_rid = actors.textures.outline
	var about := (_window+Vector2i.ONE*512)/8
	if about != _round_size:
		for rid: RID in _round.values(): _device.free_rid(rid)
		for name_: String in ["glow","veil","rear"]: _round[name_] = _rear_field._new(about)
		_round_size = about
	var set_: Array[RDUniform] = []
	var inputs := [RenderingServer.texture_get_rd_texture(source),RenderingServer.texture_get_rd_texture(looks) if layers & 1 else _blank,RenderingServer.texture_get_rd_texture(lut),_kinds]
	for rid: RID in rear: inputs.append(RenderingServer.texture_get_rd_texture(rid) if rid.is_valid() else _blank)
	for i: int in inputs.size():
		if not (inputs[i] as RID).is_valid():
			_shadow_before = null     # missed this frame's publication
			return
		var u := RDUniform.new()
		u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; u.binding = i if i < 4 else i+5
		u.add_id(_sampler); u.add_id(inputs[i]); set_.append(u)
	for i: int in 8:
		var u := RDUniform.new()
		u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE; u.binding = 4+i if i < 5 else 8+i
		u.add_id(_targets[["cue","lit","way","tile_colour","tile_place","wall","skin","wall_skin"][i]]); set_.append(u)
	if _bins != BINS[level] or not _targets.has("rays"):
		var old: RID = _targets.get("rays",RID())
		_targets.rays = _texture(Vector2i(BINS[level],Emitters.STATIONS),RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT)
		if old.is_valid(): _device.free_rid(old)
		old = _targets.get("rays_brief",RID())
		_targets.rays_brief = _texture(Vector2i(BINS[level]/16+BINS[level]/64+BINS[level]/256,Emitters.STATIONS),RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT)
		if old.is_valid(): _device.free_rid(old)
		_bins = BINS[level]
		_shadow_before = null
	var shapes: RID = RenderingServer.texture_get_rd_texture(outlines) if outlines.is_valid() else RID()
	var loose := int(shapes.is_valid())
	if loose == 0: shapes = _clear
	# The SubViewport may still show the previous draw when compute starts.
	# Expire the swept area again when this frame's draw first becomes readable.
	var identity := [generation,preview,play_preview,extent,_bins]
	# A borrowed Play texture has no accepted-patch history. Its owner can
	# edit it in place, so its RID alone cannot certify an unchanged frame.
	if identity != _shadow_world or play_preview != 0 or (shapes != _shadow_shapes and motion.is_empty()):
		_shadow_before = null
	if placed.rays != 0:
		changes.append_array(_prior_motion)
		changes.append_array(motion)
	_prior_motion = motion
	_shadow_world = identity
	_shadow_shapes = shapes
	shadow_mask = Emitters.changed(_shadow_before,placed,changes,_bins)
	var dirty := Emitters.places(shadow_mask)
	shadow_slots = Emitters.places(placed.rays).size()
	shadow_rows = dirty.size()
	for slot: int in dirty: shadow_counts[slot] += 1
	shadow_total += shadow_rows
	var stirred := Emitters.stirred(_shadow_before,placed)
	if stirred != 0 and stirred != Emitters.ALL:
		var was: PackedByteArray = _shadow_before.lamps.to_byte_array()
		_device.buffer_update(_gone,0,was.size(),was)
	_shadow_before = placed
	var lights := placed.bytes(dirty,casters if float(how.cast) > 0.0 else [])
	_device.buffer_update(_placed,0,lights.size(),lights)
	lights = extra.to_byte_array()
	var bodies := casters.filter(func(c: Dictionary) -> bool: return c.get("body",true)).size() if float(how.cast) > 0.0 else 0
	lights.append_array(PackedInt32Array([bodies,0,0,0]).to_byte_array())
	var moving := actors.moved(casters if float(how.cast) > 0.0 else [])
	_device.buffer_update(_more,0,lights.size(),lights)
	_device.buffer_update(_calls,0,16,PackedInt32Array(NO_CALLS).to_byte_array())
	_device.buffer_update(_list,0,16,PackedInt32Array([0,0,0,0]).to_byte_array())
	for row: Array in [[17,_targets.rays],[21,shapes]]:
		var u := RDUniform.new()
		u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; u.binding = row[0]
		u.add_id(_sampler); u.add_id(row[1]); set_.append(u)
	for row: Array in [[19,_targets.beam],[20,_targets.aux],[22,_targets.seen],[23,_targets.wall_seen]]:
		var u := RDUniform.new()
		u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE; u.binding = row[0]
		u.add_id(row[1]); set_.append(u)
	var hung := RDUniform.new()
	hung.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER; hung.binding = 18
	hung.add_id(_placed); set_.append(hung)
	# What was worked out for a cell holds only while the window stands where it stood, over the same planes.
	var stands := [origin,size_,extent,layers,dress,generation,preview,looks,lut]
	var fresh: bool = reset or frames < 4 or stands != _standing
	var wall_moved: bool = wall_origin != _wall_stood
	_standing = stands
	_wall_stood = wall_origin
	var bytes := carried.to_byte_array()
	_device.buffer_update(_carried,0,bytes.size(),bytes)
	var held := RDUniform.new()
	held.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER; held.binding = 16
	held.add_id(_carried); set_.append(held)
	var told := RDUniform.new()
	told.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER; told.binding = 45
	told.add_id(_more); set_.append(told)
	set_.append_array(CyberRadianceField.bind([[37,_targets.rays_brief,_sampler],[38,actors.textures.brief,_sampler],[39,_field.blue(),_field.linear()],[40,_rear_field.blue(),_rear_field.linear()],
		[41,_targets.lean_a],[42,_targets.lean_b],[43,_targets.gloss],[44,_targets.film],[46,_surfaces,_sampler],[47,actors.textures.glow,_sampler],[48,_targets.sheen],[49,_targets.sheen_before,_sampler]]))
	set_.append(actors._buffer(50,actors._boxes))
	set_.append(actors._buffer(51,_list))
	set_.append_array(CyberRadianceField.bind([[24,_field.textures.glow0],[25,_field.textures.veil0],[26,_field.field(),_field.linear()],[27,_field.way(),_field.linear()],
		[28,actors.textures.outline,_sampler],[29,actors.textures.map,_sampler],[30,_rear_field.textures.glow0],[31,_rear_field.textures.veil0],
		[32,_rear_field.field(),_rear_field.linear()],[33,_rear_field.way(),_rear_field.linear()],[34,_round.glow],[35,_round.veil],[36,_round.rear]]))
	var bound := UniformSetCacheRD.get_cache(_shader,0,set_)
	# What this pass costs, from the frames the GPU has finished. Read by the Lighting panel.
	_read_pass_times()
	_device.capture_timestamp("light begin")
	var plain_sheet: RID = RenderingServer.texture_get_rd_texture(sheet) if sheet.is_valid() else _blank
	var plain_detail: RID = RenderingServer.texture_get_rd_texture(detail) if detail.is_valid() else _blank
	actors.run(casters if float(how.cast) > 0.0 else [],plain_sheet,plain_detail,origin,_placed,placed.count(),_sampler)
	if _profile_pass: _device.capture_timestamp("light actor")
	var list := _device.compute_list_begin()
	if shadow_rows > 0 or placed.bolted != 0:
		var ray_set: Array[RDUniform] = []
		for row: Array in [[0,inputs[0]],[1,_kinds],[2,shapes]]:
			var u := RDUniform.new()
			u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; u.binding = row[0]
			u.add_id(_sampler); u.add_id(row[1]); ray_set.append(u)
		var target := RDUniform.new()
		target.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE; target.binding = 3
		target.add_id(_targets.rays); ray_set.append(target)
		var held_lights := RDUniform.new()
		held_lights.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER; held_lights.binding = 4
		held_lights.add_id(_placed); ray_set.append(held_lights)
		ray_set.append_array(CyberRadianceField.bind([[5,_targets.rays_brief]]))
		_device.compute_list_bind_compute_pipeline(list,_rays_pipeline)
		_device.compute_list_bind_uniform_set(list,UniformSetCacheRD.get_cache(_rays,0,ray_set),0)
		if placed.bolted != 0:
			var mounts := PackedInt32Array([extent.x,extent.y,_bins,loose,0,0,0,0]).to_byte_array()
			_device.compute_list_set_push_constant(list,mounts,mounts.size())
			_device.compute_list_dispatch(list,1,1,1)
			_device.compute_list_add_barrier(list)
		if shadow_rows > 0:
			for step_: int in [1,2]:      # the rays, then the short account of them
				var reach := PackedInt32Array([extent.x,extent.y,_bins,loose,step_,0,0,0]).to_byte_array()
				_device.compute_list_set_push_constant(list,reach,reach.size())
				_device.compute_list_dispatch(list,((_bins if step_ == 1 else _bins/16+_bins/64+_bins/256)+63)/64,shadow_rows,1)
				_device.compute_list_add_barrier(list)
	if _profile_pass:
		_device.compute_list_end()
		_device.capture_timestamp("light shadow")
		list = _device.compute_list_begin()
	# The light stage also says which cells are Play and which are dressing, so it runs without lamps too.
	# The field is worked out every other frame while the window stands and nothing loose moves, and the steadying below bridges
	# the one between. Fine air follows every frame.
	var work_field := area_on and (fresh or tier > 1 or not motion.is_empty() or frames % 2 == 0)
	# The rear field takes the frames between, so neither frame carries both, and every fourth when cells are hardly a pixel.
	var work_rear := layered and (fresh or (frames % 2 == 1 if how.fine else frames % 4 == 1))
	for stage: int in ([0]+([3] if layers & 8 else [])+[1,4]+([5] if work_field else [])+([6] if work_field or work_rear else [])+([7] if work_rear else [])+[2]):
		if stage == 2 and (work_field or work_rear):
			_device.compute_list_end()
			if _profile_pass: _device.capture_timestamp("light medium")
			if work_field: _field.run(origin,size_,0.0 if reset else clampf(float(how.steady),0.0,1.0)*(0.85 if casters.is_empty() else 0.55),40.0+260.0*float(how.carry),reset,_round.glow,_round.veil)
			if work_rear: _rear_field.run(origin,size_,0.0 if reset else clampf(float(how.steady),0.0,1.0)*0.85,40.0+260.0*float(how.carry),reset,_round.rear,_blank)
			if _profile_pass: _device.capture_timestamp("light area")
			list = _device.compute_list_begin()
		if stage == 2: _who_is_awake(list,origin,size_,fresh or stirred == Emitters.ALL or moving < 0,level,stirred,moving,how,area_on,layered,carried)
		_device.compute_list_bind_compute_pipeline(list,_pipelines[stage])
		_device.compute_list_bind_uniform_set(list,bound,0)
		var area := size_+Vector2i.ONE*19 if stage == 3 else size_
		var push := PackedInt32Array([origin.x,origin.y,area.x,area.y,extent.x,extent.y,stage,layers]).to_byte_array()
		push.append_array(PackedFloat32Array([torch.x,torch.y,float(how.torch),float(how.shadow)]).to_byte_array())
		push.append_array(PackedInt32Array([wall_origin.x,wall_origin.y]).to_byte_array())
		push.append_array(PackedFloat32Array([0.22 if frames > 3 and not reset else 1.0,_clock()]).to_byte_array())
		push.append_array(PackedInt32Array([2 if reset and stage in [4,5] else int(fresh or (stage == 3 and wall_moved)),frames,(_rear_field.medium if stage == 7 else _field.medium) if area_on else 0,_field.probe | _rear_field.probe << 8]).to_byte_array())
		push.append_array(PackedFloat32Array([float(how.area),float(how.soft),origin.x-_lit_origin.x,origin.y-_lit_origin.y,float(how.bounce),float(how.living),float(how.layers) if area_on else 0.0,float(how.cast)]).to_byte_array())
		push.append_array(PackedInt32Array([dress.x,dress.y,level,loose]).to_byte_array())
		if stage == 2: _lit_origin = origin
		_device.compute_list_set_push_constant(list,push,push.size())
		var across := size_/16+Vector2i.ONE*2 if stage == 1 else (size_+Vector2i.ONE*(_field.medium-1))/_field.medium if stage == 5 else (size_+Vector2i.ONE*512)/8 if stage == 6 else (size_+Vector2i.ONE*(_rear_field.medium-1))/_rear_field.medium if stage == 7 else area
		for again: int in (_again if stage in [2,4] else 1):
			if stage == 2: _device.compute_list_dispatch_indirect(list,_calls,0)
			else: _device.compute_list_dispatch(list,(across.x+7)/8,(across.y+7)/8,1)
		_device.compute_list_add_barrier(list)
		if _profile_pass and stage not in [2,5,6,7] and (stage != 0 or not layers & 8):
			_device.compute_list_end()
			_device.capture_timestamp("light tile" if stage == 1 else "light gas" if stage == 4 else "light surface")
			list = _device.compute_list_begin()
	_device.compute_list_end()
	_device.texture_copy(_targets.sheen,_targets.sheen_before,Vector3.ZERO,Vector3.ZERO,Vector3(size_.x,size_.y,1),0,0,0,0)
	if _profile_pass: _device.capture_timestamp("light light")
	if uses_air(how) and depth.solid_rid().is_valid():
		var seen_by_air := {"ground":depth.solid_rid(),"pieces":shapes,"passage":RenderingServer.texture_get_rd_texture(passage),"beam":_targets.beam,
			"glow":_field.textures.glow0,"field":_field.field(),"rear":_rear_field.field(),"rear_probe":_rear_field.probe,"layered":float(layered),"nearest":_sampler,"linear":_field.linear()}
		var air_push := {"origin":origin,"size":size_,"world":extent,"loose":loose,"medium":_field.medium,"probe":_field.probe,"clock":_clock(),
			"keep":0.0 if reset else clampf(float(how.steady),0.0,1.0)*0.9,"aim":clampf(float(how.aim),0.0,1.0),"noise":minf(float(how.drift),1.0),
			"settle":float(how.settle),"lit":float(how.area),"moved":Vector2i.ZERO}
		var key := [origin,size_,extent,ground_serial,_window]
		if key != _look_key or not motion.is_empty() or _look_moved:
			_air.look(seen_by_air,air_push)
			_look_moved = not motion.is_empty()    # the outlines are drawn after this pass reads them, so look once more
			_look_key = key
		_air.breathe(seen_by_air,air_push)
	_device.capture_timestamp("light end")


# The blocks whose light is worked out in this frame, see light_awake.compute.txt.
func _who_is_awake(list: int, origin: Vector2i, size_: Vector2i, fresh: bool, level: int, stirred: int, moving: int, how: Dictionary, area_on: bool, layered: bool, worn: PackedFloat32Array) -> void:
	var set_ := CyberRadianceField.bind([[0,_targets.seen],[1,_targets.kept],[4,_targets.rays_brief,_sampler],[5,_field.field(),_field.linear()],[6,_rear_field.field(),_rear_field.linear()]])
	for row: Array in [[2,_placed],[3,actors._boxes],[7,_calls],[8,_list],[9,_gone]]: set_.append(actors._buffer(row[0],row[1]))
	_device.compute_list_bind_compute_pipeline(list,_awake_pipeline)
	_device.compute_list_bind_uniform_set(list,UniformSetCacheRD.get_cache(_awake,0,set_),0)
	# Glowing things as separate lamps, lamps that machines carry and the light at the cursor say nothing of when they move.
	var restless := not area_on or float(how.torch) > 0.0 or (worn.size() > 0 and worn[0] > 0.0)
	var push := PackedInt32Array([origin.x,origin.y,size_.x,size_.y,frames,1 if fresh else 2 if restless else 0,level,_bins,stirred,moving,shadow_mask & 0xFFFFFFFF,(shadow_mask >> 32) & 0xFFFFFFFF]).to_byte_array()
	push.append_array(PackedFloat32Array([float(how.soft),float(how.cast),float(_field.probe) if area_on else 0.0,float(_rear_field.probe) if layered else 0.0]).to_byte_array())
	_device.compute_list_set_push_constant(list,push,push.size())
	var across := (size_+Vector2i.ONE*7)/8             # the last block of a row may be cut off by the window
	_device.compute_list_dispatch(list,(across.x+7)/8,(across.y+7)/8,1)
	_device.compute_list_add_barrier(list)


static func uses_air(how: Dictionary) -> bool:
	return float(how.air) > 0.0 or float(how.depth) > 0.0 or float(how.ground) > 0.0 or float(how.rim) > 0.0 or float(how.motes) > 0.0 or int(how.show) == 3 or (float(how.mode) > 0.0 and float(how.select) > 0.0)


# What the last step needs to know about depth: how far back each layer hangs, and where the pilot is.
func _show_depth(planes: Dictionary) -> void:
	var on := uses_air(settings) and depth.solid_texture() != null
	material.set_shader_parameter("air_on",on)
	if not on: return
	material.set_shader_parameter("air_map",_air_view)
	material.set_shader_parameter("actor_map",_outline_view)
	material.set_shader_parameter("how_cast",float(settings.cast) if _outline_view.texture_rd_rid.is_valid() else 0.0)
	material.set_shader_parameter("sight_map",_sight_view)
	material.set_shader_parameter("ground_map",depth.solid_texture())
	material.set_shader_parameter("passage_map",depth.passage_texture())
	material.set_shader_parameter("ground_known",depth.source != "none")
	material.set_shader_parameter("air_grain",float(_air.grain))
	for key: String in ["air","depth","ground","rim","select"]: material.set_shader_parameter("how_"+key,float(settings[key]))
	material.set_shader_parameter("how_mode",int(settings.mode))
	material.set_shader_parameter("how_style",int(settings.style))
	material.set_shader_parameter("air_tint",Vector3(settings.tint_r,settings.tint_g,settings.tint_b))
	var back := Vector3(0.22,0.5,1.0)
	if planes.has("scripted"): back.x = clampf(0.10+float(planes.scripted.get("depth",0.15))*0.9,0.10,1.0)
	if planes.has("effects"): back.y = clampf(0.22+float(planes.effects.get("depth",0.35))*0.9,back.x+0.12,1.2)
	back.z = back.y+0.45
	material.set_shader_parameter("layer_back",back)
	var pilot := Rect2()
	var overlay: Control = host.physical_actor_overlay
	if is_instance_valid(overlay) and overlay.visible:
		var seen: Array = overlay.presentation_bounds(1)
		if not seen.is_empty(): pilot = seen[0]
	material.set_shader_parameter("pilot",Vector4(pilot.get_center().x,pilot.get_center().y,maxf(pilot.size.x,pilot.size.y)*0.5,1.0) if pilot.has_area() else Vector4.ZERO)


func _read_pass_times() -> void:
	var start := -1
	var last := -1
	var times: Dictionary
	for i: int in _device.get_captured_timestamps_count():
		var label := _device.get_captured_timestamp_name(i)
		if label == "light begin":
			start = _device.get_captured_timestamp_gpu_time(i)
			last = start
			if _profile_pass: times = {"gpu_frame":_device.get_captured_timestamps_frame()}
		elif start >= 0 and label == "light end":
			var end := _device.get_captured_timestamp_gpu_time(i)
			pass_ms = (end-start)/1000000.0
			if _profile_pass:
				times.air_ms = (end-last)/1000000.0
				times.total_ms = pass_ms
				if times.size() >= 9: pass_breakdown = times
			start = -1
		elif start >= 0 and _profile_pass and label.begins_with("light "):
			var next := _device.get_captured_timestamp_gpu_time(i)
			times[label.trim_prefix("light ")+"_ms"] = (next-last)/1000000.0
			last = next
