extends SceneTree

# This is the native half of the interval contract. It executes actual World
# operations and receipts, but makes no claim that a solver has advanced. The
# cumulative owner/consumer campaign separately proves the complete sequence.
var checks: int = 0
var failures: Array[String] = []
var records: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
	return ok


func fresh(attached: bool = false, generation: int = 1) -> Object:
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	check(world.diagnostic_reset({"extent":Vector2i(128,128), "workbench":true,
		"workers":1}), "actual empty World construction")
	if attached:
		check(world.simulation_tick(), "completed native boundary before attachment")
		check(world.object_shard_attach(Rect2i(0,0,128,128)).get("ok",false),
			"same-World empty coherent ownership attachment")
	check(world.mechanical_owner_bind({"generation":generation}).get("accepted",false),
		"native World binds one mechanical owner")
	return world


func base(identity: Dictionary) -> Dictionary:
	return {"native_lease":identity.native_lease, "interval_id":identity.interval_id,
		"generation":identity.generation}


func prepare(world: Object, identity: Dictionary, index: int, step: int) -> Dictionary:
	var request: Dictionary = base(identity)
	request.segment_index = index
	request.physics_step = step
	return world.mechanical_segment_prepare(request)


func completed_intervals(attached: bool, count: int) -> void:
	var world: Object = fresh(attached)
	var label: String = "attached%s/segments%d" % [attached,count]
	var before: int = world.get_tick_index()
	var begin: Dictionary = world.mechanical_interval_begin({"generation":1,"physics_step":0,
		"interval_id":1,"interval_delta":1.0 / 60.0,"segment_count":count})
	if not check(begin.get("accepted",false), label + ":native lease admitted"):
		records.append({"case":label,"failure":begin})
		return
	var identity: Dictionary = begin.identity
	check(int(identity.native_instance_id) == world.get_instance_id(), label + ":native instance issued")
	check(int(identity.native_generation) == world.get_liquid_policy_session_generation(),
		label + ":actual native generation issued")
	check(not world.simulation_tick(), label + ":uncoordinated semantic tick refused")
	var early: Dictionary = world.mechanical_interval_complete(base(identity))
	check(not early.get("accepted",false), label + ":premature native completion refused")
	for index: int in range(count):
		var prepared: Dictionary = prepare(world,identity,index,index + 1)
		if not check(prepared.get("accepted",false), label + ":ordered preparation"):
			records.append({"case":label,"failure":prepared})
			return
		check(int(prepared.prepared_native_operations) == 0 and not prepared.material_effects_committed,
			label + ":preparation is reversible before time or material consumption")
		check(not world.simulation_tick(), label + ":raw tick fenced while prepared")
		check(not world.diagnostic_fill_rect(Vector2i(12,12),Vector2i.ONE,3,7),
			label + ":native edit fenced while prepared")
		var forged: Dictionary = prepared.identity.duplicate(true)
		forged.native_lease = int(forged.native_lease) + 1
		check(not world.mechanical_segment_commit(forged,[],{}).get("accepted",false),
			label + ":forged lease refused")
		check(world.mechanical_interval_status().completed_segments == index,
			label + ":refused identity consumes nothing")
		var committed: Dictionary = world.mechanical_segment_commit(prepared.identity,[],{})
		if not check(committed.get("accepted",false), label + ":actual empty native operation committed"):
			records.append({"case":label,"failure":committed})
			return
		check(int(committed.native_tick) == before, label + ":segments preserve semantic tick")
		check(int(committed.completed_segments) == index + 1, label + ":native receipt accounting")
		check(absf(float(committed.consumed_delta) - (index + 1) / (60.0 * count)) < 1e-12,
			label + ":consumed time is one bounded share")
		check(committed.occupancy_committed, label + ":empty native occupancy explicitly committed")
		var status: Dictionary = world.mechanical_interval_status()
		check(status.readback.active_bodies == 0, label + ":authoritative empty cohort")
		check(not world.mechanical_segment_commit(prepared.identity,[],{}).get("accepted",false),
			label + ":duplicate commit refused")
	var complete: Dictionary = world.mechanical_interval_complete(base(identity))
	check(complete.get("accepted",false), label + ":one actual native tick completed")
	check(world.get_tick_index() == before + 1, label + ":semantic time advances exactly once")
	check(complete.get("native_tick_completed",false), label + ":native completion observable")
	check(absf(float(complete.get("consumed_delta",0.0)) - 1.0 / 60.0) < 1e-12,
		label + ":total mechanical duration matches native interval")
	check(not world.mechanical_interval_complete(base(identity)).get("accepted",false),
		label + ":duplicate semantic completion refused")
	records.append({"case":label,"before":before,"after":world.get_tick_index(),
		"complete":complete})
	if attached:
		check(not world.object_shard_retire(), label + ":attached owner requires explicit World replacement")
	check(world.mechanical_owner_retire({"generation":1}).get("accepted",false),
		label + ":mechanical retirement fences actual native World")
	check(not world.simulation_tick(), label + ":retired mechanical owner cannot continue native time")
	check(not world.mechanical_owner_bind({"generation":2}).get("accepted",false),
		label + ":replacement required before a new mechanical owner")


