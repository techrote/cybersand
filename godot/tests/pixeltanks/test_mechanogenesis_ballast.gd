extends "res://tests/pixeltanks/test_mechanogenesis_locomotion.gd"
## Finite constructor stock, actual mass split and semantic custody witnesses.
const Articulated = preload("res://scripts/pixeltanks/pixeltanks_articulated_vehicle.gd")

func _run() -> void:
	var initial_children: int = root.get_child_count()
	check(ClassDB.class_exists("RapierPhysicsServer2D"), "actual selected Rapier required for stock custody")
	for invalid: Variant in [-1.0, NAN, INF, "4", 4.1, 0.0005, 0.001]:
		var value: Dictionary = Definitions.entry("scout", "raycast_virtual")
		value["initial_ballast_mass"] = invalid
		check(not Definitions.validate(value).is_empty(), "invalid initial stock refused before body construction")
	for invalid: Variant in [-INF, INF, NAN, "4", -18.1, 18.1]:
		var value: Dictionary = Definitions.entry("scout", "raycast_virtual")
		value["initial_ballast_mass"] = 2.0
		value["initial_ballast_offset_x"] = invalid
		check(not Definitions.validate(value).is_empty(), "nonfinite or off-hull fixed stock mount refused")
	var empty_mount: Dictionary = Definitions.entry("scout", "raycast_virtual")
	empty_mount["initial_ballast_offset_x"] = -4.0
	check(not Definitions.validate(empty_mount).is_empty(), "mount requires explicit positive constructor stock")
	var legacy: Dictionary = Definitions.entry("scout", "sampled")
	legacy["initial_ballast_mass"] = 1.0
	check(not Definitions.validate(legacy).is_empty(), "finite stock cannot enable old reservoir controls")
	if failures.is_empty():
		await _stock_case("scout", 0.0)
		await _stock_case("proteus", 2.0)
		await _stock_case("mammoth", 4.0)
		await _stock_case("atlas", 4.0)
		await _stock_case("centipede", 1.5)
		await _stock_case("excavator", 4.0, -18.0)
		await _stock_case("centipede", 1.5, -8.0)
	check(evidence.size() == 7, "all seven constructor-stock specimens completed")
	check(root.get_child_count() == initial_children, "stock qualification leaves no scene owner")
	var sources: Dictionary = {}
	for path: String in ["scripts/pixeltanks/pixeltanks_vehicle.gd", "scripts/pixeltanks/pixeltanks_articulated_vehicle.gd", "scripts/pixeltanks/pixeltanks_vehicle_definition.gd", "track_lab/models/raycast_track.gd", "tests/pixeltanks/test_mechanogenesis_ballast.gd"]:
		sources[path] = FileAccess.get_sha256("res://" + path)
	var report: Dictionary = {"schema_version": 1, "specimen": "mechanogenesis_ballast_stock", "checks": checks, "failures": failures, "semantic_steps": ticks, "godot": Engine.get_version_info(), "source_files_sha256": sources, "source_sha": OS.get_environment("MECHANOGENESIS_SOURCE_SHA"), "observations": evidence, "scope": "actual vehicle bodies and finite authored stock; powered equipment and native cells are separate", "physical_owner_acceptance": false}
	var output: String = OS.get_environment("CYBERSAND_MECHANOGENESIS_BALLAST_REPORT")
	if not output.is_empty():
		var file: FileAccess = FileAccess.open(output, FileAccess.WRITE)
		check(file != null, "stock receipt opens")
		if file != null:
			report.checks = checks
			file.store_string(JSON.stringify(report, "\t") + "\n")
			file.close()
	print("MECHANOGENESIS_BALLAST " + JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)

