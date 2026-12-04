extends SceneTree
## Diagnostic mirror of the retained fixture; original physical predicates unchanged.
## Full completed-segment observations are supplemental, not internal CCD substeps.
## Apparatus success is distinct from each unchanged physical predicate.
const Bench = preload("res://scripts/rapier_collision_bench.gd")
const LEASES: StringName = &"_cybersand_physics_space_leases_v1"

class SegmentedOwner extends "res://scripts/mechanical_interval_session.gd":
	func initialize_owned(space: RID, bodies: Array[RigidBody2D], sizes: PackedVector2Array,
			ids: PackedInt64Array) -> Error:
		if not _dynamic_roster:
			return initialize_cohort(space, bodies, sizes, ids)
		return super.initialize_owned(space, bodies, sizes, ids)

class SegmentedAssembly extends "res://scripts/rapier_semantic_reconstruction.gd":
	func _new_owner() -> RefCounted:
		return SegmentedOwner.new()

var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		failures.append(label)
		push_error("MECHANICAL_SEGMENT_COLLISION: " + label)
	return value

func fixture(mode: int, segments: int, workers: int) -> void:
	print("CCD_CASE_BEGIN ", mode, " ", segments, " ", workers)
	var source := Bench.new()
	var spec: Dictionary = source.authored(mode if mode < 4 else 0)
	source.free()
	if mode == 4:
		# A real 0.25-pixel gap above the fixed wall: a correction must not
		# manufacture a contact while improving the original positive case.
		spec.bodies[0].pose.origin.y = -1.25
		spec.bodies[0].rest_pose = spec.bodies[0].pose
	var candidate: RefCounted = SegmentedAssembly.new()
	var native: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	check(native.diagnostic_reset({"extent": Vector2i(128,128), "workbench": true, "workers": workers}), "native admission")
	if not check(candidate.stage(self, spec).get("ok", false) and candidate.activate().get("ok", false), "collision assembly admitted"):
		candidate.retire()
		return
	var owner: RefCounted = candidate._owner
	check(owner.bind_native_world(native).get("accepted", false), "actual native owner binding")
	var turns: Array[Dictionary] = [candidate.observe()]
	var segment_max_x: float = float(turns[0].states[0])
	var trace: Array[Dictionary] = [{"step": 0, "states": Array(turns[0].states)}]
	for turn: int in range(8):
		if not check(owner.begin_interval(segments).get("accepted", false), "interval begins"):
			break
		for part: int in range(segments):
			print("CCD_SEGMENT_BEGIN ", turn * segments + part + 1)
			if not check(owner.prepare_segment().get("accepted", false) and owner.advance_segment().get("accepted", false), "actual native/mechanical segment completes"):
				break
			var state: Dictionary = candidate.observe()
			check(state.step == turn * segments + part + 1, "exact completed segment count")
			for value: float in state.states:
				check(is_finite(value), "completed collision value is finite")
			segment_max_x = maxf(segment_max_x, float(state.states[0]))
			trace.append({"step": state.step, "states": Array(state.states)})
			print("CCD_SEGMENT_END ", state.step)
		check(owner.complete_interval().get("accepted", false), "native interval completes")
		check(native.get_tick_index() == turn + 1, "one native semantic tick per complete interval")
		check(absf(owner.interval_status().consumed_delta - 1.0 / 60.0) < 1e-12, "segments consume one intended turn")
		turns.append(candidate.observe())
	if turns.size() == 9:
		var first: PackedFloat64Array = turns[1].states
		var a := Vector2(first[3], first[4])
		var b := Vector2(first[13], first[14])
		var velocity_response: bool = a.distance_to(spec.bodies[0].velocity) > 0.01 or b.distance_to(spec.bodies[1].velocity) > 0.01 or absf(first[5]) > 0.01 or absf(first[15]) > 0.01
		var free_a: Vector2 = spec.bodies[0].pose.origin + spec.bodies[0].velocity / 60.0
		var free_b: Vector2 = spec.bodies[1].pose.origin + spec.bodies[1].velocity / 60.0
		var displacement_response: bool = Vector2(first[0], first[1]).distance_to(free_a) > 0.01 or Vector2(first[10], first[11]).distance_to(free_b) > 0.01
		var changed: bool = velocity_response or displacement_response
		var row: Dictionary = {"mode": mode, "segments": segments, "native_workers": workers,
			"actual_native_ticks": native.get_tick_index(), "mechanical_steps": owner.manual_step_count(),
			"velocity_response_first_turn": velocity_response, "displacement_response_first_turn": displacement_response,
			"first_turn": first, "final_turn": turns[-1].states,
			"expected_contact": mode < 3, "physical_predicate_met": changed if mode < 3 else not changed}
		if mode < 2:
			var half_width: float = 1.0 if mode == 0 else 5.0
			var turn_max_x: float = -INF
			for state: Dictionary in turns:
				turn_max_x = maxf(turn_max_x, float(state.states[0]))
			row["penetration_px"] = maxf(0.0, turn_max_x + half_width - 127.5)
			row["segment_peak_penetration_px"] = maxf(0.0, segment_max_x + half_width - 127.5)
			row["allowed_penetration_px"] = 0.25
			row.physical_predicate_met = changed and row.penetration_px <= 0.25
		if mode >= 3:
			# Negative controls remain mandatory even when positive specimens
			# expose an unsupported or insufficiently corrected CCD boundary.
			check(row.physical_predicate_met, "true near miss remains free motion")
		if mode == 1 and segments == 1:
			check(row.physical_predicate_met, "retained box fixed-wall positive control")
		row["completed_segment_trace"] = trace
		rows.append(row)
	var retired: Dictionary = candidate.retire()
	for _frame: int in range(8):
		if retired.get("complete", false):
			break
		await process_frame
		retired = candidate.retire()
	check(retired.get("complete", false), "ordinary assembly retirement")
	print("CCD_CASE_END ", mode, " ", segments, " ", workers)

func run() -> void:
	for workers: int in [1, 6]:
		for segments: int in [1, 2, 4, 8, 16]:
			for mode: int in range(5):
				await fixture(mode, segments, workers)
	check(rows.size() == 50, "complete five-fixture two-worker five-segment matrix")
	check((get_meta(LEASES, {}) as Dictionary).is_empty(), "all mechanical leases retire")
	print("CCD_FORENSICS_SEGMENT_TRACE ", JSON.stringify({"ok": failures.is_empty(), "checks": checks,
		"failures": failures, "rows": rows, "selected_backend_changed": false,
		"scope": "Actual native intervals; four unchanged retained collision fixtures plus fixed-wall gap control. Physical predicates are classified individually; segment count is a consumer contract, not a general CCD repair."}))
	quit(0 if failures.is_empty() else 1)
