extends "res://tests/test_object_shard_m5_receipt_isolation.gd"

const IntervalOwner = preload("res://scripts/mechanical_interval_session.gd")

class InvalidPayload:
	extends "res://scripts/mechanical_interval_session.gd"
	func _native_segment_payload(_observation: Dictionary) -> Dictionary:
		return {"poses":"invalid","workbench_sample":{}}

class RetiringPayload:
	extends "res://scripts/mechanical_interval_session.gd"
	func _native_segment_payload(_observation: Dictionary) -> Dictionary:
		shutdown()
		return {"poses":[],"workbench_sample":{}}


func frontier(value: Dictionary, label: String) -> void:
	var full: Dictionary = value.world.mechanical_interval_status()
	var bounded: Dictionary = value.world.mechanical_interval_status(false)
	var expected: Dictionary = full.duplicate(true)
	if str(full.phase) not in ["held","partial_retired","retired"]:
		expected.erase("readback")
		expected["observation_scope"] = "native-interval-frontier"
	check(full.has("readback"),label+": default native observation remains full")
	check(bounded == expected,label+": bounded view is exact native scalar frontier")
	var saved: Dictionary = bounded.duplicate(true)
	corrupt(bounded)
	check(value.world.mechanical_interval_status() == full,label+": bounded public mutation isolated")
	records.append({"case":"native-frontier","label":label,"full":full,"bounded":saved,
		"full_after_mutation":value.world.mechanical_interval_status()})


func full_failure(value: Dictionary, result: Dictionary, label: String) -> void:
	var owner: RefCounted = value.owner
	var status: Dictionary = owner.interval_status()
	check(not result.get("accepted",true),label+": actual bounded request refused")
	check(result.get("status",{}) == status,label+": complete retained owner custody returned")
	check(result.get("partial",false) == (status.phase != "idle" and (status.consumed_delta > 0.0 or status.native_effects_committed)),label+": material or mechanical partial progress remains explicit")
	if owner._native_world != null:
		check(result.get("native_custody_available",false),label+": live native custody available")
		check(result.get("native_custody",{}) == value.world.mechanical_interval_status(),label+": fresh full native custody exact")
		check(result.native_custody.has("readback"),label+": native cohort remains in refusal")
	else:
		check(not result.get("native_custody_available",true),label+": released native binding explicitly unavailable")
		check(status.native_retirement.has("readback"),label+": detached actual retirement receipt retained")
	var saved: Dictionary = result.duplicate(true)
	corrupt(result)
	check(owner.interval_status() == status,label+": refused public receipt remains detached")
	records.append({"case":"failure","label":label,"result":saved,"status":status,
		"status_after_mutation":owner.interval_status(),"native":value.world.mechanical_interval_status(),
		"step":owner.manual_step_count(),"tick":value.world.get_tick_index()})


func completed_mixed() -> void:
	var value: Dictionary = fixture(16)
	if not value.valid:
		close(value)
		return
	var owner: RefCounted = value.owner
	check(owner.request_m5_transfer(cut(value,0),true).get("accepted",false),"actual native claims admitted")
	check(owner.request_m5_microfragment(cut(value,1)).get("accepted",false),"actual compact fragment admitted")
	var before_tick: int = value.world.get_tick_index()
	var before_atoms: int = census(owner)
	var bounded_count: int = 0
	var full_count: int = 0
	for segments: int in [1,4,16]:
		check(owner.begin_interval(segments).get("accepted",false),"actual mixed interval begins")
		frontier(value,"ready-%d"%segments)
		for segment: int in range(segments):
			check(owner.prepare_segment().get("accepted",false),"actual ordered native preparation")
			frontier(value,"prepared-%d-%d"%[segments,segment])
			if segments == 4 and segment == 0:
				var stale: Dictionary = value.world.mechanical_interval_status().identity
				stale.generation += 1
				var refused: Dictionary = value.world.mechanical_segment_commit(stale,[],{})
				check(not refused.get("accepted",true) and refused.has("readback"),"native forged generation refuses with full custody")
				check(owner.manual_step_count() == 1 and value.world.get_tick_index() == before_tick+1,"stale identity consumes neither clock")
			var full: bool = segment%2 == 1
			var advanced: Dictionary = owner.advance_segment() if full else owner.advance_segment(false)
			check(advanced.get("accepted",false),"actual solver and native segment completed")
			var status: Dictionary = owner.interval_status()
			if full:
				full_count += 1
				check(advanced.has("observation") and advanced.has("status") and advanced.has("native_receipt"),"default public segment return remains complete")
				check(advanced.native_receipt == status.last_native_receipt,"default completed native receipt exact")
			else:
				bounded_count += 1
				var expected: Dictionary = {"accepted":true,"reason":"segment_completed",
					"observation_scope":"completed-segment-frontier"}
				for field: String in ["generation","interval_id","completed_segments","native_completed_segments","consumed_delta","native_consumed_delta"]:
					expected[field] = status[field]
				check(advanced == expected,"explicit bounded success has exact completed accounting")
			var saved: Dictionary = advanced.duplicate(true)
			corrupt(advanced)
			check(owner.interval_status() == status,"completed public response mutation isolated")
			records.append({"case":"segment","full":full,"response":saved,"status":status,
				"status_after_mutation":owner.interval_status(),"native":value.world.mechanical_interval_status(),
				"census":census(owner),"step":owner.manual_step_count(),"tick":value.world.get_tick_index()})
		var completed: Dictionary = owner.complete_interval()
		check(completed.get("accepted",false) and completed.native_receipt.has("readback"),"interval completion remains a full native receipt")
		check(owner.synchronize_population(false).get("accepted",false),"actual continuing material synchronization")
	check(bounded_count == 11 and full_count == 10,"both default and opt-in return populations exercised")
	check(value.world.get_tick_index() == before_tick+3 and owner.manual_step_count() == 21,"exact native and mechanical durations")
	check(before_atoms == 302 and census(owner) == before_atoms,"complete mixed material census conserved")
	records.append({"case":"completed","bounded_segments":bounded_count,"full_segments":full_count,
		"native_intervals":3,"mechanical_segments":21,"before_census":before_atoms,"after_census":census(owner)})
	close(value)


