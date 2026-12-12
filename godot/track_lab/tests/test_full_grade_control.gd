extends SceneTree
## Separate matched control specimen; existing campaign results stay unchanged.
const Fixture = preload("res://track_lab/fixture.gd")
const GRADE: float = 0.1
const PLANE_SIZE := Vector2(3600, 24)
const PLANE_CENTER := Vector2(100, 192)
const SPAWN := Vector2(100, 140)
const FACE_TOLERANCE: float = 0.5
const PHASES: Array[Dictionary] = [
	{"name":"settle_braked", "ticks":360, "left":0.0, "right":0.0, "brake":1.0},
	{"name":"hold", "ticks":300, "left":0.0, "right":0.0, "brake":1.0},
	{"name":"controlled_descent", "ticks":180, "left":-0.05, "right":-0.05, "brake":0.0},
	{"name":"stop", "ticks":180, "left":0.0, "right":0.0, "brake":1.0},
	{"name":"neutral_release", "ticks":120, "left":0.0, "right":0.0, "brake":0.0},
	{"name":"final_stop", "ticks":120, "left":0.0, "right":0.0, "brake":1.0}
]
var checks: int = 0
var failures: Array[String] = []
var observations: Array[Dictionary] = []
var downhill: Vector2 = Vector2(-1, GRADE).normalized()
var plane_normal: Vector2 = Vector2(-GRADE, -1).normalized()

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
		push_error(label)

func _run() -> void:
	var selected: bool = ClassDB.class_exists("RapierPhysicsServer2D") and str(ProjectSettings.get_setting("physics/2d/physics_engine", "")) == "Rapier2D"
	check(selected, "selected real Rapier backend required")
	if selected:
		for architecture: String in Fixture.ARCHITECTURES:
			await _specimen(architecture)
	var sources: Dictionary = {}
	var paths: Array[String] = ["track_lab/tests/test_full_grade_control.gd","track_lab/fixture.gd","scripts/rapier_physics_bridge.gd","track_lab/terrain.gd"]
	for architecture: String in Fixture.ARCHITECTURES:
		paths.append(str(Fixture.MODEL_PATHS[architecture]).trim_prefix("res://"))
	for path: String in paths: sources[path] = FileAccess.get_sha256("res://"+path)
	var report: Dictionary = {
		"schema_version":1, "specimen":"matched_full_grade_control", "checks":checks, "failures":failures,
		"godot":Engine.get_version_info(), "backend":ProjectSettings.get_setting("physics/2d/physics_engine", ""),
		"source_files_sha256":sources, "source_sha":OS.get_environment("TRACK_LAB_SOURCE_SHA"), "workflow_source_sha":OS.get_environment("GITHUB_SHA"),
		"grade":GRADE, "plane_size_cells":_vector(PLANE_SIZE), "plane_center":_vector(PLANE_CENTER),
		"spawn":_vector(SPAWN), "terrain_mu":0.9, "face_tolerance_cells":FACE_TOLERANCE,
		"normal_alignment_minimum":0.995, "phases":PHASES, "ticks_per_architecture":1260,
		"brake_semantics":"binary 0/1 only; brake applied from first settling step",
		"speed_semantics":"completed chassis-pose differences projected downhill; raw solver endpoint velocity separate",
		"contact_semantics":"footprints are pre-step/previous solver-contact observations; direct solver contacts and chassis pose are post-step",
		"support_semantics":"supported_ticks counts any positive footprint load or external solver impulse; missing load in a sleeping frame does not prove loss of geometric support",
		"behavior_criteria":{"hold_max_displacement_cells":0.5,"stop_tail_mean_abs_speed_cells_s":0.05,"controlled_descent_target_cells_s":2.3,"controlled_descent_relative_band":0.25,"neutral_release_min_displacement_cells":0.5},
		"behavior_gates_ci":false, "qualification_gates":"finite state, no fixture faults, complete bounded execution, actual teardown; no architecture-specific behavior whitelist",
		"observations":observations, "physical_owner_qualification":false, "cross_platform_lockstep_claim":false
	}
	var destination: String = OS.get_environment("TRACK_LAB_FULL_GRADE_REPORT")
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output="): destination = argument.substr(9)
	if not destination.is_empty():
		var output: FileAccess = FileAccess.open(destination, FileAccess.WRITE)
		if output == null:
			check(false, "requested full-grade report can be written")
			report.checks = checks
		else:
			output.store_string(JSON.stringify(report, "\t")+"\n")
			output.close()
	print("TRACK_LAB_FULL_GRADE "+JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)

