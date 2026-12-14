extends "res://tests/test_persistent_areas_workbench.gd"

# Separate opt-in extension; ordinary test discovery must not launch it
# without the explicit isolated expedition profile and process supervisor.
const Routes = preload("res://scripts/persistent_area_connectivity.gd")

func frontier() -> Dictionary:
	var identities := {}
	for id: String in AreaClock.EXPEDITION_IDS:
		var r: Dictionary = controller.manifest.areas[id]
		identities[id] = {"native_sha256":r.native_sha256,"physical_hash":r.physical_hash,
			"authored_source_sha256":r.authored_source_sha256,"incarnation":r.incarnation,"completed_tick":r.completed_tick}
	return {"clock":controller.clock.duplicate(true),"areas":identities}

func route(id: String) -> bool:
	if id==controller.active_area: return true
	if not check(id in Routes.adjacent(str(controller.active_area),true),"reciprocal authored route"): return false
	return await travel(id)

func demote_to_cold() -> bool:
	# Two passes: retire actual inactive native owners, then their WARM bytes.
	for i: int in 2:
		if not check(controller.request_eviction(),"safe inactive eviction admitted"): return false
		if not await operation_finished("safe inactive eviction"): return false
	var ledger: Dictionary = controller._cache.status(controller.clock)
	return check(int(ledger.hot_count)==1 and int(ledger.warm_count)==0
		and ledger.areas.b.residency=="COLD" and int(ledger.pending_reservations)==0,
		"both arms start with only the active native owner and COLD Waterworks")

func waterworks_arm(prefetch: bool) -> Dictionary:
	if not await demote_to_cold(): return {}
	var before := frontier()
	var handle := 0
	var prep: Dictionary = {}
	if prefetch:
		if not await expedition_config({"prefetch":true}): return {}
		if not check(controller.request_prefetch("b"),"Waterworks private preparation admitted"): return {}
		if not await until(func() -> bool:
			return not controller._prefetch_busy and not controller._cache.entry("b").hot.is_empty(),
			"actual prepared Waterworks owner available",90000): return {}
		handle = int(controller._cache.entry("b").hot.handle)
		var preparation: Dictionary = controller._prefetched_handles.get("b",{})
		for item: Dictionary in controller.metrics.prefetch_records:
			if str(item.operation_id)==str(preparation.get("operation_id","")): prep = item.duplicate(true)
		if not check(not prep.is_empty() and prep.status=="completed","actual preparation terminal receipt"): return {}
		if not await expedition_config({"prefetch":false}): return {}
		if not check(int(controller._cache.entry("b").hot.get("handle",0))==handle,
			"exact prepared owner remains after speculation disabled"): return {}
	if not check(frontier()==before and AreaClock.debt(controller.clock,"b")==0,"matched paused frontier"): return {}
	if not await route("b"): return {}
	var arrival: Dictionary = controller.metrics.operation_records.back().duplicate(true)
	if not check(arrival.kind=="travel" and arrival.target_area=="b" and arrival.status=="completed"
		and arrival.residency==("HOT" if prefetch else "COLD") and bool(arrival.prefetch_hit)==prefetch
		and int(arrival.native_ticks_executed)==0,"actual paired arrival tier and zero native debt"): return {}
	var decodes := int(arrival.io_after.native_deserializations)-int(arrival.io_before.native_deserializations)
	if not check(decodes==(0 if prefetch else 1),"actual paired native construction count"): return {}
	if prefetch and not check(int(controller._cache.entry("b").hot.get("handle",0))==handle,
		"exact prepared handle reused on arrival"): return {}
	if not check(frontier()==before,"arrival retains all exact native identities"): return {}
	var frame: Dictionary = {}
	for sample: Dictionary in samples:
		if sample.get("kind","")=="travel_post_ack_frame" and sample.get("operation_id","")==arrival.operation_id:
			frame=sample.duplicate(true)
	if graphical and not check(not frame.is_empty(),"actual post-ack framebuffer witness"): return {}
	if not await route("a"): return {}
	if not check(frontier()==before,"return preserves all native identities"): return {}
	return {"frontier":before,"arrival":arrival,"preparation":prep,"post_ack_frame":frame,"prepared_handle":handle}

