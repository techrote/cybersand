extends "res://tests/test_persistent_area_prefetch_concurrency.gd"

# Deliberately enqueue real native authoring immediately before freeze. This
# exercises the retry branch; no worker flags, generations or ticks are forged.
func run() -> void:
	fixture = Fixture.create()
	if not check(not fixture.has("error"),"control actual native fixture constructs"): finish(); return
	worker = Worker.new(false)
	worker.set_physical_actor_epoch(31)
	set_paused(true)
	if not check(worker.start_worker(Vector2(24,222))==OK,"control actual owner thread starts"): finish(); return
	worker.queue_lab(command(fixture.checked.definition,1,fixture.options))
	if not check(await wait_for(func() -> bool: return installed(1)),"control actual A installs"): finish(); return
	var lease := "3".repeat(32)
	var captured := await request("capture",lease)
	if not check(captured.get("ok",false),"control source captures"): finish(); return
	original = captured.result.capsule
	var bound := await request("resident_bind",lease,{"identity":identity("a",fixture.checked.hash)})
	if not check(bound.get("ok",false),"control resident owner binds"): finish(); return
	native_bound = int(bound.result.receipt.native_reservation_bytes)
	authoring = {"setup":Setup.fresh(fixture.bridge.default_liquid_policy(),Vector2i(512,512)),
		"definition":fixture.checked.definition,"generated_packet":{},"material_baseline":{},
		"camera":{"origin":Vector2i.ZERO,"view_size":Vector2i(512,512),"zoom":1.0,"mode":"overview"}}
	if not check((await request("release",lease)).get("ok",false),"control initial owner releases"): finish(); return
	set_paused(false)
	if not check(await tick_at_least(4),"control A advances actual native ticks"): finish(); return
	var started_before := int(worker.persistent_prefetch_poll(0).private_preparations_started)
	var admitted: Dictionary = worker.persistent_prefetch_request(prediction("c","a".repeat(32),0))
	if not check(admitted.get("ok",false),"control actual private preparation admits"): finish(); return
	var token := int(admitted.token)
	if not check(await wait_for(func() -> bool: return int(worker.persistent_prefetch_poll(token).private_preparations_started)==started_before+1),
		"control separate native preparation really starts"): finish(); return
	var generation := int(worker.paint_state().generation)
	var before: Dictionary = worker.paint_state()
	for index: int in 64: worker.queue_paint(80+index%8,60+index/8,8,58)
	lease = "b".repeat(32)
	var observed := await freeze_after_owner_drain(lease,generation)
	observed.merge({"phase":"deliberate-real-authoring-drain","before":before,
		"after":worker.paint_state(),"queued_real_paints":64})
	events.append(observed)
	print("RAMCACHE_PREFETCH_FREEZE ",JSON.stringify(observed))
	if not check(observed.receipt.get("ok",false),"control same-generation freeze completes: "+str(observed)): finish(); return
	check(observed.attempts>1 and observed.refusal_count>0,"control observes actual multiple admission attempts")
	for refused: Dictionary in observed.refusal_samples:
		check(not refused.get("ok",true) and refused.get("retryable",false)
			and refused.get("error","")=="Wait for authoring completion before persistent capture.",
			"every retry follows real authoring refusal")
	check(int(observed.receipt.result.world_generation)==generation
		and observed.receipt.operation_id==lease and observed.token>0,
		"retries retain actual generation, operation and one admitted token")
	check(worker.persistent_prefetch_cancel(token),"control exact private token cancels")
	var cancelled := await await_prediction(token)
	check(cancelled.get("ok",false) and cancelled.get("status","")=="cancelled","control private owner retires")
	set_paused(true)
	check((await request("release",lease)).get("ok",false),"control freeze lease releases")
	captured = await request("capture",lease)
	if not check(captured.get("ok",false),"control drained native source captures"): finish(); return
	var final_a: Dictionary = captured.result.capsule
	var restored := Fixture.prepare(fixture,Fixture.restore_options(fixture,final_a,Store.new_nonce()))
	check(restored>0 and fixture.bridge.commit_liquid_world(fixture.world,restored),"control exact native capture restores independently")
	check(fixture.world.material_at(80,60)==58,"real queued authoring survives freeze and exact capture")
	check((await request("release",lease)).get("ok",false),"control final owner lease retires")
	finish()