func _specimen(architecture: String) -> void:
	var fixture := Fixture.new()
	root.add_child(fixture)
	var admitted: Error = fixture.configure(architecture,"flat","rock",{"spawn":SPAWN})
	check(admitted == OK, architecture+": common neutral fixture admitted")
	if admitted != OK:
		fixture.shutdown()
		fixture.free()
		return
	# Replace all terrain before the first step. Keep the accepted owner,
	# common chassis, model configuration and complete assembly unchanged.
	for old: StaticBody2D in fixture.terrain_bodies: old.free()
	fixture.terrain_bodies.clear()
	var plane := StaticBody2D.new()
	plane.position = PLANE_CENTER
	plane.rotation = -atan(GRADE)
	plane.collision_layer = 1
	plane.collision_mask = 6
	var material := PhysicsMaterial.new()
	material.friction = 0.9
	material.bounce = 0.0
	plane.physics_material_override = material
	var shape := RectangleShape2D.new()
	shape.size = PLANE_SIZE
	var collider := CollisionShape2D.new()
	collider.shape = shape
	plane.add_child(collider)
	fixture.add_child(plane)
	fixture.terrain_bodies.append(plane)
	await process_frame
	check(fixture.tick_count == 0 and fixture.terrain_bodies.size() == 1, architecture+": no unbraked settling or flat terrain admitted")
	check(absf(float(fixture.initial_assembly.mass)-6.0) < 0.0001, architecture+": matched total mass")
	var assembly_rids: Array[RID] = []
	var body_ids: Array[int] = [plane.get_instance_id()]
	var joint_ids: Array[int] = []
	for body: RigidBody2D in fixture.assembly:
		assembly_rids.append(body.get_rid())
		body_ids.append(body.get_instance_id())
	for joint: Joint2D in fixture.model.joints(): joint_ids.append(joint.get_instance_id())
	var result: Dictionary = {"architecture":architecture,"initial_assembly":fixture.initial_assembly.duplicate(true),"phases":[],"pose_checkpoints":[],"body_nodes_created":body_ids.size(),"joint_nodes_created":joint_ids.size()}
	for phase: Dictionary in PHASES:
		var summary: Dictionary = _phase(fixture,plane,assembly_rids,phase,result.pose_checkpoints)
		result.phases.append(summary)
		check(bool(summary.finite) and summary.fixture_faults.is_empty(), architecture+": "+str(phase.name)+" remains finite without fixture faults")
		if not bool(summary.finite) or not summary.fixture_faults.is_empty(): break
	result.completed_ticks = fixture.tick_count
	check(fixture.tick_count == 1260 and result.phases.size() == 6, architecture+": all exact control phases complete")
	if result.phases.size() == PHASES.size():
		var held: Dictionary = result.phases[1]
		var descent: Dictionary = result.phases[2]
		var stopped: Dictionary = result.phases[3]
		var released: Dictionary = result.phases[4]
		var final_stopped: Dictionary = result.phases[5]
		result.behavior = {
			"held_within_half_cell":float(held.max_displacement_cells) <= 0.5,
			"hold_tail_speed_below_0_05":float(held.tail_mean_abs_speed_cells_s) <= 0.05,
			"downhill_command_moves_downhill":float(descent.downhill_displacement_cells) > 0.0,
			"downhill_tail_speed_within_25_percent_of_2_3":absf(float(descent.tail_mean_downhill_speed_cells_s)-2.3) <= 2.3*0.25,
			"command_stop_tail_mean_abs_speed_below_0_05":float(stopped.tail_mean_abs_speed_cells_s) <= 0.05,
			"command_stop_endpoint_speed_below_0_05":float(stopped.final_pose_speed_cells_s) <= 0.05,
			"neutral_allows_gravity_descent":float(released.downhill_displacement_cells) > 0.5,
			"final_stop_tail_mean_abs_speed_below_0_05":float(final_stopped.tail_mean_abs_speed_cells_s) <= 0.05,
			"final_stop_endpoint_speed_below_0_05":float(final_stopped.final_pose_speed_cells_s) <= 0.05
		}
	var model: RefCounted = fixture.model
	fixture.shutdown()
	check(not fixture.initialized and fixture.assembly.is_empty() and model.bodies().is_empty() and model.joints().is_empty(), architecture+": owner and model shutdown release assembly state")
	fixture.free()
	await process_frame
	var surviving_bodies: int = 0
	var surviving_joints: int = 0
	for instance_id: int in body_ids: surviving_bodies += int(is_instance_id_valid(instance_id))
	for instance_id: int in joint_ids: surviving_joints += int(is_instance_id_valid(instance_id))
	result.body_nodes_surviving = surviving_bodies
	result.joint_nodes_surviving = surviving_joints
	check(surviving_bodies == 0 and surviving_joints == 0, architecture+": actual bodies, terrain and joints are destroyed")
	observations.append(result)

