extends SceneTree

const Candidate = preload("res://scripts/rapier_semantic_reconstruction.gd")
const Fault = preload("res://tests/fixtures/rapier_semantic_fault_candidate.gd")
var failures: Array[String] = []
var assertions: int = 0
var candidates: Array[RefCounted] = []
var continuations: Array[Dictionary] = []

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, detail: String) -> void:
	assertions += 1
	if not ok:
		failures.append(detail)
		push_error(detail)

func body(id: int, position: Vector2, fixed: bool = false) -> Dictionary:
	return {"id": id, "rest_pose": Transform2D(0.0, position), "pose": Transform2D(0.0, position),
		"velocity": Vector2.ZERO, "omega": 0.0, "sleeping": false, "can_sleep": true, "static": fixed,
		"mass": 2.0, "inertia": 20.0, "com": Vector2(0.25, -0.5), "gravity": 0.0,
		"linear_damp": 0.0, "angular_damp": 0.0, "friction": 0.2, "bounce": 0.0,
		"layer": 1, "mask": 0, "ccd": 2,
		"shapes": [{"kind": "rectangle", "data": Vector2(4, 6), "pose": Transform2D.IDENTITY, "disabled": false}]}

func specimen(kind: String) -> Dictionary:
	var bodies: Array = []
	var joints: Array = []
	if kind in ["free", "sleep", "compound"]:
		var one: Dictionary = body(101, Vector2(20, 20))
		one.sleeping = kind == "sleep"
		if kind != "sleep":
			one.velocity = Vector2(3, -2)
			one.omega = 0.25
		if kind == "compound":
			one.shapes.append({"kind": "circle", "data": 1.5, "pose": Transform2D(0.0, Vector2(5, 0)), "disabled": false})
		bodies.append(one)
	else:
		bodies.append(body(101, Vector2(20, 20), true))
		bodies.append(body(102, Vector2(20, 30)))
		if kind in ["pin", "pin_motor"]:
			bodies[1].gravity = 0.1 if kind == "pin" else 0.0
			joints.append({"id": 501, "kind": "pin", "a": 101, "b": 102,
				"anchor_a": Vector2(0, 5), "anchor_b": Vector2(0, -5), "collisions_disabled": true,
				"parameters": {"softness": 0.0, "lower": -0.75, "upper": 0.75,
					"motor_velocity": 0.5 if kind == "pin_motor" else 0.0,
					"limit_enabled": kind == "pin", "motor_enabled": kind == "pin_motor"}})
		else:
			bodies[1].pose.origin.y += 3.0
			joints.append({"id": 502, "kind": "spring", "a": 101, "b": 102,
				"anchor_a": Vector2.ZERO, "anchor_b": Vector2.ZERO, "collisions_disabled": true,
				"parameters": {"rest_length": 10.0, "stiffness": 20.0, "damping": 2.0}})
	return {"schema": 1, "source_generation": 0, "source_step": 0, "fixed_delta": 1.0 / 60.0, "bodies": bodies, "joints": joints}

func make(state: Dictionary) -> RefCounted:
	var candidate: RefCounted = Candidate.new()
	candidates.append(candidate)
	var staged: Dictionary = candidate.stage(self, state)
	check(staged.get("ok", false), "stage " + str(staged))
	return candidate

func direct(candidate: RefCounted, id: int) -> Dictionary:
	var rid: RID = candidate._bodies[id].get_rid()
	return {"pose": PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM),
		"velocity": PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
		"omega": PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY),
		"sleeping": PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING)}

func frontier(candidate: RefCounted) -> Dictionary:
	return {"generation": candidate.generation(), "physics_step": candidate.observe().step, "native_tick": 0,
		"native_pending": false, "response_pending": false, "material_pending": false, "replacing": false}

func mechanism_metrics(candidate: RefCounted, kind: String) -> Dictionary:
	if kind not in ["pin", "pin_motor", "spring"]:
		return {}
	var a: Dictionary = direct(candidate, 101)
	var b: Dictionary = direct(candidate, 102)
	var point_a: Vector2 = a.pose * (Vector2(0, 5) if kind != "spring" else Vector2.ZERO)
	var point_b: Vector2 = b.pose * (Vector2(0, -5) if kind != "spring" else Vector2.ZERO)
	var error: float = point_a.distance_to(point_b)
	var energy: float = b.velocity.length_squared() + 10.0 * b.omega * b.omega
	if kind == "spring":
		energy += 10.0 * (error - 10.0) * (error - 10.0)
	return {"anchor_distance": error, "kinetic_plus_spring_energy": energy, "omega": b.omega}

