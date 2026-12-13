extends SceneTree

# Narrow independent qualification. Uses the existing production authorities;
# no production source, catalogue, schema, clock or ownership rule is changed.
const Fixture = preload("res://tests/fixtures/persistent_area_native_fixture.gd")
const Contract = preload("res://scripts/microscenario_contract.gd")
const Cache = preload("res://scripts/persistent_area_cache.gd")
const Store = preload("res://scripts/persistent_area_store.gd")
const Clock = preload("res://scripts/persistent_area_clock.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Worker = preload("res://scripts/simulation_worker.gd")
var checks := 0
var failures: Array[String] = []
var events: Array = []
var worker: CyberSimulationWorker
var fixture: Dictionary
var output := ""
var runtime_path := ""
var runtime_sha := ""
var expected_native_sha := ""
var sources: Dictionary = {}
var serial := 0
var native_backend := false

func _initialize() -> void:
	var evidence := OS.get_environment("MATERIAL_RENAISSANCE_RAMCACHE_EVIDENCE_DIR")
	if evidence.is_empty():
		var campaign := OS.get_environment("MATERIAL_RENAISSANCE_EVIDENCE_DIR")
		evidence = campaign.path_join("ramcache") if not campaign.is_empty() else \
			ProjectSettings.globalize_path("user://material-renaissance-ramcache-"+Store.new_nonce())
	check(DirAccess.make_dir_recursive_absolute(evidence)==OK,"isolated evidence directory is writable")
	output = evidence.path_join("readback.json")
	var binary := "cybersand_native.windows.x86_64.dll" if OS.get_name()=="Windows" else "libcybersand_native.linux.x86_64.so"
	runtime_path = "res://addons/cybersand_native/bin/"+binary
	runtime_sha = FileAccess.get_sha256(runtime_path)
	expected_native_sha = OS.get_environment("MATERIAL_RENAISSANCE_EXPECTED_NATIVE_SHA256")
	ProjectSettings.set_setting("cybersand/native_worker_threads",1)
	for path: String in ["res://scripts/persistent_area_cache.gd","res://scripts/persistent_area_store.gd",
			"res://scripts/persistent_area_clock.gd","res://scripts/simulation_worker.gd",
			"res://scripts/persistent_area_worker_protocol.gd","res://scripts/microscenario_contract.gd",
			"res://tests/fixtures/persistent_area_native_fixture.gd","res://tests/material_renaissance_ramcache_test.gd"]:
		sources[path] = FileAccess.get_sha256(path)
	run.call_deferred()

func check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		failures.append(label)
		push_error("RENAISSANCE_RAMCACHE: "+label)
	return value

func definition() -> Dictionary:
	var d: Dictionary = Fixture.definition()
	d.presentation.title = "Renaissance all29 bounded residency fixture"
	d.rectangles = []
	# Separate closed 5x5 Chemical Glass chambers preserve all29 species while
	# real aging, movement, morphology and local state evolve for17 ticks.
	for id: int in range(132,161):
		var x := 20+(id-132)*16
		d.rectangles.append_array([x,64,5,5,71,x+1,65,3,3,0,x+2,66,1,1,id])
		if id==146: d.rectangles.append_array([x+3,66,1,1,147])
	# Retained ordinary physical witnesses, separate from the new-ID chambers.
	d.rectangles.append_array([24,128,120,1,1,24,110,1,18,1,143,110,1,18,1,
		32,120,16,8,3,60,110,12,10,2,96,120,8,8,7,98,116,4,4,6])
	return d

func create_fixture() -> Dictionary:
	var f: Dictionary = Fixture.create(1)
	if f.has("error"): return f
	var checked: Dictionary = Contract.validate(definition())
	if not checked.get("ok",false): return {"error":checked.get("error","")}
	f.checked = checked
	f.options.definition_hash = checked.hash
	var token := Fixture.prepare(f,f.options)
	if token<=0 or not f.bridge.commit_liquid_world(f.world,token):
		return {"error":f.bridge.get_last_error()}
	return f

func authoring(f: Dictionary) -> Dictionary:
	var setup: Dictionary = Setup.fresh(f.bridge.default_liquid_policy(),Vector2i(512,512))
	setup.edits = []
	var r: Array = f.checked.definition.rectangles
	for i: int in range(0,r.size(),5): setup.edits.append(r.slice(i,i+5))
	return {"setup":setup,"definition":f.checked.definition.duplicate(true),"generated_packet":{},
		"material_baseline":{},"camera":{"origin":Vector2i.ZERO,"view_size":Vector2i(512,512),"zoom":1.0,"mode":"overview"}}

func fence(f: Dictionary) -> Dictionary:
	return {"operation_id":Store.new_nonce(),"source_area":"a",
		"world_generation":int(f.world.get_liquid_policy_session_generation()),
		"mutation_generation":int(f.world.get_revision()),"completed_tick":int(f.world.get_tick_index()),
		"physical_hash":str(f.world.get_physical_state_hash())}

func capture(f: Dictionary) -> Dictionary:
	var c: Dictionary = f.bridge.capture_workbench_continuation(f.world)
	check(not c.is_empty(),"actual native complete continuation capture: "+str(f.bridge.get_last_error()))
	return c

func sample_new_cells(f: Dictionary, label: String) -> Array:
	var samples: Array = []
	for id: int in range(132,161):
		var x := 20+(id-132)*16
		var count := 0
		for px: int in range(x+1,x+4):
			for py: int in range(65,68):
				if f.world.stored_material_at(px,py)==id: count += 1
		check(count>0,label+": new material remains present "+str(id))
		var found := false
		for px: int in range(x+1,x+4):
			for py: int in range(65,68):
				if found or f.world.stored_material_at(px,py)!=id: continue
				var cell: Dictionary = f.bridge.inspect_material_lab_cell(f.world,Vector2i(px,py))
				check(cell.get("ok",false),label+": actual compact-state inspection "+str(id))
				samples.append({"material":id,"x":px,"y":py,"state_a":cell.get("state_a",-1),
					"state_b":cell.get("state_b",-1),"temperature":cell.get("stored_temperature_raw",-1),"chamber_count":count})
				found = true
		check(found,label+": material stays in its separate chamber "+str(id))
	return samples

func native_receipt(f: Dictionary, area: String) -> Dictionary:
	for entry: Dictionary in f.bridge.resident_status(f.world).get("entries",[]):
		if entry.identity.area_id==area: return entry
	return {}

func native_identity(manifest: Dictionary, area: String, source: String) -> Dictionary:
	return {"session_id":manifest.session_id,"area_id":area,"incarnation":manifest.areas[area].incarnation,
		"runtime_sha256":runtime_sha,"authored_source_sha256":source}

func hot_switch(f: Dictionary, cache: RefCounted, area: String, expected: PackedByteArray) -> bool:
	var before: Dictionary = f.bridge.resident_status(f.world)
	serial += 1
	var moved: Dictionary = f.bridge.resident_activate(f.world,native_receipt(f,area),before.active,"renaissance-hot-%d" % serial)
	if not check(moved.get("ok",false),"real HOT native handoff to "+area+": "+str(moved.get("error",""))): return false
	var after: Dictionary = f.bridge.resident_status(f.world)
	for key: String in ["source_constructions","native_restorations","captures"]:
		check(before.counters[key]==after.counters[key],"HOT handoff performs zero "+key)
	check(moved.native_deserializations==0 and moved.source_constructions==0 and moved.checkpoint_captures==0,
		"HOT handoff receipt excludes rebuild, restoration and checkpoint capture")
	check(f.bridge.export_physical_state(f.world)==expected,"HOT handoff retains every serialized native state byte")
	for id: String in ["a","b"]:
		var current := native_receipt(f,id)
		check(cache.refresh_hot(id,current,int(current.mutation_generation)).get("ok",false),"real native receipt refreshes Godot ledger "+id)
	check(cache.set_active(area).get("ok",false),"Godot ledger activates actual retained native handle")
	events.append({"stage":"HOT","area":area,"active":after.active,"before_counters":before.counters,"after_counters":after.counters,
		"physical_sha256":Store.digest(expected)})
	return true

func native_cache_boundary() -> bool:
	var a := create_fixture()
	if not check(not a.has("error"),"small source-qualified all29 fixture constructs: "+str(a.get("error",""))): return false
	var initial := capture(a)
	if initial.is_empty(): return false
	var authored := authoring(a)
	check(Store._authoring_error(authored).is_empty(),"complete authored new-ID source passes existing Store validation")
	var store := Store.new()
	var profile := output.get_base_dir().path_join("profile-"+Store.new_nonce())
	var opened: Dictionary = store.open_profile(profile,"renaissance-ramcache","renaissance-native:"+runtime_sha)
	if not check(opened.get("ok",false) and opened.fresh,"real isolated persistent store opens"): return false
	var updates := {}
	for area: String in Clock.AREA_IDS:
		updates[area] = {"capture":initial,"authoring":authored,"incarnation":Store.new_nonce(),"mutation_generation":int(a.world.get_revision())}
	var owner_fence := fence(a)
	var staged: Dictionary = store.prepare_commit({"active_area":"a","clock":Clock.fresh()},updates,0,Store.new_nonce(),owner_fence)
	if not check(staged.get("ok",false),"actual all29 checkpoint payloads stage: "+str(staged.get("error",""))): store.close_profile(); return false
	var published: Dictionary = store.commit_prepared(staged.receipt,owner_fence)
	if not check(published.get("ok",false),"actual source-bound persistent manifest commits"): store.close_profile(); return false
	var manifest: Dictionary = store.current_manifest()
	var cache := Cache.new()
	check(cache.open(manifest,Cache.DEFAULT_BUDGET_BYTES).get("ok",false),"Godot RAMCACHE opens the real persisted manifest within its existing default budget")
	var admit_a: Dictionary = a.bridge.resident_admit(a.world,native_identity(manifest,"a",a.checked.hash))
	if not check(admit_a.get("ok",false),"native active A receives real unique HOT handle"): store.close_profile(); return false
	native_backend = true
	check(cache.admit_hot("a",admit_a.receipt,authored,int(admit_a.receipt.mutation_generation)).get("ok",false),"Godot cache admits actual native A receipt")
	check(cache.set_active("a").get("ok",false),"Godot cache pins actual active A")
	var b := create_fixture()
	if not check(not b.has("error"),"independent native B constructs"): store.close_profile(); return false
	var admit_b: Dictionary = b.bridge.resident_admit(b.world,native_identity(manifest,"b",b.checked.hash))
	var imported: Dictionary = a.bridge.resident_import(a.world,b.world,admit_b.receipt)
	if not check(imported.get("ok",false) and imported.get("candidate_consumed",false),"native registry consumes one unique independent B owner"): store.close_profile(); return false
	check(b.bridge.resident_status(b.world).entries.is_empty(),"spent private B adapter retains no native allocation")
	check(cache.admit_hot("b",imported.receipt,authored,int(imported.receipt.mutation_generation)).get("ok",false),"Godot cache admits actual inactive B receipt")
	for i: int in 17: check(a.world.simulation_tick(),"actual all29 native aging tick")
	var evolved := capture(a)
	var evolved_receipt := native_receipt(a,"a")
	var samples := sample_new_cells(a,"evolved A")
	if not check(samples.size()==29,"all29 actual compact-state samples are available"): store.close_profile(); return false
	check(evolved.bytes!=initial.bytes and evolved.completed_tick==17,"real state evolves before retention")
	check(cache.refresh_hot("a",evolved_receipt,int(evolved_receipt.mutation_generation)).get("ok",false),"actual evolved A advances the Godot ledger")
	check(not cache.refresh_hot("a",admit_a.receipt,int(admit_a.receipt.mutation_generation)).get("ok",true),"Godot ledger rejects the stale pre-evolution owner receipt")
	var rejected: Dictionary = a.bridge.resident_activate(a.world,native_receipt(a,"b"),admit_a.receipt,"stale-evolved-owner")
	check(not rejected.get("ok",true) and a.bridge.export_physical_state(a.world)==evolved.bytes,"stale native active owner cannot replace or rewind evolved all29 state")
	var advanced_clock: Dictionary = Clock.active(manifest.clock,"a",17)
	owner_fence = fence(a)
	staged = store.prepare_commit({"active_area":"a","clock":advanced_clock.clock},
		{"a":{"capture":evolved,"authoring":authored,"incarnation":manifest.areas.a.incarnation,"mutation_generation":int(evolved_receipt.mutation_generation)}},
		int(manifest.revision),Store.new_nonce(),owner_fence)
	if not check(staged.get("ok",false),"evolved full state and actual native clock stage together: "+str(staged.get("error",""))): store.close_profile(); return false
	check(store.commit_prepared(staged.receipt,owner_fence).get("ok",false),"evolved all29 checkpoint atomically publishes")
	manifest = store.current_manifest()
	check(cache.durable_ack(manifest).get("ok",false),"Godot cache acknowledges exact evolved durable identity")
	if not hot_switch(a,cache,"b",initial.bytes) or not hot_switch(a,cache,"a",evolved.bytes) or not hot_switch(a,cache,"b",initial.bytes): store.close_profile(); return false
	var old_a := native_receipt(a,"a")
	var warm: Dictionary = a.bridge.resident_capture(a.world,old_a)
	check(warm.get("ok",false) and warm.capsule.bytes==evolved.bytes,"inactive actual A capture retains exact evolved compact state")
	check(cache.retain_warm("a",warm.capsule,authored,int(old_a.mutation_generation),manifest.areas.a.incarnation).get("ok",false),"real all29 native capsule crosses Godot WARM admission")
	var corrupted: Dictionary = warm.capsule.duplicate(true)
	corrupted.bytes[corrupted.bytes.size()-1] = int(corrupted.bytes[corrupted.bytes.size()-1]) ^ 1
	check(not cache.retain_warm("a",corrupted,authored,int(old_a.mutation_generation),manifest.areas.a.incarnation).get("ok",true),"WARM boundary refuses altered native bytes with stale digest")
	check(cache.entry("a").capture.bytes==evolved.bytes,"failed WARM admission preserves the authoritative good capsule")
	check(a.bridge.resident_release(a.world,old_a).get("ok",false),"inactive HOT A releases its actual native allocation")
	check(cache.complete_eviction("a",int(old_a.resident_generation),int(old_a.handle),true).get("ok",false),"Godot ledger acknowledges native HOT-to-WARM release")
	check(cache.entry("a").residency=="WARM" and cache.entry("a").hot.is_empty() and native_receipt(a,"a").is_empty(),"WARM retains bytes and authoring without claiming a native handle")
	check(not a.bridge.resident_release(a.world,old_a).get("ok",true),"retired HOT owner cannot release twice")
	check(not cache.admit_hot("a",old_a,authored,int(old_a.mutation_generation)).get("ok",true),"released stale handle cannot be reclassified HOT")
	store.close_profile()
	store = Store.new()
	var reopened: Dictionary = store.open_profile(profile,"renaissance-ramcache","renaissance-native:"+runtime_sha)
	check(reopened.get("ok",false) and not reopened.fresh,"existing native filesystem Store reopens source-bound checkpoints")
	var loaded: Dictionary = store.read_area("a")
	if not check(loaded.get("ok",false) and loaded.capture.bytes==evolved.bytes,"Godot durable decode preserves exact all29 WARM bytes"): store.close_profile(); return false
	var retained_b: PackedByteArray = a.bridge.export_physical_state(a.world)
	var token := Fixture.prepare(a,Fixture.restore_options(a,cache.entry("a").capture,"renaissance-warm-restore"))
	if not check(token>0,"actual WARM bytes prepare a private native restoration: "+str(a.bridge.get_last_error())): store.close_profile(); return false
	check(a.bridge.export_physical_state(a.world)==retained_b,"private WARM reconstruction does not replace active B early")
	var prepared: Dictionary = a.bridge.capture_prepared_workbench_continuation(a.world,token)
	check(prepared.bytes==evolved.bytes and prepared.physical_hash==evolved.physical_hash,"WARM reconstructed complete native bytes and physical hash are exact")
	check(a.bridge.commit_liquid_world(a.world,token),"one-use native WARM restoration commits")
	check(not a.bridge.commit_liquid_world(a.world,token),"spent WARM restoration token refuses reuse")
	var new_a: Dictionary = a.bridge.resident_admit(a.world,native_identity(manifest,"a",a.checked.hash))
	check(new_a.get("ok",false) and new_a.receipt.handle!=old_a.handle,"restored WARM A receives a fresh real native handle")
	check(cache.admit_hot("a",new_a.receipt,authored,int(old_a.mutation_generation)).get("ok",false),"Godot ledger admits fresh restored handle against retained source and edit fence")
	check(cache.set_active("a").get("ok",false),"restored real A becomes cache-active")
	check(sample_new_cells(a,"WARM restored A")==samples,"all29 actual material identities, compact a/b, temperatures and counts survive WARM")
	check(a.bridge.export_physical_state(a.world)==evolved.bytes,"complete restored A remains byte exact after read-only inspection")
	events.append({"stage":"WARM","source_sha256":a.checked.hash,"native_sha256":runtime_sha,
		"capsule_sha256":evolved.sha256,"physical_hash":evolved.physical_hash,"completed_tick":evolved.completed_tick,
		"old_handle":old_a.handle,"fresh_handle":new_a.receipt.handle,"samples":samples,"profile":profile,
		"cache":cache.status(),"source_stale_refusal":rejected.get("error","")})
	store.close_profile()
	return failures.is_empty()

func wait_for(predicate: Callable, milliseconds := 30000) -> bool:
	var deadline := Time.get_ticks_msec()+milliseconds
	while Time.get_ticks_msec()<deadline:
		if predicate.call(): return true
		await process_frame
	return false

func installed(request_serial: int) -> bool:
	var snap: CyberSimulationSnapshot = worker.take_latest_snapshot(0)
	return snap!=null and int(snap.lab_context.get("scenario_request_serial",-1))==request_serial and bool(snap.lab_context.get("scenario_request_applied",false))

func request(kind: String, operation: String, extra: Dictionary = {}) -> Dictionary:
	var command := extra.duplicate(true)
	command.kind = kind
	command.operation_id = operation
	var accepted: Dictionary = worker.persistent_request(command)
	if not accepted.get("ok",false): return accepted
	var token := int(accepted.token)
	if not await wait_for(func() -> bool: return worker.persistent_poll(token).get("status","")!="pending"):
		return {"ok":false,"error":"bounded worker-owner wait expired"}
	return worker.persistent_poll(token)

func command(d: Dictionary, number: int, options: Dictionary) -> Dictionary:
	return {"scenario_reset":d,"scenario_request_serial":number,"scenario_mode":"Inspect",
		"sampled_character_enabled":false,"runtime_enclosure_recovery_enabled":false,"exploratory_actor_definitions":[],
		"liquid_policy":fixture.bridge.default_liquid_policy(),"controlled_liquid_setup":options}

func worker_identity(area: String, source: String) -> Dictionary:
	return {"session_id":"1".repeat(32),"area_id":area,"incarnation":area.repeat(32),"runtime_sha256":runtime_sha,"authored_source_sha256":source}

func worker_boundary() -> bool:
	fixture = create_fixture()
	if not check(not fixture.has("error"),"worker-owner fixture constructs"): return false
	worker = Worker.new(false)
	worker.set_physical_actor_epoch(29)
	worker.set_frame_state(0,false,true,Vector2i(256,256),Vector2i.ZERO,Vector2i(512,512),0,0,true,false,true)
	if not check(worker.start_worker(Vector2(24,222))==OK,"real exclusive native simulation worker starts"): return false
	worker.queue_lab(command(fixture.checked.definition,1,fixture.options))
	if not check(await wait_for(func() -> bool: return installed(1)),"worker installs actual all29 source"): return false
	var op := "3".repeat(32)
	var frozen: Dictionary = await request("capture",op)
	if not check(frozen.get("ok",false),"real worker acquires exclusive native capture lease"): return false
	var completed := 0
	while completed<17:
		var advanced: Dictionary = await request("advance_active",op,{"max_ticks":17-completed,"max_us":100000})
		if not check(advanced.get("ok",false) and int(advanced.result.completed_ticks)>0,
				"exclusive worker completes a real bounded aging slice"): return false
		completed += int(advanced.result.completed_ticks)
	check(completed==17,"exclusive worker completes exactly17 actual aging ticks")
	var admitted: Dictionary = await request("resident_bind",op,{"identity":worker_identity("a",fixture.checked.hash)})
	if not check(admitted.get("ok",false),"worker binds actual evolved A native HOT ownership"): return false
	var kept_a: Dictionary = await request("resident_capture",op,{"receipt":admitted.result.receipt})
	if not check(kept_a.get("ok",false),"worker retains complete evolved A capsule for exact comparison"): return false
	var d_b := definition()
	d_b.rectangles.append_array([18,18,1,1,58])
	var checked_b: Dictionary = Contract.validate(d_b)
	var options_b: Dictionary = fixture.options.duplicate(true)
	options_b.definition_hash = checked_b.hash
	options_b.persistent_operation_id = op
	options_b.persistent_stage = true
	worker.queue_lab(command(checked_b.definition,2,options_b))
	var ready := false
	for i: int in 100:
		var pending: Dictionary = await request("status",op)
		if pending.get("ok",false) and pending.result.get("prepared",false): ready = true; break
		await process_frame
	if not check(ready,"worker privately stages independently sourced B with all29 IDs"): return false
	if not check((await request("commit",op)).get("ok",false),"ordinary prepared owner commits B"): return false
	if not check(await wait_for(func() -> bool: return installed(2)),"worker acknowledges B installation"): return false
	if not check((await request("resident_bind",op,{"identity":worker_identity("b",checked_b.hash)})).get("ok",false),"worker binds distinct source B native handle"): return false
	var state: Dictionary = await request("resident_status",op)
	var active_b: Dictionary = state.result.active
	var inactive_a: Dictionary = state.result.inactive[0]
	var kept_b: Dictionary = await request("resident_capture",op,{"receipt":active_b})
	var generation := int(state.result.owner_fence.world_generation)
	var handoff := {"operation_id":op,"target_receipt":inactive_a,"serial":3,"expected_generation":generation}
	var stale := handoff.duplicate(true)
	stale.serial = 2
	check(not worker.persistent_stage_resident_handoff(stale).get("ok",true),"stale Main serial cannot stage an all29 HOT owner")
	stale = handoff.duplicate(true)
	stale.expected_generation = generation-1
	check(not worker.persistent_stage_resident_handoff(stale).get("ok",true),"stale World generation cannot stage an all29 HOT owner")
	var old_ticket: Dictionary = worker.persistent_stage_resident_handoff(handoff)
	check(old_ticket.get("ok",false),"fresh Main handoff receives an actual one-use worker ticket")
	check((await request("release",op)).get("ok",false),"departing exclusive operation releases its ownership lease")
	var next_op := "4".repeat(32)
	if not check((await request("freeze",next_op,{"expected_generation":generation})).get("ok",false),"new owner lease freezes the unchanged B World"): return false
	var activate := {"target_receipt":inactive_a,"active_receipt":active_b,"serial":3,"expected_generation":generation,"worker_ticket":old_ticket.get("ticket",0)}
	var denied: Dictionary = await request("activate_resident",next_op,activate)
	check(not denied.get("ok",true),"old operation ticket cannot cross the new owner lease")
	check(not (await request("resident_status",op)).get("ok",true),"stale owner operation cannot issue commands during the new lease")
	var unchanged_b: Dictionary = await request("resident_capture",next_op,{"receipt":active_b})
	check(unchanged_b.get("ok",false) and unchanged_b.result.capsule.bytes==kept_b.result.capsule.bytes,"stale-owner refusals preserve complete actual B state")
	handoff.operation_id = next_op
	var fresh_ticket: Dictionary = worker.persistent_stage_resident_handoff(handoff)
	activate.worker_ticket = fresh_ticket.get("ticket",0)
	var before: Dictionary = (await request("resident_status",next_op)).result
	if not check((await request("activate_resident",next_op,activate)).get("ok",false),"fresh source-fenced worker ticket activates retained actual A"): return false
	check(await wait_for(func() -> bool: return installed(3)),"HOT worker handoff publishes its new Main acknowledgement")
	var after: Dictionary = (await request("resident_status",next_op)).result
	for key: String in ["source_constructions","native_restorations","captures"]:
		check(before.counters[key]==after.counters[key],"actual worker HOT handoff performs zero "+key)
	var returned: Dictionary = await request("resident_capture",next_op,{"receipt":after.active})
	check(returned.get("ok",false) and returned.result.capsule.bytes==kept_a.result.capsule.bytes,"all compact physical state survives actual worker A-to-B-to-A ownership")
	check(not (await request("activate_resident",next_op,activate)).get("ok",true),"used worker HOT handoff ticket cannot activate twice")
	check((await request("release",next_op)).get("ok",false),"successful worker owner lease releases cleanly")
	worker.stop_worker()
	worker = null
	var token := Fixture.prepare(fixture,Fixture.restore_options(fixture,returned.result.capsule,"worker-output-readback"))
	check(token>0 and fixture.bridge.commit_liquid_world(fixture.world,token),"worker capsule reconstructs through the actual bounded native continuation API")
	var samples := sample_new_cells(fixture,"worker-owned returned A")
	events.append({"stage":"WORKER_HOT","before_counters":before.counters,"after_counters":after.counters,
		"source_a":fixture.checked.hash,"source_b":checked_b.hash,"completed_tick":returned.result.capsule.completed_tick,
		"capsule_sha256":returned.result.capsule.sha256,"active_receipt":after.active,"samples":samples,
		"stale_ticket_error":denied.get("error","")})
	return true

func run() -> void:
	check(Engine.get_version_info().string=="4.7-stable (official)","exact pinned Godot4.7 runtime")
	var exact_runtime := check(OS.get_name() in ["Linux","Windows"] and Store._hex(expected_native_sha,64) \
		and runtime_sha==expected_native_sha,"actual target-platform native runtime matches the custody-provided candidate SHA256")
	if exact_runtime and check(ClassDB.class_has_method(&"CyberDemoBridge",&"resident_activate"),"actual native residency API is available") \
			and native_cache_boundary(): await worker_boundary()
	if worker!=null: worker.stop_worker()
	for path: String in sources: check(FileAccess.get_sha256(path)==sources[path],"production source remains unchanged: "+path)
	check(FileAccess.get_sha256(runtime_path)==runtime_sha,"native runtime remains unchanged")
	var result := {"schema":"cybersand.material-renaissance.ramcache","schema_version":1,
		"status":"passed" if failures.is_empty() else "failed","checks":checks,"failures":failures,
		"native_backend":native_backend,
		"native_sha256":runtime_sha,"expected_native_sha256":expected_native_sha,
		"godot":Engine.get_version_info().string,"display":DisplayServer.get_name(),"os":OS.get_name(),
		"sources":sources,"events":events,"configured_workers":1,"extent":[512,512],
		"scope":"Actual GDScript RAMCACHE ledger, native HOT registry, current filesystem Store and private WARM restoration, plus real simulation-worker owner lease and Main handoff tickets. All29 IDs; no production changes.",
		"excluded":["Graphical rendering or physical-owner acceptance","1024x512 showcase persistence","Actorful or other unsupported persistent families","Cross-process HOT residency","Godot worker4 parity; separate native proof owns that scope"]}
	if not output.is_empty():
		var file := FileAccess.open(output,FileAccess.WRITE)
		if file!=null: file.store_string(JSON.stringify(result,"\t")+"\n")
		else:
			check(false,"native readback evidence is writable")
			result.status = "failed"
			result.checks = checks
	print("MATERIAL_RENAISSANCE_RAMCACHE_RESULT ",JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)
