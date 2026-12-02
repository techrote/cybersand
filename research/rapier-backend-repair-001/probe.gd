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