func mechanics() -> void:
	for kind: String in ["free", "sleep", "compound", "pin", "pin_motor", "spring"]:
		var first: RefCounted = make(specimen(kind))
		check(not first.advance().accepted and first.observe().step == 0, kind + " private preparation cannot integrate")
		check(first.activate().ok, kind + " activates explicitly")
		for _step: int in range(30):
			check(first.advance().accepted, kind + " source step")
		var before: Dictionary = first.observe()
		var captured: Dictionary = first.capture(frontier(first))
		check(captured.get("ok", false), kind + " capture accepts completed frontier")
		if not captured.get("ok", false):
			continue
		check(first.observe() == before, kind + " capture does not advance or republish")
		var second: RefCounted = make(captured.state)
		check(second.observe().step == 0 and second.generation() != first.generation(), kind + " prepared replacement has fresh generation and no hidden step")
		for row: Dictionary in captured.state.bodies:
			var a: Dictionary = direct(first, row.id)
			var b: Dictionary = direct(second, row.id)
			check(a.pose.is_equal_approx(b.pose) and a.velocity.is_equal_approx(b.velocity)
				and is_equal_approx(a.omega, b.omega) and (row.static or a.sleeping == b.sleeping), kind + " reconstruction preserves actual public body state")
		check(second.activate(first, frontier(first)).ok and first.resources().retired, kind + " activation retires previous only after preparation")
		var initial_mechanics: Dictionary = mechanism_metrics(second, kind)
		var released: RefCounted
		if kind in ["pin", "spring"]:
			var control: Dictionary = captured.state.duplicate(true)
			control.joints = []
			released = make(control)
			check(released.activate().ok, kind + " omitted-joint negative control activates")
		var max_position: float = 0.0
		for _step: int in range(120):
			check(second.advance().accepted, kind + " continued step")
			if released != null:
				check(released.advance().accepted, kind + " omitted-joint control step")
			for id: int in second._bodies:
				var state: Dictionary = direct(second, id)
				check(state.pose.is_finite() and state.velocity.is_finite() and is_finite(state.omega), kind + " finite continuation")
				max_position = maxf(max_position, state.pose.origin.length())
		var final_mechanics: Dictionary = mechanism_metrics(second, kind)
		var released_mechanics: Dictionary = mechanism_metrics(released, kind) if released != null else {}
		if kind == "pin":
			check(final_mechanics.anchor_distance < released_mechanics.anchor_distance * 0.1,
				"reconstructed pin transfers load; omitted topology control fails the same anchor witness")
		elif kind == "pin_motor":
			check(absf(final_mechanics.omega) > 0.1, "reconstructed enabled motor delivers actual angular motion")
		elif kind == "spring":
			check(final_mechanics.kinetic_plus_spring_energy < initial_mechanics.kinetic_plus_spring_energy
				and final_mechanics.kinetic_plus_spring_energy < released_mechanics.kinetic_plus_spring_energy,
				"reconstructed damped spring dissipates energy relative to its omitted-topology control")
		continuations.append({"kind": kind, "actual_steps": 150, "max_position_norm": max_position,
			"bodies": second.resources().body_nodes, "joints": second.resources().joint_rids,
			"initial_mechanics": initial_mechanics, "final_mechanics": final_mechanics,
			"omitted_joint_control": released_mechanics})
		if released != null:
			released.retire()
		var retired: Dictionary = second.retire()
		check(not retired.complete and retired.after.body_nodes == retired.before.body_nodes
			and retired.after.joint_rids == 0 and retired.after.viewport == 1
			and not retired.after.owner_initialized and not retired.after.active,
			kind + " closes physical authority and accounts for deferred node retirement")

