extends Control
## Loose pieces drawn by the World's own material programme. Grain, courses and
## looks are read at the cell each piece was authored at, so a beam keeps its
## finish through any number of cuts, and a face a cut exposed shows bare matter.
## Pictures only: it reads detached completed rows and gives nothing back.
const PieceShader = preload("res://scripts/workbench_piece_shader.gd")
const MAX_TRAVEL := 8.0          # cells a turn; the same limits as workbench_actor_interpolation.gd
const MAX_TURN := PI*0.5
var host: Control
var front_plane := false # Shares arriving light. Only Play provides the moving shadow masks.
var between_turns := true        # draw between two completed turns, one turn behind. Off draws the last completed pose
var _shader: Shader
var _start_cells: ImageTexture
var _start_looks: ImageTexture
var _shading: ImageTexture
var _pieces := {}                # id -> {node, mat, tex, rev, from, to, size}
var uploads := 0
var upload_bytes := 0
var _profile_pass := OS.get_environment("LEDGER") == "1"
var piece_upload_usec := 0
# Last measured draw of the silhouette viewport. A held viewport can reuse this sample.
var caster_ms: float:
	get:
		if not _profile_pass or _casters == null: return -1.0
		return RenderingServer.viewport_get_measured_render_time_gpu(_casters.get_viewport_rid())
var caster_draws := 0
var _changes: Array[Rect2i] = []
var _caster_frame := -1
# Decorative layers observe the very same interpolated pose as the Play sheet.
var rear_sections: Array[Node2D] = []
var _publication := -1
var _first_draw := -1
var _drawn_turn := -1
var _period_usec := 0.0

# A depth cue shared by all the falling layers. Use the same immutable
# silhouettes and interpolated poses as Play, including holes and splits.
# This viewport is never read back or given to the mechanical owner.
var _casters: SubViewport
var _ink: ShaderMaterial
var _strength := -1.0
var _lighting := {}
var _lighting_revision := 0


func begin_rear_shadows(extent: Vector2i) -> Texture2D:
	end_rear_shadows()
	if not ready_to_draw(): return null
	_casters = SubViewport.new()
	_casters.world_2d = World2D.new()
	_casters.disable_3d = true
	_casters.size = extent
	_casters.transparent_bg = true
	_casters.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_casters)
	if _profile_pass: RenderingServer.viewport_set_measure_render_time(_casters.get_viewport_rid(),true)
	_ink = ShaderMaterial.new()
	_ink.shader = preload("res://shaders/strata_caster.gdshader")
	_ink.set_shader_parameter("optics",CyberMaterialOptics.texture())
	for p: Dictionary in _pieces.values(): _add_caster(p)
	return _casters.get_texture()


func end_rear_shadows() -> void:
	if _casters == null: return
	for p: Dictionary in _pieces.values(): p.erase("caster")
	_changes.assign([Rect2i(Vector2i.ZERO,_casters.size)])
	_casters.queue_free()
	_casters = null
	_ink = null
	_strength = -1.0
	_caster_frame = -1


# The same silhouettes for lights an author placed, whether or not any back wall can fall.
func silhouettes(extent: Vector2i) -> Texture2D:
	if _pieces.is_empty(): return null
	if _casters == null: begin_rear_shadows(extent)
	if _casters == null: return null
	return _casters.get_texture()


func take_shadow_changes() -> Array[Rect2i]:
	var changes := _changes
	_changes = []
	return changes


# Record damage in World space even outside the view. Bound storage while
# the light pass is hidden. One last draw also clears a retired silhouette.
func _damage(area: Rect2i) -> void:
	if _caster_frame != Engine.get_frames_drawn():
		_casters.render_target_update_mode = SubViewport.UPDATE_ONCE
		_caster_frame = Engine.get_frames_drawn()
		caster_draws += 1
	if _changes.size() < 512: _changes.append(area)
	elif _changes.size() == 512: _changes.append(Rect2i(Vector2i.ZERO,_casters.size))


func _move_caster(p: Dictionary, pose: Transform2D) -> void:
	var bounds: Rect2 = pose*Rect2(Vector2.ZERO,p.tex.get_size())
	var area := Rect2i(Vector2i(bounds.position.floor()),Vector2i(bounds.end.ceil()-bounds.position.floor())).grow(1)
	if p.has("bounds") and p.bounds != area: _damage(p.bounds)
	_damage(area)
	p.bounds = area
	p.caster.transform = pose


func _add_caster(p: Dictionary) -> void:
	var caster := Sprite2D.new()
	caster.texture = p.tex
	caster.centered = false
	caster.material = _ink
	caster.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_casters.add_child(caster)
	p.caster = caster
	_move_caster(p,p.get("drawn",p.to))


