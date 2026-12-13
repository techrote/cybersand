extends SceneTree

# Real torque-impulse energy and ordinary native Workshop continuity. No fake
# effort receipts or second physics step. Solver work is measured separately.
const Equipment = preload("res://scripts/machinery_lab/equipment.gd")
const Runtime = preload("res://scripts/machinery_lab/machinery_runtime.gd")
const Bridge = preload("res://scripts/rapier_physics_bridge.gd")
const Definitions = preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
const DT: float = 1.0 / 60.0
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
	var start: int = Time.get_ticks_usec()
	_check(ClassDB.class_exists(&"RapierPhysicsServer2D"), "selected Rapier required")
	_check(ClassDB.class_exists(&"CyberNativeCellWorld"), "source native World required")
	if failures.is_empty():
		await _power_case()
		await _support_case()
		await _hook_case()
		await _grade_case()
		await _beveled_mount_case()
		await _dry_carrier_mass_case()
	var result: Dictionary = {"suite":"mechanogenesis-equipment-v1", "checks":checks,
		"failures":failures, "rows":rows, "wall_ms":(Time.get_ticks_usec()-start)/1000.0,
		"godot":Engine.get_version_info().string, "owner_physically_qualified":false}
	print("MECHANOGENESIS_EQUIPMENT "+JSON.stringify(result))
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--pixeltanks-output="):
			var output := FileAccess.open(argument.trim_prefix("--pixeltanks-output="),FileAccess.WRITE)
			if output != null: output.store_string(JSON.stringify(result)+"\n")
	quit(0 if failures.is_empty() else 1)

func _dry_carrier_mass_case() -> void:
	var plain_definition: Dictionary = Definitions.entry("excavator","raycast_virtual")
	plain_definition.erase("initial_ballast_mass")
	plain_definition.erase("initial_ballast_offset_x")
	plain_definition.equipment["carrier_dry_mass"] = plain_definition.chassis_mass
	var stocked_definition: Dictionary = plain_definition.duplicate(true)
	stocked_definition.initial_ballast_mass = 4.0
	stocked_definition.initial_ballast_offset_x = -18.0
	var equipment_masses: Array[float] = []
	var assembly_masses: Array[float] = []
	for definition: Dictionary in [plain_definition,stocked_definition]:
		var runtime := Runtime.new()
		root.add_child(runtime)
		_check(runtime.configure({"definition":definition,"environment":"articulation",
			"extent":Vector2i(512,512),"workers":1}),"dry carrier: actual matched equipment assembly admitted")
		if not runtime.active():
			runtime.free()
			continue
		for index: int in range(90): runtime.step({"brake":true},true)
		_check(not runtime.failed and runtime.tick==90,"dry carrier: complete native and Rapier operation")
		var mass: float = 0.0
		for body: RigidBody2D in runtime.equipment.bodies(): mass += body.mass
		equipment_masses.append(mass)
		assembly_masses.append(float(runtime.vehicle.refresh_observation().mass))
		if definition.has("initial_ballast_mass"):
			var saved: Dictionary = runtime.capture_state()
			var prior: Object = runtime.world
			var broken: Dictionary = saved.duplicate(true)
			broken.equipment.carrier_dry_mass = float(definition.chassis_mass)+4.0
			_check(not runtime.restore_state(broken) and runtime.world==prior,
				"dry carrier: contradictory equipment mass rating refuses before live replacement")
			_check(runtime.restore_state(saved),"dry carrier: loaded fixed-stock assembly reconstructs")
			var before_mass: float = 0.0
			for body: RigidBody2D in runtime._bodies: before_mass += body.mass
			_check(runtime.vehicle.release_ballast(),"dry carrier: fitted stock releases an actual independent body")
			runtime.step({"brake":true},true)
			var after_mass: float = 0.0
			for body: RigidBody2D in runtime._bodies: after_mass += body.mass
			var after_equipment: float = 0.0
			for body: RigidBody2D in runtime.equipment.bodies(): after_equipment += body.mass
			_check(not runtime.failed and is_equal_approx(before_mass,after_mass)
				and is_equal_approx(after_equipment,mass),"dry carrier: physical release preserves equipment rating and complete owned mass")
			var released: Dictionary = runtime.capture_state()
			_check(runtime.restore_state(released),"dry carrier: released stock and original implement masses reconstruct together")
			rows.append({"case":"fixed_stock_equipment_rating","dry_carrier_mass":definition.chassis_mass,
				"fitted_stock_mass":4.0,"fitted_stock_mount_x":-18.0,"equipment_mass":mass,
				"total_before_release":before_mass,"total_after_release":after_mass,"native_ticks":runtime.tick})
		runtime.close()
		runtime.free()
		await process_frame
	_check(equipment_masses.size()==2 and is_equal_approx(equipment_masses[0],equipment_masses[1]),
		"dry carrier: fitting counterweight does not manufacture heavier implements")
	_check(assembly_masses.size()==2 and is_equal_approx(assembly_masses[1]-assembly_masses[0],4.0),
		"dry carrier: matched assembly mass differs only by its actual fitted stock")
	_check(not Equipment.validate_spec({"kind":"excavator","carrier_dry_mass":NAN}).is_empty(),
		"dry carrier: nonfinite authored construction rating refuses")

