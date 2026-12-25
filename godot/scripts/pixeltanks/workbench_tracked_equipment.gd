extends Node2D

# Adapter only. The Workbench bridge samples and steps the same bodies as the
# carrier. Equipment owns the existing pins, paired grooves and actuators.
const Equipment = preload("res://scripts/pixeltanks/pixeltanks_equipment.gd")
const MAX_OWNERS := 4 # PixelTanksTerrain.admit_equipment_owner

var fault := ""
var _gear: Equipment
var _vehicle: Node2D
var _joints: Array[Dictionary] = []
var _bucket := 0
var _generation := 0
var _material_enabled := false
var _in_flight: Dictionary = {}
var _dry_inertia_offset := 0.0
var _grapple_enabled := false


# Catalogue projection of the donor's initial pose, needed before a Space
# exists. The live assembly is checked against these rows on every install.
static func append_definition(result: Dictionary) -> void:
	var spec: Dictionary = result.vehicle
	var kind: String = spec.equipment.kind
	var tool: Dictionary = Equipment.default_spec(kind)
	tool.merge(spec.equipment,true)
	if kind == "none" and not tool.outriggers: return
	tool.gravity = float(spec.gravity)
	tool.tool_enabled = false
	result["tracked_equipment"] = tool
	var half: float = clampf(spec.chassis_size.x * 0.5,4.0,48.0)
	var mass := float(tool.get("carrier_dry_mass",result.parts[0].mass))
	if kind == "blade":
		var pivot := Vector2(half-2.0,1.0)
		var size := Vector2(float(tool.get("blade_width",3.0)),float(tool.get("blade_height",14.0)))
		_append_part(result,"blade",pivot+Vector2(8,3),0.0,size,maxf(0.25,mass*0.14),0,pivot,Vector2(-1,0.5))
	elif kind in ["excavator","crane"]:
		var crane := kind == "crane"
		var pivot := Vector2(half-3.0,-4.0)
		var boom := 24.0 if crane else float(tool.get("boom_length",20.0))
		var stick := 20.0 if crane else float(tool.get("stick_length",18.0))
		var elbow := pivot + Vector2.RIGHT.rotated(-0.65)*boom
		var end := elbow + Vector2.RIGHT.rotated(0.65)*stick
		var size := Vector2(5,6) if crane else Vector2(float(tool.get("bucket_width",9.0)),float(tool.get("bucket_height",7.0)))
		var mount := Vector2(3,2) if crane else size*0.5-Vector2(1.5,1.5)
		_append_part(result,"boom",(pivot+elbow)*0.5,-0.65,Vector2(boom,4),maxf(0.3,mass*0.16),0,pivot,Vector2(-1.55,0.25))
		_append_part(result,"jib" if crane else "stick",(elbow+end)*0.5,0.65,Vector2(stick,3),
			maxf(0.25,mass*0.12),result.parts.size()-1,elbow,Vector2(-0.1,2.5))
		_append_part(result,"hook" if crane else "bucket",end+mount.rotated(0.2),0.2,size,
			maxf(0.2,mass*0.10),result.parts.size()-1,end,Vector2(-1.8,1.4))
	if tool.outriggers:
		for side: float in [-1.0,1.0]:
			var mount := Vector2(side*(half+float(tool.outrigger_mount_outset)),6)
			_append_part(result,"left_foot" if side<0 else "right_foot",mount,0.0,Vector2(7,2),
				maxf(0.15,mass*0.06),0,mount,Vector2(-2,16),true)