func _stock_fixture(id: String, amount: float, offset: float = 0.0) -> Dictionary:
	var host := Node2D.new()
	root.add_child(host)
	var value: Dictionary = Definitions.entry(id, "raycast_virtual")
	value["initial_ballast_mass"] = amount
	if not is_zero_approx(offset): value["initial_ballast_offset_x"] = offset
	var vehicle: Node2D = Articulated.new() if int(value.section_count) == 2 else Vehicle.new()
	host.add_child(vehicle)
	check(vehicle.configure(value, Vector2(100, 130), host.get_world_2d().space) == OK, id + " finite-stock machine configures")
	var bridge: RefCounted = Bridge.new()
	check(bridge.initialize(host.get_world_2d().space, vehicle.bodies(), vehicle.body_sizes()) == OK, id + " uses one physical bridge")
	bridge.rebuild_hard_surface_colliders_from_rectangles(PackedInt32Array([-2000, 180, 6000, 64]))
	return {"host": host, "vehicle": vehicle, "bridge": bridge}

func _mass_momentum(parts: Array[RigidBody2D]) -> Dictionary:
	var total: float = 0.0
	var linear := Vector2.ZERO
	var angular: float = 0.0
	for body: RigidBody2D in parts:
		var momentum: Vector2 = _velocity(body) * body.mass
		total += body.mass
		linear += momentum
		angular += body.inertia * float(PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)) + (_pose(body) * body.center_of_mass).cross(momentum)
	return {"mass": total, "linear": linear, "angular": angular}