func cancellations() -> void:
	var world: Object = fresh(false,2)
	var begin: Dictionary = world.mechanical_interval_begin({"generation":2,"physics_step":0,
		"interval_id":1,"interval_delta":1.0 / 60.0,"segment_count":4})
	check(begin.get("accepted",false), "cancel:interval admitted")
	var prepared: Dictionary = prepare(world,begin.identity,0,1)
	check(prepared.get("accepted",false), "cancel:preparation admitted")
	var cancelled: Dictionary = world.mechanical_interval_cancel(base(begin.identity))
	check(cancelled.get("accepted",false) and not cancelled.get("partial",true)
		and cancelled.consumed_delta == 0.0, "cancel:unconsumed interval cancels without rollback")
	check(world.get_tick_index() == 0, "cancel:no native time invented")
	begin = world.mechanical_interval_begin({"generation":2,"physics_step":0,
		"interval_id":2,"interval_delta":1.0 / 60.0,"segment_count":4})
	prepared = prepare(world,begin.identity,0,1)
	check(world.mechanical_segment_commit(prepared.identity,[],{}).get("accepted",false),
		"partial:first real native commit")
	cancelled = world.mechanical_interval_cancel(base(begin.identity))
	check(cancelled.get("accepted",false) and cancelled.get("partial",false),
		"partial:only unconsumed remainder cancelled")
	check(cancelled.get("rollback_performed",true) == false
		and absf(float(cancelled.consumed_delta) - 1.0 / 240.0) < 1e-12,
		"partial:consumed time retained without rollback claim")
	check(not world.simulation_tick(), "partial:ordinary tick remains held")
	check(not world.mechanical_interval_begin({"generation":2,"physics_step":1,"interval_id":3,
		"interval_delta":1.0 / 60.0,"segment_count":1}).get("accepted",false),
		"partial:continuation requires World replacement")
	var previous_native_generation: int = world.get_liquid_policy_session_generation()
	check(world.diagnostic_reset({"extent":Vector2i(128,128),"workbench":true}),
		"partial:ordinary explicit World replacement succeeds")
	check(world.get_liquid_policy_session_generation() > previous_native_generation,
		"replacement:World generation advances")
	check(not world.mechanical_segment_commit(prepared.identity,[],{}).get("accepted",false),
		"replacement:old native identity is retired")
	check(world.mechanical_owner_bind({"generation":3}).get("accepted",false),
		"replacement:new native World binds replacement mechanical owner")
	var replacement: Dictionary = world.mechanical_interval_begin({"generation":3,"physics_step":0,
		"interval_id":1,"interval_delta":1.0 / 60.0,"segment_count":1})
	check(replacement.get("accepted",false), "replacement:new owner generation admitted")
	check(int(replacement.identity.native_lease) > int(begin.identity.native_lease),
		"replacement:native lease never aliases prior admission")
	check(world.mechanical_interval_cancel(base(replacement.identity)).get("accepted",false),
		"replacement:new unconsumed owner retires")
	records.append({"case":"cancellation","partial":cancelled,"replacement":replacement})


func malformed_and_partial_failure() -> void:
	var world: Object = fresh()
	for count: int in [0,17]:
		check(not world.mechanical_interval_begin({"generation":1,"physics_step":0,"interval_id":1,
			"interval_delta":1.0 / 60.0,"segment_count":count}).get("accepted",false),
			"bounded segment count refusal")
	for delta: float in [0.0,1.0 / 30.0,INF,NAN]:
		check(not world.mechanical_interval_begin({"generation":1,"physics_step":0,"interval_id":1,
			"interval_delta":delta,"segment_count":1}).get("accepted",false),
			"only one supported native semantic delta admitted")
	var begin: Dictionary = world.mechanical_interval_begin({"generation":1,"physics_step":0,
		"interval_id":1,"interval_delta":1.0 / 60.0,"segment_count":2})
	check(begin.get("accepted",false), "failure:actual interval admitted")
	check(not prepare(world,begin.identity,1,1).get("accepted",false), "failure:segment skip refused")
	var prepared: Dictionary = prepare(world,begin.identity,0,1)
	var rejected: Dictionary = world.mechanical_segment_commit(prepared.identity,[],{"fabricated":true})
	check(not rejected.get("accepted",false) and rejected.phase == "held",
		"failure:malformed native effect quarantines completed mechanical step")
	check(absf(float(rejected.consumed_delta) - 1.0 / 120.0) < 1e-12
		and rejected.physics_step == 1 and rejected.completed_segments == 0,
		"failure:irreversible mechanical time survives failed native commitment")
	check(world.get_tick_index() == 0 and not world.simulation_tick(),
		"failure:uncompleted native effect cannot advance semantic time")
	records.append({"case":"post_mechanical_native_refusal","receipt":rejected})


func run() -> void:
	for attached: bool in [false,true]:
		for count: int in [1,2,4,16]:
			completed_intervals(attached,count)
	cancellations()
	malformed_and_partial_failure()
	print("NATIVE_MECHANICAL_INTERVAL ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"scope":"actual native World half; no solver claim"}))
	quit(0 if failures.is_empty() else 1)
