class_name CyberPhysicalActorOverlay
extends Control

# Filled polygons use the actual rectangle or circle shape and the bridge's
# authoritative physics transform. This node owns no gameplay or collision.
const PresentationBounds = preload("res://scripts/actor_presentation_bounds.gd")
const CableArt = preload("res://scripts/cableworks_art.gd")
var _cable_art: RefCounted
var outlines: bool = true
var _parts: Array = []
var source_origin: Vector2 = Vector2.INF
var equipment_markers: Dictionary = {}
var actor_labels: Dictionary = {}
var _origin: Vector2 = Vector2.ZERO
var _view_size: Vector2 = Vector2.ONE
var _water_layer: CyberPhysicalActorOverlay = null
var _water_state: Dictionary = {}
var _is_water_layer: bool = false
# Painted machines (actor_art.gd) stand in for the bare shapes wherever a skin exists. "Plain" shows the real colliders.
var host: Node = null
var painted: bool = OS.get_environment("CYBERSAND_MACHINE_ART") != "plain"
var contact_shadows: bool = true
var art: CyberActorArt = null
const WATER_COMPOSITION_SHADER = preload("res://shaders/workbench_water_actor_composition.gdshader")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func present(parts: Array, origin: Vector2, view_size: Vector2i, content: Rect2, water_state: Variant = null) -> void:
	_parts = parts.duplicate(true)
	_origin = origin
	_view_size = Vector2(view_size)
	position = content.position
	size = content.size
	visible = not _parts.is_empty() or source_origin.is_finite() or not equipment_markers.is_empty()
	var water_parts: Array = []
	if not _is_water_layer and (not _water_state.is_empty() or (water_state is Dictionary and not water_state.is_empty())):
		for part: Dictionary in _parts:
			if part.get("water_composed", false) and _may_draw_part(part): water_parts.append(part)
	if water_state is Dictionary:
		# Bind only for this submission's drawable Water parts. A camera change
		# re-evaluates them against its own mapping before any polygon is drawn.
		set_water_composition(water_state if not water_parts.is_empty() else {})
	if not _is_water_layer and _water_layer != null and not _water_state.is_empty():
		_water_layer.outlines = outlines
		var shader: ShaderMaterial = _water_layer.material
		shader.set_shader_parameter("world_origin", _origin)
		shader.set_shader_parameter("view_size", _view_size)
		shader.set_shader_parameter("overlay_size", size.max(Vector2.ONE))
		_water_layer.present(water_parts, origin, view_size, Rect2(Vector2.ZERO, size))
	_present_art()
	queue_redraw()


# The Lighting panel's switches. A test or a recording that needs the bare shapes sets CYBERSAND_MACHINE_ART=plain.
func show_machines(as_painted: bool, contact: bool) -> void:
	painted = as_painted and OS.get_environment("CYBERSAND_MACHINE_ART") != "plain"
	contact_shadows = contact
	_present_art()
	queue_redraw()


func _present_art() -> void:
	if _is_water_layer: return
	var wanted := painted and _parts.any(func(part: Dictionary) -> bool: return CyberActorArt.paints(str(part.get("model",""))))
	if not wanted:
		if art != null and art.visible:
			art.present([],_origin,_view_size,size,{})
			art.hide()
		return
	if art == null:
		art = CyberActorArt.new()
		add_child(art)
	art.show()
	art.shadows = 1.0 if contact_shadows else 0.0
	var scene := {}
	var world: ShaderMaterial = host.world_shader if host != null else null
	if world != null and world.get_shader_parameter("current_world_texture") is Texture2D:
		scene = {"cells":world.get_shader_parameter("current_world_texture"),"world_size":world.get_shader_parameter("world_size_px")}
		if is_instance_valid(host.material_relief) and host.material_relief.visible: scene.merge(host.material_relief.arriving_light())
	# World time, so a paused World holds its waterline and flames still.
	scene["clock"] = fmod(float(host.latest_snapshot.tick_index)/60.0,3600.0) if host != null and host.get("latest_snapshot") != null else 0.0
	art.present(_parts,_origin,_view_size,size,scene)


