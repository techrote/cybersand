extends SceneTree

# RAPIER-BACKEND-FORENSICS-001. Focused extraction of the #808 RID-level
# apparatus at 5e3c44ee47e9a183af25dd4af3a872ed5661bfa2; see source-origin.json.
# No CyberSand bridge, native World or production addon is loaded.
const SERVER: StringName = &"RapierPhysicsServer2D"
var config: Dictionary = {}
var failures: Array[String] = []
var resources: Array[RID] = []
var space: RID

func _init() -> void:
	call_deferred("run")

func run() -> void:
	var arguments := OS.get_cmdline_user_args()
	if arguments.size() != 1:
		push_error("Pass exactly one fixture JSON path")
		quit(2)
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(arguments[0]))
	if not parsed is Dictionary:
		push_error("Invalid fixture JSON")
		quit(2)
		return
	config = parsed
	if not ClassDB.class_exists(SERVER) or not ClassDB.class_has_method(SERVER, &"space_step"):
		push_error("Rapier manual-step server unavailable")
		quit(2)
		return
	var result: Dictionary = {}
	match str(config.get("case", "")):
		"query_transition": result = query_transition()
		"query_one_way_child": result = query_one_way_child()
		"ghost_collision": result = ghost_collision()
		"replacement_resource": result = replacement_resource()
		"owner_retirement": result = owner_retirement()
		"immediate_query": result = immediate_query()
		"query_scale": result = query_scale()
		"pending_capture": result = pending_capture()
		"sleeping_mass": result = sleeping_mass()
		"ccd_addon": result = ccd_addon()
		_: failures.append("Unknown fixture case")
	result["parameters"] = config
	result["failures"] = failures
	result["godot"] = Engine.get_version_info()
	result["thread_environment"] = OS.get_environment("GODOT_RAPIER_NUM_THREADS")
	result["thread_name_counts"] = thread_inventory()
	cleanup()
	print("BACKEND_FORENSICS_ADDON_RESULT ", JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)

func thread_inventory() -> Dictionary:
	var counts: Dictionary = {}
	if OS.get_name() != "Linux": return counts
	for name: String in DirAccess.get_directories_at("/proc/self/task"):
		var file := FileAccess.open("/proc/self/task/" + name + "/comm", FileAccess.READ)
		var thread_name := file.get_line().strip_edges() if file else "<unreadable>"
		if thread_name.is_empty(): thread_name = "<empty-procfs-read>"
		counts[thread_name] = int(counts.get(thread_name, 0)) + 1
	return counts

func state_of(rid: RID) -> Array:
	var transform: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
	var velocity: Vector2 = velocity_of(rid)
	var omega: float = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
	if not transform.origin.is_finite() or not velocity.is_finite() or not is_finite(omega):
		failures.append("Non-finite rigid-body state")
	return [transform.origin.x, transform.origin.y, transform.get_rotation(),
		velocity.x, velocity.y, omega,
		PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING)]

func contact_of(rid: RID) -> Dictionary:
	var impulse: Vector2 = ClassDB.class_call_static(SERVER, &"body_get_total_contact_impulse", rid)
	var friction: float = ClassDB.class_call_static(SERVER, &"body_get_total_friction_impulse", rid)
	var state: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(rid)
	return {"normal_impulse": [impulse.x, impulse.y], "friction_magnitude": friction,
		"reported_count": state.get_contact_count() if state else -1}

func query_at(position: Vector2, radius: float = 1.0) -> Array:
	var shape := CircleShape2D.new()
	shape.radius = radius
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, position)
	var hits := PhysicsServer2D.space_get_direct_state(space).intersect_shape(query, 64)
	var indices: Array = []
	for hit: Dictionary in hits:
		indices.append(int(hit.shape))
	indices.sort()
	return indices

func shape_topology(rid: RID) -> Array:
	var result: Array = []
	for index: int in range(PhysicsServer2D.body_get_shape_count(rid)):
		var transform := PhysicsServer2D.body_get_shape_transform(rid, index)
		var shape := PhysicsServer2D.body_get_shape(rid, index)
		var half: Vector2 = PhysicsServer2D.shape_get_data(shape)
		result.append({"index": index, "x": transform.origin.x, "y": transform.origin.y,
			"shape_rid": shape.get_id(), "half_extents": [half.x, half.y]})
	return result

func query_details_at(position: Vector2, subject: RID) -> Array:
	var shape := CircleShape2D.new()
	shape.radius = 1.0
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, position)
	var result: Array = []
	for hit: Dictionary in PhysicsServer2D.space_get_direct_state(space).intersect_shape(query, 64):
		var rid: RID = hit.rid
		result.append({"body_rid": rid.get_id(), "subject_rid_matches": rid == subject, "shape_index": hit.shape})
	return result