func _phase(fixture: Node2D, plane: StaticBody2D, assembly_rids: Array[RID], phase: Dictionary, samples: Array) -> Dictionary:
	var start: Vector2 = _pose(fixture.chassis).origin
	var previous: Vector2 = start
	var command: Dictionary = {"left":phase.left,"right":phase.right,"brake":phase.brake}
	var result: Dictionary = {
		"name":phase.name,"command":command,"start_tick":fixture.tick_count,"requested_ticks":phase.ticks,
		"start_position":_vector(start),"finite":true,"fixture_faults":[],"completed_ticks":0,
		"max_displacement_cells":0.0,"max_abs_pose_speed_cells_s":0.0,"max_abs_pitch_radians":0.0,
		"final_pose_speed_cells_s":0.0,"final_pose_downhill_speed_cells_s":0.0,
		"tail_mean_downhill_speed_cells_s":0.0,"tail_mean_abs_speed_cells_s":0.0,
		"positive_load_footprint_observations":0,"positive_impulse_solver_observations":0,
		"positive_footprint_ticks":0,"positive_solver_ticks":0,"supported_ticks":0,"full_grade_supported_ticks":0,
		"footprint_occupancy_violations":0,"solver_occupancy_violations":0,"chassis_outside_plane_ticks":0,
		"max_face_distance_cells":0.0,"minimum_edge_clearance_cells":PLANE_SIZE.x*0.5,
		"minimum_chassis_edge_clearance_cells":PLANE_SIZE.x*0.5,"minimum_normal_alignment":1.0,
		"occupancy_violation_examples":[],"requested_traction_peak":0.0,"applied_traction_peak":0.0,
		"requested_traction_observations":0,"applied_traction_observations":0
	}
	var tail_count: int = 0
	for tick: int in range(int(phase.ticks)):
		var state: Dictionary = fixture.advance(command)
		var pose: Transform2D = _pose(fixture.chassis)
		var current: Vector2 = pose.origin
		var delta: Vector2 = current-previous
		var speed: float = delta.length()/Fixture.DT
		var downhill_speed: float = delta.dot(downhill)/Fixture.DT
		result.final_pose_speed_cells_s = speed
		result.final_pose_downhill_speed_cells_s = downhill_speed
		result.completed_ticks += 1
		var fault: String = str(state.get("fault",""))
		if not fault.is_empty() and fault not in result.fixture_faults: result.fixture_faults.append(fault)
		result.finite = bool(result.finite) and current.is_finite() and is_finite(speed) and is_finite(downhill_speed) and Vector2(state.get("velocity",Vector2.ZERO)).is_finite() and is_finite(float(state.get("angular_velocity",0.0)))
		result.max_displacement_cells = maxf(float(result.max_displacement_cells),current.distance_to(start))
		result.max_abs_pose_speed_cells_s = maxf(float(result.max_abs_pose_speed_cells_s),speed)
		result.max_abs_pitch_radians = maxf(float(result.max_abs_pitch_radians),absf(float(state.get("pitch",0.0))))
		if tick >= int(phase.ticks)-60:
			tail_count += 1
			result.tail_mean_downhill_speed_cells_s += downhill_speed
			result.tail_mean_abs_speed_cells_s += speed
		var local_center: Vector2 = plane.global_transform.affine_inverse()*current
		var half: Vector2 = Vector2(fixture.cfg.chassis_size)*0.5
		var extent: float = absf(downhill.dot(pose.x))*half.x+absf(downhill.dot(pose.y))*half.y
		var chassis_clearance: float = PLANE_SIZE.x*0.5-absf(local_center.x)-extent
		result.minimum_chassis_edge_clearance_cells = minf(float(result.minimum_chassis_edge_clearance_cells),chassis_clearance)
		result.chassis_outside_plane_ticks += int(chassis_clearance < 0.0)
		var before_bad: int = int(result.footprint_occupancy_violations)+int(result.solver_occupancy_violations)
		var loaded: int = 0
		var requested: float = 0.0
		var applied: float = 0.0
		for row: Dictionary in fixture.footprint:
			if float(row.normal_load) <= 0.0: continue
			loaded += 1
			_observe_contact(result,plane,Vector2(row.position),Vector2(row.normal),"footprint",fixture.tick_count,float(Vector2(row.footprint).x)*0.5)
			if bool(row.get("traction_requested_available",true)):
				requested += absf(float(row.traction_requested))
				result.requested_traction_observations += 1
			if row.get("traction_applied") != null and bool(row.get("traction_applied_available",true)):
				applied += absf(float(row.traction_applied))
				result.applied_traction_observations += 1
		result.finite = bool(result.finite) and is_finite(requested) and is_finite(applied)
		result.requested_traction_peak = maxf(float(result.requested_traction_peak),requested)
		result.applied_traction_peak = maxf(float(result.applied_traction_peak),applied)
		result.positive_load_footprint_observations += loaded
		result.positive_footprint_ticks += int(loaded > 0)
		var external: int = 0
		for body: RigidBody2D in fixture.assembly:
			var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(body.get_rid())
			result.finite = bool(result.finite) and direct.transform.is_finite() and direct.linear_velocity.is_finite() and is_finite(direct.angular_velocity)
			for contact: int in range(direct.get_contact_count()):
				var other: RID = direct.get_contact_collider(contact)
				if other in assembly_rids or direct.get_contact_impulse(contact).length() <= 0.0: continue
				external += 1
				if other != plane.get_rid(): result.solver_occupancy_violations += 1
				_observe_contact(result,plane,direct.get_contact_collider_position(contact),direct.get_contact_local_normal(contact).normalized(),"solver",fixture.tick_count)
		result.positive_impulse_solver_observations += external
		result.positive_solver_ticks += int(external > 0)
		result.supported_ticks += int(loaded > 0 or external > 0)
		var no_bad: bool = before_bad == int(result.footprint_occupancy_violations)+int(result.solver_occupancy_violations)
		result.full_grade_supported_ticks += int((loaded > 0 or external > 0) and no_bad and chassis_clearance >= 0.0)
		if tick % 30 == 0 or tick == int(phase.ticks)-1:
			samples.append({"tick":fixture.tick_count,"phase":phase.name,"position":_vector(current),"pose_downhill_speed":downhill_speed,"loaded_footprints":loaded,"external_impulse_contacts":external,"sleeping_bodies":state.get("sleeping_bodies",0)})
		previous = current
		if not bool(result.finite) or not result.fixture_faults.is_empty(): break
	result.end_tick = fixture.tick_count
	result.end_position = _vector(previous)
	result.displacement_cells = _vector(previous-start)
	result.downhill_displacement_cells = (previous-start).dot(downhill)
	result.mean_downhill_speed_cells_s = float(result.downhill_displacement_cells)/maxf(Fixture.DT,float(result.completed_ticks)*Fixture.DT)
	result.tail_mean_downhill_speed_cells_s /= maxi(1,tail_count)
	result.tail_mean_abs_speed_cells_s /= maxi(1,tail_count)
	result.tail_window_ticks = tail_count
	result.raw_endpoint_velocity = _vector(Vector2(fixture.latest.get("velocity",Vector2.ZERO)))
	result.all_reported_loaded_contacts_on_plane = int(result.footprint_occupancy_violations) == 0 and int(result.solver_occupancy_violations) == 0
	if int(result.requested_traction_observations) == 0: result.requested_traction_peak = null
	if int(result.applied_traction_observations) == 0: result.applied_traction_peak = null
	return result