static func _append_part(result: Dictionary, id: String, offset: Vector2, angle: float, size: Vector2,
		mass: float, a: int, pivot: Vector2, limits: Vector2, slide: bool = false) -> void:
	var b: int = result.parts.size()
	var relative := angle - float(result.parts[a].get("angle",0.0))
	var joint := {"id":id,"type":"slide" if slide else "rotary","a":a,"b":b,"anchor":pivot,
		"limits":limits if slide else limits-Vector2.ONE*relative}
	if slide: joint["axis"] = Vector2.DOWN
	result.joints.append(joint)
	var steel := id in ["bucket","hook","blade"] or slide
	result.parts.append({"id":id,"offset":offset,"angle":angle,"size":size,"mass":mass,
		"shape":"rectangle","color":Color("#a3b5bf") if steel else result.vehicle.tint.lightened(0.15)})
	result.bounds = result.bounds.merge(Transform2D(angle,offset) * Rect2(-size*0.5,size))


func configure(vehicle: Node2D, definition: Dictionary, parts: Array[RigidBody2D], slot: int, generation: int) -> Error:
	if _gear != null: return ERR_ALREADY_IN_USE
	if not is_inside_tree() or parts.is_empty() or parts[0] != vehicle.chassis_body() \
			or not definition.has("tracked_equipment") or slot < 0 or generation < 1 or generation > 2147483647:
		fault = "Invalid Workbench equipment carrier or incarnation."
		return ERR_INVALID_PARAMETER
	_vehicle = vehicle
	_generation = generation
	if slot < MAX_OWNERS and definition.tracked_equipment.kind in ["blade","excavator"]:
		_bucket = slot+1
	_gear = Equipment.new()
	_gear.visible = false
	add_child(_gear)
	# The donor requires a positive ID even for purely mechanical apparatus.
	# No command is enabled until the host admits this generation explicitly.
	var error := _gear.configure(parts[0],definition.tracked_equipment,get_world_2d().space,maxi(1,_bucket))
	if error != OK:
		fault = "Workbench implement setup refused. " + _gear.fault
		shutdown()
		return error
	var tools := _gear.bodies()
	if not _matches_parts(definition,parts,tools) or not _borrow_joints(definition,parts.size()):
		fault = "Workbench implement geometry does not match the registered assembly."
		shutdown()
		return ERR_INVALID_DATA
	_gear.set_grapple_targets([])
	_vehicle.register_equipment_bodies(tools)
	_gear.exclude_assembly_bodies(_vehicle.assembly_bodies())
	parts.append_array(tools)
	return OK


func _matches_parts(definition: Dictionary, parts: Array[RigidBody2D], tools: Array[RigidBody2D]) -> bool:
	if parts.size()+tools.size() != definition.parts.size(): return false
	var sizes := _gear.body_sizes()
	var local := parts[0].global_transform.affine_inverse()
	for index: int in tools.size():
		var row: Dictionary = definition.parts[parts.size()+index]
		var pose := local * tools[index].global_transform
		# Cell coordinates up to 8192 are single-precision in Godot.
		if row.id != _gear._part_names[index] or row.size != sizes[index] \
				or not is_equal_approx(row.mass,tools[index].mass) or not is_equal_approx(row.angle,pose.get_rotation()) \
				or pose.origin.distance_to(row.offset) > 0.004: return false
	return true


func _borrow_joints(definition: Dictionary, first: int) -> bool:
	var index := 0
	for source: Dictionary in definition.joints:
		if source.b < first: continue
		if index >= _gear._constraints.size(): return false
		var joint := source.duplicate(true)
		var a: Dictionary = definition.parts[joint.a]
		var b: Dictionary = definition.parts[joint.b]
		var angle_a := float(a.get("angle",0.0))
		var angle_b := float(b.angle)
		joint["enabled"] = true
		joint["target"] = 0.0
		joint["initial_relative_angle"] = angle_b-angle_a
		joint["anchor_a_local"] = (Vector2(joint.anchor)-Vector2(a.offset)).rotated(-angle_a)
		joint["anchor_b_local"] = (Vector2(joint.anchor)-Vector2(b.offset)).rotated(-angle_b)
		joint["node"] = _gear._constraints[index]
		index += 1
		if joint.type == "slide":
			if index >= _gear._constraints.size() or not joint.node is GrooveJoint2D \
					or not _gear._constraints[index] is GrooveJoint2D: return false
			joint["guide_node"] = _gear._constraints[index]
			joint["axis_local"] = Vector2.DOWN
			joint["rest_separation"] = Vector2(b.offset)-Vector2(a.offset)
			index += 1
		elif not joint.node is PinJoint2D: return false
		_joints.append(joint)
	return index == _gear._constraints.size()


