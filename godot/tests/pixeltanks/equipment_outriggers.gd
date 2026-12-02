extends SceneTree

# Coupled outrigger load-transfer witness with the production crawler, powered
# crane, an independently registered payload, and a real static floor.
const Vehicle = preload("res://scripts/pixeltanks/pixeltanks_vehicle.gd")
const Definitions = preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
const Equipment = preload("res://scripts/pixeltanks/pixeltanks_equipment.gd")
const Bridge = preload("res://scripts/rapier_physics_bridge.gd")
const DT: float = 1.0/60.0
var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run")

func _create_equipment() -> Node2D:
	return Equipment.new()


func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error(label)


func _run() -> void:
	var started: int = Time.get_ticks_usec()
	_check(ClassDB.class_exists("RapierPhysicsServer2D"),"selected Rapier backend required")
	if not failures.is_empty():
		_finish(started)
		return
	var retracted: Dictionary = await _case(false)
	var deployed: Dictionary = await _case(true)
	if not retracted.is_empty() and not deployed.is_empty():
		_check(float(deployed.mean_support_force)>float(retracted.mean_support_force)+50.0,
			"deployed support feet carry more positive actuator load")
		_check(float(deployed.mean_abs_tilt)<float(retracted.mean_abs_tilt),
			"deployed outriggers reduce loaded chassis tilt")
	var lost_support: Dictionary = await _case(true,true)
	if not lost_support.is_empty() and not deployed.is_empty():
		_check(float(lost_support.max_abs_tilt)>float(deployed.max_abs_tilt)+0.03,
			"removing a loaded support produces a measured mechanical attitude response")
	_finish(started)


