extends SceneTree

const Candidate = preload("res://scripts/rapier_semantic_reconstruction.gd")
const Fault = preload("res://tests/fixtures/rapier_semantic_fault_candidate.gd")
var assertions := 0
var failures: Array[String] = []
var candidates: Array[RefCounted] = []
var receipts: Array[Dictionary] = []

func _init() -> void:
	call_deferred("run")

func check(ok: bool, detail: String) -> void:
	assertions += 1
	if not ok:
		failures.append(detail)
		push_error(detail)

func body(id: int, point: Vector2, fixed: bool = false) -> Dictionary:
	return {"id":id,"rest_pose":Transform2D(0,point),"pose":Transform2D(0,point),"velocity":Vector2.ZERO,
		"omega":0.0,"sleeping":false,"can_sleep":true,"static":fixed,"mass":2.0,"inertia":20.0,
		"com":Vector2.ZERO,"gravity":0.0,"linear_damp":0.0,"angular_damp":0.0,"friction":0.2,"bounce":0.0,
		"layer":1,"mask":0,"ccd":2,
		"shapes":[{"kind":"rectangle","data":Vector2(4,6),"pose":Transform2D.IDENTITY,"disabled":false}]}

func specimen(pin: bool = false) -> Dictionary:
	var value := {"schema":1,"source_generation":0,"source_step":0,"fixed_delta":1.0/60.0,
		"bodies":[body(101,Vector2(20,20),pin)],"joints":[]}
	if pin:
		value.bodies.append(body(102,Vector2(20,30)))
		value.joints.append({"id":501,"kind":"pin","a":101,"b":102,"anchor_a":Vector2(0,5),"anchor_b":Vector2(0,-5),
			"collisions_disabled":true,"parameters":{"softness":0.0,"lower":-0.5,"upper":0.5,
				"motor_velocity":0.0,"limit_enabled":true,"motor_enabled":false}})
	return value

func owned(value: Dictionary) -> RefCounted:
	var candidate: RefCounted = Candidate.new()
	candidates.append(candidate)
	check(candidate.stage(self,value).ok and candidate.activate().ok,"source assembly initializes")
	return candidate

func proposal(witness: Dictionary) -> Dictionary:
	var value: Dictionary = witness.duplicate(true)
	var left: Dictionary = value.bodies[0]
	left.pose.origin.x -= 1.0
	left.rest_pose.origin.x -= 1.0
	left.mass = 1.0
	left.inertia = 5.0
	left.shapes[0].data = Vector2(2,6)
	var right: Dictionary = left.duplicate(true)
	right.id = 103
	right.pose.origin.x += 2.0
	right.rest_pose.origin.x += 2.0
	value.bodies.append(right)
	return value

func motion(candidate: RefCounted, id: int) -> Dictionary:
	var rid: RID = candidate._bodies[id].get_rid()
	return {"pose":PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM),
		"velocity":PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
		"omega":PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)}

func command(candidate: RefCounted, id: int, generation: int = -1) -> Dictionary:
	return {"generation":candidate.generation() if generation < 0 else generation,"sequence":1,"target_step":1,
		"commands":[{"kind":"impulse","body_id":id,"impulse":Vector2(2,0),"torque":5.0}]}