func empty_interval_fixture(supplied: RefCounted = null) -> Dictionary:
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	check(world.diagnostic_reset({"extent":Vector2i(128,128),"workbench":true,"workers":1}),"actual native interval World")
	var owner: RefCounted = IntervalOwner.new() if supplied == null else supplied
	var bodies: Array[RigidBody2D] = []
	check(owner.initialize_cohort(view.world_2d.space,bodies,PackedVector2Array(),PackedInt64Array()) == OK,"selected actual mechanical owner")
	check(owner.bind_native_world(world).get("accepted",false),"actual same-World native binding")
	return {"view":view,"world":world,"owner":owner}


func adverse(label: String) -> void:
	var supplied: RefCounted = InvalidPayload.new() if label == "invalid-payload" else RetiringPayload.new() if label == "retired-payload" else null
	var value: Dictionary = empty_interval_fixture(supplied)
	var owner: RefCounted = value.owner
	check(owner.begin_interval(4).get("accepted",false),label+": interval begins")
	if label == "completed-boundary":
		for segment: int in range(4):
			check(owner.prepare_segment().get("accepted",false) and owner.advance_segment(false).get("accepted",false),"actual bounded segment before successful interval completion")
		check(owner.complete_interval().get("accepted",false),"actual interval completed before invalid extra advancement")
		full_failure(value,owner.advance_segment(false),label)
		check(owner.manual_step_count() == 4 and value.world.get_tick_index() == 1,"complete prior interval is not a new partial transaction")
	elif label == "stale-generation":
		check(value.world.diagnostic_reset({"extent":Vector2i(128,128),"workbench":true,"workers":1}),"actual explicit World generation replacement")
		full_failure(value,owner.advance_segment(false),label)
		check(owner.manual_step_count() == 0 and value.world.get_tick_index() == 0,"stale generation cannot consume either clock")
		check(not owner._native_is_current(),"replacement is explicitly outside old binding")
	elif label == "native-only-partial":
		check(value.world.diagnostic_fill_rect(Vector2i(40,40),Vector2i.ONE,1),"actual native material commitment before mechanical time")
		check(not owner.cancel_interval().get("accepted",true),"material-only partial cancellation explicit")
		frontier(value,label)
		full_failure(value,owner.advance_segment(false),label)
		check(value.world.stored_material_at(40,40) == 1 and owner.manual_step_count() == 0,"native material retained without fictitious mechanical time")
	else:
		check(owner.prepare_segment().get("accepted",false),label+": actual prepared boundary")
		if label == "unconsumed-cancel":
			check(owner.cancel_interval().get("accepted",false),"actual unconsumed cancellation")
			full_failure(value,owner.advance_segment(false),label)
			check(owner.manual_step_count() == 0 and value.world.get_tick_index() == 0,"cancellation consumed neither clock")
		elif label == "consumed-partial":
			check(owner.advance_segment(false).get("accepted",false),"actual one bounded segment consumed")
			check(not owner.cancel_interval().get("accepted",true),"consumed partial cancellation explicit")
			frontier(value,label)
			full_failure(value,owner.advance_segment(false),label)
			check(owner.manual_step_count() == 1 and value.world.get_tick_index() == 0,"partial mechanical time retained without native tick")
		else:
			full_failure(value,owner.advance_segment(false),label)
			check(owner.manual_step_count() == 1 and value.world.get_tick_index() == 0,"post-consumption interruption preserves distinct clocks")
	owner.shutdown()
	value.view.free()


func run() -> void:
	completed_mixed()
	for label: String in ["unconsumed-cancel","stale-generation","consumed-partial","native-only-partial","invalid-payload","retired-payload","completed-boundary"]:
		adverse(label)
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"all actual owner resources retired")
	print("M5_INTERVAL_FRONTIER_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"disposition":"EXPERIMENTAL_DRAFT_HOLD"}))
	quit(0 if failures.is_empty() else 1)
