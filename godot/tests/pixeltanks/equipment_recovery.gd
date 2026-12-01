extends SceneTree

# Recovery apparatus exercises production tether forces with actual Rapier
# bodies. Chassis transforms are never assigned during operation.
const Equipment = preload("res://scripts/pixeltanks/pixeltanks_equipment.gd")
const Bridge = preload("res://scripts/rapier_physics_bridge.gd")
const DT: float = 1.0/60.0
var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error(label)


func _body(owner: Node2D, position_value: Vector2, size: Vector2, mass_value: float) -> RigidBody2D:
	var body := RigidBody2D.new()
	body.position = position_value
	body.mass = mass_value
	body.inertia = mass_value*size.length_squared()/12.0
	body.gravity_scale = 0.0
	body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.linear_damp = 0.0
	body.angular_damp = 0.0
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider)
	owner.add_child(body)
	return body


func _fixture(dynamic: bool, weak_cable: bool = false) -> Dictionary:
	var owner := Node2D.new()
	root.add_child(owner)
	var chassis: RigidBody2D = _body(owner,Vector2(80.0,100.0),Vector2(24.0,8.0),8.0)
	var equipment = Equipment.new()
	owner.add_child(equipment)
	var spec: Dictionary = Equipment.default_spec("none")
	spec.gravity = 0.0
	if weak_cable:
		spec.tether_max_force = 1000.0
		spec.tether_break_force = 1200.0
	_check(equipment.configure(chassis,spec,owner.get_world_2d().space,1)==OK,"recovery equipment admitted")
	var bodies: Array[RigidBody2D] = [chassis]
	var sizes := PackedVector2Array([Vector2(24.0,8.0)])
	var target: PhysicsBody2D
	if dynamic:
		target = _body(owner,Vector2(160.0,98.0),Vector2(8.0,8.0),4.0)
		bodies.append(target as RigidBody2D)
		sizes.append(Vector2(8.0,8.0))
	else:
		var support := StaticBody2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(4.0,400.0)
		var collider := CollisionShape2D.new()
		collider.shape = shape
		support.position = Vector2(200.0,100.0)
		support.add_child(collider)
		owner.add_child(support)
		target = support
	var bridge = Bridge.new()
	_check(bridge.initialize(owner.get_world_2d().space,bodies,sizes)==OK,"recovery actual physics admitted")
	bridge.step()
	return {"owner":owner,"chassis":chassis,"equipment":equipment,"target":target,"bridge":bridge,"spec":spec}


func _retire(fixture: Dictionary) -> void:
	fixture.bridge.shutdown()
	fixture.equipment.shutdown()
	fixture.owner.queue_free()
	await process_frame


func _run() -> void:
	var start: int = Time.get_ticks_usec()
	_check(ClassDB.class_exists("RapierPhysicsServer2D"),"selected Rapier backend required")
	if not failures.is_empty():
		_finish(start)
		return
	await _dynamic_winch()
	await _offset_center_winch()
	await _ground_anchor()
	await _overload()
	await _hook_lifecycle()
	_finish(start)