func query_snapshot(subject: RID, probes: Array, label: String) -> Dictionary:
	var queries: Array = []
	for probe: Vector2 in probes:
		queries.append({"probe": [probe.x, probe.y], "hits": query_details_at(probe, subject)})
	return {"phase": label, "subject_rid": subject.get_id(),
		"shape_count": PhysicsServer2D.body_get_shape_count(subject),
		"topology": shape_topology(subject), "queries": queries}

func query_transition() -> Dictionary:
	make_space(0.0)
	var shared := rectangle(Vector2(5.0, 5.0))
	var moving := body(shared, Vector2.ZERO, false)
	var shape_count := int(config.get("shape_count", 2))
	for index: int in range(1, shape_count):
		var shape := shared if bool(config.get("shared_resource", true)) else rectangle(Vector2(5.0, 5.0))
		PhysicsServer2D.body_add_shape(moving, shape, Transform2D(0.0, Vector2(index * 40.0, 0.0)))
	if int(config.get("disabled_index", -1)) >= 0:
		PhysicsServer2D.body_set_shape_disabled(moving, int(config.disabled_index), true)
	if int(config.get("one_way_index", -1)) >= 0:
		PhysicsServer2D.body_set_shape_as_one_way_collision(moving, int(config.one_way_index), true, 1.0)
	step(1.0 / 60.0)
	var before: Array = []
	var probes: Array = []
	for index: int in range(shape_count):
		probes.append(Vector2(index * 40.0, 0.0))
		before.append(query_at(probes[-1]))
	var snapshots: Array = [query_snapshot(moving, probes, "before_remove")]
	match str(config.get("operation", "remove")):
		"clear": PhysicsServer2D.body_clear_shapes(moving)
		"remove_all":
			for _i: int in range(shape_count):
				PhysicsServer2D.body_remove_shape(moving, 0)
				step(1.0 / 60.0)
		_: PhysicsServer2D.body_remove_shape(moving, int(config.get("remove_index", 0)))
	snapshots.append(query_snapshot(moving, probes, "after_remove_before_flush"))
	ClassDB.class_call_static(SERVER, &"space_flush_queries", space)
	snapshots.append(query_snapshot(moving, probes, "after_flush"))
	if ClassDB.class_has_method(SERVER, &"space_update_queries") and bool(config.get("refresh_queries", true)):
		ClassDB.class_call_static(SERVER, &"space_update_queries", space)
		snapshots.append(query_snapshot(moving, probes, "after_update"))
	step(1.0 / 60.0)
	snapshots.append(query_snapshot(moving, probes, "after_one_step"))
	var records: Array = []
	var after_five_steps: Array = []
	for index: int in range(5): step(1.0 / 60.0)
	for probe: Vector2 in probes: after_five_steps.append(query_at(probe))
	snapshots.append(query_snapshot(moving, probes, "after_five_more_steps"))
	PhysicsServer2D.free_rid(moving)
	resources.erase(moving)
	step(1.0 / 60.0)
	var after_free: Array = []
	for probe: Vector2 in probes: after_free.append(query_at(probe))
	return {"before_remove": before, "records": records, "snapshots": snapshots,
		"after_five_more_steps": after_five_steps, "after_body_free_and_step": after_free}

func ghost_collision() -> Dictionary:
	make_space(980.0)
	var first := rectangle(Vector2(5.0, 5.0))
	var second := rectangle(Vector2(5.0, 5.0))
	var terrain := body(first, Vector2(0.0, 100.0), false)
	PhysicsServer2D.body_add_shape(terrain, second, Transform2D(0.0, Vector2(40.0, 0.0)))
	step(1.0 / 60.0)
	var remove_index := int(config.get("remove_index", 0))
	PhysicsServer2D.body_remove_shape(terrain, remove_index)
	step(1.0 / 60.0)
	var drops: Array[RID] = []
	for x: float in [0.0, 40.0]:
		var moving := body(circle(2.0), Vector2(x, 60.0))
		PhysicsServer2D.body_set_continuous_collision_detection_mode(moving, PhysicsServer2D.CCD_MODE_CAST_SHAPE)
		drops.append(moving)
	var checkpoints: Array = []
	var impulse_peaks: Array = [0.0, 0.0]
	for index: int in range(180):
		step(1.0 / 60.0)
		for child: int in range(2):
			var impulse: Vector2 = ClassDB.class_call_static(SERVER, &"body_get_total_contact_impulse", drops[child])
			impulse_peaks[child] = maxf(impulse_peaks[child], impulse.length())
		if index % 15 == 0 or index == 179:
			checkpoints.append({"step": index + 1, "left": state_of(drops[0]), "right": state_of(drops[1]),
				"left_contact": contact_of(drops[0]), "right_contact": contact_of(drops[1])})
	return {"removed_index": remove_index, "remaining_topology": shape_topology(terrain),
		"left_final": state_of(drops[0]), "right_final": state_of(drops[1]),
		"contact_impulse_peaks": impulse_peaks, "checkpoints": checkpoints,
		"removed_footprint_supports_body": position_of(drops[remove_index]).y < 150.0,
		"retained_footprint_supports_body": position_of(drops[1 - remove_index]).y < 150.0}