func _beveled_mount_case() -> void:
	var runtime := Runtime.new()
	root.add_child(runtime)
	_check(runtime.configure({"vehicle":"excavator","architecture":"raycast_virtual",
		"environment":"articulation","extent":Vector2i(512,512),"workers":1}),"mount geometry: actual beveled excavator admitted")
	if not runtime.active():
		runtime.free()
		return
	var polygon_found: bool = false
	for child: Node in runtime.vehicle.chassis_body().get_children():
		if child is CollisionShape2D and child.shape is ConvexPolygonShape2D: polygon_found = true
	_check(polygon_found,"mount geometry: selected chassis is actual convex beveled geometry")
	_check(is_equal_approx(float(runtime.equipment._half_width),24.0),"mount geometry: full hull width retained")
	_check(is_equal_approx(Vector2(runtime.equipment._rotary[0].anchor_a).x,21.0),"mount geometry: boom pivot remains at actual front chassis socket")
	_check(is_equal_approx(Vector2(runtime.equipment._legs[0].mount).x,-32.0)
		and is_equal_approx(Vector2(runtime.equipment._legs[1].mount).x,32.0),"mount geometry: physical support spread remains64 cells")
	for index: int in range(60): runtime.step({"brake":true},true)
	_check(not runtime.failed and runtime.tick==60,"mount geometry: actual native and Rapier clocks advance")
	var stowed: Dictionary = runtime.equipment.refresh_observation()
	_check(float(stowed.outriggers[0].extension)<-7.0 and float(stowed.outriggers[1].extension)<-7.0,
		"mount geometry: finite actual support stroke stows both feet above their mounts")
	_check(runtime.equipment.configure(runtime.vehicle.chassis_body(),{"kind":"excavator","support_stow_retraction":0.0})==ERR_ALREADY_IN_USE
		and is_equal_approx(float(runtime.equipment.operation_descriptor().support_stow_retraction),8.0),
		"mount geometry: refused reconfiguration cannot change an operating support rating")
	var saved: Dictionary = runtime.capture_state()
	var prior: Object = runtime.world
	var broken: Dictionary = saved.duplicate(true)
	broken.equipment.chassis_mount_half_extent = 12.0
	_check(not runtime.restore_state(broken) and runtime.world==prior,"mount geometry: contradictory saved socket frame refused atomically")
	broken = saved.duplicate(true)
	broken.equipment.machinery_drive.support_stow_retraction = 0.0
	_check(not runtime.restore_state(broken) and runtime.world==prior,"mount geometry: contradictory saved stow travel refused atomically")
	_check(runtime.restore_state(saved),"mount geometry: exact admitted socket frame reconstructs")
	rows.append({"case":"beveled_chassis_mounts","chassis_width":48.0,"boom_socket_x":21.0,
		"support_span":64.0,"half_width":runtime.equipment._half_width,"native_ticks":runtime.tick})
	runtime.close()
	runtime.free()
	await process_frame

func _body(owner: Node2D, position: Vector2, size: Vector2, mass: float) -> RigidBody2D:
	var body := RigidBody2D.new()
	body.position = position
	body.mass = mass
	body.inertia = mass*size.length_squared()/12.0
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