func fracture() -> void:
	var original: Dictionary = specimen()
	original.bodies[0].velocity = Vector2(3,-2)
	var source: RefCounted = owned(original)
	var witness: Dictionary = source.capture().state
	var old_generation: int = source.generation()
	var before: Dictionary = source.observe()
	var value: Dictionary = proposal(witness)
	var next: RefCounted = Candidate.new()
	candidates.append(next)
	var staged: Dictionary = next.stage_transaction(self,witness,value)
	check(staged.ok and staged.executed_steps == 0 and source.observe() == before,
		"structural candidate prepares privately without spending original state")
	if not staged.ok: return
	check(staged.changes.added_bodies == PackedInt64Array([103]) and staged.changes.changed_bodies == PackedInt64Array([101])
		and staged.changes.removed_bodies.is_empty(),"transaction reports exact stable body identity changes")
	check(not next.submit_commands(command(next,101)).accepted and not next.advance().accepted,
		"prepared structural candidate has no application authority")
	# Mutation of caller-owned request/witness must not change the staged work.
	value.bodies[0].mass = 999.0
	witness.bodies[0].pose.origin.x += 7.0
	var activated: Dictionary = next.activate(source)
	check(activated.ok and source.resources().retired and next.generation() != old_generation
		and next.observe().step == 0,"structural activation atomically changes generation and closes old authority")
	if not activated.ok: return
	var state: Dictionary = next.capture().state
	check(state.bodies.size() == 2 and state.bodies[0].mass == 1.0 and state.bodies[1].mass == 1.0,
		"authored fragment mass survives detached staging")
	var total_momentum := Vector2.ZERO
	for row: Dictionary in state.bodies:
		total_momentum += motion(next,row.id).velocity * float(row.mass)
	check(total_momentum.is_equal_approx(Vector2(6,-4)),"explicit mass-preserving fixture retains total linear momentum")
	var rid: RID = next._bodies[101].get_rid()
	check(PhysicsServer2D.shape_get_data(PhysicsServer2D.body_get_shape(rid,0)) == Vector2(1,3),
		"actual fragment collider uses replacement geometry")
	check(not next.submit_commands(command(next,101,old_generation)).accepted,
		"reused body identity rejects an old-generation mechanical command")
	check(next.submit_commands(command(next,101)).accepted and next.advance().accepted,
		"fresh structural generation admits actual command")
	check(motion(next,101).velocity.is_equal_approx(Vector2(5,-2)) and is_equal_approx(motion(next,101).omega,1.0)
		and motion(next,103).velocity.is_equal_approx(Vector2(3,-2)) and is_zero_approx(motion(next,103).omega),
		"cold replacement responds to authored mass/inertia without wrong-body delivery")
	receipts.append(activated)
	var current: Dictionary = next.capture().state
	var reduced: Dictionary = current.duplicate(true)
	reduced.bodies.pop_back()
	var retiring_body: RefCounted = Candidate.new()
	candidates.append(retiring_body)
	var removal: Dictionary = retiring_body.stage_transaction(self,current,reduced)
	check(removal.ok and removal.changes.removed_bodies == PackedInt64Array([103]),
		"explicit body removal reports the retired logical identity")
	check(retiring_body.activate(next).ok and retiring_body.capture().state.bodies.size() == 1,
		"body retirement activates only the admitted remaining geometry")
	check(not retiring_body.submit_commands(command(retiring_body,103)).accepted,
		"removed body cannot receive a fresh-generation command")
	retiring_body.retire()

func machinery() -> void:
	var source: RefCounted = owned(specimen(true))
	var witness: Dictionary = source.capture().state
	var value: Dictionary = witness.duplicate(true)
	value.bodies[1].shapes = [{"kind":"circle","data":2.0,"pose":Transform2D.IDENTITY,"disabled":false}]
	value.bodies[1].pose.origin.y += 3.0
	value.joints[0] = {"id":501,"kind":"spring","a":101,"b":102,"anchor_a":Vector2.ZERO,"anchor_b":Vector2.ZERO,
		"collisions_disabled":true,"parameters":{"rest_length":10.0,"stiffness":20.0,"damping":2.0}}
	var next: RefCounted = Candidate.new()
	candidates.append(next)
	var result: Dictionary = next.stage_transaction(self,witness,value)
	check(result.ok and result.changes.changed_joints == PackedInt64Array([501]),
		"authored pin-to-spring replacement reports exact joint revision")
	if not result.ok: return
	check(next.activate(source).ok,"joint and shape replacement activates together")
	check(PhysicsServer2D.joint_get_type(next._joints[501]) == PhysicsServer2D.JOINT_TYPE_DAMPED_SPRING,
		"actual backend joint kind changes")
	var initial_y: float = motion(next,102).pose.origin.y
	for _index: int in range(30):
		check(next.advance().accepted,"new spring executes")
	check(motion(next,102).pose.origin.y < initial_y - 0.1,"new spring exerts real restoring force on replacement circle")
	var current: Dictionary = next.capture().state
	var released: Dictionary = current.duplicate(true)
	released.joints.clear()
	var free: RefCounted = Candidate.new()
	candidates.append(free)
	var removal: Dictionary = free.stage_transaction(self,current,released)
	check(removal.ok and removal.changes.removed_joints == PackedInt64Array([501]),
		"explicit joint retirement reports its logical identity")
	check(free.activate(next).ok and free.resources().joint_rids == 0,
		"joint retirement removes the actual active backend constraint")
	var before: Vector2 = motion(free,102).velocity
	check(free.advance().accepted and motion(free,102).velocity.is_equal_approx(before),
		"retired spring no longer changes free-body velocity")
	free.retire()

