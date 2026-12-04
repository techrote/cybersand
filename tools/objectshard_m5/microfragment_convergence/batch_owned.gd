extends SceneTree
## Matched full-rigid reference plus isolated selected-backend shadow; no shared ownership.
const Owner = preload("res://scripts/object_shard_owned_session.gd")
# Raw-RID selected-backend diagnostic. It never owns native material or steps a production space.
class Shadow:
	extends RefCounted
	var view: SubViewport
	var space: RID
	var generation: int
	var ready: bool = false
	var bodies: Dictionary = {}
	var terrain: Dictionary = {}
	var shapes: Dictionary = {}
	var intervals: int = 0
	var steps: int = 0
	var timings: Array[Dictionary] = []
	var errors: Array[Dictionary] = []
	var refusal: String = ""
	var setup_usec: int = 0
	var observed_contacts: int = 0
	var contact_samples: int = 0
	const SERVER: StringName = &"RapierPhysicsServer2D"

	func reject(reason: String) -> bool:
		refusal = reason
		ready = false
		return false

	func copy_body(source: RID, override_pose: Variant = null) -> RID:
		var dst: RID = PhysicsServer2D.body_create()
		if not dst.is_valid():
			return RID()
		var mode: int = PhysicsServer2D.body_get_mode(source)
		PhysicsServer2D.body_set_mode(dst, mode)
		PhysicsServer2D.body_set_space(dst,space)
		for i: int in range(PhysicsServer2D.body_get_shape_count(source)):
			var original: RID = PhysicsServer2D.body_get_shape(source,i)
			if PhysicsServer2D.shape_get_type(original) != PhysicsServer2D.SHAPE_RECTANGLE:
				PhysicsServer2D.free_rid(dst)
				return RID()
			var data: Vector2 = PhysicsServer2D.shape_get_data(original)
			if not data.is_finite() or data.x <= 0 or data.y <= 0:
				PhysicsServer2D.free_rid(dst)
				return RID()
			if not shapes.has(data):
				var shape: RID = PhysicsServer2D.rectangle_shape_create()
				PhysicsServer2D.shape_set_data(shape,data)
				shapes[data] = shape
			var local_pose: Transform2D = PhysicsServer2D.body_get_shape_transform(source,i)
			PhysicsServer2D.body_add_shape(dst,shapes[data],local_pose,false)
			if not Transform2D(PhysicsServer2D.body_get_shape_transform(dst,i)).is_equal_approx(local_pose):
				PhysicsServer2D.free_rid(dst)
				return RID()
		PhysicsServer2D.body_set_collision_layer(dst,PhysicsServer2D.body_get_collision_layer(source))
		PhysicsServer2D.body_set_collision_mask(dst,PhysicsServer2D.body_get_collision_mask(source))
		for param: int in [PhysicsServer2D.BODY_PARAM_FRICTION,PhysicsServer2D.BODY_PARAM_BOUNCE]:
			PhysicsServer2D.body_set_param(dst,param,PhysicsServer2D.body_get_param(source,param))
		if mode == PhysicsServer2D.BODY_MODE_RIGID:
			for param: int in [PhysicsServer2D.BODY_PARAM_MASS,PhysicsServer2D.BODY_PARAM_INERTIA,
					PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS,PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE,
					PhysicsServer2D.BODY_PARAM_LINEAR_DAMP_MODE,PhysicsServer2D.BODY_PARAM_ANGULAR_DAMP_MODE,
					PhysicsServer2D.BODY_PARAM_LINEAR_DAMP,PhysicsServer2D.BODY_PARAM_ANGULAR_DAMP]:
				PhysicsServer2D.body_set_param(dst,param,PhysicsServer2D.body_get_param(source,param))
			PhysicsServer2D.body_set_continuous_collision_detection_mode(dst,PhysicsServer2D.body_get_continuous_collision_detection_mode(source))
			PhysicsServer2D.body_set_max_contacts_reported(dst,PhysicsServer2D.body_get_max_contacts_reported(source))
			for key: int in [PhysicsServer2D.BODY_STATE_CAN_SLEEP,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY]:
				PhysicsServer2D.body_set_state(dst,key,PhysicsServer2D.body_get_state(source,key))
		var transform: Transform2D = PhysicsServer2D.body_get_state(source,PhysicsServer2D.BODY_STATE_TRANSFORM) if override_pose == null else override_pose
		PhysicsServer2D.body_set_state(dst,PhysicsServer2D.BODY_STATE_TRANSFORM,transform)
		if mode == PhysicsServer2D.BODY_MODE_RIGID:
			PhysicsServer2D.body_set_state(dst,PhysicsServer2D.BODY_STATE_SLEEPING,PhysicsServer2D.body_get_state(source,PhysicsServer2D.BODY_STATE_SLEEPING))
			for param: int in [PhysicsServer2D.BODY_PARAM_MASS,PhysicsServer2D.BODY_PARAM_INERTIA,PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE,PhysicsServer2D.BODY_PARAM_FRICTION,PhysicsServer2D.BODY_PARAM_BOUNCE]:
				if not is_equal_approx(float(PhysicsServer2D.body_get_param(dst,param)),float(PhysicsServer2D.body_get_param(source,param))):
					PhysicsServer2D.free_rid(dst)
					return RID()
			if not Vector2(PhysicsServer2D.body_get_param(dst,PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS)).is_equal_approx(Vector2(PhysicsServer2D.body_get_param(source,PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS))):
				PhysicsServer2D.free_rid(dst)
				return RID()
		if not Transform2D(PhysicsServer2D.body_get_state(dst,PhysicsServer2D.BODY_STATE_TRANSFORM)).is_equal_approx(transform):
			PhysicsServer2D.free_rid(dst)
			return RID()
		return dst

	func sync_terrain(owner: RefCounted) -> bool:
		var seen: Dictionary = {}
		for id: Variant in owner._material_terrain:
			var record: Dictionary = owner._material_terrain[id]
			seen[id] = true
			if terrain.has(id):
				var previous: Dictionary = terrain[id]
				if int(record.revision) < int(previous.revision) or (record.revision == previous.revision and record.digest != previous.digest):
					return reject("stale_terrain")
				if record.revision == previous.revision:
					continue
			var node: StaticBody2D = record.node
			for child: Node in node.get_children():
				if child is CollisionShape2D and (child.disabled or child.one_way_collision):
					return reject("unsupported_terrain_shape_policy")
			var new_rid: RID = copy_body(node.get_rid())
			if not new_rid.is_valid():
				return reject("terrain_clone")
			if terrain.has(id):
				PhysicsServer2D.free_rid(terrain[id].rid)
			terrain[id] = {"rid":new_rid,"revision":record.revision,"digest":record.digest}
		for id: Variant in terrain.keys():
			if not seen.has(id):
				PhysicsServer2D.free_rid(terrain[id].rid)
				terrain.erase(id)
		return true

	func setup(root: Window, owner: RefCounted, population: int = 0) -> bool:
		var start: int = Time.get_ticks_usec()
		view = SubViewport.new()
		view.world_2d = World2D.new()
		root.add_child(view)
		space = view.world_2d.space
		generation = view.get_instance_id()
		PhysicsServer2D.space_set_active(space,false)
		if space == owner._space or not ClassDB.class_exists(SERVER):
			return reject("not_isolated_selected_backend")
		if not sync_terrain(owner):
			return false
		var ids: Array = owner._material_bodies.keys()
		ids.sort()
		if ids.is_empty():
			return reject("empty_template")
		var count: int = ids.size() if population == 0 else population
		for i: int in range(count):
			var key: int = int(ids[i]) if population == 0 else i + 1
			var source_id: int = int(ids[i]) if population == 0 else int(ids[0])
			var record: Dictionary = owner._material_bodies[source_id]
			var source: RigidBody2D = record.node
			for child: Node in source.get_children():
				if child is CollisionShape2D and (child.disabled or child.one_way_collision):
					return reject("unsupported_body_shape_policy")
			var override_pose: Variant = null
			if population > 0:
				override_pose = Transform2D(0.0,Vector2(20 + (i % 16)*6,215.8 - floori(float(i)/16)*3.2))
			var rid: RID = copy_body(source.get_rid(),override_pose)
			if not rid.is_valid():
				return reject("body_clone_or_readback")
			bodies[key] = {"rid":rid,"generation":generation,"revision":record.revision}
		setup_usec = Time.get_ticks_usec() - start
		ready = true
		return true

	func advance(segments: int) -> bool:
		if not ready or segments < 1 or segments > 16:
			return false
		var start: int = Time.get_ticks_usec()
		var observation_usec: int = 0
		var consumed: float = 0.0
		var active_count: int = 0
		for i: int in range(segments):
			var dt: float = 1.0/60.0 - consumed if i == segments-1 else 1.0/60.0/segments
			ClassDB.class_call_static(SERVER,&"space_step",space,dt)
			steps += 1
			consumed += dt
			var obs_start: int = Time.get_ticks_usec()
			var active: Array = ClassDB.class_call_static(SERVER,&"space_get_active_bodies",space)
			var transforms: Array = ClassDB.class_call_static(SERVER,&"space_get_bodies_transform",space,active)
			if transforms.size() != active.size():
				return reject("batch_count_mismatch")
			active_count = active.size()
			ClassDB.class_call_static(SERVER,&"space_flush_queries",space)
			for j: int in range(active.size()):
				var direct: Transform2D = PhysicsServer2D.body_get_state(active[j],PhysicsServer2D.BODY_STATE_TRANSFORM)
				if not direct.is_equal_approx(transforms[j]):
					return reject("batch_direct_transform_mismatch")
			observation_usec += Time.get_ticks_usec() - obs_start
		intervals += 1
		var physical_usec: int = Time.get_ticks_usec() - start - observation_usec
		var publication_start: int = Time.get_ticks_usec()
		var minimum_y: float = INF
		var maximum_y: float = -INF
		var max_speed: float = 0.0
		for key: Variant in bodies:
			var record: Dictionary = bodies[key]
			if record.generation != generation:
				return reject("generation")
			var rid: RID = record.rid
			var pose: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
			var v: Vector2 = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
			var omega: float = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
			if not pose.is_finite() or not v.is_finite() or not is_finite(omega):
				return reject("nonfinite")
			# Detached values only. Never expose or overwrite the authoritative native pose.
			record["completed"] = {"position":pose.origin,"angle":pose.get_rotation(),"velocity":v,"omega":omega,"serial":steps}
			minimum_y = minf(minimum_y,pose.origin.y)
			maximum_y = maxf(maximum_y,pose.origin.y)
			max_speed = maxf(max_speed,v.length())
			var state: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(rid)
			if state != null:
				observed_contacts += state.get_contact_count()
				contact_samples += 1
		timings.append({"interval":intervals,"physical_usec":physical_usec,"batch_observation_usec":observation_usec,
			"publication_usec":Time.get_ticks_usec()-publication_start,"active":active_count,
			"min_y":minimum_y,"max_y":maximum_y,"max_speed":max_speed})
		return true

	func compare(poses: Array[Dictionary], owner: RefCounted) -> bool:
		if not ready or poses.size() != bodies.size():
			return reject("roster_changed")
		var pos: float = 0.0
		var vel: float = 0.0
		var angle: float = 0.0
		var omega: float = 0.0
		for reference: Dictionary in poses:
			var id: int = int(reference.id)
			if not bodies.has(id) or not owner._material_bodies.has(id):
				return reject("missing_member")
			var record: Dictionary = bodies[id]
			if record.revision != int(reference.geometry_revision):
				return reject("geometry_changed")
			var v: Dictionary = record.completed
			pos = maxf(pos,Vector2(v.position).distance_to(Vector2(float(reference.position_x),float(reference.position_y))))
			vel = maxf(vel,Vector2(v.velocity).distance_to(Vector2(float(reference.vx),float(reference.vy))))
			angle = maxf(angle,absf(wrapf(float(v.angle)-float(reference.rotation),-PI,PI)))
			omega = maxf(omega,absf(float(v.omega)-float(reference.angular_velocity)))
		errors.append({"interval":intervals,"position":pos,"velocity":vel,"angle":angle,"omega":omega,
			"within_screen":pos<=0.25 and vel<=2.0 and angle<=0.2 and omega<=0.5})
		return true

	func result() -> Dictionary:
		return {"generation":generation,"completed_intervals":intervals,"steps":steps,"bodies":bodies.size(),
			"unique_shapes":shapes.size(),"terrain_chunks":terrain.size(),"setup_usec":setup_usec,"refusal":refusal,
			"contacts_sampled":observed_contacts if contact_samples>0 else null,"contact_samples":contact_samples,
			"timings":timings,"errors":errors,"status":"INCONCLUSIVE",
			"scope":"isolated exact native geometry shadow; no material ownership or native coupling"}

	func close() -> bool:
		for key: Variant in bodies:
			PhysicsServer2D.free_rid(bodies[key].rid)
		bodies.clear()
		for key: Variant in terrain:
			PhysicsServer2D.free_rid(terrain[key].rid)
		terrain.clear()
		for key: Variant in shapes:
			PhysicsServer2D.free_rid(shapes[key])
		shapes.clear()
		if is_instance_valid(view):
			view.free()
		ready = false
		return bodies.is_empty() and terrain.is_empty() and shapes.is_empty()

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