func _stock_case(id: String, amount: float, offset: float = 0.0) -> void:
	var f: Dictionary = _stock_fixture(id, amount, offset)
	await process_frame
	var vehicle: Node2D = f.vehicle
	var chassis: RigidBody2D = vehicle.chassis_body()
	var fitted_count: int = vehicle.bodies().size()
	var expected_mass: float = float(vehicle.definition.chassis_mass) * int(vehicle.definition.section_count) + amount
	check(is_equal_approx(float(_mass_momentum(vehicle.bodies()).mass), expected_mass), id + " stock is included in actual total mass exactly once")
	check(is_equal_approx(vehicle.ballast_mass, amount), id + " exact finite stock is fitted")
	var original_com: Vector2 = chassis.center_of_mass
	check(is_equal_approx(original_com.x, offset * amount / (float(vehicle.definition.chassis_mass) + amount)), id + " fixed authored offset contributes exact actual COM")
	if int(vehicle.definition.section_count) == 2:
		check(is_zero_approx(vehicle.rear_chassis_body().center_of_mass.x), "rear section does not duplicate the lead stock offset")
	check(vehicle.set_trim(0.6) and chassis.center_of_mass == original_com, id + " selected trim does not teleport fitted mass")
	check(not vehicle.set_ballast(amount + 0.1), id + " no setter can replenish constructor stock")
	if amount > 0.0: check(not vehicle.set_ballast(0.0), id + " stock cannot be silently discarded through a mass setter")
	var settled: Dictionary = _vehicle_steps(f, {"brake": true}, 360)
	var start: Vector2 = settled.last.position
	var driven: Dictionary = _vehicle_steps(f, {"drive": 0.3}, 120)
	check(bool(settled.finite) and bool(driven.finite) and float(driven.last.position.x) > start.x + 5.0, id + " fitted stock participates in actual supported driving")
	var before: Dictionary = _mass_momentum(vehicle.bodies())
	var events: Array = [0]
	vehicle.topology_changed.connect(func() -> void: events[0] = int(events[0]) + 1)
	var released: bool = vehicle.release_ballast()
	check(released == (amount > 0.0), id + " release requires actual fitted inventory")
	var after: Dictionary = _mass_momentum(vehicle.bodies())
	check(is_equal_approx(float(before.mass), float(after.mass)), id + " release conserves actual total mass")
	var linear_error: float = Vector2(after.linear).distance_to(Vector2(before.linear))
	var angular_error: float = absf(float(after.angular) - float(before.angular))
	check(linear_error < 0.01 and angular_error < 0.5, id + " finite stock split preserves measured momentum")
	check(int(events[0]) == int(amount > 0.0), id + " topology changes exactly once for stock release")
	check(not vehicle.release_ballast(), id + " repeated release cannot duplicate stock")
	check(vehicle.bodies().size() == fitted_count + int(amount > 0.0), id + " exact released body population")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(vehicle.capture_state()))
	var fresh: Node2D = Articulated.new() if int(vehicle.definition.section_count) == 2 else Vehicle.new()
	f.host.add_child(fresh)
	check(fresh.configure(vehicle.definition, Vector2(500, 100), f.host.get_world_2d().space) == OK, id + " fresh semantic reconstruction configures")
	var pristine: Dictionary = fresh.capture_state()
	if amount > 0.0:
		var missing: Dictionary = saved.duplicate(true)
		missing.parts.pop_back()
		check(not fresh.restore_state(missing), id + " missing released inventory refused before reconstruction")
		var duplicate: Dictionary = saved.duplicate(true)
		duplicate.parts.append(duplicate.parts[-1].duplicate(true))
		check(not fresh.restore_state(duplicate), id + " duplicate released inventory refused before reconstruction")
		var changed: Dictionary = saved.duplicate(true)
		changed.parts[-1].mass = amount * 0.5
		check(not fresh.restore_state(changed), id + " changed released quantity refused before reconstruction")
		if not is_zero_approx(offset):
			var shifted: Dictionary = saved.duplicate(true)
			shifted.definition["initial_ballast_offset_x"] = offset + 1.0
			check(not fresh.restore_state(shifted), id + " incompatible mounting cannot move stock during reconstruction")
		var double_owned: Dictionary = saved.duplicate(true)
		double_owned.ballast_mass = amount
		double_owned.parts[0].mass = float(vehicle.definition.chassis_mass) + amount
		check(not fresh.restore_state(double_owned), id + " fitted and released double custody refused")
		check(fresh.capture_state() == pristine, id + " all rejected stock restorations leave candidate unchanged")
	check(fresh.restore_state(saved), id + " valid stock custody reconstructs")
	var reconstructed: Array[RigidBody2D] = fresh.bodies()
	check(reconstructed.size() == vehicle.bodies().size() and is_equal_approx(float(_mass_momentum(reconstructed).mass), expected_mass), id + " reconstructed stock retains exact body count and quantity")
	var identities: Array[int] = []
	for body: RigidBody2D in reconstructed: identities.append(body.get_instance_id())
	check(fresh.restore_state(saved), id + " repeated valid restoration admits without adding inventory")
	for index: int in range(identities.size()): check(fresh.bodies()[index].get_instance_id() == identities[index], id + " in-place restoration retains actual body identity")
	if amount > 0.0:
		check(fresh.capture_state().parts[-1].released and fresh.capture_state().parts[-1].mass == amount, id + " semantic released part identity and mass persist")
	fresh.shutdown()
	fresh.free()
	for identity: int in identities: check(not is_instance_id_valid(identity), id + " every reconstructed stock body retires")
	# The topology event is owned by the ordinary runtime. This component fixture
	# explicitly rebuilds the same bridge with the additional owned body.
	f.bridge.shutdown()
	check(f.bridge.initialize(f.host.get_world_2d().space, vehicle.bodies(), vehicle.body_sizes()) == OK, id + " sole bridge admits released stock topology")
	f.bridge.rebuild_hard_surface_colliders_from_rectangles(PackedInt32Array([-2000, 180, 6000, 64]))
	var continued: Dictionary = _vehicle_steps(f, {"brake": true, "ballast": true, "drop_weight": true}, 120)
	check(bool(continued.finite) and vehicle.bodies().size() == fitted_count + int(amount > 0.0) and is_equal_approx(float(_mass_momentum(vehicle.bodies()).mass), expected_mass), id + " held ballast and drop controls cannot change spent inventory")
	evidence.append({"case": "finite_constructor_stock", "vehicle": id, "initial_stock": amount, "fixed_stock_offset_x": offset, "actual_total_mass": after.mass, "bodies_after_release": vehicle.bodies().size(), "drive_distance_with_stock": float(driven.last.position.x) - start.x, "linear_momentum_error": linear_error, "angular_momentum_error": angular_error, "initial_com": original_com, "stock_mount": "fixed roof mount; trim uses active struts", "powered_equipment_included": false})
	_destroy_vehicle(f)
	await process_frame
