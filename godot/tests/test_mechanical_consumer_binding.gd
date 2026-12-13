extends SceneTree

const Fixture = preload("res://tests/support/mechanical_consumer_fixture.gd")
const Owner = preload("res://scripts/rapier_owned_session.gd")
const Commands = preload("res://scripts/mechanical_consumer_commands.gd")
var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []

func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error("MECHANICAL_CONSUMER_BINDING: " + label)

func _fixture(rotation: float = 0.0) -> RefCounted:
	var fixture: RefCounted = Fixture.new()
	var description: Dictionary = Fixture.body(101, Vector2(80, 120))
	description.pose = Transform2D(rotation, description.pose.origin)
	description.rest_pose = description.pose
	_check(fixture.setup(self, Fixture.description([description])).ok, "bind actual captured owner")
	return fixture

func _coordinates() -> void:
	for rotation: float in [0.0, 0.7, -1.2]:
		for kind: String in ["point_force", "local_force", "offset_force", "point_impulse", "local_impulse", "offset_impulse"]:
			var fixture: RefCounted = _fixture(rotation)
			var sample: Dictionary = fixture.adapter.sample()
			_check(sample.get("ok", false), "completed sample")
			if not sample.get("ok", false):
				await fixture.retire()
				continue
			var before: Dictionary = fixture.state(101)
			var pose: Transform2D = before.pose
			var local_point := Vector2(3, -2)
			var force := Vector2(7, -11)
			var point: Vector2 = pose * local_point if kind.begins_with("point") else (local_point if kind.begins_with("local") else pose.basis_xform(local_point))
			var world_force: Vector2 = pose.basis_xform(force) if kind.begins_with("local") else force
			var impulse: Vector2 = world_force * (1.0 if kind.ends_with("impulse") else Fixture.DT)
			var lever: Vector2 = pose.basis_xform(local_point - Vector2(0.25, -0.5))
			var expected_linear: Vector2 = impulse / 2.0
			var expected_angular: float = lever.cross(impulse) / 20.0
			var result: Dictionary = fixture.deliver(sample, [{"kind": kind, "body_id": 101, "vector": force, "point": point}])
			_check(result.ok, "force delivery " + kind)
			var actual: Dictionary = fixture.state(101)
			_check(Vector2(actual.linear).distance_to(expected_linear) < 0.00003, "actual linear response " + kind)
			_check(absf(float(actual.angular) - expected_angular) < 0.00003, "actual COM angular response " + kind)
			_check(fixture.candidate._owner.manual_step_count() == 1, "exactly one owner step")
			_check(not fixture.adapter.submit(sample.ticket).get("ok", false), "same consumer ticket cannot replay")
			_check(fixture.candidate.advance().accepted, "empty continuation")
			var continued: Dictionary = fixture.state(101)
			_check(continued.linear == actual.linear and continued.angular == actual.angular, "force not repeated next step")
			rows.append({"kind": kind, "rotation": rotation, "expected_angular": expected_angular,
				"actual_angular": actual.angular, "expected_linear": [expected_linear.x, expected_linear.y],
				"actual_linear": [actual.linear.x, actual.linear.y]})
			_check((await fixture.retire()).get("complete", false), "coordinate owner retires")

