extends "res://tests/test_cumulative_mechanical_workbench.gd"

# FRAGMENT-CONTACT-004 regression (owner TIMBER-337): ordinary cumulative
# Workbench > Structures / Mechanics > Timber and Acid, Load scene with
# Structures off, enable, then Step (or Play) with no editing: 1 native worker,
# 4 segments. Before the activation correction a one-cell Wood split child
# (activated asleep while touching the Wall floor) never obtained a floor
# contact, fell through it and held at interval 337 with NotResident.
# Checks run beyond 400 intervals into settlement: no fault, no material body
# embedded in intact terrain, every body inside the admitted bounds, no Wood
# duplication, natural solver sleep, settled bodies, and the owner-side
# refusal witness. Usage: -- [--timber-mode=play] [--timber-intervals=N]

const FLOOR_PENETRATION_SLACK: float = 0.75
var mode: String = "step"
var target: int = 700 # The last two pieces settle after 480 since Acid runs faster.
var embedded_samples: Array[Dictionary] = []
var interval_usec: Array[int] = []
var sleep_frontier_mismatches: int = 0
var sleep_frontier_differences: Array[Dictionary] = []
var native_sleep_frontiers: int = 0
var roster_sleep_frontiers: int = 0

func terrain_rects(owner: RefCounted) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for id: Variant in owner._material_terrain:
		var node: StaticBody2D = owner._material_terrain[id].get("node")
		if not is_instance_valid(node): continue
		for child: Node in node.get_children():
			var shape: CollisionShape2D = child as CollisionShape2D
			if shape == null or shape.disabled or not (shape.shape is RectangleShape2D): continue
			var size: Vector2 = (shape.shape as RectangleShape2D).size
			var centre: Vector2 = shape.global_position
			rects.append(Rect2(centre - size * 0.5, size))
	return rects

# A material rectangle centre that lies deeper than the slack inside an intact
# terrain rectangle means the body passed into terrain (resting contact keeps
# the centre half a cell outside).
func embedded_bodies(owner: RefCounted) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var rects: Array[Rect2] = terrain_rects(owner)
	for id: Variant in owner._material_bodies:
		var record: Dictionary = owner._material_bodies[id]
		if not record.active: continue
		var node: RigidBody2D = record.node
		var cells: PackedInt32Array = record.rectangles
		for index: int in range(0, cells.size(), 4):
			var centre: Vector2 = node.global_transform * Vector2(cells[index] + cells[index + 2] * 0.5, cells[index + 1] + cells[index + 3] * 0.5)
			for rect: Rect2 in rects:
				# A sliver thinner than twice the slack cannot hold a centre that deep.
				if minf(rect.size.x, rect.size.y) <= FLOOR_PENETRATION_SLACK * 2.0: continue
				if rect.grow(-FLOOR_PENETRATION_SLACK).has_point(centre):
					result.append({"id":int(id),"centre":[centre.x,centre.y],"terrain":[rect.position.x,rect.position.y,rect.size.x,rect.size.y]})
					break
	return result