func refusals_and_replacement() -> void:
	var live: RefCounted = make(specimen("free"))
	check(live.activate().ok, "refusal control activates")
	var saved: Dictionary = live.capture(frontier(live)).state
	var unchanged: Dictionary = live.observe()
	var malformed: Array[Dictionary] = []
	var missing: Dictionary = saved.duplicate(true)
	missing.erase("bodies")
	malformed.append(missing)
	var duplicate: Dictionary = saved.duplicate(true)
	duplicate.bodies.append(duplicate.bodies[0].duplicate(true))
	malformed.append(duplicate)
	var geometry: Dictionary = saved.duplicate(true)
	geometry.bodies[0].shapes[0].data.x = -1.0
	malformed.append(geometry)
	var scale: Dictionary = saved.duplicate(true)
	scale.bodies[0].pose.x *= 2.0
	malformed.append(scale)
	var unsupported: Dictionary = specimen("pin")
	unsupported.joints[0].kind = "arbitrary_joint"
	malformed.append(unsupported)
	var stale_reference: Dictionary = specimen("pin")
	stale_reference.joints[0].b = 999
	malformed.append(stale_reference)
	for value: Dictionary in malformed:
		var candidate: RefCounted = Candidate.new()
		candidates.append(candidate)
		check(not candidate.stage(self, value).ok and candidate.resources().body_nodes == 0
			and candidate.resources().viewport == 0, "malformed snapshot refuses before allocation")
		check(live.observe() == unchanged and live.resources().active, "malformed replacement preserves live World")
	for mode: String in ["body", "joint"]:
		var candidate: RefCounted = Fault.new()
		candidates.append(candidate)
		candidate.fail_body_at = 1 if mode == "body" else -1
		candidate.fail_joint_at = 0 if mode == "joint" else -1
		var result: Dictionary = candidate.stage(self, specimen("spring"))
		check(not result.ok and result.reason == mode + "_allocation", mode + " allocation failure is explicit")
		var pending: Dictionary = candidate.resources()
		check(pending.body_nodes == pending.pending_body_nodes and pending.joint_rids == 0
			and pending.viewport == pending.pending_viewports and not pending.owner_initialized and not pending.active,
			mode + " allocation failure retains exact pending cleanup accounting")
		check(live.observe() == unchanged and live.resources().active, mode + " allocation failure preserves live World")
	for flag: String in ["native_pending", "response_pending", "material_pending", "replacing"]:
		var boundary: Dictionary = frontier(live)
		boundary[flag] = true
		check(not live.capture(boundary).ok and live.observe() == unchanged, flag + " capture refusal is observational")
	var prepared: RefCounted = make(saved)
	var live_rid: RID = live._bodies[101].get_rid()
	var moved: Transform2D = saved.bodies[0].pose
	moved.origin.x += 1.0
	PhysicsServer2D.body_set_state(live_rid, PhysicsServer2D.BODY_STATE_TRANSFORM, moved)
	check(prepared.activate(live, frontier(live)).reason == "stale_replacement" and live.resources().active,
		"same-step physical edit refuses stale replacement")
	PhysicsServer2D.body_set_state(live_rid, PhysicsServer2D.BODY_STATE_TRANSFORM, saved.bodies[0].pose)
	var private_rid: RID = prepared._bodies[101].get_rid()
	PhysicsServer2D.body_set_state(private_rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2(99, 0))
	check(prepared.activate(live, frontier(live)).reason == "prepared_motion_drift" and live.resources().active,
		"private candidate motion drift refuses before existing World retirement")
	PhysicsServer2D.body_set_state(private_rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, saved.bodies[0].velocity)
	check(live.submit_commands({"generation": live.generation(), "sequence": 1, "target_step": 1,
		"commands": [{"kind": "velocity", "body_id": 101, "linear": Vector2(1, 0), "angular": 0.0}]}).accepted, "replacement-race command retained")
	check(not prepared.activate(live, frontier(live)).ok and live.resources().active and not prepared.resources().active, "pending command prevents replacement without destroying live World")
	check(live.advance().accepted, "retained command completes after failed replacement")
	check(prepared.activate(live, frontier(live)).reason == "stale_replacement" and live.resources().active, "changed completed step refuses stale prepared replacement")
	prepared.retire()
	var updated: Dictionary = live.capture(frontier(live)).state
	var replacement: RefCounted = make(updated)
	check(replacement.activate(live, frontier(live)).ok and live.resources().retired, "freshly prepared replacement activates transactionally")
	var changed: Dictionary = replacement.capture().state
	changed.bodies[0].pose.origin = Vector2(9999, 9999)
	check((replacement.capture().state.bodies[0].pose as Transform2D).origin != Vector2(9999, 9999), "returned semantic values are detached")
	PhysicsServer2D.body_set_param(replacement._bodies[101].get_rid(), PhysicsServer2D.BODY_PARAM_MASS, 7.0)
	check(not replacement.capture().ok, "unregistered configuration drift refuses capture")
	replacement.retire()

func first_input() -> void:
	var initial: Dictionary = specimen("free")
	initial.bodies[0].velocity = Vector2.ZERO
	initial.bodies[0].omega = 0.0
	var candidate: RefCounted = make(initial)
	check(candidate.activate().ok, "cold reconstruction activates without integrating")
	check(candidate.submit_commands({"generation": candidate.generation(), "sequence": 1, "target_step": 1,
		"commands": [{"kind": "impulse", "body_id": 101, "impulse": Vector2(12, -8), "torque": 40.0}]}).accepted, "cold reconstructed impulse admitted")
	check(candidate.advance().accepted, "cold reconstructed impulse step")
	var actual: Dictionary = direct(candidate, 101)
	check(actual.velocity.is_equal_approx(Vector2(6, -4)) and is_equal_approx(actual.omega, 2.0),
		"first reconstructed impulse has actual authored mass/inertia response without warmup")
	candidate.retire()

func _run() -> void:
	mechanics()
	refusals_and_replacement()
	first_input()
	for candidate: RefCounted in candidates:
		candidate.retire()
	await process_frame
	await process_frame
	for candidate: RefCounted in candidates:
		var retired: Dictionary = candidate.retire()
		check(retired.complete and retired.after.body_nodes == 0 and retired.after.joint_rids == 0
			and retired.after.viewport == 0, "safe deletion boundary closes exact final resource counts")
	print("RAPIER_SEMANTIC_RECONSTRUCTION_TEST ", JSON.stringify({"ok": failures.is_empty(),
		"assertions": assertions, "failures": failures, "continuations": continuations,
		"engine": Engine.get_version_info(), "platform": OS.get_name(),
		"source_sha256": FileAccess.get_sha256("res://scripts/rapier_semantic_reconstruction.gd"),
		"test_sha256": FileAccess.get_sha256("res://tests/test_rapier_semantic_reconstruction.gd"),
		"rapier_sha256": FileAccess.get_sha256("res://addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so")}))
	quit(0 if failures.is_empty() else 1)