## The body on the winch line, or null.
func towed_body() -> RigidBody2D:
	if _gear == null or _gear._tether.is_empty() or _gear._tether.target_ref == null: return null
	return _gear._tether.target_ref.get_ref() as RigidBody2D


func joints() -> Array[Dictionary]:
	return _joints.duplicate()


func advance(action: Dictionary, delta: float) -> void:
	if _gear == null or not fault.is_empty(): return
	var controls := action.duplicate()
	var move: Vector2 = controls.get("move",Vector2.ZERO)
	controls["drive"] = 0.0 if move.y > 0.0 else controls.get("drive",move.x)
	var friction: Variant = controls.get("support_friction")
	if not _gear._legs.is_empty() and (friction is float or friction is int) \
			and not is_equal_approx(float(friction),_gear._spec.support_friction):
		_gear.set_support_friction(float(friction))
	# The donor edge-detects outriggers, tether and grapple toggles itself.
	# Rate-limited material requests require a finished previous transfer.
	_gear._spec.tool_enabled = _material_enabled and _in_flight.is_empty() and _gear._requests.is_empty()
	var empty := _gear._grapple.is_empty()
	_gear.advance(controls,delta)
	fault = _gear.fault
	if empty != _gear._grapple.is_empty(): _refresh_payload()
	for i: int in _gear._rotary.size():
		_joints[i].target = float(_gear._rotary[i].target) - float(_joints[i].initial_relative_angle)
	for i: int in _gear._legs.size():
		_joints[_gear._rotary.size()+i].target = _gear._legs[i].target


func set_grapple_targets(targets: Array[RigidBody2D]) -> void:
	if _gear == null or _gear._spec.kind != "crane": return
	var empty := _gear._grapple.is_empty()
	_gear.set_grapple_targets(targets)
	_grapple_enabled = not targets.is_empty()
	if empty != _gear._grapple.is_empty(): _refresh_payload()


# A release and fresh catch of the same barrel must start a new lift.
# Report only the identity of the live hook pin, never a borrowed body.
func grapple_pin_for(target: RigidBody2D) -> int:
	if not _grapple_enabled or _gear == null or _gear._grapple.is_empty(): return 0
	if not is_instance_valid(target) or _gear._grapple.target.get_ref() != target: return 0
	var pin: PinJoint2D = _gear._grapple.node
	if not is_instance_valid(pin) or not pin.is_inside_tree() or pin.is_queued_for_deletion() \
			or pin.get_node_or_null(pin.node_b) != target \
			or pin.get_node_or_null(pin.node_a) != _gear._parts[_gear._bucket_index]: return 0
	return pin.get_instance_id()


func _refresh_payload() -> void:
	# A grapple changes the force and collision family only. No additional
	# bridge row, transform or ownership change for a borrowed load.
	var attached := _gear.bodies()
	attached.append_array(_gear.attached_payload_bodies())
	_vehicle.register_equipment_bodies(attached)
	_gear.exclude_assembly_bodies(_vehicle.assembly_bodies())


func material_identity() -> Dictionary:
	if _gear == null or _bucket == 0: return {}
	return {"bucket_id":_bucket,"assembly_generation":_generation}


func material_part() -> int:
	if _gear == null: return -1
	for joint: Dictionary in _joints:
		if joint.id in ["blade","bucket"]: return int(joint.b)
	return -1