func refusals() -> void:
	var source: RefCounted = owned(specimen())
	var witness: Dictionary = source.capture().state
	var before: Dictionary = source.observe()
	for treatment: String in ["wrong_source","invalid_shape","duplicate_body","invalid_witness","stale_joint"]:
		var expected: Dictionary = witness.duplicate(true)
		var value: Dictionary = proposal(witness)
		match treatment:
			"wrong_source": value.source_generation += 1
			"invalid_shape": value.bodies[0].shapes[0].data.x = -1.0
			"duplicate_body": value.bodies[1].id = value.bodies[0].id
			"invalid_witness": expected.source_generation = 0
			"stale_joint":
				value.joints = specimen(true).joints
				value.joints[0].b = 999
		var rejected: RefCounted = Candidate.new()
		candidates.append(rejected)
		check(not rejected.stage_transaction(self,expected,value).ok and rejected.resources().body_nodes == 0
			and rejected.resources().viewport == 0,"structural "+treatment+" refuses before allocation")
		check(source.observe() == before and source.resources().active,"structural admission refusal preserves source")
	var partial: RefCounted = Fault.new()
	partial.fail_body_at = 1
	candidates.append(partial)
	check(partial.stage_transaction(self,witness,proposal(witness)).reason == "body_allocation"
		and partial.resources().retired and not partial.resources().active,"partial structural allocation closes candidate authority")
	check(source.observe() == before and source.resources().active,"partial structural allocation leaves playable source intact")
	var joint_partial: RefCounted = Fault.new()
	joint_partial.fail_joint_at = 0
	candidates.append(joint_partial)
	var articulated: Dictionary = specimen(true)
	articulated.source_generation = witness.source_generation
	articulated.source_step = witness.source_step
	check(joint_partial.stage_transaction(self,witness,articulated).reason == "joint_allocation"
		and joint_partial.resources().retired and joint_partial.resources().joint_rids == 0,
		"joint allocation refusal independently retires staged structural resources")
	check(source.observe() == before and source.resources().active,"joint allocation refusal preserves the original World")
	var ordinary: RefCounted = Candidate.new()
	candidates.append(ordinary)
	check(ordinary.stage(self,proposal(witness)).ok and ordinary.activate(source).reason == "stale_replacement"
		and source.resources().active,"ordinary reconstruction still rejects unrequested structural differences")
	ordinary.retire()
	var next: RefCounted = Candidate.new()
	candidates.append(next)
	check(next.stage_transaction(self,witness,proposal(witness)).ok,"valid structural refusal fixture stages")
	check(next.activate().reason == "previous_required" and not next.resources().active,
		"structural candidate cannot bypass its old-owner witness")
	var source_rid: RID = source._bodies[101].get_rid()
	var altered: Transform2D = witness.bodies[0].pose
	altered.origin.x += 1.0
	PhysicsServer2D.body_set_state(source_rid,PhysicsServer2D.BODY_STATE_TRANSFORM,altered)
	check(next.activate(source).reason == "stale_replacement" and source.resources().active,
		"same-step original motion invalidates structural witness")
	PhysicsServer2D.body_set_state(source_rid,PhysicsServer2D.BODY_STATE_TRANSFORM,witness.bodies[0].pose)
	var private_rid: RID = next._bodies[101].get_rid()
	PhysicsServer2D.body_set_state(private_rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,Vector2(99,0))
	check(next.activate(source).reason == "prepared_motion_drift" and source.resources().active,
		"private candidate tampering refuses without retiring original")
	PhysicsServer2D.body_set_state(private_rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,Vector2.ZERO)
	check(source.submit_commands(command(source,101)).accepted,"old-generation command is retained")
	check(next.activate(source).reason == "previous_capture_refused" and source.resources().active,
		"pending original command blocks structural activation")
	check(source.advance().accepted and motion(source,101).velocity.is_equal_approx(Vector2(1,0)),
		"refused structural activation does not discard pending physical effect")
	check(next.activate(source).reason == "stale_replacement" and source.resources().active,
		"completed old command invalidates prepared structural generation")
	next.retire()
	source.retire()

func run() -> void:
	fracture()
	machinery()
	refusals()
	for candidate: RefCounted in candidates: candidate.retire()
	await process_frame
	await process_frame
	for candidate: RefCounted in candidates:
		var retired: Dictionary = candidate.retire()
		check(retired.complete and retired.after.body_nodes == 0 and retired.after.joint_rids == 0
			and retired.after.viewport == 0,"structural final resource rows are complete")
	check((get_meta(Candidate.Owner.LEASES_META,{}) as Dictionary).is_empty(),"structural transactions retire every space lease")
	print("RAPIER_STRUCTURAL_TRANSACTIONS ",JSON.stringify({"ok":failures.is_empty(),"assertions":assertions,
		"failures":failures,"receipts":receipts,"source_sha256":FileAccess.get_sha256("res://scripts/rapier_semantic_reconstruction.gd")}))
	quit(0 if failures.is_empty() else 1)
