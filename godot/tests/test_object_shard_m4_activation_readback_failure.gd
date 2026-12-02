extends SceneTree

# Actual Rapier allocation and activation; inject only the final readback
# refusal, NOT a backend physics failure. This is a protocol negative control.
class ReadbackFaultBridge:
	extends CyberObjectShardPhysicsBridge
	var remaining_reads: int = 0
	var injected: int = 0

	func _readback_mass(rid: RID, mass: float, com: Vector2, inertia: float) -> bool:
		var actual: bool = super._readback_mass(rid, mass, com, inertia)
		if remaining_reads > 0:
			remaining_reads -= 1
			if remaining_reads == 0 and actual:
				injected += 1
				return false
		return actual

var checks: int = 0
var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _expect(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		failures.append(message)
		push_error(message)
	return ok

func _shard(session: int) -> Dictionary:
	return {"session":session,"id":1,"generation":1,"body_generation":1,
		"transaction":1,"geometry_revision":1,"geometry_digest":"review-activation",
		"rectangles":PackedInt32Array([0,0,2,2]),"width":2,"height":2,
		"origin_x":70,"origin_y":20,"position_x":70.0,"position_y":20.0,
		"rotation":0.3,"mass":4.0,"com_x":1.0,"com_y":1.0,"inertia":8.0/3.0,
		"vx":2.0,"vy":-1.0,"angular_velocity":0.1,
		"lifecycle":"ReadyToActivate","owns_inventory":true}

func _run() -> void:
	var bridge = ReadbackFaultBridge.new()
	var shard: Dictionary = _shard(8140)
	if _expect(bridge.initialize(8140).get("ok",false),"actual Rapier initialized") \
		and _expect(bridge.reserve_body(shard).get("ok",false),"actual disabled body reserved"):
		var rid: RID = bridge.bodies[1].rid
		var steps: int = bridge.steps
		# First read is the exact reservation check; second is post-mutation.
		bridge.remaining_reads = 2
		var receipt: Dictionary = bridge.activate(shard)
		_expect(bridge.injected==1,"post-mutation readback fault actually injected")
		_expect(not receipt.get("ok",false),"first failed readback cannot acknowledge activation")
		_expect(receipt.get("quarantine",false) and bridge.motion_refused,
			"failed post-mutation activation explicitly holds the bridge")
		_expect(not bridge.bodies[1].active and bridge.bodies[1].rid==rid,
			"failed activation retains RID without marking logical body active")
		_expect(not bridge.activate(shard).get("ok",false),
			"duplicate cannot transform failed activation into successful receipt")
		_expect(not bridge.step().get("ok",false) and bridge.steps==steps,
			"held session admits no further physics")
		_expect(bridge.sample_poses().is_empty(),"failed activation publishes no valid pose")
		for event: Dictionary in bridge.diagnostic_events:
			_expect(str(event.get("kind",""))!="BodyActivated","no false activation event")
	bridge.shutdown()
	_expect(bridge.bodies.is_empty() and not bridge.space.is_valid(),"shutdown retires failed session")
	shard = _shard(8141)
	if _expect(bridge.initialize(8141).get("ok",false),"fresh session initialized") \
		and _expect(bridge.reserve_body(shard).get("ok",false),"fresh disabled body reserved"):
		_expect(bridge.activate(shard).get("ok",false),"normal activation passes actual readback")
		var duplicate: Dictionary = bridge.activate(shard)
		_expect(duplicate.get("ok",false) and duplicate.get("duplicate",false),
			"genuinely installed body still admits idempotent receipt")
		_expect(bridge.step().get("ok",false),"fresh owner progresses")
	bridge.shutdown()
	print(JSON.stringify({"schema":"objectshard-activation-readback-failure-v1",
		"checks":checks,"failures":failures,"injected":bridge.injected,
		"source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"scope":"actual private Rapier bridge; synthetic post-mutation readback refusal"}))
	quit(0 if failures.is_empty() else 1)