func enable_material_tools(bucket_id: int, generation: int) -> bool:
	if _gear == null or _bucket == 0 or bucket_id != _bucket or generation != _generation: return false
	if _material_enabled: return true
	# Workbench can scale mass and inertia after apparatus construction.
	# Preserve the registered empty bucket independently of any native cargo.
	var index := _gear._bucket_index
	if index >= 0:
		var body := _gear._parts[index]
		_gear._base_masses[index] = body.mass
		var nominal := body.mass * _gear._sizes[index].length_squared() / 12.0
		if not is_equal_approx(nominal,body.inertia): _dry_inertia_offset = body.inertia - nominal
	_material_enabled = true
	return true


func material_requests() -> Array[Dictionary]:
	if not _material_enabled or not _in_flight.is_empty(): return []
	var requests := _gear.material_requests()
	if requests.is_empty(): return []
	var row: Dictionary = requests[0]
	if requests.size() != 1 or row.bucket_id != _bucket:
		fault = "Invalid tracked tool request identity."
		return []
	row["assembly_generation"] = _generation
	_in_flight = row.duplicate()
	return requests


func accept_material_receipt(receipt: Dictionary) -> bool:
	if not _material_enabled or _in_flight.is_empty() \
			or not receipt.get("assembly_generation") is int or receipt.assembly_generation != _generation \
			or not receipt.get("bucket_id") is int or receipt.bucket_id != _bucket \
			or not receipt.get("equipment_request_id") is int or receipt.equipment_request_id != _in_flight.request_id \
			or not receipt.get("ok") is bool: return false
	var result := receipt.duplicate(true)
	if result.ok:
		if not result.get("collected") is int or not result.get("released") is int \
				or not result.get("remaining") is int: return false
		var collected: int = result.get("collected",0)
		var released: int = result.get("released",0)
		if collected < 0 or released < 0 or collected+released > _in_flight.max_cells \
				or (collected > 0 and _in_flight.kind != "collect") or (released > 0 and _in_flight.kind != "release") \
				or result.get("remaining",-1) != _gear._bucket_count + collected - released: return false
	else:
		# A refused operation never changes cargo, even when its native
		# refusal precedes inventory sampling and returns empty fields.
		if result.get("collected",0) != 0 or result.get("released",0) != 0: return false
		result.erase("remaining")
		result.erase("carried_mass")
	var old_mass := _gear._bucket_mass
	if not _gear.accept_material_receipt(result): return false
	_in_flight.clear()
	# Equipment already updated the real bucket's mass, inertia and momentum.
	# Vehicle samples all registered bodies. Never add the cargo twice.
	if result.ok and _dry_inertia_offset != 0.0:
		var bucket := _gear._parts[_gear._bucket_index]
		var corrected := bucket.inertia + _dry_inertia_offset
		if _gear._bucket_mass > old_mass:
			var angular := Equipment._omega(bucket) * bucket.inertia / corrected
			PhysicsServer2D.body_set_state(bucket.get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY,angular)
		bucket.inertia = corrected
	get_parent().refresh_mass_properties()
	return true


func has_cargo() -> bool:
	return not _in_flight.is_empty() or (_gear != null and _gear._bucket_count > 0)


func refresh_observation() -> Dictionary:
	if _gear == null: return {}
	var result := _gear.refresh_observation()
	result["bucket_id"] = _bucket
	result["material_enabled"] = _material_enabled
	result["material_pending"] = not _in_flight.is_empty()
	result["grapple_enabled"] = _grapple_enabled
	return result


func clear_actions() -> void:
	if _gear != null: _gear.clear_actions()


func shutdown() -> void:
	if _gear == null: return
	var empty: Array[RigidBody2D] = []
	if is_instance_valid(_vehicle): _vehicle.register_equipment_bodies(empty)
	_joints.clear()
	_gear.shutdown()
	_gear.free()
	_gear = null
	_vehicle = null
	_material_enabled = false


func _exit_tree() -> void:
	shutdown()