func query_one_way_child() -> Dictionary:
	make_space(0.0)
	var shapes: Array[RID] = [rectangle(Vector2(5.0, 5.0)), rectangle(Vector2(5.0, 5.0)), rectangle(Vector2(5.0, 5.0))]
	var replacement := rectangle(Vector2(15.0, 5.0))
	var terrain := body(shapes[0], Vector2.ZERO, false)
	PhysicsServer2D.body_add_shape(terrain, shapes[1], Transform2D(0.0, Vector2(40.0, 0.0)))
	PhysicsServer2D.body_add_shape(terrain, shapes[2], Transform2D(0.0, Vector2(80.0, 0.0)))
	PhysicsServer2D.body_set_shape_as_one_way_collision(terrain, 2, true, 1.0)
	step(1.0 / 60.0)
	var probes: Array = [Vector2(0.0, 0.0), Vector2(40.0, 0.0), Vector2(80.0, 0.0), Vector2(92.0, 0.0)]
	var snapshots: Array = [query_snapshot(terrain, probes, "before_mutation")]
	match str(config.get("mutation", "resize")):
		"resize": PhysicsServer2D.shape_set_data(shapes[2], Vector2(15.0, 5.0))
		"replace": PhysicsServer2D.body_set_shape(terrain, 2, replacement)
		"remove": PhysicsServer2D.body_remove_shape(terrain, 2)
		_: failures.append("Unknown one-way mutation")
	snapshots.append(query_snapshot(terrain, probes, "after_mutation"))
	if bool(config.get("refresh_queries", false)) and ClassDB.class_has_method(SERVER, &"space_update_queries"):
		ClassDB.class_call_static(SERVER, &"space_update_queries", space)
		snapshots.append(query_snapshot(terrain, probes, "after_update"))
	for index: int in range(6): step(1.0 / 60.0)
	snapshots.append(query_snapshot(terrain, probes, "after_six_steps"))
	return {"snapshots": snapshots}

func make_space(gravity: float = 980.0) -> RID:
	space = PhysicsServer2D.space_create()
	PhysicsServer2D.space_set_active(space, false)
	PhysicsServer2D.area_set_param(space, PhysicsServer2D.AREA_PARAM_GRAVITY, gravity)
	PhysicsServer2D.area_set_param(space, PhysicsServer2D.AREA_PARAM_GRAVITY_VECTOR, Vector2.DOWN)
	PhysicsServer2D.area_set_param(space, PhysicsServer2D.AREA_PARAM_LINEAR_DAMP, 0.0)
	PhysicsServer2D.area_set_param(space, PhysicsServer2D.AREA_PARAM_ANGULAR_DAMP, 0.0)
	return space

func rectangle(half_extents: Vector2) -> RID:
	var shape := PhysicsServer2D.rectangle_shape_create()
	PhysicsServer2D.shape_set_data(shape, half_extents)
	resources.append(shape)
	return shape

func circle(radius: float) -> RID:
	var shape := PhysicsServer2D.circle_shape_create()
	PhysicsServer2D.shape_set_data(shape, radius)
	resources.append(shape)
	return shape

func body(shape: RID, position: Vector2, dynamic: bool = true, mass: float = 1.0) -> RID:
	var result := PhysicsServer2D.body_create()
	PhysicsServer2D.body_set_mode(result, PhysicsServer2D.BODY_MODE_RIGID if dynamic else PhysicsServer2D.BODY_MODE_STATIC)
	PhysicsServer2D.body_add_shape(result, shape)
	PhysicsServer2D.body_set_param(result, PhysicsServer2D.BODY_PARAM_MASS, mass)
	PhysicsServer2D.body_set_param(result, PhysicsServer2D.BODY_PARAM_FRICTION, float(config.get("friction", 0.5)))
	PhysicsServer2D.body_set_param(result, PhysicsServer2D.BODY_PARAM_BOUNCE, float(config.get("restitution", 0.0)))
	PhysicsServer2D.body_set_state(result, PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, position))
	PhysicsServer2D.body_set_state(result, PhysicsServer2D.BODY_STATE_CAN_SLEEP, bool(config.get("can_sleep", true)))
	PhysicsServer2D.body_set_collision_layer(result, 1)
	PhysicsServer2D.body_set_collision_mask(result, 1)
	PhysicsServer2D.body_set_max_contacts_reported(result, 32)
	PhysicsServer2D.body_set_space(result, space)
	resources.append(result)
	return result

func step(dt: float) -> int:
	var start := Time.get_ticks_usec()
	ClassDB.class_call_static(SERVER, &"space_step", space, dt)
	var elapsed := Time.get_ticks_usec() - start
	ClassDB.class_call_static(SERVER, &"space_flush_queries", space)
	return elapsed