func _observe_contact(result: Dictionary, plane: StaticBody2D, point: Vector2, normal: Vector2, kind: String, tick: int, half_footprint: float = 0.0) -> void:
	var local: Vector2 = plane.global_transform.affine_inverse()*point
	var distance: float = absf(local.y+PLANE_SIZE.y*0.5)
	var clearance: float = PLANE_SIZE.x*0.5-absf(local.x)-half_footprint
	var alignment: float = normal.dot(plane_normal)
	result.finite = bool(result.finite) and point.is_finite() and normal.is_finite() and is_finite(half_footprint)
	result.max_face_distance_cells = maxf(float(result.max_face_distance_cells),distance)
	result.minimum_edge_clearance_cells = minf(float(result.minimum_edge_clearance_cells),clearance)
	result.minimum_normal_alignment = minf(float(result.minimum_normal_alignment),alignment)
	if distance > FACE_TOLERANCE or clearance < -FACE_TOLERANCE or alignment < 0.995:
		var key: String = kind+"_occupancy_violations"
		result[key] += 1
		if result.occupancy_violation_examples.size() < 6:
			result.occupancy_violation_examples.append({"tick":tick,"kind":kind,"position":_vector(point),"face_distance":distance,"edge_clearance":clearance,"normal_alignment":alignment})

func _pose(body: RigidBody2D) -> Transform2D:
	return PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)

func _vector(value: Vector2) -> Array[float]:
	return [value.x,value.y]