func fixture(n: int, kind: int, material: int, segments: int, population: int, mutate_support: bool = false) -> void:
	var label: String = "full-rigid/%d/%d/%d/%d/%d" % [material, n, kind, segments, population]
	if mutate_support:
		label = "M5-supp-native-support/" + label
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
	var shadow := Shadow.new()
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
				var initialized_shadow: bool = shadow.setup(root,owner)
				row["shadow_initialized"] = initialized_shadow
				if n == 4 and kind == 2 and material == 7 and segments == 4 and population == 1 and not mutate_support:
					for count: int in [32,64,128,256]:
						var experiment := Shadow.new()
						var setup_ok: bool = experiment.setup(root,owner,count)
						if setup_ok:
							for j: int in range(120):
								if not experiment.advance(segments):
									break
						var batch_row: Dictionary = experiment.result()
						batch_row["case_id"] = "M5-supp-rubble-batch/%d" % count
						batch_row["requested"] = count
						batch_row["resources_retired"] = experiment.close()
						print("M5_BATCH_POPULATION ",JSON.stringify(batch_row))
				var tick0: int = world.get_tick_index()
				var completed: int = 0
				var elapsed_usec: Array[int] = []
				var minimum_awake: int = population
				for i: int in range(120):
					if mutate_support and i == 85:
						var edits: Array[Dictionary] = []
						for x: int in range(16,28):
							edits.append(world.object_shard_edit_cell(Vector2i(x,220),0,0,0,200))
						row["support_edits"] = edits
						row["support_sync"] = owner.synchronize_population()
					if shadow.ready:
						shadow.sync_terrain(owner)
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
					if shadow.ready and shadow.advance(segments):
						shadow.compare(poses,owner)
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
	row["shadow"] = shadow.result()
	row["shadow_resources_retired"] = shadow.close()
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
	for population: int in [8,16]:
		fixture(4,2,7,4,population)
	fixture(4,2,7,4,1,true)
	var leases_clear: bool = (get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty()
	print("M5_FULL_RIGID_SUMMARY ",JSON.stringify({"rows":rows.size(),"failures":failures,
		"leases_clear":leases_clear,"scope":"actual native full rigid with isolated selected backend shadow; not admitted mixed representation or physical fidelity qualification"}))
	quit(0 if failures.is_empty() and leases_clear and rows.size() == 26 else 1)