# The lighting pass runs after the machines are placed; its window may have moved on by then.
func receive_light(light: Dictionary) -> void:
	if art != null and art.visible: art.receive_light(light)


## What this frame's actors cast: the painted sprites where there are any, otherwise the real part shapes. Nearest the middle
## of the window first. Poses are the drawn ones, interpolation included.
func casters(window: Rect2) -> Array:
	if not visible: return []
	var found := {}
	for part: Dictionary in _parts:
		var id := int(part.actor_id)
		if not found.has(id): found[id] = {"id":id,"box":Rect2(),"rows":PackedFloat32Array(),"painted":_painted_by_art(part),"body":true,"shines":false}
		var entry: Dictionary = found[id]
		if entry.painted: continue
		var pose: Transform2D = part.transform
		var disc := str(part.get("shape","rectangle")) == "circle"
		CyberActorShadows.part(entry.rows,pose,Vector2(part.size),2 if disc else 1)
		_grow(entry,pose,Vector2(part.size)*0.5)
		if part.get("markings","") == "pixeltank_scout":
			for roller: Vector2 in part.rollers:
				CyberActorShadows.part(entry.rows,Transform2D(0.0,pose*roller),Vector2.ONE*2.0*float(part.radius),2)
				_grow(entry,Transform2D(0.0,pose*roller),Vector2.ONE*float(part.radius))
	var out := []
	for id: int in found:
		var entry: Dictionary = found[id]
		if entry.painted:
			entry.rows = (art.casters.get(id,PackedFloat32Array()) as PackedFloat32Array).duplicate()
			_surround(entry)
			entry.reach = entry.box
			var flames: PackedFloat32Array = art.flames.get(id,PackedFloat32Array())
			if not flames.is_empty():
				# Flames light the room from outside the body. They need drawing, and no ray has to look for them.
				var fire := {"box":entry.box,"rows":flames}
				_surround(fire)
				entry.reach = fire.box
				entry.rows.append_array(flames)
			entry.shines = range(7,entry.rows.size(),CyberActorShadows.ROW).any(func(i: int) -> bool: return entry.rows[i] > 0.0)
		entry.count = entry.rows.size()/CyberActorShadows.ROW
		if entry.count > 0 and entry.box.grow(1.0).intersects(window): out.append(entry)
	var middle := window.get_center()
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.box.get_center().distance_squared_to(middle) < b.box.get_center().distance_squared_to(middle))
	var left := CyberActorShadows.PARTS
	var some := []
	for entry: Dictionary in out:
		if some.size() >= CyberActorShadows.MOST or entry.count > left: break
		left -= entry.count
		some.append(entry)
	return some


## Light that this frame's tools and aims give: see CyberActorShadows.streak().
func cue_light(strength: float, solid: Image) -> Array:
	if host == null or not visible: return []
	var usable: Variant = host.get("usable_overlay")
	return CyberCueLight.streaks(usable._context if is_instance_valid(usable) else {},_parts,solid,strength)


# Inverse axes back to each sprite's half extents, as one box round them all.
func _surround(entry: Dictionary) -> void:
	for i: int in range(0,entry.rows.size(),CyberActorShadows.ROW):
		var back := Transform2D(Vector2(entry.rows[i],entry.rows[i+2]),Vector2(entry.rows[i+1],entry.rows[i+3]),Vector2.ZERO)
		var ahead := back.affine_inverse()
		ahead.origin = Vector2(entry.rows[i+4],entry.rows[i+5])
		_grow(entry,ahead,Vector2(0.5,0.5))


func _grow(entry: Dictionary, pose: Transform2D, half: Vector2) -> void:
	var reach := pose.x.abs()*half.x+pose.y.abs()*half.y
	var box := Rect2(pose.origin-reach,reach*2.0).grow(0.5)
	entry.box = box if not entry.box.has_area() else entry.box.merge(box)


func _painted_by_art(part: Dictionary) -> bool:
	return art != null and art.visible and art.drawn.has(int(part.actor_id))


