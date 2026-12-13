extends SceneTree

const Fixture = preload("res://tests/support/mechanical_consumer_fixture.gd")
const Adapter = preload("res://scripts/mechanical_consumer_adapter.gd")
const Commands = preload("res://scripts/mechanical_consumer_commands.gd")
const Actuator = preload("res://scripts/mechanical_finite_actuator.gd")
const Owner = preload("res://scripts/rapier_owned_session.gd")

class SegmentedOwner extends "res://scripts/mechanical_interval_session.gd":
	var command_capture_probe: Callable
	var dispatch_capture_refusals: int = 0
	func initialize_owned(space: RID, bodies: Array[RigidBody2D], sizes: PackedVector2Array,
			ids: PackedInt64Array) -> Error:
		if not _dynamic_roster:
			return initialize_cohort(space, bodies, sizes, ids)
		return super.initialize_owned(space, bodies, sizes, ids)
	func _native_segment_payload(_observation: Dictionary) -> Dictionary:
		if command_capture_probe.is_valid() and not command_capture_probe.call().get("ok", false):
			dispatch_capture_refusals += 1
		return {"poses": [], "workbench_sample": {}}

class SegmentedAssembly extends "res://scripts/rapier_semantic_reconstruction.gd":
	func _new_owner() -> RefCounted:
		return SegmentedOwner.new()

var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []

func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		failures.append(label)
		push_error("MECHANICAL_CONSUMER_SEGMENTS: " + label)
	return value

func _retire(candidate: RefCounted, adapter: RefCounted) -> void:
	adapter.retire()
	var result: Dictionary = candidate.retire()
	for _frame: int in range(4):
		if result.get("complete", false):
			break
		await process_frame
		result = candidate.retire()
	_check(result.get("complete", false), "segmented consumer natural retirement")

