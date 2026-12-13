class_name CyberPixelTanksObjects
extends Node2D

# Passive objects reuse the existing Workbench rig. The same rectangles own
# Rapier contact and the native moving boundary.
const Rig = preload("res://scripts/physical_actor_rig.gd")
const LIMIT: int = 16
const KINDS: Array[String] = ["crate","heavy_crate","girder"]
var _entries: Array[Dictionary] = []
var _next_id: int = 1
var _gravity: float = 156.0

static func definition(kind: String, gravity: float = 156.0) -> Dictionary:
	var index: int = KINDS.find(kind)
	if index<0: return {}
	var sizes: Array[Vector2] = [Vector2(10,10),Vector2(14,10),Vector2(64,6)]
	var masses: Array[float] = [2.0,6.0,8.0]
	var colors: Array[Color] = [Color("#c89455"),Color("#b4a87d"),Color("#7e969d")]
	return {"id":"pixeltanks_"+kind,"name":kind.capitalize(),"equipment_preparation":"none",
		"parts":[{"id":kind,"offset":Vector2.ZERO,"size":sizes[index],"mass":masses[index],
			"angle":0.0,"friction":0.85,"bounce":0.0,"color":colors[index]}],
		"joints":[],"mounts":[],"profile":{"gravity":gravity,"air_drag":0.12,"angular_drag":0.3},
		"bounds":Rect2(-sizes[index]*0.5,sizes[index]),"body_size":sizes[index]}

func configure(gravity: float) -> void:
	_gravity = clampf(gravity,1.0,500.0)

func add_object(kind: String, origin: Vector2, identity: int = 0) -> bool:
	if not is_inside_tree() or _entries.size()>=LIMIT or not origin.is_finite(): return false
	var spec: Dictionary = definition(kind,_gravity)
	if spec.is_empty(): return false
	var id: int = _next_id if identity==0 else identity
	if id<1 or id>1000000: return false
	for entry: Dictionary in _entries:
		if int(entry.id)==id: return false
	var rig: Node2D = Rig.new()
	add_child(rig)
	if rig.configure(spec,origin,_entries.size(),1)!=OK:
		rig.close()
		rig.free()
		return false
	_entries.append({"id":id,"kind":kind,"rig":rig})
	_next_id = maxi(_next_id,id+1)
	return true

func bodies() -> Array[RigidBody2D]:
	var result: Array[RigidBody2D] = []
	for entry: Dictionary in _entries: result.append_array(entry.rig.bodies())
	return result

func body_sizes() -> PackedVector2Array:
	var result := PackedVector2Array()
	for entry: Dictionary in _entries: result.append_array(entry.rig.body_sizes())
	return result

func collision_rects(index: int) -> Array[Dictionary]:
	if index<0 or index>=_entries.size(): return []
	return _entries[index].rig.collision_rects(0)

func refresh() -> void:
	for entry: Dictionary in _entries: entry.rig.refresh_observation()

func count() -> int:
	return _entries.size()

func capture_state() -> Dictionary:
	var states: Array[Dictionary] = []
	for entry: Dictionary in _entries:
		var body: RigidBody2D = entry.rig.bodies()[0]
		var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
		states.append({"id":entry.id,"kind":entry.kind,"position":pose.origin,"angle":pose.get_rotation(),
			"velocity":PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
			"angular_velocity":PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)})
	return {"schema":1,"next_id":_next_id,"entries":states}

func restore_state(state: Dictionary) -> bool:
	if state.get("schema")!=1 or not state.get("entries") is Array or state.entries.size()>LIMIT: return false
	if not state.get("next_id") is int or state.next_id<1 or state.next_id>1000001: return false
	var ids: Dictionary = {}
	for value: Variant in state.entries:
		if not value is Dictionary or not value.get("id") is int or int(value.id)<1 or int(value.id)>=int(state.next_id): return false
		if ids.has(value.id) or str(value.get("kind","")) not in KINDS: return false
		ids[value.id] = true
		for key: String in ["position","velocity"]:
			if not value.get(key) is Vector2 or not value[key].is_finite(): return false
		for key: String in ["angle","angular_velocity"]:
			if typeof(value.get(key)) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(value[key])): return false
		if Vector2(value.position).length()>131072.0 or Vector2(value.velocity).length()>10000.0 or absf(float(value.angular_velocity))>1000.0: return false
	# Only a fresh continuation candidate may reconstruct object ownership.
	if not _entries.is_empty(): return false
	for value: Dictionary in state.entries:
		if not add_object(str(value.kind),value.position,int(value.id)):
			close()
			return false
		var body: RigidBody2D = _entries[-1].rig.bodies()[0]
		var pose := Transform2D(float(value.angle),Vector2(value.position))
		body.global_transform = pose
		body.linear_velocity = value.velocity
		body.angular_velocity = float(value.angular_velocity)
		if Vector2(value.velocity).length_squared()>0.0 or float(value.angular_velocity)!=0.0:
			PhysicsServer2D.body_set_state(body.get_rid(),PhysicsServer2D.BODY_STATE_SLEEPING,false)
		PhysicsServer2D.body_set_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM,pose)
		PhysicsServer2D.body_set_state(body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,value.velocity)
		PhysicsServer2D.body_set_state(body.get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY,float(value.angular_velocity))
	_next_id = int(state.next_id)
	refresh()
	return true

func close() -> void:
	for entry: Dictionary in _entries:
		if is_instance_valid(entry.rig):
			entry.rig.close()
			entry.rig.free()
	_entries.clear()
	_next_id = 1

func _exit_tree() -> void:
	close()