func _case(deployed: bool, remove_support: bool = false) -> Dictionary:
	var label: String = "deployed_then_support_removed" if remove_support else ("deployed" if deployed else "retracted")
	var owner := Node2D.new()
	root.add_child(owner)
	var floor_body := StaticBody2D.new()
	var floor_shape := CollisionShape2D.new()
	var floor_rectangle := RectangleShape2D.new()
	floor_rectangle.size = Vector2(258.0,8.0) if remove_support else Vector2(700.0,8.0)
	floor_shape.shape = floor_rectangle
	floor_body.position = Vector2(-1.0,300.0) if remove_support else Vector2(220.0,300.0)
	floor_body.add_child(floor_shape)
	owner.add_child(floor_body)
	var support_plate: StaticBody2D = null
	if remove_support:
		# A separate real ground plate supports the front foot at x~134.
		# Removing it later leaves a 32-cell opening beside the track support.
		support_plate = _ground_plate(owner,Vector2(144.0,300.0),Vector2(32.0,8.0))
		_ground_plate(owner,Vector2(365.0,300.0),Vector2(410.0,8.0))
	var vehicle = Vehicle.new()
	owner.add_child(vehicle)
	var definition: Dictionary = Definitions.entry("atlas","sampled")
	_check(vehicle.configure(definition,Vector2(100.0,260.0),owner.get_world_2d().space)==OK,label+": actual vehicle admitted")
	var equipment = _create_equipment()
	owner.add_child(equipment)
	_check(equipment.configure(vehicle.chassis_body(),definition.equipment,owner.get_world_2d().space,1)==OK,label+": crane and feet admitted")
	var hook: RigidBody2D = equipment.bodies()[equipment._bucket_index]
	var payload := RigidBody2D.new()
	payload.position = Vector2(650.0,100.0) # Inert fixture storage until loading begins.
	payload.mass = 6.0
	payload.inertia = 36.0
	payload.gravity_scale = float(definition.gravity)/float(ProjectSettings.get_setting("physics/2d/default_gravity",980.0))
	payload.freeze = true
	var payload_shape := CollisionShape2D.new()
	var payload_rectangle := RectangleShape2D.new()
	payload_rectangle.size = Vector2(6.0,6.0)
	payload_shape.shape = payload_rectangle
	payload.add_child(payload_shape)
	owner.add_child(payload)
	var bodies: Array[RigidBody2D] = vehicle.bodies()
	bodies.append_array(equipment.bodies())
	bodies.append(payload)
	var sizes: PackedVector2Array = vehicle.body_sizes()
	sizes.append_array(equipment.body_sizes())
	sizes.append(Vector2(6.0,6.0))
	var own: Array[RigidBody2D] = vehicle.assembly_bodies()
	own.append_array(equipment.bodies())
	equipment.exclude_assembly_bodies(own)
	var bridge = Bridge.new()
	var admitted: Error = bridge.initialize(owner.get_world_2d().space,bodies,sizes)
	_check(admitted==OK,label+": actual Rapier assembly admitted")
	if admitted != OK:
		equipment.shutdown()
		vehicle.shutdown()
		owner.queue_free()
		await process_frame
		return {}
	bridge.step()
	var ground_pose: Transform2D = PhysicsServer2D.body_get_state(floor_body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
	_check(ground_pose.origin.distance_to(floor_body.global_position)<0.001,label+": authored static ground pose reaches physics")
	var equipment_bodies: Array[RigidBody2D] = equipment.bodies()
	vehicle.register_equipment_bodies(equipment_bodies)
	# Establish support before loading. The earlier fixture began with an
	# airborne load before the support stroke had completed.
	for tick: int in range(300):
		vehicle.advance({"brake":true},DT)
		var axes := Vector3.ZERO
		var loading_targets := Vector3(-1.35,1.9,-0.8)
		for index: int in range(3):
			axes[index] = clampf((loading_targets[index]-float(equipment._rotary[index].target))/1.2/DT,-0.30,0.30)
		equipment.advance({"outriggers":deployed and tick==0,"equipment_axis":axes},DT)
		bridge.step()
		vehicle.complete_step()
	var before_loading: Dictionary = {"vehicle":vehicle.refresh_observation(),
		"equipment":equipment.refresh_observation(),"support_geometry":_support_geometry(vehicle,equipment)}
	# Explicit paused apparatus placement of the independent load, before
	# attachment. No transforms are assigned while the payload is operated.
	var initial_load_position: Vector2 = Equipment._pose(hook).origin+Vector2(0.0,10.0)
	_check(initial_load_position.y+3.0<296.0,label+": actuator-positioned hook has clear loading space above floor")
	# Frozen nodes do not receive normal dynamic pose synchronization. Keep
	# scene and server placement coherent before unfreezing or creating joints.
	payload.global_transform = Transform2D(0.0,initial_load_position)
	PhysicsServer2D.body_set_state(payload.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM,Transform2D(0.0,initial_load_position))
	PhysicsServer2D.body_set_state(payload.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,Vector2.ZERO)
	PhysicsServer2D.body_set_state(payload.get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY,0.0)
	bridge.step()
	_check(Equipment._pose(payload).origin.distance_to(initial_load_position)<0.01,label+": authored frozen payload pose reaches physics")
	_check(equipment.attach_grapple(),label+": real independent load attached after support preparation")
	payload.freeze = false
	_check(Equipment._pose(payload).origin.distance_to(initial_load_position)<0.01,label+": unfreezing preserves authored payload placement")
	var assembly: Array[RigidBody2D] = equipment.bodies()
	assembly.append_array(equipment.attached_payload_bodies())
	vehicle.register_equipment_bodies(assembly)
	var finite: bool = true
	var max_tilt: float = 0.0
	var maximum_hook_error: float = 0.0
	var tilt_sum: float = 0.0
	var support_sum: float = 0.0
	var wheel_sum: float = 0.0
	var foot_contact_ticks: int = 0
	var steady_count: int = 0
	var started: int = Time.get_ticks_usec()
	var loading_trace: Array[Dictionary] = []
	var support_removed: bool = false
	var post_removal_no_front_contact: int = 0
	for tick: int in range(720):
		if remove_support and tick==360:
			_check(_has_contact(equipment._legs[1].body,support_plate.get_rid()),label+": loaded front foot contacts the specific removable plate")
			_check(not _has_contact(equipment._legs[0].body,support_plate.get_rid()),label+": rear support remains on independent ground")
			support_plate.free()
			support_removed = true
		vehicle.advance({"brake":true},DT)
		equipment.advance({},DT)
		bridge.step()
		vehicle.complete_step()
		for body: RigidBody2D in bodies:
			finite = finite and Equipment._pose(body).is_finite() and Equipment._velocity(body).is_finite()
		var tilt: float = absf(wrapf(Equipment._pose(vehicle.chassis_body()).get_rotation(),-PI,PI))
		max_tilt = maxf(max_tilt,tilt)
		maximum_hook_error = maxf(maximum_hook_error,float(equipment.refresh_observation().get("grapple_anchor_error_cells",-1.0)))
		if remove_support and tick>361:
			var front_state: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(equipment._legs[1].body.get_rid())
			if front_state != null and front_state.get_contact_count()==0:
				post_removal_no_front_contact += 1
		if tick in [0,15,30,60,120,240,359,361,390,480,719]:
			loading_trace.append({"tick":tick,"tilt":tilt,"feet":equipment.refresh_observation().outriggers,
				"payload":Equipment._pose(payload).origin,"hook_gap":equipment.refresh_observation().get("grapple_anchor_error_cells",-1.0),
				"support_geometry":_support_geometry(vehicle,equipment,payload)})
		if tick>=600:
			steady_count += 1
			tilt_sum += tilt
			wheel_sum += float(vehicle.refresh_observation().get("normal_load_estimate",0.0))
			var contacts: int = 0
			for leg: Dictionary in equipment._legs:
				var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(leg.body.get_rid())
				var count: int = direct.get_contact_count() if direct != null else 0
				contacts += count
				if count>0: support_sum += maxf(0.0,float(leg.force))
			if contacts>0: foot_contact_ticks += 1
	var row: Dictionary = {"deployed":deployed,"support_removed":support_removed,
		"post_removal_no_front_contact":post_removal_no_front_contact,"settling_ticks":300,"ticks":720,"before_loading":before_loading,"loading_trace":loading_trace,"wall_ms":(Time.get_ticks_usec()-started)/1000.0,
		"mean_abs_tilt":tilt_sum/maxi(1,steady_count),"max_abs_tilt":max_tilt,"maximum_hook_error":maximum_hook_error,
		"mean_support_force":support_sum/maxi(1,steady_count),
		"mean_wheel_support":wheel_sum/maxi(1,steady_count),
		"foot_contact_ticks":foot_contact_ticks,"steady_ticks":steady_count,
		"finite":finite,"vehicle":vehicle.refresh_observation(),"equipment":equipment.refresh_observation(),
		"support_geometry":_support_geometry(vehicle,equipment,payload),
		"scope":"actual production crawler and six-mass payload; actuator-positioned loading pose; floor collider only, no native terrain"}
	rows.append(row)
	_check(finite,label+": loaded mechanism remains finite")
	_check(maximum_hook_error<2.0,label+": lifting pin remains geometrically bounded")
	_check(not vehicle.chassis_body().freeze,label+": supports do not freeze chassis")
	_check(bool(equipment.refresh_observation().grapple_attached),label+": lifting constraint survives load transfer")
	if remove_support:
		_check(support_removed and not is_instance_valid(support_plate),label+": physical support collider is destroyed")
		_check(post_removal_no_front_contact>0,label+": loaded foot experiences actual contact loss")
	if deployed and not remove_support:
		_check(foot_contact_ticks>60,label+": actual support feet sustain contact")
		_check(float(row.mean_support_force)>100.0,label+": supports carry positive load")
		_check(float(row.mean_abs_tilt)<0.35,label+": loaded chassis remains within twenty degrees")
	equipment.detach_grapple()
	bridge.shutdown()
	equipment.shutdown()
	vehicle.shutdown()
	owner.queue_free()
	await process_frame
	return row





func _has_contact(body: RigidBody2D, collider: RID) -> bool:
	var state: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(body.get_rid())
	if state == null: return false
	for index: int in range(state.get_contact_count()):
		if state.get_contact_collider(index)==collider: return true
	return false


func _ground_plate(owner: Node2D, center: Vector2, size: Vector2) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.position = center
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider)
	owner.add_child(body)
	return body


