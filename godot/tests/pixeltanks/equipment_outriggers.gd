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
	_finish(started)


func _case(deployed: bool) -> Dictionary:
	var label: String = "deployed" if deployed else "retracted"
	var owner := Node2D.new()
	root.add_child(owner)
	var floor_body := StaticBody2D.new()
	var floor_shape := CollisionShape2D.new()
	var floor_rectangle := RectangleShape2D.new()
	floor_rectangle.size = Vector2(700.0,8.0)
	floor_shape.shape = floor_rectangle
	floor_body.position = Vector2(220.0,300.0)
	floor_body.add_child(floor_shape)
	owner.add_child(floor_body)
	var vehicle = Vehicle.new()
	owner.add_child(vehicle)
	var definition: Dictionary = Definitions.entry("atlas","sampled")
	_check(vehicle.configure(definition,Vector2(100.0,260.0),owner.get_world_2d().space)==OK,label+": actual vehicle admitted")
	var equipment = Equipment.new()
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
	var equipment_bodies: Array[RigidBody2D] = equipment.bodies()
	vehicle.register_equipment_bodies(equipment_bodies)
	# Establish support before loading. The earlier fixture began with an
	# airborne load before the support stroke had completed.
	for tick: int in range(300):
		vehicle.advance({"brake":true},DT)
		equipment.advance({"outriggers":deployed and tick==0},DT)
		bridge.step()
		vehicle.complete_step()
	var before_loading: Dictionary = {"vehicle":vehicle.refresh_observation(),
		"equipment":equipment.refresh_observation()}
	# Explicit paused apparatus placement of the independent load, before
	# attachment. No transforms are assigned while the payload is operated.
	var initial_load_position: Vector2 = Equipment._pose(hook).origin+Vector2(0.0,10.0)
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
	var tilt_sum: float = 0.0
	var support_sum: float = 0.0
	var wheel_sum: float = 0.0
	var foot_contact_ticks: int = 0
	var steady_count: int = 0
	var started: int = Time.get_ticks_usec()
	var loading_trace: Array[Dictionary] = []
	for tick: int in range(720):
		vehicle.advance({"brake":true},DT)
		equipment.advance({},DT)
		bridge.step()
		vehicle.complete_step()
		for body: RigidBody2D in bodies:
			finite = finite and Equipment._pose(body).is_finite() and Equipment._velocity(body).is_finite()
		var tilt: float = absf(wrapf(Equipment._pose(vehicle.chassis_body()).get_rotation(),-PI,PI))
		max_tilt = maxf(max_tilt,tilt)
		if tick in [0,15,30,60,120,240,480,719]:
			loading_trace.append({"tick":tick,"tilt":tilt,"feet":equipment.refresh_observation().outriggers,
				"payload":Equipment._pose(payload).origin,"hook_gap":equipment.refresh_observation().get("grapple_anchor_error_cells",-1.0)})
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
	var row: Dictionary = {"deployed":deployed,"settling_ticks":300,"ticks":720,"before_loading":before_loading,"loading_trace":loading_trace,"wall_ms":(Time.get_ticks_usec()-started)/1000.0,
		"mean_abs_tilt":tilt_sum/maxi(1,steady_count),"max_abs_tilt":max_tilt,
		"mean_support_force":support_sum/maxi(1,steady_count),
		"mean_wheel_support":wheel_sum/maxi(1,steady_count),
		"foot_contact_ticks":foot_contact_ticks,"steady_ticks":steady_count,
		"finite":finite,"vehicle":vehicle.refresh_observation(),"equipment":equipment.refresh_observation(),
		"scope":"actual production crawler and payload; floor collider only, no native terrain"}
	rows.append(row)
	_check(finite,label+": loaded mechanism remains finite")
	_check(not vehicle.chassis_body().freeze,label+": supports do not freeze chassis")
	_check(bool(equipment.refresh_observation().grapple_attached),label+": lifting constraint survives load transfer")
	if deployed:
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
