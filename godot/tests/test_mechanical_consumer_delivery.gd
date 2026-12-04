extends SceneTree

const Fixture = preload("res://tests/support/mechanical_consumer_fixture.gd")
const Owner = preload("res://scripts/rapier_owned_session.gd")
var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []

func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error("MECHANICAL_CONSUMER_DELIVERY: " + label)

func _correctness() -> void:
	var fixture: RefCounted = Fixture.new()
	_check(fixture.setup(self, Fixture.description([Fixture.body(101, Vector2(80, 120))])).get("ok", false), "actual owner binds")
	var sample: Dictionary = fixture.adapter.sample()
	var before: Dictionary = fixture.state(101)
	var intents: Array = [{"kind": "local_impulse", "body_id": 101, "vector": Vector2(4, -6), "point": Vector2(3, 2)}]
	var delivered: Dictionary = fixture.adapter.deliver(sample.ticket, intents)
	_check(delivered.get("ok", false) and delivered.queued and not delivered.advanced, "atomic delivery only queues")
	_check(fixture.state(101) == before, "no physical advancement inside consumer adapter")
	intents[0].vector = Vector2(900, 0)
	_check(not fixture.adapter.deliver(sample.ticket, intents).get("ok", false), "atomic ticket cannot replay")
	_check(fixture.candidate.advance().get("accepted", false), "only authoritative owner advances")
	var after: Dictionary = fixture.state(101)
	_check(Vector2(after.linear).distance_to(Vector2(2, -3)) < 0.00001 \
		and absf(float(after.angular) - Vector2(2.75, 2.5).cross(Vector2(4, -6)) / 20.0) < 0.00001,
		"atomic retained impulse stays detached and acts at correct COM lever")
	sample = fixture.adapter.sample()
	var sequence: int = fixture.candidate.command_status().accepted_sequence
	_check(not fixture.adapter.deliver(sample.ticket, [
		{"kind": "central_impulse", "body_id": 101, "vector": Vector2(90, 0), "torque": 0.0},
		{"kind": "unsupported"}]).get("ok", false), "invalid atomic suffix refuses whole command batch")
	_check(fixture.candidate.command_status().accepted_sequence == sequence and fixture.state(101) == after,
		"refused atomic batch has no prefix effect")
	_check(fixture.adapter.deliver(sample.ticket, []).get("ok", false) \
		and fixture.candidate.command_status().accepted_sequence == sequence, "empty atomic batch spends no owner sequence")
	sample = fixture.adapter.sample()
	fixture.candidate.advance()
	_check(not fixture.adapter.deliver(sample.ticket, []).get("ok", false), "atomic delivery repeats completed-frontier validation")
	_check((await fixture.retire()).get("complete", false), "atomic delivery owner retires")

func _distribution(values: Array[int]) -> Dictionary:
	var sorted: Array[int] = values.duplicate()
	sorted.sort()
	return {"p50": sorted[int(sorted.size() * 0.50)], "p95": sorted[mini(sorted.size() - 1, int(sorted.size() * 0.95))],
		"p99": sorted[mini(sorted.size() - 1, int(sorted.size() * 0.99))], "max": sorted[-1]}

func _population(count: int, atomic: bool, repeat: int) -> Dictionary:
	var fixture: RefCounted = Fixture.new()
	var descriptions: Array = []
	for index: int in range(count):
		descriptions.append(Fixture.body(101 + index, Vector2(30 + index * 12, 80)))
	_check(fixture.setup(self, Fixture.description(descriptions)).get("ok", false), "matched population setup")
	var latency: Array[int] = []
	var solver: Array[int] = []
	var cold: int = 0
	for step: int in range(140):
		var started: int = Time.get_ticks_usec()
		var sample: Dictionary = fixture.adapter.sample()
		var intents: Array = [{"kind": "central_wrench", "body_id": 101,
			"vector": Vector2(0.25, 0), "torque": 0.0}]
		var delivery: Dictionary
		if atomic:
			delivery = fixture.adapter.deliver(sample.ticket, intents)
		else:
			var prepared: Dictionary = fixture.adapter.prepare(sample.ticket, intents)
			delivery = fixture.adapter.submit(sample.ticket) if prepared.get("ok", false) else prepared
		var cost: int = Time.get_ticks_usec() - started
		_check(delivery.get("ok", false), "matched live command delivery")
		var mechanics_started: int = Time.get_ticks_usec()
		_check(fixture.candidate.advance().get("accepted", false), "matched actual owner step")
		var mechanics_cost: int = Time.get_ticks_usec() - mechanics_started
		if step == 0:
			cold = cost
		if step >= 20:
			latency.append(cost)
			solver.append(mechanics_cost)
	var final: Dictionary = fixture.state(101)
	var result: Dictionary = {"population": count, "pipeline": "sample_deliver" if atomic else "sample_prepare_submit",
		"repeat": repeat, "warmup_steps": 20, "measured_steps": latency.size(),
		"command_boundary_usec": _distribution(latency), "mechanical_advance_usec": _distribution(solver),
		"cold_command_boundary_usec": cold, "steps": fixture.candidate.observe().step,
		"final_position": [final.pose.origin.x, final.pose.origin.y],
		"final_velocity": [final.linear.x, final.linear.y], "final_angular": final.angular,
		"counts": fixture.adapter.statistics()}
	_check((await fixture.retire()).get("complete", false), "matched population resources retire")
	return result

func _run() -> void:
	await _correctness()
	for count: int in [1, 4, 16, 64]:
		for repeat: int in range(3):
			var first: Dictionary = await _population(count, repeat % 2 == 0, repeat)
			var second: Dictionary = await _population(count, repeat % 2 != 0, repeat)
			_check(first.final_position == second.final_position and first.final_velocity == second.final_velocity \
				and first.final_angular == second.final_angular and first.steps == second.steps,
				"matched pipeline completes identical physical contract")
			rows.append(first)
			rows.append(second)
	_check((get_meta(Owner.LEASES_META, {}) as Dictionary).is_empty(), "all delivery owners retire")
	print("MECHANICAL_CONSUMER_DELIVERY ", JSON.stringify({"ok": failures.is_empty(), "checks": checks,
		"failures": failures, "measurements": rows, "engine": Engine.get_version_info(),
		"physics_server": PhysicsServer2D.get_class(),
		"scope": "matched synchronous consumer boundary cost; native time, graphical FPS and legacy owner throughput are not measured here"}))
	quit(0 if failures.is_empty() else 1)