func position_of(rid: RID) -> Vector2:
	var transform: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
	return transform.origin

func velocity_of(rid: RID) -> Vector2:
	return PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)

func cleanup() -> void:
	for index: int in range(resources.size() - 1, -1, -1):
		PhysicsServer2D.free_rid(resources[index])
	resources.clear()
	if space.is_valid():
		PhysicsServer2D.free_rid(space)
		space = RID()


# Both shape slots initially own the same resource. Replacement must transfer
# exactly one ownership reference, including for a disabled replacement slot.
# Ordinary positive steps are explicit; this is NOT an immediate-query test.
func replacement_resource() -> Dictionary:
	make_space(0.0)
	var old := rectangle(Vector2(5.0, 5.0))
	var replacement := rectangle(Vector2(5.0, 5.0))
	var terrain := body(old, Vector2.ZERO, false)
	PhysicsServer2D.body_add_shape(terrain, old, Transform2D(0.0, Vector2(40.0, 0.0)))
	var disabled := bool(config.get("disabled", false))
	if disabled:
		PhysicsServer2D.body_set_shape_disabled(terrain, 1, true)
	step(1.0 / 60.0)
	var probes: Array = [Vector2.ZERO, Vector2(10.0, 0.0), Vector2(40.0, 0.0), Vector2(52.0, 0.0)]
	var snapshots: Array = [query_snapshot(terrain, probes, "initial")]
	PhysicsServer2D.body_set_shape(terrain, 1, replacement)
	var replacement_attached := PhysicsServer2D.body_get_shape(terrain, 1) == replacement
	if disabled:
		PhysicsServer2D.body_set_shape_disabled(terrain, 1, false)
	step(1.0 / 60.0)
	snapshots.append(query_snapshot(terrain, probes, "replaced"))
	PhysicsServer2D.shape_set_data(replacement, Vector2(15.0, 5.0))
	step(1.0 / 60.0)
	snapshots.append(query_snapshot(terrain, probes, "replacement_resized"))
	PhysicsServer2D.shape_set_data(old, Vector2(12.0, 5.0))
	step(1.0 / 60.0)
	snapshots.append(query_snapshot(terrain, probes, "old_resized"))
	# Resource retirement must remove its owning slot, not merely hide it.
	PhysicsServer2D.free_rid(replacement)
	resources.erase(replacement)
	step(1.0 / 60.0)
	# Avoid reading shape data for a retired resource in the negative control.
	var retirement_hits: Array = []
	for point: Vector2 in probes:
		retirement_hits.append(query_details_at(point, terrain))
	var remaining_count := PhysicsServer2D.body_get_shape_count(terrain)
	var remaining_old := remaining_count > 0 and PhysicsServer2D.body_get_shape(terrain, 0) == old
	return {"snapshots": snapshots, "replacement_attached": replacement_attached,
		"remaining_count": remaining_count, "remaining_old": remaining_old,
		"retirement_hits": retirement_hits}

# Inspect actual serialized addon shape owner state through its existing
# StateManager2D API; no new diagnostic API and no imported snapshot.
func retained_owner_map(manager: Node) -> Dictionary:
	var raw: Variant = manager.call("export_state", space, "Json")
	if not raw is String:
		failures.append("StateManager did not return JSON")
		return {}
	var parsed: Variant = JSON.parse_string(raw)
	if not parsed is Dictionary or not parsed.has("physics_objects_state"):
		failures.append("Missing exported object state")
		return {}
	var maps: Array[Dictionary] = []
	for object_state: Dictionary in parsed["physics_objects_state"].values():
		for shape_list: Array in object_state["shape_owners"].values():
			for shape_state: Dictionary in shape_list:
				if shape_state.has("ShapeBase"):
					var owner_map: Variant = shape_state["ShapeBase"]["state"]["owners"]
					if owner_map is Dictionary:
						maps.append(owner_map)
	if maps.size() != 1:
		failures.append("Expected exactly one anchored exported shape")
		return {}
	return maps[0]

