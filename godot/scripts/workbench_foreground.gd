extends "res://scripts/workbench_piece_layer.gd"

## Attached appearances are independent of the Play plane. A released rectangle
## can cross to the existing material owner once, or fall as a picture only.
## All state changes are driven by completed turns, including cosmetic motion.
const Document = preload("res://scripts/workbench_structures_document.gd")
const MAX_PARTS := 64
const COSMETIC_TURNS := 90
var fade := false
var traversal := preload("res://scripts/deckwalker_traversal_field.gd").new()
var _bench: Control
var _fronts := {}
var _serial := 0
var _turn := 0
var _keep := 1.0


func mount(bench: Control) -> void:
	_bench = bench
	host = bench.host
	name = "AttachedForeground"
	front_plane = true
	process_priority = 11
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	z_index = 42
	host.world_view.add_child(self)
	set_process(false)


func install(assemblies: Array, replace: bool = false) -> void:
	if replace:
		_fronts.clear()
		clear()
		_turn = 0
	var next := {}
	var has_contact := false
	for row: Dictionary in assemblies:
		has_contact = has_contact or row.has("traversal")
		var prior: Dictionary = _fronts.get(row.id,{})
		if not prior.is_empty() and (prior.phase != "attached" or prior.source == row):
			next[row.id] = prior
			continue
		var box := Document.rect(row)
		var kind := int(row.material)
		_serial += 1
		var image := Image.create_empty(box.size.x,box.size.y,false,Image.FORMAT_RGBA8)
		image.fill(Color8(kind & 255,0,kind >> 8,255))
		var picture := {"id":_serial,"generation":_serial,"material_revision":1,
			"width":box.size.x,"height":box.size.y,"authored_origin":box.position,
			"position_x":box.position.x,"position_y":box.position.y,"rotation":0.0,"render_cells":image.get_data()}
		next[row.id] = {"source":row.duplicate(true),"box":box,"picture":picture,
			"phase":"attached","body_id":0,"generation":0,"reason":"","start":-1,"last_attempt":-1}
	# Live undo / redo cannot issue a second body for an already released ID.
	for id: String in _fronts:
		if not next.has(id) and _fronts[id].phase != "attached": next[id] = _fronts[id]
	_fronts = next
	# A prepared actor session owns a private World2D. Parenting solver
	# geometry to the displayed canvas would leave it in the host's space.
	var session: Node = host.physical_actor_session
	traversal.sync(session,_fronts if is_instance_valid(session) else {})
	if is_instance_valid(session):
		var runner := int(_bench.applied.get("deckwalker",{}).get("actor",0))
		var selected: int = session.slot_for_instance(runner) if runner > 0 else -1
		for slot: int in session._rigs.size():
			var rig: Variant = session._rigs[slot]
			if has_contact or selected == slot: rig.enable_traversal(traversal)
			else: rig.disable_traversal(traversal)
	_redraw_fronts()


func state(id: String) -> Dictionary:
	var entry: Dictionary = _fronts.get(id,{})
	if entry.is_empty(): return {}
	return {"phase":entry.phase,"traversal":entry.source.get("traversal","pass") if entry.phase == "attached" else "released",
		"body_id":entry.body_id,"generation":entry.generation,
		"reason":entry.reason,"release_turn":entry.start,"entry_turn":entry.get("entered",-1)}


func release(id: String, ctl: Node) -> bool:
	var entry: Dictionary = _fronts.get(id,{})
	if entry.is_empty() or entry.phase != "attached" or not ctl.active() or not ctl.material._boundary():
		return false
	_turn = ctl.completed_intervals
	traversal.retire(id)
	entry.start = _turn
	entry.phase = "waiting" if entry.source.physical else "cosmetic"
	if entry.phase == "waiting": _try_entry(entry,ctl)
	_redraw_fronts()
	return true