func _frontiers() -> void:
	var fixture: RefCounted = _fixture()
	var sample: Dictionary = fixture.adapter.sample()
	var intents: Array = [{"kind": "central_impulse", "body_id": 101, "vector": Vector2(2, 0), "torque": 0.0}]
	var before: Dictionary = fixture.state(101)
	var plan: Dictionary = fixture.adapter.prepare(sample.ticket, intents)
	_check(plan.ok and not plan.has("envelope"), "private immutable prepared envelope")
	intents[0].vector = Vector2(900, 0)
	plan["envelope"] = {"commands": [{"kind": "velocity", "body_id": 101, "linear": Vector2(900, 0), "angular": 9.0}]}
	sample.configuration.bodies[0].mass = 200.0
	sample.snapshot.states[0] = 9999.0
	_check(fixture.state(101) == before, "detached edits and preparation have no physical effect")
	_check(fixture.adapter.submit(sample.ticket).ok, "original private plan queued")
	_check(fixture.state(101) == before, "queue remains unconsumed before owner step")
	_check(not fixture.adapter.cancel(sample.ticket).get("ok", false), "consumer cannot cancel already submitted owner work")
	_check(fixture.candidate.advance().accepted, "owner consumes submitted work")
	_check(fixture.state(101).linear == Vector2(1, 0), "returned/caller mutation cannot redirect impulse")
	var fresh: Dictionary = fixture.adapter.sample()
	_check(fixture.adapter.prepare(fresh.ticket, [{"kind": "torque", "body_id": 101, "torque": 20.0}]).ok, "second sample prepared")
	_check(fixture.adapter.cancel(fresh.ticket).ok, "unsubmitted work can cancel")
	_check(fixture.candidate.advance().accepted and fixture.state(101).angular == 0.0, "cancel has no physical effect")
	fresh = fixture.adapter.sample()
	_check(fixture.adapter.prepare(fresh.ticket, [{"kind": "torque", "body_id": 101, "torque": 20.0}]).ok, "prepare before external advance")
	_check(fixture.candidate.advance().accepted, "host advances independently")
	_check(not fixture.adapter.submit(fresh.ticket).get("ok", false), "completed frontier change refuses stale plan")
	fresh = fixture.adapter.sample()
	fixture.roster_revision += 1
	_check(not fixture.adapter.prepare(fresh.ticket, []).get("ok", false), "actual roster provider change refuses plan")
	fixture.roster_revision -= 1
	fresh = fixture.adapter.sample()
	fixture.world_generation += 1
	_check(not fixture.adapter.prepare(fresh.ticket, []).get("ok", false), "actual World identity change refuses plan")
	fixture.world_generation -= 1
	fresh = fixture.adapter.sample()
	fixture.candidate._bodies[101].mass = 3.0
	_check(not fixture.adapter.prepare(fresh.ticket, []).get("ok", false), "live authoritative property drift refuses")
	fixture.candidate._bodies[101].mass = 2.0
	_check((await fixture.retire()).get("complete", false), "frontier owner retires")
	_check(not fixture.adapter.sample().get("ok", false), "retired consumer cannot observe another owner")

func _zero_and_refusal() -> void:
	var fixture: RefCounted = Fixture.new()
	var body: Dictionary = Fixture.body(101, Vector2(80, 120))
	body.can_sleep = true
	body.sleeping = true
	_check(fixture.setup(self, Fixture.description([body])).ok, "sleeping owner bind")
	var sample: Dictionary = fixture.adapter.sample()
	var plan: Dictionary = fixture.adapter.prepare(sample.ticket, [
		{"kind": "point_impulse", "body_id": 101, "vector": Vector2.ZERO, "point": Vector2.ZERO},
		{"kind": "central_wrench", "body_id": 101, "vector": Vector2.ZERO, "torque": 0.0},
		{"kind": "sleep", "body_id": 101, "sleeping": true}])
	_check(plan.ok and not plan.dispatch_required and plan.command_count == 0, "zero effect and identical sleep omitted")
	_check(fixture.adapter.submit(sample.ticket).ok, "empty effect completes consumer plan")
	_check(fixture.candidate._owner.command_status().accepted_sequence == 0, "zero plan consumes no owner sequence")
	_check(fixture.state(101).sleeping, "zero commands do not wake sleeping body")
	sample = fixture.adapter.sample()
	_check(not fixture.adapter.prepare(sample.ticket, [
		{"kind": "central_impulse", "body_id": 101, "vector": Vector2(1, 0), "torque": 0.0},
		{"kind": "mass", "body_id": 101, "mass": 1.0}]).get("ok", false), "unsupported tail refuses complete batch")
	_check(fixture.candidate._owner.command_status().accepted_sequence == 0, "refused suffix admits no prefix")
	_check(fixture.deliver(sample, [{"kind": "sleep", "body_id": 101, "sleeping": false}]).ok, "explicit wake delivered")
	_check(not fixture.state(101).sleeping, "actual wake response")
	_check((await fixture.retire()).get("complete", false), "sleep owner retires")

func _run() -> void:
	await _coordinates()
	await _frontiers()
	await _zero_and_refusal()
	_check((get_meta(Owner.LEASES_META, {}) as Dictionary).is_empty(), "all owned leases retired")
	print("MECHANICAL_CONSUMER_BINDING ", JSON.stringify({"ok": failures.is_empty(), "checks": checks,
		"failures": failures, "measurements": rows, "engine": Engine.get_version_info(),
		"physics_server": PhysicsServer2D.get_class(),
		"scope": "actual captured-owner force and identity boundaries; no native World claim"}))
	quit(0 if failures.is_empty() else 1)
