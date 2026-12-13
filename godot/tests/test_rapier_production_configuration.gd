extends SceneTree

# Independent capture tamper controls. A refused snapshot must preserve the
# existing live World; a successful one must not silently use stale authored
# contact material instead of the current public physical parameter.
const Candidate = preload("res://scripts/rapier_semantic_reconstruction.gd")
const Owner = preload("res://scripts/rapier_owned_session.gd")
var checks: int = 0
var failures: Array[String] = []
var receipts: Array[Dictionary] = []


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)


func fixture(fixed: bool) -> Dictionary:
	return {"schema":1, "source_generation":0, "source_step":0, "fixed_delta":1.0 / 60.0,
		"bodies":[{"id":11, "rest_pose":Transform2D.IDENTITY, "pose":Transform2D.IDENTITY,
			"velocity":Vector2.ZERO, "omega":0.0, "sleeping":false, "can_sleep":true, "static":fixed,
			"mass":2.0, "inertia":20.0, "com":Vector2.ZERO, "gravity":0.0, "linear_damp":0.0,
			"angular_damp":0.0, "friction":0.2, "bounce":0.1, "layer":0, "mask":0, "ccd":0,
			"shapes":[{"kind":"rectangle", "data":Vector2(4, 4), "pose":Transform2D.IDENTITY, "disabled":false}]}],
		"joints":[]}


func boundary(candidate) -> Dictionary:
	return {"generation":candidate.generation(), "physics_step":candidate.observe().step, "native_tick":0,
		"native_pending":false, "response_pending":false, "material_pending":false, "replacing":false}


func contact_material(fixed: bool, parameter: int, field: String) -> void:
	var candidate = Candidate.new()
	var label: String = ("fixed" if fixed else "dynamic") + "/" + field
	check(candidate.stage(self, fixture(fixed)).ok and candidate.activate().ok, label + " admitted")
	var original: Dictionary = candidate.capture(boundary(candidate))
	check(original.ok, label + " unmodified capture accepted")
	var before: Dictionary = candidate.observe()
	var rid: RID = candidate._bodies[11].get_rid()
	var old: float = PhysicsServer2D.body_get_param(rid, parameter)
	PhysicsServer2D.body_set_param(rid, parameter, 0.75)
	check(is_equal_approx(float(PhysicsServer2D.body_get_param(rid, parameter)), 0.75), label + " actual public parameter changed")
	var refused: Dictionary = candidate.capture(boundary(candidate))
	check(not refused.ok and refused.reason == "body_parameter_drift", label + " stale authored material explicitly refused")
	check(candidate.observe() == before and candidate.resources().active, label + " refusal preserves active World without hidden integration")
	PhysicsServer2D.body_set_param(rid, parameter, old)
	var recovered: Dictionary = candidate.capture(boundary(candidate))
	check(recovered.ok and recovered.state == original.state, label + " restored public parameter recovers exact prior capture")
	receipts.append({"case":label, "capture_after_mutation":refused, "restored":recovered.ok})
	candidate.retire()
	await process_frame
	await process_frame
	var final: Dictionary = candidate.resources()
	check(final.body_nodes == 0 and final.viewport == 0 and final.joint_rids == 0 and final.terrain_rids == 0
		and final.retained_worlds == 0 and final.retirement_complete, label + " independent final resources zero")
	check((get_meta(Owner.LEASES_META, {}) as Dictionary).is_empty(), label + " lease final zero")


func run() -> void:
	for fixed: bool in [false, true]:
		await contact_material(fixed, PhysicsServer2D.BODY_PARAM_FRICTION, "friction")
		await contact_material(fixed, PhysicsServer2D.BODY_PARAM_BOUNCE, "bounce")
	print("RAPIER_PRODUCTION_CONFIGURATION_TEST ", JSON.stringify({"ok":failures.is_empty(), "checks":checks,
		"failures":failures, "receipts":receipts}))
	quit(0 if failures.is_empty() else 1)