# Called once, before Structures takes the World, while every member is still in place.
func adopt_start(world: Object, extent: Vector2i, cells: PackedByteArray) -> void:
	_start_cells = ImageTexture.create_from_image(Image.create_from_data(extent.x,extent.y,false,Image.FORMAT_RGBA8,cells))
	var looks: PackedByteArray = world.copy_finish_plane() if world.get_finish_revision() > 0 else PackedByteArray()
	_start_looks = ImageTexture.create_from_image(Image.create_from_data(extent.x,extent.y,false,Image.FORMAT_R8,looks)) if looks.size() == extent.x*extent.y else null

# Windows without a working OpenGL driver draws through ANGLE, which rewrites each
# shader for Direct3D. A second palette programme took it from half a minute to more
# than a minute, inside one frame. Pieces keep the plain pictures there.
static func translated() -> bool:
	return CyberPaletteShader.uses_bounded_crossfade()

# False when the World's programme cannot be adapted, or would cost too much to
# compile here. The caller then keeps its own pictures.
func ready_to_draw() -> bool:
	if translated(): return false
	if _shader == null:
		var code: String = PieceShader.code()
		if code.is_empty(): return false
		_shader = Shader.new()
		_shader.code = code
	return host.world_shader is ShaderMaterial

# Drawing the first loose piece compiles its shader, a third of a second on a
# fresh start. Draw a clear speck ahead of time, while nothing is moving yet.
func warm() -> void:
	if _speck != null or not ready_to_draw(): return
	_speck = _new_piece(0).node
	var empty := Image.create_empty(2,2,false,Image.FORMAT_RGBA8)
	_speck.texture = ImageTexture.create_from_image(empty)
	(_speck.material as ShaderMaterial).set_shader_parameter("piece_cells",_speck.texture)
	(_speck.material as ShaderMaterial).set_shader_parameter("piece_size",Vector2i(2,2))
	get_tree().create_timer(0.5).timeout.connect(_speck.queue_free)
var _speck: Sprite2D


func clear() -> void:
	_publication = -1
	_first_draw = -1
	_drawn_turn = -1
	end_rear_shadows()
	for piece: Dictionary in _pieces.values(): piece.node.queue_free()
	_pieces.clear()
	_lighting.clear()

func _new_piece(id: int) -> Dictionary:
	if _shading == null: _shading = ImageTexture.create_from_image(CyberMaterialShading.create_image())
	var mat := ShaderMaterial.new(); mat.shader = _shader
	var world: ShaderMaterial = host.world_shader
	for key: String in ["material_lut","material_program_lut","material_lut_size","finish_lut","world_size_px"]: mat.set_shader_parameter(key,world.get_shader_parameter(key))
	mat.set_shader_parameter("shading",_shading)
	mat.set_shader_parameter("optics",CyberMaterialOptics.texture())
	var node := Sprite2D.new(); node.centered = false; node.material = mat; node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(node)
	return {"id":id,"node":node,"mat":mat,"tex":null,"rev":[],"from":Transform2D.IDENTITY,"to":Transform2D.IDENTITY,"turn":-1}

# rows: material.presentation_bodies() with "render_cells" added. turn: completed_intervals.
func publish(rows: Array, turn: int) -> void:
	_publication = turn
	var live := {}
	for row: Dictionary in rows:
		var id := int(row.id); live[id] = true
		var p: Dictionary = _pieces.get(id,{})
		if p.is_empty(): p = _new_piece(id); _pieces[id] = p
		var pose := Transform2D(float(row.rotation),Vector2(row.position_x,row.position_y))
		# A recycled handle or a cut that changes the source lattice cannot
		# interpolate the new silhouette from the previous body's transform.
		var same: bool = p.turn == turn-1 and not p.rev.is_empty() and p.rev[0] == row.generation \
			and p.rev[2] == row.width and p.rev[3] == row.height and p.rev[4] == row.get("authored_origin")
		p.from = p.to if same else pose
		p.to = pose; p.turn = turn
		if p.from.origin.distance_to(pose.origin) > MAX_TRAVEL or absf(angle_difference(p.from.get_rotation(),pose.get_rotation())) > MAX_TURN: p.from = pose
		var rev := [row.generation,row.material_revision,row.width,row.height,row.get("authored_origin")]
		if p.rev == rev: continue
		var start := Time.get_ticks_usec() if _profile_pass else 0
		var size_ := Vector2i(row.width,row.height)
		var image := Image.create_from_data(size_.x,size_.y,false,Image.FORMAT_RGBA8,row.render_cells)
		if p.tex != null and Vector2i(p.tex.get_size()) == size_: p.tex.update(image)
		else:
			p.tex = ImageTexture.create_from_image(image); p.node.texture = p.tex
			p.mat.set_shader_parameter("piece_cells",p.tex); p.mat.set_shader_parameter("piece_size",size_)
			if _casters != null:
				if p.has("caster"): p.caster.texture = p.tex
				else: _add_caster(p)
		if _profile_pass: piece_upload_usec += Time.get_ticks_usec()-start
		if p.has("caster"): _move_caster(p,p.caster.transform)
		uploads += 1
		upload_bytes += row.render_cells.size()
		p.rev = rev
		var placed: bool = row.has("authored_origin") and _start_cells != null
		p.mat.set_shader_parameter("piece_placed",placed)
		p.mat.set_shader_parameter("piece_origin",row.authored_origin if placed or front_plane else Vector2i.ZERO)
		p.mat.set_shader_parameter("start_cells",_start_cells)
		p.mat.set_shader_parameter("finish_texture",_start_looks); p.mat.set_shader_parameter("finish_enabled",placed and _start_looks != null)
	for id: int in _pieces.keys():
		if not live.has(id):
			if _pieces[id].has("caster"):
				_damage(_pieces[id].bounds)
				_pieces[id].caster.hide()
				_pieces[id].caster.queue_free()
			_pieces[id].node.hide()
			_pieces[id].node.queue_free()
			_pieces.erase(id)