func set_water_composition(state: Dictionary) -> void:
	if _is_water_layer: return
	var enabled: bool = state.get("enabled", false) and state.get("current_texture") is Texture2D \
		and state.get("previous_texture") is Texture2D and state.get("world_size") is Vector2i
	if not enabled:
		# Proof availability can alternate on consecutive admitted frames. Keep
		# one bounded layer/material rather than allocate and retire GPU resources
		# on every transition. Drop texture references while it is inactive.
		if not _water_state.is_empty() and _water_layer != null:
			_water_layer._parts.clear()
			_water_layer.hide()
			var shader: ShaderMaterial = _water_layer.material
			shader.set_shader_parameter("current_material", null)
			shader.set_shader_parameter("previous_material", null)
			_water_layer.queue_redraw()
		_water_state.clear()
		return
	if _water_layer == null:
		_water_layer = CyberPhysicalActorOverlay.new()
		_water_layer.name = "ProvenWaterActors"
		_water_layer._is_water_layer = true
		_water_layer.show_behind_parent = true
		var shader := ShaderMaterial.new()
		shader.shader = WATER_COMPOSITION_SHADER
		_water_layer.material = shader
		add_child(_water_layer)
	if state == _water_state: return
	_water_state = state.duplicate()
	var shader: ShaderMaterial = _water_layer.material
	shader.set_shader_parameter("current_material", state.current_texture)
	shader.set_shader_parameter("previous_material", state.previous_texture)
	shader.set_shader_parameter("world_size", Vector2(state.world_size))
	shader.set_shader_parameter("previous_active", bool(state.get("previous_active", false)))
	shader.set_shader_parameter("snapshot_blend", float(state.get("snapshot_blend", 1.0)))

func presentation_bounds(limit: int = 8) -> Array[Rect2]:
	# Evaluated only when a caller needs visual assistance. Reuses the displayed
	# part poses, including existing presentation interpolation, without queries.
	return PresentationBounds.physical(_parts, limit)


func show_actor_labels(labels: Dictionary) -> void:
	if labels != actor_labels:
		actor_labels = labels.duplicate(true)
		queue_redraw()


func polygon(part: Dictionary) -> PackedVector2Array:
	var result := PackedVector2Array()
	var half: Vector2 = part.size * 0.5
	var transform: Transform2D = part.transform
	var corners := PackedVector2Array()
	if str(part.get("shape", "rectangle")) == "circle":
		for index: int in range(24):
			corners.append(Vector2.from_angle(float(index) * TAU / 24.0) * half.x)
	elif float(part.get("bevel",0.0)) > 0.0:
		var b := float(part.bevel)
		corners = PackedVector2Array([Vector2(-half.x,-half.y), Vector2(half.x,-half.y),
			Vector2(half.x,half.y-b),Vector2(half.x-b,half.y),Vector2(-half.x+b,half.y),Vector2(-half.x,half.y-b)])
	else:
		corners = PackedVector2Array([Vector2(-half.x, -half.y), Vector2(half.x, -half.y),
			Vector2(half.x, half.y), Vector2(-half.x, half.y)])
	for corner: Vector2 in corners:
		result.append((transform * corner - _origin) * size / _view_size)
	return result


func show_workbench_source(receipt: Dictionary) -> void:
	var origin: Vector2 = Vector2(receipt.origin) if receipt.get("armed",false) else Vector2.INF
	if origin != source_origin:
		source_origin = origin
		visible = not _parts.is_empty() or source_origin.is_finite() or not equipment_markers.is_empty()
		queue_redraw()


# IN-TOOLS #361 device markers from the worker's copied equipment receipt.
func show_liquid_equipment(receipt: Dictionary, selected_valve: int = -1) -> void:
	var markers := {}
	if receipt.get("configured",false):
		var config: Dictionary = receipt.get("config",{})
		var rects := []
		for i: int in receipt.get("valves",[]).size():
			var valve: Dictionary = receipt.valves[i]
			rects.append([valve.rect,valve.open,"valve",i == selected_valve])
		if not config.get("drain",[]).is_empty(): rects.append([config.drain,receipt.drain.open,"drain",false])
		markers.rects = rects
		if not config.get("nozzle",[]).is_empty(): markers.nozzle = [config.nozzle,receipt.nozzle.on,receipt.nozzle.angle]
	if markers != equipment_markers:
		equipment_markers = markers
		visible = not _parts.is_empty() or source_origin.is_finite() or not equipment_markers.is_empty()
		queue_redraw()