func _angular_state(bodies: Array[RigidBody2D]) -> Vector2:
	var kinetic: float = 0.0
	var momentum: float = 0.0
	for body: RigidBody2D in bodies:
		var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(body.get_rid())
		if direct == null or float(direct.inverse_inertia)<=0.0: continue
		var inertia: float = 1.0/float(direct.inverse_inertia)
		var omega: float = Equipment._omega(body)
		kinetic += 0.5*inertia*omega*omega
		momentum += inertia*omega
	return Vector2(kinetic,momentum)

func _power_case() -> void:
	var owner := Node2D.new()
	root.add_child(owner)
	var chassis: RigidBody2D = _body(owner,Vector2(120,180),Vector2(24,8),8.0)
	var equipment = Equipment.new()
	owner.add_child(equipment)
	var spec: Dictionary = Equipment.default_spec("excavator")
	spec.outriggers = false
	spec.gravity = 0.0
	spec["max_actuator_power"] = 200.0
	_check(equipment.configure(chassis,spec,owner.get_world_2d().space,1)==OK,"power: three real links admitted")
	var bodies: Array[RigidBody2D] = [chassis]
	bodies.append_array(equipment.bodies())
	var sizes := PackedVector2Array([Vector2(24,8)])
	sizes.append_array(equipment.body_sizes())
	var bridge = Bridge.new()
	var admitted: bool = bridge.initialize(owner.get_world_2d().space,bodies,sizes)==OK
	_check(admitted,"power: actual Rapier owner admitted")
	if not admitted:
		equipment.shutdown()
		owner.free()
		return
	bridge.step()
	var start_angle: float = float(equipment.refresh_observation().actuators[0].angle)
	var maximum_change: float = 0.0
	var maximum_work: float = 0.0
	var maximum_momentum_error: float = 0.0
	var limited: int = 0
	var finite: bool = true
	var bounded: bool = true
	for tick: int in range(240):
		var before: Vector2 = _angular_state(bodies)
		var axes := Vector3(-1,1,-1) if tick<120 else Vector3(1,-1,1)
		equipment.advance({"equipment_axis":axes},DT)
		var after: Vector2 = _angular_state(bodies)
		var observed: Dictionary = equipment.refresh_observation()
		var work: Dictionary = observed.get("actuator_work",{})
		finite = finite and equipment.fault.is_empty() and before.is_finite() and after.is_finite()
		bounded = bounded and not work.is_empty() and float(work.get("positive_work_bound",INF))<=200.0*DT+0.001 \
			and float(after.x-before.x)<=200.0*DT+0.01
		maximum_work = maxf(maximum_work,after.x-before.x)
		maximum_momentum_error = maxf(maximum_momentum_error,absf(after.y-before.y))
		if bool(work.get("power_limited",false)): limited += 1
		for actuator: Dictionary in observed.actuators:
			bounded = bounded and absf(float(actuator.applied_torque))<=float(spec.max_torque)+0.001
		bridge.step()
		maximum_change = maxf(maximum_change,absf(float(equipment.refresh_observation().actuators[0].angle)-start_angle))
	_check(finite,"power: live impulse states remain finite")
	_check(bounded,"power: independently observed spin-energy injection respects finite budget")
	_check(limited>0,"power: actual motion engages power ceiling")
	_check(maximum_momentum_error<0.02,"power: reciprocal torque impulses conserve spin momentum")
	_check(maximum_change>0.08,"power: finite powered boom actually moves")
	_check(bridge._manual_step_count==241,"power: shared bridge alone advances the clock")
	rows.append({"case":"coupled_rotary_energy","steps":240,"limited_steps":limited,
		"maximum_spin_work":maximum_work,"budget":200.0*DT,"momentum_error":maximum_momentum_error,
		"boom_motion":maximum_change,"scope":"zero-gravity dynamic reaction frame; impulse energy before solver"})
	var ids: Array[int] = []
	for body: RigidBody2D in bodies: ids.append(body.get_instance_id())
	bridge.shutdown()
	equipment.shutdown()
	owner.free()
	await process_frame
	for id: int in ids: _check(not is_instance_id_valid(id),"power: actual body retired")

