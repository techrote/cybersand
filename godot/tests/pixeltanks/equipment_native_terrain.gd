extends SceneTree

# Causal transfer witness: actual equipment geometry emits commands to the
# actual native owner, then real Rapier articulation transports the cargo.
# Cellular time is deliberately paused to isolate custody from settling.
# Evolving-terrain coupling remains the separate integrated Workshop gate.
const Equipment = preload("res://scripts/pixeltanks/pixeltanks_equipment.gd")
const Terrain = preload("res://scripts/pixeltanks/pixeltanks_terrain.gd")
const Bridge = preload("res://scripts/rapier_physics_bridge.gd")
var checks: int = 0
var failures: Array[String] = []
var records: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
		push_error(label)


func _run() -> void:
	if not ClassDB.class_exists("CyberNativeCellWorld") or not ClassDB.class_exists("RapierPhysicsServer2D"):
		_check(false, "actual native and Rapier runtimes required")
		_finish()
		return
	for kind: String in ["blade", "excavator"]:
		await _case(kind)
	_finish()


func _case(kind: String) -> void:
	var world: Object = ClassDB.instantiate("CyberNativeCellWorld")
	_check(world.has_method("mechanical_terrain_command"), kind + ": source-matched native mechanical API required")
	if not world.has_method("mechanical_terrain_command"):
		return
	var reset: bool = world.diagnostic_reset({"extent": Vector2i(512,512),
		"mechanical_world": true, "workbench": true, "workers": 1, "wave_flow": false})
	_check(reset, kind + ": native mechanical World admitted")
	if not reset:
		return
	var terrain = Terrain.new()
	terrain.configure(world, Vector2i(512,512))
	var owner := Node2D.new()
	root.add_child(owner)
	var chassis := RigidBody2D.new()
	chassis.position = Vector2(180.0,180.0)
	chassis.mass = 8.0
	chassis.inertia = 416.0
	chassis.gravity_scale = 0.0
	chassis.freeze = true
	var collider := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(24.0,8.0)
	collider.shape = rectangle
	chassis.add_child(collider)
	owner.add_child(chassis)
	var apparatus = Equipment.new()
	owner.add_child(apparatus)
	var configured: Error = apparatus.configure(chassis,{"kind":kind,"gravity":0.0,"outriggers":false},owner.get_world_2d().space,1)
	_check(configured == OK, kind + ": actual equipment admitted")
	if configured != OK:
		owner.queue_free()
		await process_frame
		return
	var bodies: Array[RigidBody2D] = [chassis]
	bodies.append_array(apparatus.bodies())
	var sizes := PackedVector2Array([Vector2(24.0,8.0)])
	sizes.append_array(apparatus.body_sizes())
	var bridge = Bridge.new()
	_check(bridge.initialize(owner.get_world_2d().space,bodies,sizes) == OK, kind + ": real physics initialized")
	var tool: RigidBody2D = apparatus.bodies()[0 if kind == "blade" else apparatus._bucket_index]
	var local_lip := Vector2(2.5,5.0) if kind == "blade" else Vector2(3.0,5.0)
	var initial_lip: Vector2 = Equipment._pose(tool) * local_lip
	world.paint_disc(floori(initial_lip.x),floori(initial_lip.y),3,2)
	var before: PackedByteArray = world.mechanical_terrain_snapshot(Vector2i.ZERO,Vector2i(512,512)).cells
	var before_count: int = before.count(2)
	_check(before_count > 0, kind + ": actual native Sand bank exists")
	# Consume a global command ID before the first equipment-local request.
	terrain.push(Vector2i(20,20),Vector2i.RIGHT,1,1)
	var transfers: int = 0
	var all_receipts: Array[Dictionary] = []
	for tick: int in range(20):
		apparatus.advance({"tool":true,"drive":1.0 if kind == "blade" else 0.0},1.0/60.0)
		for receipt: Dictionary in terrain.apply_requests(apparatus.material_requests()):
			all_receipts.append(receipt.duplicate(true))
			_check(apparatus.accept_material_receipt(receipt),kind + ": native receipt identity and cargo admitted")
			transfers += int(receipt.get("moved",0))+int(receipt.get("collected",0))
		bridge.step()
	var after_capture: PackedByteArray = world.mechanical_terrain_snapshot(Vector2i.ZERO,Vector2i(512,512)).cells
	var cargo: Dictionary = world.mechanical_cargo_state()
	var native_bucket: Dictionary = cargo.buckets[1]
	_check(transfers > 0, kind + ": actual tool changed native material ownership")
	_check(after_capture.count(2)+int(native_bucket.remaining) == before_count,kind + ": native material plus cargo conserves Sand")
	if kind == "blade":
		_check(after_capture != before, "blade: terrain change persists in native storage")
		_check(int(native_bucket.remaining) == 0, "blade: pushing does not create hidden cargo")
	else:
		_check(int(native_bucket.remaining) > 0, "excavator: native owner holds collected cells")
		_check(int(apparatus.refresh_observation().bucket_cells) == int(native_bucket.remaining),"excavator: telemetry count matches native custody")
		_check(is_equal_approx(float(apparatus.refresh_observation().bucket_mass_estimate),float(native_bucket.carried_mass)),"excavator: actual bucket mass uses native density model")
		for tick: int in range(150):
			apparatus.advance({"equipment_axis":Vector3(-0.5,0.2,-0.15) if tick < 75 else Vector3.ZERO},1.0/60.0)
			bridge.step()
		var release_lip: Vector2 = Equipment._pose(tool) * local_lip
		_check(release_lip.distance_to(initial_lip)>4.0,"excavator: actual powered arm transported the bucket")
		for tick: int in range(180):
			apparatus.advance({"dump":true},1.0/60.0)
			for receipt: Dictionary in terrain.apply_requests(apparatus.material_requests()):
				all_receipts.append(receipt.duplicate(true))
				_check(apparatus.accept_material_receipt(receipt),"excavator: release receipt admitted")
			bridge.step()
		var final_cells: PackedByteArray = world.mechanical_terrain_snapshot(Vector2i.ZERO,Vector2i(512,512)).cells
		var final_bucket: Dictionary = world.mechanical_cargo_state().buckets[1]
		_check(int(final_bucket.remaining)==0,"excavator: cargo returned to native terrain")
		_check(final_cells.count(2)==before_count,"excavator: complete collect/transport/release conserves Sand")
		_check(final_cells!=before,"excavator: deposit differs from original bank")
		_check(int(apparatus.refresh_observation().bucket_cells)==0 and is_zero_approx(float(apparatus.refresh_observation().bucket_mass_estimate)),"excavator: released cargo mass retired")
	records.append({"kind":kind,"initial_sand_cells":before_count,
		"native_tick":int(world.get_tick_index()),"physical_steps":bridge.manual_step_count(),
		"receipts":all_receipts,"equipment":apparatus.refresh_observation(),
		"scope":"native transfer custody with paused cellular clock; actual articulated Rapier transport"})
	bridge.shutdown()
	apparatus.shutdown()
	owner.queue_free()
	await process_frame


func _finish() -> void:
	var result: Dictionary = {"suite":"pixeltanks-equipment-native-v1","checks":checks,
		"failures":failures,"records":records,"godot":Engine.get_version_info().string,
		"physics_engine":ProjectSettings.get_setting("physics/2d/physics_engine","")}
	var encoded: String = JSON.stringify(result)
	print("PIXELTANKS_EQUIPMENT_NATIVE_RESULT "+encoded)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--pixeltanks-output="):
			var output := FileAccess.open(argument.trim_prefix("--pixeltanks-output="),FileAccess.WRITE)
			if output != null: output.store_string(encoded+"\n")
	quit(0 if failures.is_empty() else 1)