func step(ctl: Node) -> void:
	_turn = ctl.completed_intervals
	var changed := false
	for entry: Dictionary in _fronts.values():
		if entry.phase == "waiting" and entry.last_attempt < _turn:
			_try_entry(entry,ctl)
			changed = changed or entry.phase != "waiting"
		elif entry.phase == "cosmetic":
			var age: int = _turn-entry.start
			changed = true
			if age >= COSMETIC_TURNS:
				entry.phase = "gone"
				continue
			var seconds := age/60.0
			var box: Rect2i = entry.box
			var pivot := Vector2(box.size)*0.5
			var rotation := seconds*0.34
			var origin := Vector2(box.position)+pivot-pivot.rotated(rotation)+Vector2(0,78.0*seconds*seconds)
			entry.picture.position_x = origin.x
			entry.picture.position_y = origin.y
			entry.picture.rotation = rotation
	if changed: _redraw_fronts()


func _try_entry(entry: Dictionary, ctl: Node) -> void:
	entry.last_attempt = _turn
	if not ctl.active() or not ctl.material._boundary(): return
	var box: Rect2i = entry.box
	# The first mechanical turn can precede the shared actor occupancy mask.
	# Check the completed Rapier poses too. Keep conservative AABBs for rotating
	# and compound bodies, and wait in front if any part is still in the way.
	if is_instance_valid(ctl._actors):
		for body: RigidBody2D in ctl._actors.bodies():
			var rid := body.get_rid()
			var pose: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
			for child: Node in body.get_children():
				if child is CollisionShape2D and child.shape != null and not child.disabled:
					if Rect2(box).intersects(pose*child.transform*child.shape.get_rect()):
						entry.reason = "Waiting for the actor to clear the opening"
						return
	var world: Object = ctl.material._world
	if not world.has_method("object_shard_prepare_foreground"):
		entry.phase = "held"
		entry.reason = "The native library lacks foreground admission"
		return
	var staged: Dictionary = world.object_shard_prepare_foreground(box.position,box.size,int(entry.source.material))
	if not staged.get("ok",false):
		var why: String = staged.get("outcome",staged.get("reason","unavailable"))
		entry.reason = "Waiting for clear Play cells" if why == "DestinationUnavailable" else why
		if why in ["NotResident","Unsupported","Quarantined","GenerationExhausted"]: entry.phase = "held"
		return
	# Reservation, immutable inventory, terrain/mask acknowledgment and activation
	# use the shared owner. A hold after commitment must never retry this admission.
	var result: Dictionary = ctl.material.synchronize(false)
	var actual: Dictionary = ctl.material.body_summary(int(staged.id))
	if not result.get("accepted",false) or actual.get("generation",-1) != staged.generation:
		var deferred: Dictionary = result.get("deferred_admission",{})
		if not deferred.get("material_effects_committed",true) and deferred.get("native_receipt",{}).get("accepted",false):
			entry.reason = "Waiting for collision capacity"
			return
		entry.reason = str(result.get("reason","body handoff incomplete"))
		entry.phase = "held"
		ctl._hold("Foreground release held · "+entry.reason)
		return
	entry.phase = "physical"
	entry.body_id = staged.id
	entry.generation = staged.generation
	entry.entered = _turn
	entry.reason = ""
	ctl._publish_action()


func _redraw_fronts() -> void:
	var rows: Array = []
	for entry: Dictionary in _fronts.values():
		if entry.phase in ["attached","cosmetic","waiting"]: rows.append(entry.picture)
	visible = not rows.is_empty()
	set_process(visible)
	if rows.is_empty() or ready_to_draw(): publish(rows,_turn)
	for entry: Dictionary in _fronts.values():
		var piece: Dictionary = _pieces.get(entry.picture.id,{})
		if piece.is_empty(): continue
		var opacity := 1.0
		if entry.phase == "waiting": opacity = 0.22
		elif entry.phase == "cosmetic": opacity = clampf((COSMETIC_TURNS-(_turn-entry.start))/24.0,0.0,1.0)
		piece.mat.set_shader_parameter("front_opacity",opacity)
		piece.mat.set_shader_parameter("front_keep",_keep)
		var role: String = entry.source.get("traversal","") if entry.phase == "attached" else ""
		piece.mat.set_shader_parameter("front_role",Document.TRAVERSAL.find(role)+1)