func _draw_equipment() -> void:
	for marker: Array in equipment_markers.get("rects",[]):
		var rect: Array = marker[0]
		var live: bool = marker[1]
		var corners := PackedVector2Array()
		for delta: Vector2 in [Vector2.ZERO,Vector2(rect[2],0),Vector2(rect[2],rect[3]),Vector2(0,rect[3]),Vector2.ZERO]:
			corners.append(_point(Vector2(rect[0],rect[1]) + delta))
		var color := (Color("7dff9a") if live else Color("ffb347")) if marker[2] == "valve" else (Color("5fc8ff") if live else Color("3a6f8f"))
		draw_polyline(corners,color,3.0 if marker[3] else (2.0 if live else 1.0))
	if equipment_markers.has("nozzle"):
		var nozzle: Array = equipment_markers.nozzle[0]
		var centre := Vector2(nozzle[0],nozzle[1]) + Vector2(0.5,0.5)
		var tip := centre + Vector2.RIGHT.rotated(deg_to_rad(float(equipment_markers.nozzle[2]))) * 8.0
		var color := Color("9ef0ff") if equipment_markers.nozzle[1] else Color("6a8a99")
		draw_circle(_point(centre),3.0,color)
		draw_line(_point(centre),_point(tip),color,2.0,true)


func _point(world: Vector2) -> Vector2:
	return (world - _origin) * size / _view_size


# Conservative overlay-local raster bounds. Labels, source and equipment
# markers have their own draw paths and keep using the full accepted part list.
func _may_draw_part(part: Dictionary) -> bool:
	if not clip_contents: return true
	if _view_size.x <= 0 or _view_size.y <= 0 or size.x <= 0 or size.y <= 0: return false
	var pose: Transform2D = part.transform
	var half: Vector2 = Vector2(part.size).abs() * 0.5
	if str(part.get("shape","rectangle")) == "circle": half = Vector2.ONE * half.x
	if part.get("markings","") == "pixeltank_scout":
		for roller: Vector2 in part.rollers: half = half.max(roller.abs() + Vector2.ONE * float(part.radius))
	var scale_px := size / _view_size
	var centre := _point(pose.origin)
	var radius := (pose.x.abs() * half.x + pose.y.abs() * half.y) * scale_px
	if part.get("markings","") == "science":
		# This particular arc uses horizontal pixel scale on both axes.
		radius = radius.max(Vector2.ONE * (minf(half.x,half.y) * 0.65 * scale_px.x))
	# The longest live flight cue extends 10 pixels from the centre. Wide
	# markings and antialiasing may reach beyond the geometric footprint.
	if bool(part.get("flight_live",false)): radius = radius.max(Vector2(10,10))
	radius += Vector2(3,3)
	return Rect2(centre - radius, 2.0 * radius).intersects(Rect2(Vector2.ZERO, size), true)