func owner_retirement() -> Dictionary:
	make_space(0.0)
	if not ClassDB.class_exists(&"StateManager2D"):
		failures.append("StateManager2D unavailable")
		return {}
	var host := Node2D.new()
	host.name = "OwnerCustody"
	root.add_child(host)
	var shape := RectangleShape2D.new()
	shape.size = Vector2(10.0, 10.0)
	var anchor := StaticBody2D.new()
	anchor.name = "Anchor"
	var child := CollisionShape2D.new()
	child.shape = shape
	anchor.add_child(child)
	host.add_child(anchor)
	PhysicsServer2D.body_set_space(anchor.get_rid(), space)
	var manager := ClassDB.instantiate(&"StateManager2D") as Node
	if manager == null:
		failures.append("StateManager2D instantiation failed")
		host.free()
		return {}
	host.add_child(manager)
	manager.set("root_node", host)
	step(1.0 / 60.0)
	var anchor_id := str(ClassDB.class_call_static(SERVER, &"get_rapier_id", anchor.get_rid()))
	var initial := retained_owner_map(manager)
	var records: Array = []
	for i in range(32):
		var area := i % 2 != 0
		var start := Time.get_ticks_usec()
		var subject: RID
		if area:
			subject = PhysicsServer2D.area_create()
			PhysicsServer2D.area_add_shape(subject, shape.get_rid(), Transform2D.IDENTITY, false)
			PhysicsServer2D.area_add_shape(subject, shape.get_rid(), Transform2D(0.0, Vector2(40.0, 0.0)), true)
			PhysicsServer2D.area_set_transform(subject, Transform2D(0.0, Vector2(0.0, 100.0)))
			PhysicsServer2D.area_set_space(subject, space)
		else:
			subject = PhysicsServer2D.body_create()
			PhysicsServer2D.body_set_mode(subject, PhysicsServer2D.BODY_MODE_STATIC)
			PhysicsServer2D.body_add_shape(subject, shape.get_rid(), Transform2D.IDENTITY, false)
			PhysicsServer2D.body_add_shape(subject, shape.get_rid(), Transform2D(0.0, Vector2(40.0, 0.0)), true)
			PhysicsServer2D.body_set_state(subject, PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, Vector2(0.0, 100.0)))
			PhysicsServer2D.body_set_space(subject, space)
		var attach_us := Time.get_ticks_usec() - start
		var live_id := str(ClassDB.class_call_static(SERVER, &"get_rapier_id", subject))
		var live_step_us := step(1.0 / 60.0)
		var live := retained_owner_map(manager)
		if area:
			PhysicsServer2D.area_set_space(subject, RID())
		else:
			PhysicsServer2D.body_set_space(subject, RID())
		# Full JSON export cannot encode some transient collider-removal keys.
		# Observe ownership after a normal detached step, not a fabricated zero step.
		step(1.0 / 60.0)
		var detached := retained_owner_map(manager)
		if area:
			PhysicsServer2D.area_set_space(subject, space)
		else:
			PhysicsServer2D.body_set_space(subject, space)
		step(1.0 / 60.0)
		var reattached := retained_owner_map(manager)
		start = Time.get_ticks_usec()
		PhysicsServer2D.free_rid(subject)
		var free_us := Time.get_ticks_usec() - start
		var retired_step_us := step(1.0 / 60.0)
		records.append({"id": live_id, "area": area, "live": live, "detached": detached,
			"reattached": reattached, "retired": retained_owner_map(manager),
			"attach_us": attach_us, "free_us": free_us, "live_step_us": live_step_us,
			"retired_step_us": retired_step_us})
	host.free()
	return {"anchor_id": anchor_id, "initial": initial, "records": records}

# All query objects are allocated before snapshot capture so allocator changes
# are not confused with authoritative state changes.
func make_manager() -> Node:
	var host := Node2D.new()
	host.name = "BoundaryHost"
	root.add_child(host)
	var manager := ClassDB.instantiate(&"StateManager2D") as Node
	if manager == null:
		failures.append("StateManager2D unavailable")
		host.free()
		return null
	host.add_child(manager)
	manager.set("root_node", host)
	return manager

func export_bytes(manager: Node) -> PackedByteArray:
	var raw: Variant = manager.call("export_state", space, "RustBincode")
	if not raw is PackedByteArray or raw.is_empty():
		failures.append("Expected completed-state binary export")
		return PackedByteArray()
	return raw

func current_query(rid: RID, point: Vector2, point_query: PhysicsPointQueryParameters2D,
		ray_query: PhysicsRayQueryParameters2D, shape_query: PhysicsShapeQueryParameters2D) -> Array:
	var state := PhysicsServer2D.space_get_direct_state(space)
	point_query.position = point
	ray_query.from = point + Vector2(0.0, -30.0)
	ray_query.to = point + Vector2(0.0, 30.0)
	shape_query.transform = Transform2D(0.0, point)
	var result: Array = [[], [], []]
	for hit: Dictionary in state.intersect_point(point_query, 16):
		result[0].append(int(hit.shape) if hit.rid == rid else -99)
	var ray: Dictionary = state.intersect_ray(ray_query)
	if not ray.is_empty():
		result[1].append(int(ray.shape) if ray.rid == rid else -99)
	for hit: Dictionary in state.intersect_shape(shape_query, 16):
		result[2].append(int(hit.shape) if hit.rid == rid else -99)
	for hits: Array in result:
		hits.sort()
	return result

