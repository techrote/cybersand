extends SceneTree

const Candidate = preload("res://scripts/rapier_semantic_reconstruction.gd")
const FaultOwner = preload("res://tests/fixtures/rapier_owned_fault_session.gd")
var checks: int = 0
var failures: Array[String] = []
var receipts: Array[Dictionary] = []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("SEMANTIC_CLEANUP: " + label)

func specimen() -> Dictionary:
	var bodies: Array = []
	var joints: Array = []
	for index: int in 3:
		var pose := Transform2D(0, Vector2(40, 40 + index * 5))
		bodies.append({"id":101 + index,"rest_pose":pose,"pose":pose,"velocity":Vector2.ZERO,
			"omega":0.0,"sleeping":false,"can_sleep":true,"static":index == 0,"mass":2.0,"inertia":2.0,
			"com":Vector2.ZERO,"gravity":0.0,"linear_damp":0.0,"angular_damp":0.0,"friction":0.2,"bounce":0.0,
			"layer":1,"mask":0,"ccd":2,
			"shapes":[{"kind":"rectangle","data":Vector2(2,2),"pose":Transform2D.IDENTITY,"disabled":false}]})
		if index > 0:
			joints.append({"id":500 + index,"kind":"pin","a":100 + index,"b":101 + index,
				"anchor_a":Vector2(0,2.5),"anchor_b":Vector2(0,-2.5),"collisions_disabled":true,
				"parameters":{"softness":0.0,"lower":-1.0,"upper":1.0,"motor_velocity":0.0,
					"limit_enabled":false,"motor_enabled":false}})
	return {"schema":1,"source_generation":0,"source_step":0,"fixed_delta":1.0/60.0,
		"bodies":bodies,"joints":joints}

func run() -> void:
	var candidate: RefCounted = Candidate.new()
	check(candidate.stage(self, specimen()).ok and candidate.activate().ok, "real three-body two-joint assembly active")
	# Substitute only the resource-release refusal seam, using the same actual
	# bodies and exclusive lease. No physical state or resource count is invented.
	candidate._owner.shutdown()
	var fault: RefCounted = FaultOwner.new()
	var bodies: Array[RigidBody2D] = []
	for id: int in [101,102,103]: bodies.append(candidate._bodies[id])
	check(fault.initialize_owned(candidate._view.world_2d.space, bodies,
		PackedVector2Array([Vector2(2,2),Vector2(2,2),Vector2(2,2)]), PackedInt64Array([101,102,103])) == OK,
		"fault owner acquires same body resources")
	candidate._owner = fault
	var space: RID = candidate._view.world_2d.space
	fault.refuse_release_count = 100
	var first: Dictionary = candidate.retire()
	receipts.append(first)
	check(first.ok and not first.complete and first.after.retired, "authority closes before deferred physical cleanup")
	check(not fault.is_initialized() and fault.terrain_resource_accounting().unreleased.size() == 1,
		"one real default terrain RID remains after release refusal")
	check(first.after.joint_rids == 0, "unrelated joints retire despite terrain release refusal")
	check(candidate._owner != null and int(first.after.get("terrain_rids", 0)) == 1,
		"semantic owner retains refused raw-resource custody")
	check(int(first.after.get("retained_worlds", 0)) == 1,
		"actual World2D lifetime remains owned while raw resources refuse retirement")
	check(candidate.generation() == 0 and not candidate.capture().ok and not candidate.advance().accepted,
		"retired authority cannot capture or integrate")
	await process_frame
	await process_frame
	var pending: Dictionary = candidate.retire()
	receipts.append(pending)
	check(pending.after.body_nodes == 0 and pending.after.viewport == 0 and pending.after.joint_rids == 0,
		"unrelated scene resources reach exact final zero")
	check(not pending.complete and int(pending.after.get("terrain_rids", 0)) == 1,
		"actual node deletion cannot falsely complete failed raw cleanup")
	check(int(pending.after.get("retained_worlds", 0)) == 1 and candidate._retiring_world != null
		and candidate._retiring_world.space == space,
		"exact original space survives independent viewport retirement")
	if candidate._retiring_world != null:
		var retained: RID = fault._terrain_unreleased[0].rid
		check(PhysicsServer2D.body_get_space(retained) == space
			and PhysicsServer2D.space_get_direct_state(space) != null,
			"actual retained body still belongs to a live queryable physics space")
	check((get_meta(&"_cybersand_physics_space_leases_v1", {}) as Dictionary).size() == 1,
		"unresolved resource retains exact old space lease")
	fault.refuse_release_count = 0
	var final: Dictionary = candidate.retire()
	receipts.append(final)
	check(final.complete and int(final.after.get("terrain_rids", -1)) == 0
		and int(final.after.get("retained_worlds", -1)) == 0 and candidate._retiring_world == null,
		"retry closes dependent raw resource before releasing its actual World2D")
	check(fault.terrain_resource_accounting().unreleased.is_empty(), "retry reaches owner final rows")
	check(final.terrain.created_bodies == final.terrain.released_bodies \
		and final.terrain.created_shapes == final.terrain.released_shapes \
		and final.terrain.release_failures == 2, "exact successful release balance retains both exceptional findings")
	check(candidate.retire() == final, "repeated completed retirement does not release resources twice")
	# Preserve usable test shutdown even when running the uncorrected control.
	fault.shutdown()
	check((get_meta(&"_cybersand_physics_space_leases_v1", {}) as Dictionary).is_empty(), "all leases finally zero")
	print("RAPIER_SEMANTIC_CLEANUP ", JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures,"receipts":receipts}))
	quit(0 if failures.is_empty() else 1)