# Once a drawn frame. No canvas command is rebuilt: a node transform and two uniforms a piece.
func frame(mapping: Transform2D, running: bool) -> void:
	var u := Engine.get_physics_interpolation_fraction() if running and between_turns else 1.0
	# A loaded structure can finish one interval across several physics
	# callbacks. The engine fraction then wraps in the middle of a pose,
	# making a rotating slab alternate between a lurch and a near stop.
	# Interpolate only across the interval that was actually published.
	if not rear_sections.is_empty():
		if not running or not between_turns or _publication<0:
			_drawn_turn = _publication
			_first_draw = -1
		else:
			var now := Time.get_ticks_usec()
			if _publication != _drawn_turn:
				var cadence := 1000000.0 / Engine.physics_ticks_per_second
				if _first_draw>=0 and _publication==_drawn_turn+1:
					cadence = maxf(cadence,float(now-_first_draw))
				_period_usec = cadence
				_drawn_turn = _publication
				_first_draw = now
			# A pause already showed the last pose. Never wind it back.
			u = 1.0 if _first_draw<0 else minf(1.0,(now-_first_draw)/_period_usec)
	var relief: Variant = host.get("material_relief")
	var shown: bool = is_instance_valid(relief) and relief.visible
	if not front_plane and is_instance_valid(relief): relief.loose_pieces = self
	var arriving: Dictionary = relief.arriving_light() if shown else {}
	# Bind the shared light maps only when they change. Uploading pixels
	# into the same texture doesn't require rebinding it on every shard.
	var lighting := {"piece_lamps":not arriving.is_empty()}
	for key: String in ["relief","surface","light","ambient","shadow"]:
		lighting["piece_"+key] = float(relief.settings[key]) if shown else (1.0 if key == "ambient" else 0.0)
	if int(relief.settings.show) in [2,4] if shown else false:
		lighting["piece_light"] = 0.0
	var marks: int = int(relief.settings.mode) if shown else 0
	lighting["piece_rim"] = float(relief.settings.rim) if shown else 0.0
	lighting["piece_gloss"] = float(relief.settings.gloss) if shown else 0.0
	if shown: lighting["surfaces"] = relief.material.get_shader_parameter("surfaces")
	lighting["piece_mark"] = (5 if marks == 4 else 0) if front_plane else marks if marks in [1,4] else 0
	lighting["piece_select"] = float(relief.settings.select) if shown else 0.0
	if shown and int(relief.settings.show) in [2,4]: lighting["piece_rim"] = 0.0
	for key: String in ["lit","way","lean_a","lean_b","window_origin","window_size"]:
		if arriving.has(key): lighting["piece_"+key] = arriving[key]
	if lighting != _lighting:
		_lighting = lighting
		_lighting_revision += 1
	for layer: Node2D in rear_sections: layer.light(lighting.piece_light if lighting.piece_lamps else 0.0)
	if _ink != null and _strength != lighting.piece_shadow:
		_strength = lighting.piece_shadow
		_ink.set_shader_parameter("strength",_strength)
		_casters.render_target_update_mode = SubViewport.UPDATE_ONCE
	for p: Dictionary in _pieces.values():
		var a: Transform2D = p.from; var b: Transform2D = p.to
		var pose := Transform2D(lerp_angle(a.get_rotation(),b.get_rotation(),u),a.origin.lerp(b.origin,u)) if u < 1.0 else b
		p.node.transform = mapping*pose
		for layer: Node2D in rear_sections: layer.follow(p.id,pose)
		if not p.has("drawn") or p.drawn != pose:
			p.drawn = pose
			if _casters != null: _move_caster(p,pose)
			p.mat.set_shader_parameter("pose_origin",pose.origin)
			p.mat.set_shader_parameter("pose_axis",pose.x)
		if p.get("light_revision",-1) != _lighting_revision:
			for key: String in _lighting: p.mat.set_shader_parameter(key,_lighting[key])
			p.light_revision = _lighting_revision
