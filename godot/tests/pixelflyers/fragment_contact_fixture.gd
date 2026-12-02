extends RefCounted

# Actual ordinary AircraftRig and pinned Rapier, with static contact specimens.
# This does not include the native World and cannot qualify World placement.
const Aircraft = preload("res://scripts/pixelflyers/catalogue.gd")
const Structure = preload("res://scripts/pixelflyers/aircraft_structure.gd")
const Rig = preload("res://scripts/pixelflyers/aircraft_rig.gd")
const Bridge = preload("res://scripts/rapier_physics_bridge.gd")
const Cargo = preload("res://scripts/pixelflyers/payload.gd")
const DT := 1.0/60.0

var _host: Node2D
var _check: Callable
var _rig: Node2D
var _bridge: RefCounted
var _generation := 401

func run(host: Node2D, check: Callable) -> Dictionary:
	_host = host
	_check = check
	var baseline_children := host.get_child_count()
	var source: Dictionary = Aircraft.initial_state("pxf_kestrel")
	var native: RefCounted = Structure.new()
	_check.call(native.restore(source.structure).accepted and native.remove_rect(Rect2i(36,11,1,4)).accepted,
		"fragment contact specimen cuts real native engine attachment")
	var plan: Dictionary = native.prepare_fragments(_generation,1,4)
	_check.call(bool(plan.get("accepted",false)) and plan.fragment_states.size()==1,"contact specimen reserves actual coherent child")
	if not bool(plan.get("accepted",false)) or plan.fragment_states.size()!=1: return {}
	var admitted: Dictionary = native.adopt_fragments(plan,_generation)
	_check.call(bool(admitted.get("accepted",false)) and admitted.fragments.size()==1,"contact specimen adopts exclusive native child")
	if not bool(admitted.get("accepted",false)) or admitted.fragments.size()!=1: return {}
	var fragment: RefCounted = admitted.fragments[0]
	var state := source.duplicate(true)
	state.model = Aircraft.FRAGMENT
	state.structure = fragment.export_state()
	state.flight.model = "thrust"
	state.flight.max_thrust = 0.0
	state.flight.torque = 0.0
	state.flight.gravity = 0.0
	state.flight.aero_scale = 0.0
	state.flight.body_drag_area = 0.0
	state.flight.angular_damping = 0.0
	state.flight.surfaces = []
	state.flight.wing_area = 0.0
	state.assistance = "manual"
	state.ballast = 0.0
	state.ballast_offset = [0.0,0.0]
	state.environment_damage = false
	var cargo: RefCounted = Cargo.new()
	cargo.configure({"capacity":0,"stock":0})
	state.payload = cargo.snapshot()
	var wall := _obstacle(Vector2(250,150),Vector2(8,300))
	var floor_body := _obstacle(Vector2(150,260),Vector2(500,12))
	var motion := {"position":Vector2(120,100),"angle":0.0,"velocity":Vector2(180,100),"omega":0.35}
	if not _install(state,motion):
		wall.free()
		floor_body.free()
		return {}
	var begin: Dictionary = _motion()
	var events: Array = []
	var moved := 0.0
	var body_revisions: Array = []
	for tick: int in 360:
		_rig.advance({},DT,true)
		_bridge.step()
		_rig.complete_step()
		var actual := _motion()
		moved = maxf(moved,Vector2(actual.position).distance_to(begin.position))
		var body: RigidBody2D = _rig._parts[0]
		var direct := PhysicsServer2D.body_get_direct_state(body.get_rid())
		var target: RID = wall.get_rid() if events.is_empty() else floor_body.get_rid()
		var selected := -1
		for contact: int in direct.get_contact_count():
			if direct.get_contact_collider(contact)==target and direct.get_contact_impulse(contact).length()>0.00001:
				selected = contact
				break
		if selected<0: continue
		var before: Dictionary = _rig.structure.snapshot()
		# The pinned backend's "local" contact position is world coordinates,
		# as measured by the #833 donor. Convert into original grid coordinates.
		var world_point: Vector2 = direct.get_contact_local_position(selected)
		var local_point := (world_point-Vector2(actual.position)).rotated(-float(actual.angle))
		var grid_point := local_point+Vector2(before.size)*0.5
		var impulse: Vector2 = direct.get_contact_impulse(selected)
		_check.call(grid_point.is_finite() and grid_point.x>=-2.0 and grid_point.x<=float(before.size.x)+2.0 and
			grid_point.y>=-2.0 and grid_point.y<=float(before.size.y)+2.0,"actual contact transforms into native fragment grid")
		var damage: Dictionary = _rig.structure.damage_disc(grid_point,2.0,2,before.revision,before.signature)
		_check.call(damage.accepted and damage.changed_cells==2,"actual moving-fragment contact removes two bounded native cells")
		if not bool(damage.get("accepted",false)) or int(damage.get("changed_cells",0))!=2: break
		var after: Dictionary = _rig.structure.snapshot()
		_check.call(after.mass<before.mass and after.occupied_cells==before.occupied_cells-2,
			"contact-derived damage changes native fragment mass and geometry")
		state = _rig.capture_aircraft_state()
		var next_motion := actual.duplicate(true)
		next_motion.velocity = Structure.velocity_after_com_shift(actual.velocity,float(actual.omega),float(actual.angle),
			before.center_of_mass,after.center_of_mass)
		var obsolete := body.get_instance_id()
		_bridge.shutdown()
		_rig.close()
		_rig.free()
		_rig = null
		_generation += 1
		if not _install(state,next_motion): break
		_check.call(not is_instance_id_valid(obsolete),"damaged fragment retires obsolete physical body before next step")
		var published: Dictionary = _rig.structure.snapshot()
		var new_body: RigidBody2D = _rig._parts[0]
		_check.call(is_equal_approx(new_body.mass,published.mass) and is_equal_approx(new_body.inertia,published.inertia) and
			new_body.center_of_mass.distance_to(published.center_of_mass)<0.00001,"replacement fragment publishes actual changed mass matrix")
		var replacement := _motion()
		_check.call(Vector2(replacement.position).distance_to(actual.position)<0.0001 and
			Vector2(replacement.velocity).distance_to(next_motion.velocity)<0.0001 and
			absf(float(replacement.omega)-float(actual.omega))<0.0001,"reconstruction preserves observed moving pose and point velocity")
		events.append({"tick":tick,"collider":"wall" if events.is_empty() else "floor","world_point":world_point,
			"grid_point":grid_point,"impulse":impulse,"before_cells":before.occupied_cells,"after_cells":after.occupied_cells,
			"before_mass":before.mass,"after_mass":after.mass,"revision":after.revision})
		body_revisions.append(after.revision)
		if events.size()==2: break
	_check.call(moved>30.0,"coherent fragment traverses actual solver space before second damage")
	_check.call(events.size()==2,"promoted fragment has separate actual wall and floor impacts after reconstruction")
	var final: Dictionary = _rig.structure.snapshot() if is_instance_valid(_rig) else {}
	if not final.is_empty():
		_check.call(final.pending_material_cells==4 and absf(float(final.mass_balance_error))<0.000001 and final.cell_balance_error==0,
			"two real contacts retain all removed matter in the same native fragment ledger")
		for _tick: int in 60:
			_rig.advance({},DT,true)
			_bridge.step()
			_rig.complete_step()
		_check.call(Vector2(_motion().velocity).is_finite(),"twice-damaged fragment continues ordinary physical interaction")
	if _bridge!=null: _bridge.shutdown()
	if is_instance_valid(_rig):
		_rig.close()
		_rig.free()
	_rig = null
	wall.free()
	floor_body.free()
	_check.call(host.get_child_count()==baseline_children,"fragment contact specimen retires all physical nodes")
	return {"scope":"ordinary AircraftRig and actual Rapier contacts; no native World placement","events":events,
		"distance":moved,"body_revisions":body_revisions,"pending_material_cells":final.get("pending_material_cells",-1)}