func immediate_query() -> Dictionary:
	make_space(0.0)
	var manager := make_manager()
	if manager == null:
		return {}
	var a := rectangle(Vector2(5.0, 5.0))
	var b := rectangle(Vector2(5.0, 5.0))
	var replacement := rectangle(Vector2(15.0, 5.0))
	var subject := body(a, Vector2.ZERO, bool(config.get("dynamic", false)))
	PhysicsServer2D.body_add_shape(subject, b, Transform2D(0.0, Vector2(40.0, 0.0)))
	var point_query := PhysicsPointQueryParameters2D.new()
	var ray_query := PhysicsRayQueryParameters2D.new()
	var shape_query := PhysicsShapeQueryParameters2D.new()
	var probe_shape := CircleShape2D.new()
	probe_shape.radius = 1.0
	shape_query.shape = probe_shape
	step(1.0 / 60.0)
	var available := ClassDB.class_has_method(SERVER, &"space_update_queries")
	var rows: Array = []
	var positions: Array[Vector2] = [Vector2.ZERO, Vector2(40.0, 0.0), Vector2(100.0, 0.0),
		Vector2(140.0, 0.0), Vector2(152.0, 0.0), Vector2(180.0, 0.0)]
	# Use a positive integrated initial control, then actual pre-step mutations.
	for phase: String in ["initial", "move", "replace", "disable", "reenable_move", "remove", "clear", "add"]:
		match phase:
			"move":
				PhysicsServer2D.body_set_state(subject, PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, Vector2(100.0, 0.0)))
			"replace":
				PhysicsServer2D.body_set_shape(subject, 1, replacement)
			"disable":
				PhysicsServer2D.body_set_shape_disabled(subject, 0, true)
			"reenable_move":
				PhysicsServer2D.body_set_shape_disabled(subject, 0, false)
				PhysicsServer2D.body_set_shape_transform(subject, 1, Transform2D(0.0, Vector2(80.0, 0.0)))
			"remove":
				PhysicsServer2D.body_remove_shape(subject, 0)
			"clear":
				PhysicsServer2D.body_clear_shapes(subject)
			"add":
				PhysicsServer2D.body_add_shape(subject, a)
		var before: PackedByteArray = export_bytes(manager)
		var start := Time.get_ticks_usec()
		var refreshed := false
		if available:
			refreshed = bool(ClassDB.class_call_static(SERVER, &"space_update_queries", space))
		var refresh_us := Time.get_ticks_usec() - start
		var hits: Array = []
		start = Time.get_ticks_usec()
		for position: Vector2 in positions:
			hits.append(current_query(subject, position, point_query, ray_query, shape_query))
		var query_us := Time.get_ticks_usec() - start
		var after: PackedByteArray = export_bytes(manager)
		var state_before := state_of(subject)
		step(1.0 / 60.0)
		var stepped_hits: Array = []
		for position: Vector2 in positions:
			stepped_hits.append(current_query(subject, position, point_query, ray_query, shape_query))
		rows.append({"phase":phase,"refreshed":refreshed,"hits":hits,"after_step_hits":stepped_hits,
			"snapshot_unchanged":not before.is_empty() and before == after,"refresh_us":refresh_us,
			"query_us":query_us,"state_before_step":state_before,"state_after_step":state_of(subject)})
	manager.get_parent().free()
	return {"available":available,"rows":rows}

func pending_capture() -> Dictionary:
	make_space(0.0)
	var manager := make_manager()
	if manager == null:
		return {}
	var s := rectangle(Vector2(5.0, 5.0))
	var a := body(s, Vector2.ZERO)
	var b := body(s, Vector2(30.0, 0.0))
	step(1.0 / 60.0)
	var before: PackedByteArray = export_bytes(manager)
	var joint := PhysicsServer2D.joint_create()
	PhysicsServer2D.joint_make_pin(joint, Vector2(15.0, 0.0), a, b)
	resources.append(joint)
	var pending_insert: Variant = manager.call("export_state", space, "RustBincode")
	manager.call("cache_state", space, "pending-insert")
	var cached_insert: Variant = manager.call("export_state_from_cache", -1, "RustBincode")
	var poses_insert: Array = [state_of(a), state_of(b)]
	step(1.0 / 60.0)
	var completed_insert: PackedByteArray = export_bytes(manager)
	var cached_insert_after_step: Variant = manager.call("export_state_from_cache", -1, "RustBincode")
	manager.call("cache_state", space, "complete-insert")
	var cached_complete_insert: Variant = manager.call("export_state_from_cache", -1, "RustBincode")
	manager.call("clear_cache")
	PhysicsServer2D.free_rid(joint)
	resources.erase(joint)
	var pending_remove: Variant = manager.call("export_state", space, "RustBincode")
	manager.call("cache_state", space, "pending-remove")
	var cached_remove: Variant = manager.call("export_state_from_cache", -1, "RustBincode")
	var poses_remove: Array = [state_of(a), state_of(b)]
	step(1.0 / 60.0)
	var completed_remove: PackedByteArray = export_bytes(manager)
	var cached_remove_after_step: Variant = manager.call("export_state_from_cache", -1, "RustBincode")
	manager.call("cache_state", space, "complete-remove")
	var cached_complete_remove: Variant = manager.call("export_state_from_cache", -1, "RustBincode")
	manager.call("clear_cache")
	manager.get_parent().free()
	return {"before_size":before.size(),"insert_refused":pending_insert == null,
		"remove_refused":pending_remove == null,"completed_insert_size":completed_insert.size(),
		"cached_insert_refused":cached_insert == null,"cached_insert_still_refused":cached_insert_after_step == null,
		"cached_remove_refused":cached_remove == null,"cached_remove_still_refused":cached_remove_after_step == null,
		"cached_complete_insert_matches":cached_complete_insert is PackedByteArray and cached_complete_insert == completed_insert,
		"cached_complete_remove_matches":cached_complete_remove is PackedByteArray and cached_complete_remove == completed_remove,
		"completed_remove_size":completed_remove.size(),"poses_insert":poses_insert,"poses_remove":poses_remove}

