extends SceneTree
## Full-rigid reference only. Never instantiates the experimental solver.
const Owner = preload("res://scripts/object_shard_owned_session.gd")
var rows: Array[Dictionary] = []
var failures: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func shape(n: int, kind: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var width: int = ceili(sqrt(float(n)))
	for i: int in range(n):
		if kind == 1:
			out.append(Vector2i(i, 0))
		elif kind == 2:
			out.append(Vector2i(i, 0) if i < width else Vector2i(0, i - width + 1))
		else:
			out.append(Vector2i(i % width, i / width))
	return out

func census(frame: Dictionary, material: int) -> int:
	var total: int = int(frame.world_material_counts[material])
	for shard: Dictionary in frame.shards:
		if shard.owns_inventory:
			for cell: int in shard.materials:
				total += int(cell == material)
	return total

func observe(frame: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for shard: Dictionary in frame.shards:
		if not shard.has_body:
			continue
		var row: Dictionary = {}
		for key: String in ["id", "generation", "body_generation", "geometry_revision", "payload_digest",
				"position_x", "position_y", "rotation", "vx", "vy", "angular_velocity", "mass", "inertia",
				"com_x", "com_y", "sleeping", "pose_serial"]:
			row[key] = shard.get(key)
		out.append(row)
	return out

func fixture(n: int, kind: int, material: int, segments: int, population: int) -> void:
	var label: String = "full-rigid/%d/%d/%d/%d/%d" % [material, n, kind, segments, population]
	var row: Dictionary = {"case_id": label, "representation": "full_rigid_native_owned",
		"cells_per_fragment": n, "geometry": kind, "material": material,
		"segments": segments, "native_workers": 1, "requested": population,
		"status": "INCONCLUSIVE", "samples": []}
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	PhysicsServer2D.space_set_active(view.world_2d.space, false)
	var host := Node2D.new()
	view.add_child(host)
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	var owner: RefCounted = Owner.new()
	var initialized: bool = world.diagnostic_reset({"extent": Vector2i(512,256), "workbench":true, "workers":1})
	if initialized:
		world.set_simulation_window_enabled(false)
		initialized = world.diagnostic_fill_rect(Vector2i(0,220),Vector2i(512,1),1) and world.simulation_tick()
	if not initialized:
		row.status = "FAIL"
		row.reason = "native_fixture"
	else:
		var admission: Dictionary = owner.initialize_material_owner(host,world,Rect2i(0,0,512,256),20.0)
		row.admission = admission
		if not admission.get("accepted", false):
			row.reason = "owner_initialization"
			row.status = "FAIL"
		else:
			var authored: int = 0
			for member: int in range(population):
				var origin := Vector2i(20 + member * (20 if population > 1 else 1), 198)
				for cell: Vector2i in shape(n,kind):
					var edit: Dictionary = world.object_shard_edit_cell(origin + cell,material,71,0,200)
					if edit.get("ok",false):
						authored += 1
					else:
						row.reason = "native_authoring_refusal"
			var sync: Dictionary = owner.synchronize_population()
			row.synchronization = sync
			var initial: Dictionary = owner.material_snapshot()
			row.authored = authored
			row.initial_inventory = census(initial,material)
			row.initial = observe(initial)
			row.admitted = row.initial.size()
			if authored != n * population:
				row.status = "FAIL"
			elif row.initial_inventory != authored:
				row.status = "FAIL"
				row.reason = "initial_census"
			elif not sync.get("accepted",false) or row.admitted != population:
				row.status = "INCONCLUSIVE"
				row.reason = "full_rigid_admission_not_established"
			else:
				var tick0: int = world.get_tick_index()
				var completed: int = 0
				var elapsed_usec: Array[int] = []
				var minimum_awake: int = population
				for i: int in range(120):
					var start: int = Time.get_ticks_usec()
					var receipt: Dictionary = owner.run_material_interval(segments)
					elapsed_usec.append(Time.get_ticks_usec() - start)
					if not receipt.get("accepted",false):
						row.interval_refusal = receipt
						break
					completed += 1
					var frame: Dictionary = owner.material_snapshot()
					var poses: Array[Dictionary] = observe(frame)
					var awake: int = 0
					for pose: Dictionary in poses:
						awake += int(not bool(pose.sleeping))
					minimum_awake = mini(minimum_awake,awake)
					row.samples.append({"tick":int(frame.tick),"poses":poses,"inventory":census(frame,material)})
				var terminal: Dictionary = owner.material_snapshot()
				row.completed = completed
				row.native_ticks = world.get_tick_index() - tick0
				row.final_inventory = census(terminal,material)
				row.final = observe(terminal)
				row.minimum_sampled_awake = minimum_awake
				row.interval_usec = elapsed_usec
				row.diagnostics = owner.material_diagnostics()
				var custody: bool = row.final_inventory == authored
				for sample: Dictionary in row.samples:
					custody = custody and sample.inventory == authored
				# This is a custody/time control, not a registered physical pass.
				row.status = "INCONCLUSIVE" if custody and completed == 120 and row.native_ticks == completed else "FAIL"
				row.reason = "physical_comparison_not_yet_reduced" if row.status == "INCONCLUSIVE" else "interval_or_custody_failure"
	owner.shutdown()
	row.resources_retired = owner._material_bodies.is_empty() and owner._material_terrain.is_empty()
	if not row.resources_retired:
		row.status = "FAIL"
		row.reason = "resource_retirement"
	view.free()
	rows.append(row)
	if row.status == "FAIL":
		failures.append(label)
	# Emit each complete specimen, retaining partial evidence if a later process fails.
	print("M5_FULL_RIGID_ROW ", JSON.stringify(row))

func run() -> void:
	for n: int in [1,2,4,8,16,17,32,64]:
		# Long vertical L controls are intentionally omitted near the floor:
		# the authored initial shape must not overlap native support.
		fixture(n,0,7,4,1)
	for segments: int in [1,2,4,8,16]:
		for material: int in [7,43,62]:
			fixture(4,2,material,segments,1)
	for population: int in [1,8,16]:
		fixture(4,2,7,4,population)
	var leases_clear: bool = (get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty()
	print("M5_FULL_RIGID_SUMMARY ",JSON.stringify({"rows":rows.size(),"failures":failures,
		"leases_clear":leases_clear,"scope":"actual full rigid reference apparatus; not mixed representation or physical fidelity qualification"}))
	quit(0 if failures.is_empty() and leases_clear and rows.size() == 26 else 1)