func _support_geometry(vehicle: Node, equipment: Node, payload: RigidBody2D = null) -> Dictionary:
	var members: Array[RigidBody2D] = vehicle.bodies()
	members.append_array(equipment.bodies())
	if is_instance_valid(payload) and bool(equipment.refresh_observation().grapple_attached):
		members.append(payload)
	var mass_sum: float = 0.0
	var weighted: Vector2 = Vector2.ZERO
	for body: RigidBody2D in members:
		var center: Vector2 = Equipment._pose(body)*Equipment._local_com(body)
		mass_sum += body.mass
		weighted += center*body.mass
	var center: Vector2 = weighted/maxf(0.0001,mass_sum)
	var left: float = INF
	var right: float = -INF
	var contacts: int = 0
	for leg: Dictionary in equipment._legs:
		var pose: Transform2D = Equipment._pose(leg.body)
		for corner: Vector2 in [Vector2(-3.5,1.0),Vector2(3.5,1.0)]:
			var point: Vector2 = pose*corner
			left = minf(left,point.x)
			right = maxf(right,point.x)
		var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(leg.body.get_rid())
		if direct != null: contacts += direct.get_contact_count()
	return {"mass":mass_sum,"combined_center_of_mass":center,"foot_sole_span":[left,right],
		"projected_com_margin":minf(center.x-left,right-center.x),"foot_contacts":contacts,
		"semantics":"mass-weighted actual body COM; projected foot-sole geometry, not solver support polygon"}

func _finish(started: int) -> void:
	var encoded: String = JSON.stringify({"suite":"pixeltanks-equipment-outriggers-v1",
		"checks":checks,"failures":failures,"rows":rows,"wall_ms":(Time.get_ticks_usec()-started)/1000.0,
		"godot":Engine.get_version_info().string,"owner_physically_qualified":false})
	print("PIXELTANKS_EQUIPMENT_OUTRIGGERS_RESULT "+encoded)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--pixeltanks-output="):
			var output := FileAccess.open(argument.trim_prefix("--pixeltanks-output="),FileAccess.WRITE)
			if output != null: output.store_string(encoded+"\n")
	quit(0 if failures.is_empty() else 1)