func mass_sample(rid: RID) -> Array:
	var state := PhysicsServer2D.body_get_direct_state(rid)
	if state == null:
		failures.append("Missing mass direct state")
		return []
	var com: Vector2 = state.get_center_of_mass_local()
	return [state.get_inverse_mass(), state.get_inverse_inertia(), com.x, com.y]

func sleeping_mass() -> Dictionary:
	make_space(0.0)
	var left := rectangle(Vector2(5.0, 5.0))
	var right := rectangle(Vector2(5.0, 5.0))
	var larger := rectangle(Vector2(15.0, 5.0))
	var subject := body(left, Vector2.ZERO, true, 4.0)
	PhysicsServer2D.body_add_shape(subject, right, Transform2D(0.0, Vector2(40.0, 0.0)))
	PhysicsServer2D.body_set_collision_layer(subject, 0)
	PhysicsServer2D.body_set_collision_mask(subject, 0)
	step(1.0 / 60.0)
	var initial := mass_sample(subject)
	var rows: Array = []
	for phase: String in ["resize", "move", "disable", "enable", "replace", "remove"]:
		PhysicsServer2D.body_set_state(subject, PhysicsServer2D.BODY_STATE_SLEEPING, true)
		var was_asleep := bool(PhysicsServer2D.body_get_state(subject, PhysicsServer2D.BODY_STATE_SLEEPING))
		match phase:
			"resize":
				PhysicsServer2D.shape_set_data(right, Vector2(10.0, 5.0))
			"move":
				PhysicsServer2D.body_set_shape_transform(subject, 1, Transform2D(0.0, Vector2(60.0, 0.0)))
			"disable":
				PhysicsServer2D.body_set_shape_disabled(subject, 1, true)
			"enable":
				PhysicsServer2D.body_set_shape_disabled(subject, 1, false)
			"replace":
				PhysicsServer2D.body_set_shape(subject, 1, larger)
			"remove":
				PhysicsServer2D.body_remove_shape(subject, 1)
		var woke := not bool(PhysicsServer2D.body_get_state(subject, PhysicsServer2D.BODY_STATE_SLEEPING))
		# The public SLEEPING report uses cached active state. Record it separately
		# from the mass oracle; verify force_mass_update before an ordinary step.
		var immediate: Array = []
		var immediate_omega := 0.0
		if bool(config.get("impulse_before_step", false)):
			PhysicsServer2D.body_apply_torque_impulse(subject, 10.0)
			immediate_omega = float(PhysicsServer2D.body_get_state(subject, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))
			immediate = mass_sample(subject)
			PhysicsServer2D.body_set_state(subject, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.0)
		step(1.0 / 60.0)
		var woke_after_step := not bool(PhysicsServer2D.body_get_state(subject, PhysicsServer2D.BODY_STATE_SLEEPING))
		var actual := mass_sample(subject)
		var reference := body(left, Vector2(0.0, 200.0), true, 4.0)
		PhysicsServer2D.body_set_collision_layer(reference, 0)
		PhysicsServer2D.body_set_collision_mask(reference, 0)
		if phase != "remove" and phase != "disable":
			var ref_shape := larger if phase == "replace" else right
			var offset := 40.0 if phase == "resize" else 60.0
			PhysicsServer2D.body_add_shape(reference, ref_shape, Transform2D(0.0, Vector2(offset, 0.0)))
		step(1.0 / 60.0)
		var expected := mass_sample(reference)
		# Independent physical response (rather than direct-state values alone).
		PhysicsServer2D.body_set_state(subject, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.0)
		PhysicsServer2D.body_apply_torque_impulse(subject, 10.0)
		PhysicsServer2D.body_apply_torque_impulse(reference, 10.0)
		var omega_a: float = PhysicsServer2D.body_get_state(subject, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
		var omega_b: float = PhysicsServer2D.body_get_state(reference, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
		PhysicsServer2D.body_set_state(subject, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.0)
		PhysicsServer2D.free_rid(reference)
		resources.erase(reference)
		rows.append({"phase":phase,"was_asleep":was_asleep,"woke":woke,"actual":actual,
			"fresh":expected,"omega":omega_a,"fresh_omega":omega_b,
			"woke_after_step":woke_after_step,"immediate_mass":immediate,"immediate_omega":immediate_omega})
	return {"initial":initial,"rows":rows}

func ccd_addon() -> Dictionary:
	make_space(0.0)
	var wall := body(rectangle(Vector2(2.0, 200.0)), Vector2(10000.0, 0.0), false)
	var moving := body(circle(5.0), Vector2(-1000.0, 0.0))
	PhysicsServer2D.body_set_state(moving, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2(30000.0, 0.0))
	PhysicsServer2D.body_set_state(moving, PhysicsServer2D.BODY_STATE_CAN_SLEEP, false)
	# Non-bullet CCD, fixed targets. No velocity/impulse edit after warmup.
	step(1.0 / 60.0)
	var warm := state_of(moving)
	var target := Vector2(-250.0, 0.0)
	PhysicsServer2D.body_set_state(wall, PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, target))
	step(1.0 / 60000.0)
	var gap := state_of(moving)
	step(1.0 / 60.0)
	var final_state := state_of(moving)
	return {"warm":warm,"gap":gap,"final":final_state,"target_x":target.x,
		"blocked":float(final_state[0]) < target.x}

# Separate cost of a query-only refresh from the authoritative step. The
# same positions and queries are sampled in both control and candidate.
func query_scale() -> Dictionary:
	make_space(0.0)
	var count := int(config["count"])
	var shape := rectangle(Vector2(4.0, 4.0))
	var objects: Array[RID] = []
	var points: Array[Vector2] = []
	var create_start := Time.get_ticks_usec()
	for i in range(count):
		var point := Vector2(float(i % 32) * 32.0, float(floori(i / 32.0)) * 80.0)
		points.append(point)
		objects.append(body(shape, point, false))
	var create_us := Time.get_ticks_usec() - create_start
	step(1.0 / 60.0)
	var available := ClassDB.class_has_method(SERVER, &"space_update_queries")
	var point_query := PhysicsPointQueryParameters2D.new()
	var ray_query := PhysicsRayQueryParameters2D.new()
	var shape_query := PhysicsShapeQueryParameters2D.new()
	var probe_shape := CircleShape2D.new()
	probe_shape.radius = 1.0
	shape_query.shape = probe_shape
	var rows: Array = []
	var static_before := OS.get_static_memory_usage()
	for iteration in range(12):
		var displacement := Vector2(0.0, 14.0 if iteration % 2 == 0 else 0.0)
		var start := Time.get_ticks_usec()
		for i in range(count):
			PhysicsServer2D.body_set_state(objects[i], PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, points[i] + displacement))
		var mutation_us := Time.get_ticks_usec() - start
		start = Time.get_ticks_usec()
		var refreshed := false
		if available:
			refreshed = bool(ClassDB.class_call_static(SERVER, &"space_update_queries", space))
		var refresh_us := Time.get_ticks_usec() - start
		start = Time.get_ticks_usec()
		var immediate_hits := 0
		var samples := 0
		for i in range(0, count, maxi(1, int(count / 32.0))):
			var hits := current_query(objects[i], points[i] + displacement, point_query, ray_query, shape_query)
			if hits == [[0], [0], [0]]:
				immediate_hits += 1
			samples += 1
		var immediate_query_us := Time.get_ticks_usec() - start
		var step_us := step(1.0 / 60.0)
		start = Time.get_ticks_usec()
		var integrated_hits := 0
		for i in range(0, count, maxi(1, int(count / 32.0))):
			var hits := current_query(objects[i], points[i] + displacement, point_query, ray_query, shape_query)
			if hits == [[0], [0], [0]]:
				integrated_hits += 1
		var integrated_query_us := Time.get_ticks_usec() - start
		rows.append({"iteration":iteration,"samples":samples,"refreshed":refreshed,"immediate_hits":immediate_hits,
			"integrated_hits":integrated_hits,"mutation_us":mutation_us,"refresh_us":refresh_us,
			"immediate_query_us":immediate_query_us,"step_us":step_us,"integrated_query_us":integrated_query_us,
			"godot_static_memory_bytes":OS.get_static_memory_usage()})
	var start := Time.get_ticks_usec()
	for rid in objects:
		PhysicsServer2D.free_rid(rid)
		resources.erase(rid)
	var free_us := Time.get_ticks_usec() - start
	step(1.0 / 60.0)
	return {"count":count,"available":available,"rows":rows,"create_us":create_us,"free_us":free_us,
		"godot_static_memory_before":static_before,"godot_static_memory_after_free":OS.get_static_memory_usage(),
		"godot_static_memory_peak":OS.get_static_memory_peak_usage()}