func exercise_expedition_write() -> void:
	await super.exercise_expedition_write()
	if not failures.is_empty() or not check(not expected.is_empty(),"baseline expedition writer completed"): return
	phase("longer native progression and controlled Waterworks matrix")
	if not await route("b"): return
	if not await route("a"): return
	if not await expedition_config({"prefetch":false,"deferred":false,"background":false}): return
	var initial_game := int(controller.clock.game_ticks)
	var circuits := [["b","c","d","e","f","g","a"],["g","f","b","c","d","e","f","b","a"]]
	for circuit: Array in circuits:
		var before := int(controller.clock.game_ticks)
		var remaining := 60
		for attempt: int in 16:
			if remaining==0: break
			if not check(controller.request_ahead(remaining),"endurance Ahead admitted"): return
			if not await operation_finished("endurance native Ahead"): return
			var done := int(controller.operation.completed_ticks)
			if not check(done>0 and done<=remaining,"completed native future work bounded"): return
			remaining-=done
		if not check(remaining==0 and int(controller.clock.game_ticks)==before+60,"exact 60 additional ticks"): return
		for id: String in circuit:
			if not await route(id): return
			if not await expedition_pay_debt(id): return
			if not await verify_edits(id): return
		if not await save_current("endurance circuit durable"): return
		for id: String in AreaClock.EXPEDITION_IDS:
			if not check(AreaClock.debt(controller.clock,id)==0,"exact caught-up area "+id): return
	if not check(int(controller.clock.game_ticks)==initial_game+120,"two circuits add exactly 120 future native ticks"): return
	var pairs: Array[Dictionary] = []
	for index: int in 4:
		var order := [false,true] if index%2==0 else [true,false]
		var arms := {}
		for prefetch: bool in order:
			var arm := await waterworks_arm(prefetch)
			if arm.is_empty(): return
			arms["prepared" if prefetch else "control"]=arm
		if not check(arms.control.frontier==arms.prepared.frontier,"same-process paired arms begin with identical native state"): return
		var pair := {"pair":index,"order":"control-prepared" if not order[0] else "prepared-control",
			"control":arms.control,"prepared":arms.prepared}
		pairs.append(pair)
		print("GEN006_EXPEDITION_WATERWORKS_PAIR ",JSON.stringify(pair))
	write_json(output.path_join("expedition-waterworks-pairs.json"),{"schema":1,"process_id":OS.get_process_id(),
		"game_ticks":controller.clock.game_ticks,"pairs":pairs})
	if not await save_current("endurance final durable checkpoint"): return
	var final := frontier()
	expected = {"version":1,"session_id":controller.manifest.session_id,"clock":final.clock,"areas":final.areas}
	write_json(output.path_join("expected-expedition-reopen.json"),expected)
	await screenshot("endurance-write-final")

func exercise_expedition_crash() -> void:
	# The supervisor terminates the real engine, not a simulated error. Capture
	# a distinct newly edited cell in the actual source-durable transaction.
	var path := output.path_join("expected-expedition-reopen.json")
	var prior: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not check(prior is Dictionary and controller.active_area=="a" and crash_phase=="source_durable",
		"interruption resumes exact endurance writer source"): return
	# JSON restores numbers as floats. Dictionary equality is type-strict in
	# Godot, so validate the exact integer domain before canonicalizing only
	# the persisted tick representation; every hash and identity stays exact.
	if not check(prior.get("areas") is Dictionary and prior.areas.size()==AreaClock.EXPEDITION_IDS.size()
		and prior.areas.has_all(AreaClock.EXPEDITION_IDS),"pre-crash expected frontier has exactly seven areas"): return
	var expected_areas: Dictionary = prior.areas.duplicate(true)
	for id: String in AreaClock.EXPEDITION_IDS:
		if not check(expected_areas[id] is Dictionary and AreaClock._integer(expected_areas[id].get("completed_tick")),
			"pre-crash expected native tick is an exact bounded integer: "+id): return
		expected_areas[id].completed_tick=int(expected_areas[id].completed_tick)
	var before := frontier()
	if not check(before.clock==AreaClock.canonical(prior.clock) and before.areas==expected_areas,"pre-crash source equals writer frontier"): return
	var marker := Vector2i(480,450)
	if not check(await native_cell(marker)!=Setup.WALL,"new native marker changes an actual cell"): return
	if not check(bench.paint(marker,Setup.WALL),"new source edit admitted"): return
	if not await until(func() -> bool: return not worker.paint_state().get("legacy_busy",false),"new edit drains"): return
	if not check(await native_cell(marker)==Setup.WALL,"new source edit read back"): return
	controller.qualification_boundary_hook = func(boundary: String, receipt: Dictionary) -> int:
		if boundary!="source_durable": return 0
		var after := frontier()
		check(after.clock==before.clock and after.areas.a.physical_hash!=before.areas.a.physical_hash,
			"source durable boundary publishes the actual new paused edit")
		for id: String in AreaClock.EXPEDITION_IDS:
			if id!="a": check(after.areas[id]==before.areas[id],"unrelated area unchanged: "+id)
		var next := {"version":1,"session_id":controller.manifest.session_id,"clock":after.clock,
			"areas":after.areas,"crash_edit":[marker.x,marker.y]}
		write_json(path,next)
		receipt["pid"]=OS.get_process_id()
		receipt["before_native"]=before
		receipt["after_native"]=after
		write_json(output.path_join("crash-receipt-source_durable.json"),receipt)
		crash_boundary_seen=true
		print("GEN006_TRANSITION_CRASH_READY ",JSON.stringify({"pid":OS.get_process_id(),"phase":boundary,
			"revision":receipt.revision,"operation_id":receipt.operation_id}))
		return 5000
	if not check(controller.request_travel("b"),"actual travel admitted before abrupt process death"): return
	if not await until(func() -> bool: return crash_boundary_seen or not controller.busy,"actual source-durable boundary"): return
	await until(func() -> bool: return not controller.busy,"supervisor must terminate at bounded hold",15000)
	check(false,"external supervisor did not terminate actual process")

func exercise_expedition_reopen() -> void:
	await super.exercise_expedition_reopen()
	if not failures.is_empty(): return
	if not check(expected.has("crash_edit") and controller.active_area=="a","independent process reopens interrupted expedition"): return
	var marker := Vector2i(expected.crash_edit[0],expected.crash_edit[1])
	check(await native_cell(marker)==Setup.WALL,"new source-durable native edit survived abrupt termination and all reopened visits")