func _hook_case() -> void:
	var owner := Node2D.new()
	root.add_child(owner)
	var chassis: RigidBody2D = _body(owner,Vector2(120,180),Vector2(24,8),8.0)
	chassis.freeze = true
	var equipment = Equipment.new()
	owner.add_child(equipment)
	var spec: Dictionary = Equipment.default_spec("crane")
	spec.outriggers = false
	spec.gravity = 0.0
	spec["hook_max_mass"] = 2.0
	_check(equipment.configure(chassis,spec,owner.get_world_2d().space,1)==OK,"hook: rated crane admitted")
	var hook: RigidBody2D = equipment.bodies()[equipment._bucket_index]
	var payload: RigidBody2D = _body(owner,Equipment._pose(hook).origin+Vector2(0,10),Vector2(6,6),4.0)
	payload.freeze = true
	var bodies: Array[RigidBody2D] = [chassis]
	bodies.append_array(equipment.bodies())
	bodies.append(payload)
	var sizes := PackedVector2Array([Vector2(24,8)])
	sizes.append_array(equipment.body_sizes())
	sizes.append(Vector2(6,6))
	var bridge = Bridge.new()
	_check(bridge.initialize(owner.get_world_2d().space,bodies,sizes)==OK,"hook: actual solver admitted")
	bridge.step()
	var targets: Array[RigidBody2D] = [payload]
	equipment.set_grapple_targets(targets)
	var initial: int = int(equipment.refresh_observation().joint_count)
	_check(not equipment.attach_grapple(),"hook: nearby overload refused")
	_check(int(equipment.refresh_observation().joint_count)==initial,"hook: refusal creates no orphan joint")
	_check(equipment.refresh_observation().hook_rating.reason=="payload_exceeds_hook_rating","hook: capacity reason visible")
	payload.mass = 1.0
	bridge.step()
	_check(equipment.attach_grapple(),"hook: in-rating independent payload attaches")
	_check(payload in equipment.attached_payload_bodies(),"hook: independent identity retained")
	_check(not equipment.can_retire(),"hook: retirement cannot discard attached body")
	payload.mass = 3.0
	equipment.advance({},DT)
	_check(equipment.attached_payload_bodies().is_empty(),"hook: changed overload releases before actuation")
	_check(is_instance_valid(payload) and payload.mass==3.0,"hook: release preserves body and mass")
	_check(int(equipment.refresh_observation().joint_count)==initial,"hook: overloaded joint retired")
	rows.append({"case":"rated_hook","capacity":2.0,"rejected_mass":4.0,"attached_mass":1.0,"released_mass":3.0})
	bridge.shutdown()
	equipment.shutdown()
	owner.free()
	await process_frame

func _kinetic_state(bodies: Array[RigidBody2D]) -> Vector3:
	var kinetic: float = 0.0
	var momentum := Vector2.ZERO
	for body: RigidBody2D in bodies:
		var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(body.get_rid())
		if direct == null: continue
		if float(direct.inverse_mass) > 0.0:
			var mass: float = 1.0 / float(direct.inverse_mass)
			var velocity: Vector2 = Equipment._velocity(body)
			kinetic += 0.5 * mass * velocity.length_squared()
			momentum += mass * velocity
		if float(direct.inverse_inertia) > 0.0:
			kinetic += 0.5 * Equipment._omega(body) * Equipment._omega(body) / float(direct.inverse_inertia)
	return Vector3(kinetic, momentum.x, momentum.y)