func _dynamic_winch() -> void:
	var f: Dictionary = _fixture(true)
	var e = f.equipment
	var chassis: RigidBody2D = f.chassis
	var target: RigidBody2D = f.target
	var no_hook_targets: Array[RigidBody2D] = []
	e.set_grapple_targets(no_hook_targets)
	_check(not e.attach_tether(Vector2.RIGHT,false),"ground anchor refuses an independent moving body")
	_check(e.attach_tether(Vector2.RIGHT,true),"winch attaches independent moving body")
	var original_distance: float = Equipment._pose(chassis).origin.distance_to(Equipment._pose(target).origin)
	var maximum_momentum: float = 0.0
	var maximum_force: float = 0.0
	var maximum_attachment_error: float = 0.0
	var initial_length: float = float(e.refresh_observation().tether.get("length",0.0))
	for tick: int in range(120):
		e.advance({"reel":1.0},DT)
		if not e._tether.is_empty():
			var actual: Vector2 = Equipment._pose(target)*Vector2(e._tether.local_point)
			maximum_attachment_error = maxf(maximum_attachment_error,actual.distance_to(Vector2(e._tether.point)))
		f.bridge.step()
		var momentum: Vector2 = Equipment._velocity(chassis)*chassis.mass+Equipment._velocity(target)*target.mass
		maximum_momentum = maxf(maximum_momentum,momentum.length())
		maximum_force = maxf(maximum_force,float(e.refresh_observation().tether.get("tension",0.0)))
	var observation: Dictionary = e.refresh_observation().tether
	_check(bool(observation.active),"dynamic winch survives bounded retraction")
	_check(Equipment._pose(chassis).origin.x>82.0 and Equipment._pose(target).origin.x<158.0,"equal/opposite winch forces move both independent bodies")
	_check(Equipment._pose(chassis).origin.distance_to(Equipment._pose(target).origin)<original_distance-10.0,"dynamic winch closes separation")
	_check(maximum_momentum<0.01,"isolated cable preserves total linear momentum")
	_check(maximum_attachment_error<0.001,"dynamic attachment follows local material point")
	_check(maximum_force<=float(f.spec.tether_max_force),"dynamic cable force remains bounded")
	e.clear_actions()
	var held_length: float = float(observation.get("length",0.0))
	for tick: int in range(30):
		e.advance({},DT)
		f.bridge.step()
	_check(is_equal_approx(float(e.refresh_observation().tether.get("length",-1.0)),held_length),"cleared controls cannot retain reel input")
	rows.append({"case":"dynamic_winch","physical_steps":151,"initial_length":initial_length,
		"final_length":held_length,"max_total_linear_momentum":maximum_momentum,
		"max_applied_tension":maximum_force,"max_attachment_error":maximum_attachment_error,
		"chassis":Equipment._pose(chassis).origin,"target":Equipment._pose(target).origin})
	target.free()
	e.advance({},DT)
	_check(not bool(e.refresh_observation().tether.active) and e.refresh_observation().tether.reason=="attachment_destroyed",
		"destroyed moving attachment releases weak target")
	await _retire(f)



func _offset_center_winch() -> void:
	var owner := Node2D.new()
	root.add_child(owner)
	var chassis: RigidBody2D = _body(owner,Vector2(80.0,100.0),Vector2(24.0,8.0),8.0)
	var target: RigidBody2D = _body(owner,Vector2(160.0,92.0),Vector2(8.0,8.0),4.0)
	# Authored collider offset produces a real AUTO centre of mass at (0,6).
	(target.get_child(0) as CollisionShape2D).position = Vector2(0.0,6.0)
	var equipment = Equipment.new()
	owner.add_child(equipment)
	var spec: Dictionary = Equipment.default_spec("none")
	spec.gravity = 0.0
	_check(equipment.configure(chassis,spec,owner.get_world_2d().space,1)==OK,"offset-body recovery equipment admitted")
	var bridge = Bridge.new()
	var bodies: Array[RigidBody2D] = [chassis,target]
	_check(bridge.initialize(owner.get_world_2d().space,bodies,PackedVector2Array([Vector2(24.0,8.0),Vector2(8.0,8.0)]))==OK,"offset-body actual physics admitted")
	bridge.step()
	var measured_com: Vector2 = Equipment._local_com(target)
	_check(measured_com.distance_to(Vector2(0.0,6.0))<0.001,"AUTO COM follows the actual offset collider")
	PhysicsServer2D.body_set_state(target.get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY,1.5)
	var world_com: Vector2 = Equipment._pose(target)*measured_com
	_check(Equipment._velocity_at(target,world_com).length()<0.001,"pure spinning body has zero point velocity at its actual COM")
	_check(equipment.attach_tether(Vector2.RIGHT,true),"winch reaches offset-body surface through its true COM height")
	equipment.advance({"reel":1.0},DT)
	var observed: Dictionary = equipment.refresh_observation().tether
	# The initial left-face contact has zero velocity along the horizontal
	# cable. Tension comes only from the known 16-cell/s reel extension.
	var expected: float = chassis.mass*45.0*16.0*DT
	_check(absf(float(observed.get("requested_tension",-1.0))-expected)<0.02,
		"offset-body damping uses physical contact velocity without false axial tension")
	rows.append({"case":"offset_auto_com","local_com":measured_com,"world_com":world_com,
		"expected_reel_tension":expected,"measured_tension":observed.get("requested_tension",-1.0),
		"angular_velocity":Equipment._omega(target),"physical_steps":1})
	bridge.shutdown()
	equipment.shutdown()
	owner.queue_free()
	await process_frame