# Sampled stations follow the authenticated hull pose, including under
# Water composition. Their phase is the existing belt's rotation, never time.
func _draw_tracked(part: Dictionary) -> void:
	var hull: Transform2D = part.transform
	var rollers: PackedVector2Array = part.rollers
	var scale_px := size.x / _view_size.x
	var radius := float(part.radius) * scale_px
	var dark := Color("162332")
	var ring := Color("527470")
	var pale := Color("b8edce")
	var tick := Vector2.from_angle(part.phase) * float(part.radius) * 0.63
	if part.has("winch_line"):
		var line: Array = part.winch_line
		draw_line(_point(hull*line[0]),_point(line[1]),Color("ff9e49") if line[2]>0.1 else pale,maxf(scale_px,1.0),true)
		draw_circle(_point(line[1]),maxf(scale_px*1.6,2.0),pale)
	if part.has("support_legs"):
		var legs: PackedVector2Array = part.support_legs
		for i: int in range(0,legs.size(),2):
			draw_line(_point(hull*legs[i]),_point(hull*legs[i+1]),pale,maxf(1.0,scale_px*2.0))
	var belt := PackedVector2Array()
	for roller: Vector2 in rollers:
		var centre := _point(hull * roller)
		belt.append(centre)
		draw_line(_point(hull * Vector2(roller.x,3.0)), centre, dark, maxf(1.0,scale_px*2.0), false)
	if belt.size() > 1: draw_polyline(belt,dark,maxf(1.0,2.0*radius),false)
	for roller: Vector2 in rollers:
		var centre := _point(hull * roller)
		draw_circle(centre,radius,dark)
		draw_circle(centre,radius*0.73,ring)
		draw_line(centre,_point(hull * (roller+tick)),pale,maxf(1.0,scale_px),false)
		draw_circle(centre,radius*0.26,dark)
	if part.get("model","").ends_with("_virtual") and rollers.size()>1:
		var treads = preload("res://scripts/pixeltanks/pixeltanks_virtual_treads.gd")
		var path: PackedVector2Array = treads.wrap_path(rollers,Vector2.RIGHT,float(part.radius)-1.05)
		var outline := PackedVector2Array()
		for p: Vector2 in path: outline.append(_point(hull*p))
		draw_polyline(outline,Color("121f2c"),maxf(1.5,2.4*scale_px),false)
		draw_polyline(outline,Color("526573"),maxf(1.0,scale_px),false)
		if scale_px>0.72:
			for stroke: Vector4 in treads.marks(path,part.tread_phase):
				var outside := Vector2(stroke.x,stroke.y)
				var inside := Vector2(stroke.z,stroke.w)
				draw_line(_point(hull*outside.lerp(inside,0.15)),_point(hull*inside.lerp(outside,0.15)),Color("abc3c7"),maxf(1.0,scale_px*0.8))
	# A recessed visor, intake and unequal fore/aft lights show orientation
	# even before the first throttle input. All markings lie inside the hull.
	draw_line(_point(hull*Vector2(-18,3)),_point(hull*Vector2(18,3)),ring,maxf(1.0,2.0*scale_px),false)
	draw_line(_point(hull*Vector2(0,-1)),_point(hull*Vector2(12,-1)),dark,maxf(1.0,4.0*scale_px),false)
	draw_line(_point(hull*Vector2(6,-2)),_point(hull*Vector2(11,-2)),Color("77daf9"),maxf(1.0,scale_px),false)
	for x: int in [-13,-10,-7]:
		draw_line(_point(hull*Vector2(x,-3)),_point(hull*Vector2(x,0)),dark,maxf(1.0,scale_px),false)
	draw_line(_point(hull*Vector2(-19,-1)),_point(hull*Vector2(-17,-1)),Color("ff7259"),maxf(1.0,scale_px*2.0),false)
	draw_line(_point(hull*Vector2(16,-1)),_point(hull*Vector2(19,-1)),Color("ffdf7f"),maxf(1.0,scale_px*2.0),false)