func _support_case() -> void:
	var owner := Node2D.new()
	root.add_child(owner)
	var chassis: RigidBody2D = _body(owner, Vector2(120,180), Vector2(24,8), 8.0)
	var equipment = Equipment.new()
	owner.add_child(equipment)
	var spec: Dictionary = Equipment.default_spec("none")
	spec.outriggers = true
	spec.gravity = 0.0
	spec["max_support_power"] = 1.0
	spec["max_support_force"] = 100.0
	_check(equipment.configure(chassis,spec,owner.get_world_2d().space,1)==OK,"supports: physical feet admitted")
	var bodies: Array[RigidBody2D] = [chassis]
	bodies.append_array(equipment.bodies())
	var sizes := PackedVector2Array([Vector2(24,8)])
	sizes.append_array(equipment.body_sizes())
	var bridge = Bridge.new()
	_check(bridge.initialize(owner.get_world_2d().space,bodies,sizes)==OK,"supports: actual solver admitted")
	bridge.step()
	var bounded: bool = true
	var limited: int = 0
	var maximum_work: float = 0.0
	var maximum_momentum_error: float = 0.0
	var maximum_extension: float = 0.0
	for tick: int in range(480):
		var before: Vector3 = _kinetic_state(bodies)
		equipment.advance({"outriggers":tick in [0,240]},DT)
		var after: Vector3 = _kinetic_state(bodies)
		var work: Dictionary = equipment.refresh_observation().support_work
		bounded = bounded and equipment.fault.is_empty() and before.is_finite() and after.is_finite() \
			and float(work.positive_work_bound)<=DT+0.00001 and after.x-before.x<=DT+0.001
		maximum_work = maxf(maximum_work,after.x-before.x)
		maximum_momentum_error = maxf(maximum_momentum_error,Vector2(after.y-before.y,after.z-before.z).length())
		if bool(work.power_limited): limited += 1
		for leg: Dictionary in equipment.refresh_observation().outriggers:
			bounded = bounded and absf(float(leg.applied_force))<=100.0001
		bridge.step()
		for leg: Dictionary in equipment.refresh_observation().outriggers:
			maximum_extension = maxf(maximum_extension,float(leg.extension))
	_check(bounded,"supports: actual pre-solver kinetic work and force remain within rating")
	_check(limited>0,"supports: finite hydraulic work limit engaged")
	_check(maximum_momentum_error<0.001,"supports: reciprocal physical reactions conserve momentum")
	_check(maximum_extension>2.0,"supports: low-power bounded feet actually extend")
	var final_extension: float = float(equipment.refresh_observation().outriggers[0].extension)
	_check(final_extension<maximum_extension-2.0,"supports: same finite work and force budgets physically retract the feet")
	rows.append({"case":"support_energy","steps":480,"limited_steps":limited,"maximum_work":maximum_work,
		"budget":DT,"momentum_error":maximum_momentum_error,"maximum_extension":maximum_extension,"final_extension":final_extension})
	bridge.shutdown()
	equipment.shutdown()
	owner.free()
	await process_frame

func _grade_case() -> void:
	var runtime = Runtime.new()
	root.add_child(runtime)
	_check(runtime.configure({"vehicle":"terraformer","architecture":"sampled",
		"environment":"ascent","extent":Vector2i(4096,2048),"workers":1}),"grade: actual vertical World admitted")
	if not runtime.active():
		runtime.free()
		return
	var equipment: Node2D = runtime.equipment
	var original: PackedVector2Array = equipment.excavation.grade_points()
	var focus: Vector2 = equipment.tool_focus_point()
	_check(original.size()==2 and absf(original[0].y-focus.y)<0.01,"grade: actual local blade defines default height")
	_check(original[0].y>1000.0,"grade: vertical-world locality exercised")
	_check(equipment.recenter_grade(160.0,-3.0)==OK,"grade: explicit local reauthoring admitted")
	var authored: PackedVector2Array = equipment.excavation.grade_points()
	_check(is_equal_approx(authored[1].x-authored[0].x,160.0),"grade: bounded authored span retained")
	for tick: int in range(24): runtime.step({"drive":0.25},true)
	_check(not runtime.failed,"grade: actual native/rigid progression: "+runtime.last_error)
	_check(equipment.excavation.grade_points()==authored,"grade: travel cannot move authored earthwork")
	runtime.set_paused(true)
	var saved: Dictionary = runtime.capture_state()
	_check(bool(saved.get("ok",false)),"grade: semantic continuation captured")
	if bool(saved.get("ok",false)):
		var old_world: int = runtime.world.get_instance_id()
		var malformed: Dictionary = saved.duplicate(true)
		malformed.equipment.machinery_drive.max_actuator_power *= 2.0
		_check(not runtime.restore_state(malformed),"grade: altered rating refused before adoption")
		_check(runtime.world.get_instance_id()==old_world,"grade: refused state retains authoritative World")
		_check(runtime.restore_state(saved),"grade: fresh owner reconstructs: "+runtime.last_error)
		_check(runtime.equipment.excavation.grade_points()==authored,"grade: exact coordinates survive reconstruction")
		_check(runtime.equipment.operation_descriptor().axes==["Blade"],"grade: Workshop receives useful actuator metadata")
		var before: int = int(runtime.world.get_tick_index())
		runtime.step({"equipment_axis":"malformed"},true)
		_check(runtime.failed and int(runtime.world.get_tick_index())==before,
			"grade: malformed machinery input refuses before another authoritative tick")
	rows.append({"case":"vertical_grade_continuity","extent":Vector2i(4096,2048),
		"original":original,"authored":authored,"native_ticks":runtime.tick})
	runtime.close()
	runtime.free()
	await process_frame