func _ground_anchor() -> void:
	var f: Dictionary = _fixture(false)
	var e = f.equipment
	var chassis: RigidBody2D = f.chassis
	_check(e.attach_tether(Vector2.RIGHT,false),"ground anchor attaches actual static support")
	_check(not chassis.freeze and PhysicsServer2D.body_get_mode(chassis.get_rid())==PhysicsServer2D.BODY_MODE_RIGID,"anchor retains dynamic chassis")
	var start: Vector2 = Equipment._pose(chassis).origin
	var length: float = float(e.refresh_observation().tether.get("length",0.0))
	PhysicsServer2D.body_apply_central_impulse(chassis.get_rid(),Vector2(32.0,0.0))
	var maximum_slack_force: float = 0.0
	for tick: int in range(60):
		e.advance({"reel":1.0},DT)
		f.bridge.step()
		maximum_slack_force = maxf(maximum_slack_force,float(e.refresh_observation().tether.get("tension",0.0)))
	_check(Equipment._pose(chassis).origin.x>start.x+2.0,"anchored chassis moves freely into cable slack")
	_check(maximum_slack_force<0.01,"slack cable cannot push")
	_check(is_equal_approx(float(e.refresh_observation().tether.get("length",-1.0)),length),"ground anchor does not respond to winch reel")
	PhysicsServer2D.body_apply_central_impulse(chassis.get_rid(),Vector2(-300.0,0.0))
	var maximum_tension: float = 0.0
	for tick: int in range(180):
		e.advance({},DT)
		f.bridge.step()
		maximum_tension = maxf(maximum_tension,float(e.refresh_observation().tether.get("tension",0.0)))
	_check(bool(e.refresh_observation().tether.active),"anchor survives sub-threshold mechanical excitation")
	_check(maximum_tension>1.0 and maximum_tension<=float(f.spec.tether_max_force),"extended anchor supplies finite restoring tension")
	_check(Equipment._pose(chassis).is_finite(),"anchor excitation remains finite")
	rows.append({"case":"ground_anchor","physical_steps":241,"slack_force":maximum_slack_force,
		"max_tension":maximum_tension,"final":e.refresh_observation().tether})
	e.detach_tether()
	for repetition: int in range(8):
		_check(e.attach_tether(Vector2.RIGHT,false),"repeated anchor deployment "+str(repetition))
		e.detach_tether()
	_check(e.bodies().is_empty() and int(e.refresh_observation().joint_count)==0,"analytic tether cycles create no orphan rigid bodies or constraints")
	await _retire(f)


func _overload() -> void:
	var f: Dictionary = _fixture(false,true)
	var e = f.equipment
	var chassis: RigidBody2D = f.chassis
	_check(e.attach_tether(Vector2.RIGHT,false),"overload fixture anchor admitted")
	PhysicsServer2D.body_apply_central_impulse(chassis.get_rid(),Vector2(-2000.0,0.0))
	f.bridge.step()
	var applied_max: float = 0.0
	var requested_max: float = 0.0
	var broken_step: int = -1
	for tick: int in range(10):
		e.advance({},DT)
		var observed: Dictionary = e.refresh_observation().tether
		applied_max = maxf(applied_max,float(observed.get("tension",0.0)))
		requested_max = maxf(requested_max,float(observed.get("requested_tension",0.0)))
		f.bridge.step()
		if not bool(observed.active):
			broken_step = tick+1
			break
	_check(e.refresh_observation().tether.reason=="overload","sustained excess tension breaks cable")
	_check(broken_step==3,"overload requires exactly three consecutive loaded steps")
	_check(applied_max<=float(f.spec.tether_max_force),"breaking cable still obeys applied-force cap")
	_check(requested_max>float(f.spec.tether_break_force),"break is caused by measured requested tension")
	_check(Equipment._pose(chassis).is_finite(),"broken cable leaves a finite independent chassis")
	rows.append({"case":"overload","broken_step":broken_step,"applied_max":applied_max,"requested_max":requested_max,
		"final":e.refresh_observation().tether})
	await _retire(f)