func _process(_delta: float) -> void:
	var content: Rect2 = host.view_content_rect()
	if not content.has_area() or host.current_view_size.x <= 0 or host.current_view_size.y <= 0: return
	position = content.position
	size = content.size
	var zoom := size/Vector2(host.current_view_size)
	var mapping := Transform2D(Vector2(zoom.x,0),Vector2(0,zoom.y),-host.presentation_camera_origin()*zoom)
	frame(mapping,not host.paused)
	# With the lighting pass on, daylight and the panel's "Actors in the dark" say how much of the marking shows unlit.
	var relief: Variant = host.get("material_relief")
	var keep := clampf(float(relief.settings.ambient)+0.5*float(relief.settings.actor),0.0,1.0) if is_instance_valid(relief) and relief.visible else 1.0
	if keep != _keep:
		_keep = keep
		for piece: Dictionary in _pieces.values(): piece.mat.set_shader_parameter("front_keep",keep)
	_present_actor(zoom)


func _present_actor(zoom: Vector2) -> void:
	# Only geometry submitted by the ordinary actor presenter can make a cue.
	# The fragment stage clips its union against this piece AND the Play image.
	var overlay: Control = host.physical_actor_overlay
	var cells: Texture2D = host.world_shader.get_shader_parameter("current_world_texture")
	var poses := PackedVector4Array()
	var axes := PackedVector4Array()
	var bounds := Rect2()
	if is_instance_valid(overlay) and overlay.visible and cells != null:
		for part: Dictionary in overlay._parts:
			if int(part.actor_id) != _bench.pilot_slot: continue
			var t: Transform2D = part.transform
			var half := Vector2(part.size)*0.5
			var aabb := t*Rect2(-half,half*2.0)
			bounds = aabb if poses.is_empty() else bounds.merge(aabb)
			poses.append(Vector4(t.origin.x,t.origin.y,half.x,half.y))
			axes.append(Vector4(t.x.x,t.x.y,float(part.get("shape","rectangle")=="circle"),float(part.get("bevel",0.0))))
			if poses.size() == MAX_PARTS: break
	var count := poses.size()
	if count > 0:
		poses.resize(MAX_PARTS)
		axes.resize(MAX_PARTS)
	for piece: Dictionary in _pieces.values():
		var overlaps: bool = count > 0 and bounds.intersects(piece.drawn*Rect2(Vector2.ZERO,piece.tex.get_size()))
		if not overlaps and not piece.get("overlap",false): continue
		piece.overlap = overlaps
		var mat: ShaderMaterial = piece.mat
		mat.set_shader_parameter("front_parts",count if overlaps else 0)
		if not overlaps: continue
		mat.set_shader_parameter("front_boxes",poses)
		mat.set_shader_parameter("front_axes",axes)
		mat.set_shader_parameter("front_fade",fade)
		mat.set_shader_parameter("front_pixel",1.5/maxf(1.0,zoom.x*get_screen_transform().x.length()))
		mat.set_shader_parameter("current_world_texture",cells)


func ready_to_draw() -> bool:
	if _shader == null:
		var code := SIMPLE if translated() else PieceShader.code()
		if code.is_empty(): return false
		# Keep the regular shard programme byte-identical on ordinary maps.
		code = code.replace("void fragment() {",FRONT+"\nvoid fragment() {")
		code = code.replace("COLOR = dressed_face(local, own, id);","COLOR = front_face(dressed_face(local, own, id), p);")
		_shader = Shader.new()
		_shader.code = code
	return host.world_shader is ShaderMaterial