func _draw_markings(part: Dictionary) -> void:
	var pose: Transform2D = part.transform
	var half: Vector2 = Vector2(part.size)*0.5
	match part.markings:
		"pixeltank_scout": _draw_tracked(part)
		"pixelboat":
			# Readable pixel livery follows each actual admitted hull rectangle.
			# These paint bands add no physical geometry, water or independent pose.
			var gunwale := PackedVector2Array()
			for local: Vector2 in [Vector2(-half.x,-half.y),Vector2(half.x,-half.y),
					Vector2(half.x,-half.y+minf(2.0,half.y)),Vector2(-half.x,-half.y+minf(2.0,half.y))]:
				gunwale.append(_point(pose*local))
			draw_colored_polygon(gunwale,Color("f3e8d1"))
			draw_line(_point(pose*Vector2(-half.x,half.y-1.0)),_point(pose*Vector2(half.x,half.y-1.0)),Color("243946"),maxf(1.0,size.x/_view_size.x),false)
			if str(part.part_id) == "hull_shape_2":
				var deck := PackedVector2Array()
				for local: Vector2 in [Vector2(-half.x+2,-half.y+2),Vector2(half.x-2,-half.y+2),
						Vector2(half.x-2,-half.y+4),Vector2(-half.x+2,-half.y+4)]: deck.append(_point(pose*local))
				draw_colored_polygon(deck,Color("284a5a"))
				for x: float in [-4.0,2.0]:
					draw_line(_point(pose*Vector2(x,-half.y+2)),_point(pose*Vector2(x,-half.y+4)),Color("bba477"),maxf(1.0,size.x/_view_size.x),false)
		"scoop":
			if str(part.part_id) == "chassis":
				draw_line(_point(pose*Vector2(-half.x*.8,0)),_point(pose*Vector2(half.x*.8,0)),Color("6ffff0"),1.0)
		"board":
			for side: float in [-.65,.65]:
				draw_line(_point(pose*Vector2(half.x*side,-half.y)),_point(pose*Vector2(half.x*side,half.y)),Color("6ffff0"),3.0)
			draw_line(_point(pose*Vector2(-half.x*.9,0)),_point(pose*Vector2(half.x*.9,0)),Color("f7f1c7"),1.0)
		"science":
			var radius: float = minf(half.x,half.y)*.65
			draw_arc(_point(pose.origin),radius*size.x/_view_size.x,0.0,TAU,20,Color("223848"),2.0)
			draw_line(_point(pose*Vector2(-radius,0)),_point(pose*Vector2(radius,0)),Color("8af6ec"),1.0)
			for side: float in [-.75,.75]:
				draw_line(_point(pose*Vector2(half.x*side,-half.y*.7)),_point(pose*Vector2(half.x*side,half.y*.7)),Color("526471"),2.0)
		"scout":
			draw_line(_point(pose*Vector2(0,-half.y*.75)),_point(pose*Vector2(0,half.y*.55)),Color("213448"),2.0)


func _draw_grip(part: Dictionary) -> void:
	var hand: Dictionary = part.cue.grip
	var p: Vector2 = part.transform.origin
	var unit := maxf(1.0,size.x/_view_size.x)
	if hand.has("point"):
		var dir := Vector2(hand.point)-p
		var shoulder := p+Vector2(signf(dir.x),-1.5)
		var elbow := shoulder.lerp(hand.point,0.55)+Vector2(0,clampf(4.0-dir.length()*0.2,0.0,2.5))
		var arm := PackedVector2Array([_point(shoulder),_point(elbow),_point(hand.point)])
		var tint := Color("f6b365") if hand.loaded else Color("9fe9cf")
		draw_polyline(arm,Color("263345"),unit*1.9)
		draw_polyline(arm,tint,unit*0.85)
		draw_circle(_point(hand.point),unit*1.2,Color("f8edce"))
	elif hand.has("nearby"):
		var ring := Color("a4ffe7b0") if hand.available else Color("ec865db0")
		draw_arc(_point(hand.nearby),unit*1.55,0.0,TAU,10,ring,maxf(1.0,unit*0.43))
	if hand.braced:
		for side: float in [-1.0,1.0]:
			draw_line(_point(p+Vector2(side*2.0,6.8)),_point(p+Vector2(side*5.0,8.0)),Color("f6b365"),unit)
	if hand.has("hit"):
		var age := clampf(float(hand.age)/14.0,0.0,1.0)
		for offset: float in [-1.0,-0.45,0.45,1.0]:
			var ray := Vector2(hand.normal).rotated(offset)
			var a := Vector2(hand.hit)+ray*(2.0+age*5.0)
			draw_line(_point(a),_point(a+ray*2.2),Color(1.0,0.8,0.48,1.0-age),unit)