func outside_bounds(owner: RefCounted) -> Array[int]:
	var result: Array[int] = []
	var bounds := Rect2(owner._material_bounds)
	for id: Variant in owner._material_bodies:
		var record: Dictionary = owner._material_bodies[id]
		if not record.active: continue
		var transform: Transform2D = PhysicsServer2D.body_get_state((record.node as RigidBody2D).get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
		var rectangles: PackedInt32Array = record.rectangles
		var outside: bool = false
		for index: int in range(0,rectangles.size(),4):
			for corner: Vector2 in [Vector2(rectangles[index],rectangles[index+1]),Vector2(rectangles[index]+rectangles[index+2],rectangles[index+1]),Vector2(rectangles[index],rectangles[index+1]+rectangles[index+3]),Vector2(rectangles[index]+rectangles[index+2],rectangles[index+1]+rectangles[index+3])]:
				var point: Vector2 = transform*corner
				outside = outside or point.x<bounds.position.x or point.y<bounds.position.y or point.x>bounds.end.x or point.y>bounds.end.y
		if outside: result.append(int(id))
	return result

func run() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--timber-mode="): mode = argument.get_slice("=",1)
		if argument.begins_with("--timber-intervals="): target = maxi(400, int(argument.get_slice("=",1)))
	root.size = Vector2i(1280,800)
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var policy: PackedInt32Array = bridge.default_liquid_policy()
	set_meta("cybersand_feature","shared_workbench")
	set_meta(Main.PLAYABLE_RECOVERY_META,{"workbench":Scenarios.create("authoring",policy),
		"workbench_water_options":{"workbench_worker_threads":1,"workbench_wave_flow":false}})
	if not check(change_scene_to_file("res://main.tscn") == OK,"ordinary scene opens"): finish();return
	if not await until(func() -> bool: return current_scene != null and current_scene.get("shared_workbench") != null,"Main initializes"): finish();return
	host = current_scene;bench = host.shared_workbench
	if not await until(installed,"authoring start installs"): finish();return
	host.open_workbench_mechanics();controller = host.workbench_mechanics;controller._panel.hide()
	if not check(controller.load_scene("timber-acid"),"Load scene with Structures off"): finish();return
	if not await until(installed,"Timber and Acid installs"): finish();return
	if not check(not host.workbench_mechanical_active(),"Structures remain off after Load scene"): finish();return
	host.open_workbench_mechanics();controller = host.workbench_mechanics;controller._panel.hide()
	controller.segment_count = 4
	var admitted: Dictionary = controller.enable()
	if not check(admitted.get("accepted",false) or admitted.get("pending",false),"Enable requested"): finish();return
	if not await until(func() -> bool:return controller.active() or not controller.fault.is_empty() or (not controller._enable_pending and not controller.last_action.is_empty()),"Enable completes"): finish();return
	if not check(controller.active(),"actual Structures owner active"): finish();return
	var owner: RefCounted = controller.material._owner
	var wood_start: int = actual_count(controller.material.frame(), Setup.WOOD)
	var wood_max: int = wood_start
	var peak_bodies: int = 0
	if mode == "play" and not check(bench.toggle_pause(),"ordinary Play begins"): finish();return
	var started: int = Time.get_ticks_msec()
	while controller.completed_intervals < target and controller.fault.is_empty() and controller.active():
		if not check(Time.get_ticks_msec() - started < 600000, "bounded wall time"): break
		var before: int = controller.completed_intervals
		var tick_started: int = Time.get_ticks_usec()
		if mode == "step":
			if not check(bench.step_once(),"ordinary Step accepted " + str(before)): break
			if not await until(func() -> bool:return not bench.step_pending or not controller.active() or not controller.fault.is_empty(),"interval acknowledgement " + str(before)): break
		else:
			while controller.completed_intervals == before and controller.active() and controller.fault.is_empty() and Time.get_ticks_msec()-started<600000: await process_frame
		interval_usec.append(Time.get_ticks_usec() - tick_started)
		var embedded: Array[Dictionary] = embedded_bodies(owner)
		if not embedded.is_empty() and embedded_samples.size() < 8:
			embedded_samples.append({"interval":controller.completed_intervals,"bodies":embedded})
		var active_count: int = 0
		for id: Variant in owner._material_bodies:
			if owner._material_bodies[id].active: active_count += 1
		peak_bodies = maxi(peak_bodies, active_count)
		check(outside_bounds(owner).is_empty(), "material bodies inside admitted bounds at " + str(controller.completed_intervals))
		var completed_frame: Dictionary = controller.material.frame()
		var completed_publication: Dictionary = owner.observe()
		var published_ids: PackedInt64Array = completed_publication.get("body_ids",PackedInt64Array())
		var published_states: PackedFloat64Array = completed_publication.get("states",PackedFloat64Array())
		if not check(published_states.size() == published_ids.size()*10,"complete immutable sleep publication"): break
		for shard: Dictionary in completed_frame.get("shards",[]):
			var id: int = int(shard.id)
			if not owner._material_bodies.has(id) or not owner._material_bodies[id].active: continue
			var rid: RID = (owner._material_bodies[id].node as RigidBody2D).get_rid()
			var actual_sleep: bool = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_SLEEPING)
			var slot: int = published_ids.find(id)
			# A newly activated child has no completed solver sample until its first segment.
			if slot < 0: continue
			# Population reconciliation may publish a new activation/geometry
			# frontier after native chemistry, before its first solver sample.
			var native_completed: bool = bool(completed_publication.get("native_tick_completed",false))
			if native_completed: native_sleep_frontiers += 1
			else: roster_sleep_frontiers += 1
			if actual_sleep != (published_states[slot*10+9] != 0.0) or (native_completed and actual_sleep != bool(shard.sleeping)):
				sleep_frontier_mismatches += 1
				if sleep_frontier_differences.size()<8: sleep_frontier_differences.append({"interval":controller.completed_intervals,"id":id,"actual":actual_sleep,"native":bool(shard.sleeping),"published":published_states[slot*10+9],"native_geometry":shard.geometry_revision,"applied_geometry":shard.applied_physics_revision,"published_geometry":completed_publication.get("geometry_revisions",{}).get(id,-1),"pose_serial":shard.pose_serial,"publication_step":completed_publication.get("step",-1)})
		wood_max = maxi(wood_max, actual_count(completed_frame, Setup.WOOD))
	if mode == "play" and not host.paused: bench.toggle_pause()
	check(controller.fault.is_empty(), "no Structures fault: " + controller.fault)
	check(controller.completed_intervals >= target, "%d intervals completed (%d)" % [target, controller.completed_intervals])
	check(embedded_samples.is_empty(), "no material body passes into intact terrain")
	check(wood_max <= wood_start, "Wood custody never duplicates (%d > %d)" % [wood_max, wood_start])
	var diagnostics: Dictionary = owner.material_diagnostics()
	check(native_sleep_frontiers > 0,"completed native sleep frontiers were compared")
	check(sleep_frontier_mismatches == 0, "actual, native and published sleeping states agree after every completed interval")
	var awake: Array[int] = []
	for id: Variant in owner._material_bodies:
		var record: Dictionary = owner._material_bodies[id]
		if record.active and not bool(PhysicsServer2D.body_get_state((record.node as RigidBody2D).get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING)):
			awake.append(int(id))
	check(awake.is_empty(), "every remaining material body has settled asleep: " + str(awake))
	# Whether the Acid parts a piece while it sleeps depends on where it runs, so that
	# case has its own fixture: test_material_activation_sleep_contact, sleeping split.
	check(int(diagnostics.get("awake_activations", 0)) >= 10, "the Acid parted pieces, and each was set moving awake")
	# Owner-side refusal witness: reports exactly the body whose attempted pose
	# leaves the admitted bounds and nothing for an in-bounds pose.
	var probe_id: int = -1
	for id: Variant in owner._material_bodies:
		if owner._material_bodies[id].active: probe_id = int(id); break
	if check(probe_id >= 0 and owner.has_method("_refusal_witness"), "owner refusal witness and a probe body are available"):
		var bounds: Rect2i = owner._material_bounds
		var inside: Dictionary = owner._refusal_witness({"poses":[{"id":probe_id,"x":bounds.get_center().x,"y":bounds.get_center().y,"rotation":0.0,"vx":0.0,"vy":0.0}]})
		var below: Dictionary = owner._refusal_witness({"poses":[{"id":probe_id,"x":bounds.get_center().x,"y":bounds.end.y + 0.5,"rotation":0.0,"vx":0.0,"vy":118.0}]})
		check(inside.is_empty(), "witness reports nothing for an in-bounds pose")
		check(below.get("bodies_outside_bounds", []).size() == 1 and int(below.bodies_outside_bounds[0].id) == probe_id, "witness names the body leaving the bounds")
	var sorted_usec: Array[int] = interval_usec.duplicate()
	sorted_usec.sort()
	var total: int = 0
	for value: int in interval_usec: total += value
	records.append({"case":"timber-acid-fragment-contact","mode":mode,"intervals":controller.completed_intervals,
		"segments":controller.completed_segments,"fault":controller.fault,"wood_start":wood_start,"wood_max":wood_max,
		"peak_active_bodies":peak_bodies,"embedded_samples":embedded_samples,"awake_at_end":awake,
		"awake_activations":diagnostics.get("awake_activations", -1),"sleep_requests_awakened":diagnostics.get("sleep_requests_awakened", -1),"sleep_frontier_mismatches":sleep_frontier_mismatches,"sleep_frontier_differences":sleep_frontier_differences,"native_sleep_frontiers":native_sleep_frontiers,"roster_sleep_frontiers":roster_sleep_frontiers,
		"interval_wall_usec_mean":total / maxi(1, interval_usec.size()),
		"interval_wall_usec_p95":sorted_usec[int(sorted_usec.size() * 0.95)] if not sorted_usec.is_empty() else 0,
		"scope":"Headless ordinary route wall time per acknowledged interval; includes process-frame pacing"})
	finish()