func _hook_lifecycle() -> void:
	var owner := Node2D.new()
	root.add_child(owner)
	var chassis: RigidBody2D = _body(owner,Vector2(80.0,100.0),Vector2(24.0,8.0),8.0)
	chassis.freeze = true
	var equipment = Equipment.new()
	owner.add_child(equipment)
	_check(equipment.configure(chassis,{"kind":"crane","gravity":0.0,"outriggers":false},owner.get_world_2d().space,1)==OK,
		"hook lifecycle equipment admitted")
	var hook: RigidBody2D = equipment.bodies()[equipment._bucket_index]
	var payload: RigidBody2D = _body(owner,Equipment._pose(hook).origin+Vector2(0.0,10.0),Vector2(6.0,6.0),1.0)
	var bodies: Array[RigidBody2D] = [chassis]
	bodies.append_array(equipment.bodies())
	bodies.append(payload)
	var sizes := PackedVector2Array([Vector2(24.0,8.0)])
	sizes.append_array(equipment.body_sizes())
	sizes.append(Vector2(6.0,6.0))
	var bridge = Bridge.new()
	_check(bridge.initialize(owner.get_world_2d().space,bodies,sizes)==OK,"hook lifecycle real physics admitted")
	bridge.step()
	var initial_joints: int = int(equipment.refresh_observation().joint_count)
	var admitted: Array[RigidBody2D] = []
	equipment.set_grapple_targets(admitted)
	_check(not equipment.attach_grapple(),"empty ownership allowlist refuses hook target")
	admitted.append(payload)
	equipment.set_grapple_targets(admitted)
	_check(equipment.attach_grapple(),"explicit independent hook target admitted")
	_check(int(equipment.refresh_observation().joint_count)==initial_joints+1,"hook owns exactly one added constraint")
	admitted.clear()
	equipment.set_grapple_targets(admitted)
	_check(not bool(equipment.refresh_observation().grapple_attached),"withdrawing ownership admission releases hook")
	admitted.append(payload)
	equipment.set_grapple_targets(admitted)
	_check(equipment.attach_grapple(),"hook may reattach after renewed ownership admission")
	var continuation: Variant = JSON.parse_string(JSON.stringify(equipment.export_state()))
	_check(continuation is Dictionary and equipment.restore_state(continuation)==OK,"live hook equipment state reopens through JSON")
	_check(not bool(equipment.refresh_observation().grapple_attached) and equipment.attached_payload_bodies().is_empty(),
		"reopening deliberately releases external attachment and assembly membership")
	_check(int(equipment.refresh_observation().joint_count)==initial_joints,"reopening retires the live external pin")
	_check(is_instance_valid(payload) and payload.is_inside_tree(),"reopening preserves independent payload ownership")
	_check(equipment.attach_grapple(),"released continuation payload remains physically attachable")
	# A topology refresh may include the currently held independent load.
	var held_assembly: Array[RigidBody2D] = [chassis]
	held_assembly.append_array(equipment.bodies())
	held_assembly.append(payload)
	equipment.exclude_assembly_bodies(held_assembly)
	_check(payload.get_rid() in equipment._excluded and payload in hook.get_collision_exceptions(),
		"held load may be excluded during an assembly topology refresh")
	equipment.detach_grapple()
	held_assembly.erase(payload)
	equipment.exclude_assembly_bodies(held_assembly)
	_check(payload.get_rid() not in equipment._excluded and payload not in hook.get_collision_exceptions(),
		"replacement membership clears released-load ray and physical exclusions")
	_check(equipment.attach_grapple(),"released load is physically reacquired after a topology refresh")
	owner.remove_child(payload)
	equipment.advance({},DT)
	_check(not bool(equipment.refresh_observation().grapple_attached),"leaving the scene releases payload attachment")
	_check(equipment.attached_payload_bodies().is_empty(),"removed payload leaves assembly membership")
	_check(int(equipment.refresh_observation().joint_count)==initial_joints,"removed payload leaves no owned hook constraint")
	_check(is_instance_valid(payload),"equipment never destroys externally owned payload")
	payload.free()
	bridge.shutdown()
	# Actual destruction while hooked differs from mere scene removal.
	# The external owner then readmits its surviving body roster.
	var doomed: RigidBody2D = _body(owner,Equipment._pose(hook).origin+Vector2(0.0,10.0),Vector2(6.0,6.0),1.0)
	bodies = [chassis]
	bodies.append_array(equipment.bodies())
	bodies.append(doomed)
	bridge = Bridge.new()
	_check(bridge.initialize(owner.get_world_2d().space,bodies,sizes)==OK,"replacement live hook roster admitted")
	bridge.step()
	admitted.clear()
	admitted.append(doomed)
	equipment.set_grapple_targets(admitted)
	_check(equipment.attach_grapple(),"independent payload is hooked immediately before actual destruction")
	doomed.free()
	equipment.advance({},DT)
	_check(not is_instance_valid(doomed) and not bool(equipment.refresh_observation().grapple_attached),
		"destroying the live payload releases the weakly owned attachment")
	_check(equipment.attached_payload_bodies().is_empty() and int(equipment.refresh_observation().joint_count)==initial_joints,
		"destroyed payload leaves neither membership nor an owned lifting pin")
	bridge.shutdown()
	bodies = [chassis]
	bodies.append_array(equipment.bodies())
	var surviving_sizes := PackedVector2Array([Vector2(24.0,8.0)])
	surviving_sizes.append_array(equipment.body_sizes())
	bridge = Bridge.new()
	_check(bridge.initialize(owner.get_world_2d().space,bodies,surviving_sizes)==OK,
		"surviving machinery resumes with the external owner's reduced body roster")
	var finite: bool = true
	for tick: int in range(60):
		equipment.advance({},DT)
		bridge.step()
		for part: RigidBody2D in equipment.bodies():
			finite = finite and Equipment._pose(part).is_finite() and Equipment._velocity(part).is_finite() and is_finite(Equipment._omega(part))
	_check(finite and equipment.fault.is_empty(),"machinery remains finite after live payload destruction")
	rows.append({"case":"destroyed_hook_payload","physical_steps":62,"joint_count":int(equipment.refresh_observation().joint_count),
		"attachment":bool(equipment.refresh_observation().grapple_attached),"finite":finite})
	bridge.shutdown()
	equipment.shutdown()
	owner.queue_free()
	await process_frame


func _finish(started: int) -> void:
	var encoded: String = JSON.stringify({"suite":"pixeltanks-equipment-recovery-v1",
		"checks":checks,"failures":failures,"rows":rows,"wall_ms":(Time.get_ticks_usec()-started)/1000.0,
		"godot":Engine.get_version_info().string,"physics_engine":ProjectSettings.get_setting("physics/2d/physics_engine",""),
		"scope":"actual production tether and Rapier bodies; isolated from terrain evolution"})
	print("PIXELTANKS_EQUIPMENT_RECOVERY_RESULT "+encoded)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--pixeltanks-output="):
			var output := FileAccess.open(argument.trim_prefix("--pixeltanks-output="),FileAccess.WRITE)
			if output != null: output.store_string(encoded+"\n")
	quit(0 if failures.is_empty() else 1)