func _draw() -> void:
	if _view_size.x <= 0.0 or _view_size.y <= 0.0:
		return
	if source_origin.is_finite():
		var outline := PackedVector2Array()
		for delta: Vector2 in [Vector2.ZERO,Vector2(4,0),Vector2(4,24),Vector2(0,24),Vector2.ZERO]:
			outline.append(_point(source_origin + delta))
		draw_polyline(outline,Color("80e9d1"),1.0)
	if not equipment_markers.is_empty(): _draw_equipment()
	var braking := {}
	for part: Dictionary in _parts:
		if not _is_water_layer and part.has("cue") and part.cue.has("grip"): _draw_grip(part)
		if not _is_water_layer and part.has("cue") and part.cue.has("cable"):
			if _cable_art == null: _cable_art = CableArt.new()
			_cable_art.draw(self,part)
			if painted and part.cue.cable.braced: braking[part.actor_id] = part.cue.cable
		if braking.has(part.actor_id) and str(part.part_id).begins_with("shoe_"):
			_cable_art.brake_shoe(self,part,braking[part.actor_id])
		if not _is_water_layer and (part.get("water_composed", false) or not _may_draw_part(part)): continue
		if painted and part.has("cue") and part.cue.has("tripod"): continue
		if not _is_water_layer and _painted_by_art(part):
			if part.get("held_grains",0)>0: draw_circle(_point(part.transform.origin),maxf(2.0,size.x/_view_size.x*1.5),Color("ffbd56"))
			continue
		var vertices: PackedVector2Array = polygon(part)
		var color: Color = part.color
		draw_colored_polygon(vertices, color.darkened(0.18))
		if part.get("held_grains",0)>0:
			# A simple cargo indicator, not additional material.
			draw_circle(_point(part.transform.origin),maxf(2.0,size.x/_view_size.x*1.5),Color("ffbd56"))

		if outlines:
			vertices.append(vertices[0])
			draw_polyline(vertices, color.lightened(0.35), 1.0, false)
		if part.has("markings"): _draw_markings(part)
		# Cues derive exclusively from the admitted/applied actuator receipt
		# and the real Rapier transform. They never integrate a separate pose.
		if bool(part.get("flight_live", false)):
			var centre: Vector2 = (part.transform.origin - _origin) * size / _view_size
			var force: Vector2 = part.get("flight_force", Vector2.ZERO)
			if force.length_squared() > 1.0:
				draw_line(centre, centre - force.normalized() * clampf(force.length() * 0.025, 2.0, 10.0),
					color.lightened(0.5), 2.0, true)
			var intent: Vector2 = part.get("flight_intent", Vector2.ZERO)
			if intent.length_squared() > 1.0:
				draw_line(centre, centre + intent.normalized() * clampf(intent.length() * 0.075, 2.0, 6.0),
					color.darkened(0.55), 1.0, true)

	# Labels use the same presented root-part transform as the actor polygons.
	# They identify controller ownership, never add a separate pose authority.
	var labelled := {}
	var font := ThemeDB.fallback_font
	for part: Dictionary in _parts:
		var actor_id: int = int(part.actor_id)
		if labelled.has(actor_id) or not actor_labels.has(actor_id): continue
		labelled[actor_id] = true
		var label: Dictionary = actor_labels[actor_id]
		var caption := str(label.text)
		# Dense sandbox casts keep IDs readable; inspection and the pilot retain
		# the full model/source label. This changes presentation only.
		if actor_labels.size() > 16 and not label.selected and not caption.ends_with(" · PILOT"):
			caption = caption.get_slice(" ",0)
		var rise := 14.0
		if part.has("support_legs"): rise += 26.0 * size.y/_view_size.y
		elif part.has("rollers"): rise += 8.0 * size.y/_view_size.y
		var anchor: Vector2 = _point(part.transform.origin) + Vector2(0,-rise)
		# Above the whole machine, never across it.
		if _painted_by_art(part): anchor.y = minf(anchor.y,_point((art.drawn[actor_id] as Rect2).position).y-10.0-4.0*size.y/_view_size.y)
		if anchor.x < 0 or anchor.x > size.x or anchor.y < 0 or anchor.y > size.y: continue
		var text_size := font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,12)
		anchor.x = clampf(anchor.x-text_size.x*0.5,3,maxf(3,size.x-text_size.x-3))
		draw_rect(Rect2(anchor-Vector2(3,13),text_size+Vector2(6,3)),Color(0.03,0.05,0.08,0.86))
		draw_string(font,anchor,caption,HORIZONTAL_ALIGNMENT_LEFT,-1,12,label.color)
		if label.selected: draw_circle(_point(part.transform.origin),5,label.color,false,1.0,true)