func _obstacle(position: Vector2, size: Vector2) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.position = position
	body.collision_layer = 1
	body.collision_mask = 1
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider)
	_host.add_child(body)
	return body

func _install(state: Dictionary, motion: Dictionary) -> bool:
	_rig = Rig.new()
	_host.add_child(_rig)
	var configured: bool = _rig.configure(Aircraft.definition(Aircraft.FRAGMENT,state),motion.position,0,_generation,
		-1,{},false,float(motion.angle))==OK
	_check.call(configured,"coherent fragment enters ordinary AircraftRig at captured physical pose")
	if not configured:
		_rig.free()
		_rig = null
		return false
	var body: RigidBody2D = _rig._parts[0]
	body.can_sleep = false
	PhysicsServer2D.body_set_state(body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,motion.velocity)
	PhysicsServer2D.body_set_state(body.get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY,motion.omega)
	_bridge = Bridge.new()
	var bodies: Array[RigidBody2D] = [body]
	var initialized: bool = _bridge.initialize(_host.get_world_2d().space,bodies,PackedVector2Array([Vector2(48,24)]))==OK
	_check.call(initialized,"fragment geometry participates in the actual manual Rapier owner")
	return initialized

func _motion() -> Dictionary:
	var body: RigidBody2D = _rig._parts[0]
	var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
	return {"position":pose.origin,"angle":pose.get_rotation(),
		"velocity":PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
		"omega":PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)}