# The Windows translation fallback reads the same material atlas without a
# second expensive palette compile. Vulkan uses the full room lighting above.
const SIMPLE := """
shader_type canvas_item;
uniform sampler2D current_world_texture : filter_nearest, repeat_disable;
uniform sampler2D material_lut : source_color, filter_nearest, repeat_disable;
uniform ivec2 piece_size;
uniform vec2 pose_origin;
uniform vec2 pose_axis;
vec2 turned(vec2 v) { return v.x * pose_axis + v.y * vec2(-pose_axis.y,pose_axis.x); }
vec4 dressed_face(ivec2 local, vec4 own, int id) {
	return texelFetch(material_lut,ivec2(32,id),0);
}
void fragment() {
	vec2 p = UV * vec2(piece_size);
	ivec2 local = ivec2(floor(p));
	vec4 own = texelFetch(TEXTURE,local,0);
	int id = int(round(own.r*255.0))+256*int(round(own.b*255.0));
	COLOR = dressed_face(local, own, id);
}
"""

const FRONT := """
uniform vec4 front_boxes[64];
uniform vec4 front_axes[64];
uniform int front_parts = 0;
uniform float front_opacity = 1.0;
uniform int front_role = 0;
uniform float front_pixel = 0.5;
uniform bool front_fade = false;
uniform float front_keep = 1.0; // Share of its painted marking a deck or ladder keeps without light.
vec4 front_face(vec4 face, vec2 p) {
	float keep = clamp(front_keep+1.5*dot(face.rgb,vec3(0.3,0.59,0.11)),0.0,1.0);
	vec2 edge = min(floor(p),vec2(piece_size)-1.0-floor(p));
	if (min(edge.x,edge.y) < 1.0) face.rgb *= 0.66;
	if (all(equal(edge,vec2(1.0)))) face.rgb = mix(face.rgb,vec3(0.95,0.80,0.51)*keep,0.75);
	// The authored material remains visible. Open spaces between ladder
	// rungs and a thin lit edge distinguish climbing, jumping and trim.
	if (front_role == 3) {
		float rung = mod(floor(p.y), 4.0);
		if (edge.x >= 1.0 && rung > 0.0) face.a *= 0.18;
		else if (rung == 0.0) face.rgb = mix(face.rgb,vec3(0.94,0.75,0.44)*keep,0.48);
	} else if (front_role > 0 && p.y < 1.0) {
		vec3 band = front_role == 2 && mod(floor(p.x),8.0) < 2.0 ?
			vec3(0.36,0.95,0.83) : vec3(0.94,0.75,0.44);
		face.rgb = mix(face.rgb,band*keep,0.55);
	}
	face.a *= front_opacity;
	if (front_parts == 0 || front_opacity < 0.4) return face;
	vec2 cell = pose_origin + turned(p);
	ivec2 where = ivec2(floor(cell));
	if (any(lessThan(where,ivec2(0))) || any(greaterThanEqual(where,textureSize(current_world_texture,0)))) return face;
	vec4 play = texelFetch(current_world_texture,where,0);
	// Suppress the cue behind any occupied Play material, including high IDs.
	if (play.r > 0.0 || play.b > 0.0) return face;
	float d = 1e6;
	for (int k=0; k<front_parts; k++) {
		vec4 box = front_boxes[k], axis = front_axes[k];
		vec2 v = cell-box.xy;
		vec2 q = vec2(dot(v,axis.xy),dot(v,vec2(-axis.y,axis.x)));
		vec2 inset = abs(q)-box.zw;
		float side = max(inset.x,inset.y);
		if (axis.w>0.0) side = max(side,(inset.x+q.y-box.w+axis.w)*0.7071);
		d = min(d,axis.z > 0.5 ? length(q)-box.z : side);
	}
	if (front_fade) face.a *= mix(0.50,1.0,smoothstep(0.0,2.0,d));
	if (d <= 0.0) {
		face.rgb = mix(face.rgb,vec3(0.02,0.11,0.14)*keep,0.72);
		if (d >= -front_pixel) face = vec4(vec3(0.60,1.0,0.88)*keep,front_opacity);
	}
	return face;
}
"""