func _case(count: int) -> void:
	var candidate: RefCounted = SegmentedAssembly.new()
	var native: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	_check(native.diagnostic_reset({"extent": Vector2i(128, 128), "workbench": true, "workers": 1}), "actual native World admission")
	var bodies: Array = [Fixture.body(101, Vector2(40, 50)), Fixture.body(202, Vector2(90, 50))]
	_check(candidate.stage(self, Fixture.description(bodies)).get("ok", false), "dynamic semantic command-read host stages")
	_check(candidate.activate().get("ok", false), "dynamic semantic host activates")
	var owner: RefCounted = candidate._owner
	_check(owner.bind_native_world(native).get("accepted", false), "actual native World binds to only mechanical owner")
	var adapter: RefCounted = Adapter.new()
	var identity: Callable = func() -> Dictionary:
		return {"world_generation": int(native.get_liquid_policy_session_generation()),
			"roster_revision": int(owner.roster_status().roster_revision)}
	var bound: Dictionary = adapter.bind(candidate, candidate.capture_for_commands, identity)
	if not bound.get("ok", false):
		print("MECHANICAL_CONSUMER_BOUNDARY_DIAGNOSTIC ", JSON.stringify(candidate.consumer_command_boundary()))
	if not _check(bound.get("ok", false), "planning read binds at native idle: " + str(bound)):
		await _retire(candidate, adapter)
		return
	_check(not candidate.capture().get("ok", false), "ordinary reconstruction does not claim native interval capture")
	var idle: Dictionary = adapter.sample()
	_check(idle.get("ok", false) and idle.segment_delta == Fixture.DT, "idle next interval duration")
	var request: Dictionary = {"a": 101, "b": 202, "mode": "torque", "target": 3.0,
		"kp": 1.0, "kd": 2.0, "speed_limit": 4.0, "torque_limit": 5.0, "power_limit": 8.0}
	_check(not Actuator.rotary(idle, request).get("ok", false), "finite actuator requires explicit next native segment")
	_check(owner.begin_interval(count).get("accepted", false), "stale-plan interval admitted")
	_check(not adapter.sample().get("ok", false), "ready read refuses before prepare")
	_check(owner.prepare_segment().get("accepted", false), "stale-plan interval prepared")
	var prepared_sample: Dictionary = adapter.sample()
	_check(prepared_sample.get("ok", false), "first prepared segment reads previous completed state")
	var rid: RID = candidate._bodies[101].get_rid()
	PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_MASS, 3.0)
	_check(not adapter.prepare(prepared_sample.ticket, []).get("ok", false), "live prepared property drift refuses consumer plan")
	PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_MASS, 2.0)
	prepared_sample = adapter.sample()
	_check(adapter.prepare(prepared_sample.ticket, [{"kind": "central_impulse", "body_id": 101,
		"vector": Vector2(500, 0), "torque": 0.0}]).get("ok", false), "private prepared segment plan")
	_check(owner.cancel_interval().get("accepted", false), "unsubmitted native segment cancelled")
	_check(owner.begin_interval(count).get("accepted", false) and owner.prepare_segment().get("accepted", false),
		"new interval can prepare without elapsed mechanical time")
	_check(not adapter.submit(prepared_sample.ticket).get("ok", false), "prior interval private plan cannot cross cancellation/reprepare")
	_check(owner.cancel_interval().get("accepted", false), "replacement prepared segment cancels without effects")
	idle = adapter.sample()
	var submitted: Dictionary = adapter.deliver(idle.ticket, [{"kind": "central_impulse", "body_id": 101, "vector": Vector2(500, 0), "torque": 0.0}])
	_check(submitted.get("ok", false), "first accepted command queued without effect")
	_check(owner.begin_interval(count).get("accepted", false), "first interval admitted")
	_check(owner.prepare_segment().get("accepted", false), "native preparation before cancellation")
	var cancelled: Dictionary = owner.cancel_interval()
	var cancelled_status: Dictionary = owner.command_status()
	_check(cancelled.get("accepted", false) and cancelled.consumed_delta == 0.0 \
		and cancelled_status.accepted_sequence == 1 and cancelled_status.cancelled_sequence == 1 \
		and cancelled_status.settled_sequence == 1 and cancelled_status.dispatched_sequence == 0,
		"cancellation settles acceptance without inventing dispatch")
	_check(owner.observe().step == 0 and native.get_tick_index() == 0 and owner.observe().states[3] == 0.0,
		"cancelled command produces no motion or native time")
	var after_cancel: Dictionary = adapter.sample()
	if not _check(after_cancel.get("ok", false), "fresh consumer sample after accepted cancellation: " + str(after_cancel)):
		await _retire(candidate, adapter)
		return
	_check(adapter.deliver(after_cancel.ticket, [{"kind": "central_wrench", "body_id": 101,
		"vector": Vector2(12, 0), "torque": 0.0}]).get("ok", false), "new accepted batch after cancellation")
	_check(owner.begin_interval(count).get("accepted", false), "replacement unconsumed interval admitted")
	owner.command_capture_probe = adapter.sample
	_check(not adapter.sample().get("ok", false), "ready phase refuses command capture before native preparation")
	var observations: Array[Dictionary] = []
	for index: int in range(count):
		_check(owner.prepare_segment().get("accepted", false), "ordered native preparation")
		if index == 0:
			_check(not adapter.sample().get("ok", false), "pending interval-wide load is not a completed command frontier")
		else:
			var sample: Dictionary = adapter.sample()
			if not _check(sample.get("ok", false), "prepared-segment completed property read: " + str(sample)):
				break
			var delta: float = Fixture.DT - float(index) * (Fixture.DT / count) if index + 1 == count else Fixture.DT / count
			_check(absf(float(sample.segment_delta) - delta) < 1e-12 \
				and sample.configuration.fixed_delta == sample.snapshot.fixed_delta,
				"observed duration and next prepared duration stay distinct")
			_check(not Actuator.rotary(sample, request, Fixture.DT).get("ok", false), "wrong whole-tick finite actuator duration refused")
			var actuation: Dictionary = Actuator.rotary(sample, request)
			_check(actuation.get("ok", false) and absf(actuation.law.segment_delta - delta) < 1e-12,
				"finite actuation uses actual next segment duration")
			var wrong: Dictionary = sample.duplicate(true)
			wrong.status.command_boundary.command_delta *= 2.0
			_check(not Commands.build(wrong.snapshot, wrong.status, wrong.configuration, []).get("ok", false), "forged command duration refused")
			_check(adapter.deliver(sample.ticket, actuation.intents).get("ok", false), "prepared-segment impulse queued once")
		var advanced: Dictionary = owner.advance_segment()
		if not _check(advanced.get("accepted", false), "one native/mechanical segment: " + str(advanced.get("reason", ""))):
			break
		observations.append({"step": advanced.observation.step, "observed_delta": advanced.observation.fixed_delta,
			"consumed_delta": advanced.status.consumed_delta, "native_completed": advanced.status.native_completed_segments})
		_check(not adapter.sample().get("ok", false), "ready/completion phase refuses command planning")
	var complete: Dictionary = owner.complete_interval()
	_check(complete.get("accepted", false) and complete.consumed_delta == Fixture.DT \
		and native.get_tick_index() == 1 and owner.observe().step == count, "one complete native semantic tick matches bounded mechanical interval")
	var final: Dictionary = adapter.sample()
	_check(final.get("ok", false) and final.segment_delta == Fixture.DT \
		and absf(final.configuration.fixed_delta - Fixture.DT / count) < 1e-12,
		"idle command duration returns to interval while observed publication retains last segment duration")
	_check(absf(float(owner.observe().states[3]) - 0.1) < 0.00001,
		"cancelled large impulse absent; sustained force consumes exactly intended total time")
	_check(owner.dispatch_capture_refusals == count, "actual dispatch callbacks cannot acquire a consumer planning frame")
	rows.append({"segments": count, "cancelled_status": cancelled_status, "observations": observations,
		"final_status": owner.command_status(), "velocity_x": owner.observe().states[3], "native_tick": native.get_tick_index(),
		"dispatch_capture_refusals": owner.dispatch_capture_refusals})
	_check(native.diagnostic_reset({"extent": Vector2i(128, 128), "workbench": true, "workers": 1}), "ordinary native World replacement")
	_check(not adapter.deliver(final.ticket, []).get("ok", false), "new actual native generation cannot consume old consumer values")
	owner.command_capture_probe = Callable()
	await _retire(candidate, adapter)

func _run() -> void:
	for count: int in [1, 2, 4, 16]:
		await _case(count)
	_check((get_meta(Owner.LEASES_META, {}) as Dictionary).is_empty(), "segmented consumer leases release")
	print("MECHANICAL_CONSUMER_SEGMENTS ", JSON.stringify({"ok": failures.is_empty(), "checks": checks,
		"failures": failures, "measurements": rows, "engine": Engine.get_version_info(),
		"physics_server": PhysicsServer2D.get_class(), "scope": "actual empty native World intervals plus live mechanical consumer bodies; not a migrated native vehicle material roster"}))
	quit(0 if failures.is_empty() else 1)
