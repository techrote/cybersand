extends "res://tests/material_renaissance_ramcache_test.gd"

# Successor-only native continuation proof. Reuse the qualified Store/Cache,
# owner-fence, fixture and HOT handoff helpers without changing the predecessor.
# This probe deliberately excludes the separate simulation-worker ticket matrix.
const EVOLUTION_TICKS := 17
const CONTINUATION_TICKS := 32
const LABORATORY_REGIONS := {
	161: Rect2i(31,78,3,6),
	162: Rect2i(71,80,3,2),
	163: Rect2i(121,80,1,1),
	164: Rect2i(159,79,83,5),
	165: Rect2i(280,80,24,1),
	166: Rect2i(360,80,40,1),
}

func _initialize() -> void:
	var evidence := OS.get_environment("MATERIAL_RENAISSANCE_002_RAMCACHE_EVIDENCE_DIR")
	if evidence.is_empty():
		evidence = ProjectSettings.globalize_path("user://material-renaissance-002-ramcache-"+Store.new_nonce())
	check(DirAccess.make_dir_recursive_absolute(evidence)==OK,"isolated successor evidence directory is writable")
	output = evidence.path_join("readback.json")
	var binary := "cybersand_native.windows.x86_64.dll" if OS.get_name()=="Windows" else "libcybersand_native.linux.x86_64.so"
	runtime_path = "res://addons/cybersand_native/bin/"+binary
	runtime_sha = FileAccess.get_sha256(runtime_path)
	expected_native_sha = OS.get_environment("MATERIAL_RENAISSANCE_EXPECTED_NATIVE_SHA256")
	ProjectSettings.set_setting("cybersand/native_worker_threads",1)
	for path: String in ["res://scripts/persistent_area_cache.gd","res://scripts/persistent_area_store.gd",
			"res://scripts/persistent_area_clock.gd","res://scripts/microscenario_contract.gd",
			"res://tests/fixtures/persistent_area_native_fixture.gd","res://tests/material_renaissance_ramcache_test.gd",
			"res://tests/material_renaissance_002_ramcache_test.gd"]:
		sources[path] = FileAccess.get_sha256(path)
	run.call_deferred()

func definition() -> Dictionary:
	var d: Dictionary = Fixture.definition()
	d.presentation.title = "Renaissance laboratory compact-state residency fixture"
	# Ordinary authored rectangles only: compact state must arise from real ticks.
	d.rectangles = [
		30,77,5,8,71, 31,78,3,6,0, 32,79,1,1,161,
		70,79,5,5,71, 71,80,3,2,0, 71,81,1,1,71, 72,81,1,1,162, 73,81,1,1,16,
		120,79,3,3,71, 121,80,1,1,163,
		160,81,80,2,71, 160,80,1,1,164,
		280,80,24,1,165, 279,80,1,1,147,
		360,80,40,1,166, 358,80,1,1,71, 358,81,3,1,71, 359,80,1,1,139,
	]
	return d

func sample_new_cells(f: Dictionary, label: String) -> Array:
	var samples: Array = []
	for id: int in range(161,167):
		var region: Rect2i = LABORATORY_REGIONS[id]
		var count := 0
		var resource := 0
		var sample: Dictionary = {}
		for y: int in range(region.position.y,region.end.y):
			for x: int in range(region.position.x,region.end.x):
				if int(f.world.stored_material_at(x,y))!=id: continue
				count += 1
				var cell: Dictionary = f.bridge.inspect_material_lab_cell(f.world,Vector2i(x,y))
				if not check(cell.get("ok",false),label+": actual compact-state inspection "+str(id)): continue
				var a := int(cell.get("state_a",-1))
				var b := int(cell.get("state_b",-1))
				resource += a
				var wanted := true
				if id==162 or id==166: wanted = a>0
				elif id==163: wanted = a>0 and b>0 and b<96
				elif id==164: wanted = a>0 and a<96
				elif id==165: wanted = a==0 and (b&128)!=0
				if sample.is_empty() and wanted:
					sample = {"material":id,"x":x,"y":y,"state_a":a,"state_b":b,
						"temperature":cell.get("stored_temperature_raw",-1)}
		check(count>0,label+": experimental identity remains present "+str(id))
		if check(not sample.is_empty(),label+": actual evolved state witnessed "+str(id)):
			sample["count"] = count
			sample["total_state_a"] = resource
			samples.append(sample)
	check(int(f.world.stored_material_at(73,81))==0,label+": occupied pore consumed its one real Oil cell")
	check(int(f.world.stored_material_at(359,80))==140,label+": routed packet consumed its one real Feed pellet")
	check(int(f.world.stored_material_at(160,80))==145,label+": finite Weaver deposited real Scar Tissue")
	check(int(f.world.stored_material_at(32,79))==0,label+": Crystal Solution moved through the ordinary liquid owner")
	return samples

func laboratory_cache_boundary() -> bool:
	var a := create_fixture()
	if not check(not a.has("error"),"six-identity native fixture constructs: "+str(a.get("error",""))): return false
	var initial := capture(a)
	if initial.is_empty(): return false
	var authored := authoring(a)
	if not check(Store._authoring_error(authored).is_empty(),"all six IDs pass ordinary authored Store validation"): return false
	var store := Store.new()
	var profile := output.get_base_dir().path_join("profile-"+Store.new_nonce())
	var opened: Dictionary = store.open_profile(profile,"renaissance-002-ramcache","renaissance-native:"+runtime_sha)
	if not check(opened.get("ok",false) and opened.fresh,"isolated native persistent Store opens"): return false
	var updates := {}
	for area: String in Clock.AREA_IDS:
		updates[area] = {"capture":initial,"authoring":authored,"incarnation":Store.new_nonce(),"mutation_generation":int(a.world.get_revision())}
	var owner_fence := fence(a)
	var staged: Dictionary = store.prepare_commit({"active_area":"a","clock":Clock.fresh()},updates,0,Store.new_nonce(),owner_fence)
	if not check(staged.get("ok",false),"real initial six-identity checkpoints stage: "+str(staged.get("error",""))): store.close_profile(); return false
	if not check(store.commit_prepared(staged.receipt,owner_fence).get("ok",false),"initial native checkpoints commit"): store.close_profile(); return false
	var manifest: Dictionary = store.current_manifest()
	var cache := Cache.new()
	if not check(cache.open(manifest,Cache.DEFAULT_BUDGET_BYTES).get("ok",false),"existing RAMCACHE opens within its unchanged budget"): store.close_profile(); return false
	var admit_a: Dictionary = a.bridge.resident_admit(a.world,native_identity(manifest,"a",a.checked.hash))
	if not check(admit_a.get("ok",false),"A acquires an actual native HOT handle"): store.close_profile(); return false
	native_backend = true
	check(cache.admit_hot("a",admit_a.receipt,authored,int(admit_a.receipt.mutation_generation)).get("ok",false),"Godot ledger admits actual A handle")
	check(cache.set_active("a").get("ok",false),"Godot ledger pins actual A")
	var b := create_fixture()
	if not check(not b.has("error"),"independent six-identity B constructs"): store.close_profile(); return false
	var admit_b: Dictionary = b.bridge.resident_admit(b.world,native_identity(manifest,"b",b.checked.hash))
	if not check(admit_b.get("ok",false),"B acquires an independent native HOT handle"): store.close_profile(); return false
	var imported: Dictionary = a.bridge.resident_import(a.world,b.world,admit_b.receipt)
	if not check(imported.get("ok",false) and imported.get("candidate_consumed",false),"native registry consumes the unique B owner"): store.close_profile(); return false
	check(b.bridge.resident_status(b.world).entries.is_empty(),"spent B adapter retains no native allocation")
	check(cache.admit_hot("b",imported.receipt,authored,int(imported.receipt.mutation_generation)).get("ok",false),"Godot ledger admits inactive B")
	for tick: int in EVOLUTION_TICKS: check(a.world.simulation_tick(),"real experimental evolution tick")
	var evolved := capture(a)
	var samples := sample_new_cells(a,"evolved A")
	if not check(samples.size()==6 and evolved.completed_tick==EVOLUTION_TICKS and evolved.bytes!=initial.bytes,
			"all six evolved identities and compact states exist before retention"): store.close_profile(); return false
	var evolved_receipt := native_receipt(a,"a")
	check(cache.refresh_hot("a",evolved_receipt,int(evolved_receipt.mutation_generation)).get("ok",false),"actual evolution advances the HOT ledger")
	var advanced_clock: Dictionary = Clock.active(manifest.clock,"a",EVOLUTION_TICKS)
	owner_fence = fence(a)
	staged = store.prepare_commit({"active_area":"a","clock":advanced_clock.clock},
		{"a":{"capture":evolved,"authoring":authored,"incarnation":manifest.areas.a.incarnation,"mutation_generation":int(evolved_receipt.mutation_generation)}},
		int(manifest.revision),Store.new_nonce(),owner_fence)
	if not check(staged.get("ok",false),"evolved compact states and admitted clock stage together: "+str(staged.get("error",""))): store.close_profile(); return false
	if not check(store.commit_prepared(staged.receipt,owner_fence).get("ok",false),"evolved native checkpoint commits"): store.close_profile(); return false
	manifest = store.current_manifest()
	check(cache.durable_ack(manifest).get("ok",false),"RAMCACHE acknowledges the exact evolved durable identity")
	if not hot_switch(a,cache,"b",initial.bytes) or not hot_switch(a,cache,"a",evolved.bytes): store.close_profile(); return false
	check(sample_new_cells(a,"HOT returned A")==samples,"HOT return preserves every sampled identity, pore, age, budget, memory and packet")
	if not hot_switch(a,cache,"b",initial.bytes): store.close_profile(); return false
	var old_a := native_receipt(a,"a")
	var warm: Dictionary = a.bridge.resident_capture(a.world,old_a)
	if not check(warm.get("ok",false) and warm.capsule.bytes==evolved.bytes,"inactive A capture retains exact evolved native bytes"): store.close_profile(); return false
	check(cache.retain_warm("a",warm.capsule,authored,int(old_a.mutation_generation),manifest.areas.a.incarnation).get("ok",false),"evolved six-identity capsule crosses actual Godot WARM admission")
	var corrupted: Dictionary = warm.capsule.duplicate(true)
	corrupted.bytes[corrupted.bytes.size()-1] = int(corrupted.bytes[corrupted.bytes.size()-1]) ^ 1
	check(not cache.retain_warm("a",corrupted,authored,int(old_a.mutation_generation),manifest.areas.a.incarnation).get("ok",true),"changed WARM bytes with stale digest are refused")
	check(cache.entry("a").capture.bytes==evolved.bytes,"rejected WARM replacement preserves the good capsule")
	check(a.bridge.resident_release(a.world,old_a).get("ok",false),"inactive HOT A releases its native allocation")
	check(cache.complete_eviction("a",int(old_a.resident_generation),int(old_a.handle),true).get("ok",false),"RAMCACHE acknowledges actual HOT-to-WARM release")
	check(cache.entry("a").residency=="WARM" and cache.entry("a").hot.is_empty() and native_receipt(a,"a").is_empty(),"WARM retains bytes without claiming a native handle")
	store.close_profile()
	store = Store.new()
	var reopened: Dictionary = store.open_profile(profile,"renaissance-002-ramcache","renaissance-native:"+runtime_sha)
	if not check(reopened.get("ok",false) and not reopened.fresh,"filesystem Store reopens the source-bound checkpoint"): return false
	var loaded: Dictionary = store.read_area("a")
	if not check(loaded.get("ok",false) and loaded.capture.bytes==evolved.bytes,"durable decode retains exact evolved six-identity bytes"): store.close_profile(); return false
	var retained_b: PackedByteArray = a.bridge.export_physical_state(a.world)
	var token := Fixture.prepare(a,Fixture.restore_options(a,cache.entry("a").capture,"renaissance-002-warm-restore"))
	if not check(token>0,"WARM capsule privately reconstructs native A: "+str(a.bridge.get_last_error())): store.close_profile(); return false
	check(a.bridge.export_physical_state(a.world)==retained_b,"private reconstruction leaves active B untouched")
	var prepared: Dictionary = a.bridge.capture_prepared_workbench_continuation(a.world,token)
	check(prepared.bytes==evolved.bytes and prepared.physical_hash==evolved.physical_hash,"prepared WARM native bytes and physical hash remain exact")
	if not check(a.bridge.commit_liquid_world(a.world,token),"one-use WARM restoration commits"): store.close_profile(); return false
	check(not a.bridge.commit_liquid_world(a.world,token),"spent WARM token refuses reuse")
	var restored: Dictionary = a.bridge.resident_admit(a.world,native_identity(manifest,"a",a.checked.hash))
	if not check(restored.get("ok",false) and restored.receipt.handle!=old_a.handle,"WARM restoration receives a fresh native handle"): store.close_profile(); return false
	check(cache.admit_hot("a",restored.receipt,authored,int(old_a.mutation_generation)).get("ok",false),"RAMCACHE admits the restored handle against the original edit fence")
	check(cache.set_active("a").get("ok",false),"restored A becomes cache-active")
	check(sample_new_cells(a,"WARM restored A")==samples,"WARM preserves occupied pore, cure age, spent budget, latched memory and routed resource")
	check(a.bridge.export_physical_state(a.world)==evolved.bytes,"read-only state inspection preserves complete restored bytes")
	events.append({"stage":"WARM","source_sha256":a.checked.hash,"native_sha256":runtime_sha,
		"capsule_sha256":evolved.sha256,"physical_hash":evolved.physical_hash,"completed_tick":evolved.completed_tick,
		"old_handle":old_a.handle,"fresh_handle":restored.receipt.handle,"samples":samples,"profile":profile,"cache":cache.status()})
	# The control evolves independently from the authored start and is never
	# restored. Matching it excludes two restorations agreeing on the same loss.
	var control := create_fixture()
	if not check(not control.has("error"),"independent continuation control constructs"): store.close_profile(); return false
	for tick: int in EVOLUTION_TICKS: check(control.world.simulation_tick(),"uninterrupted control independently evolves from authored source")
	check(control.bridge.export_physical_state(control.world)==evolved.bytes,"uninterrupted control reaches the exact retained native state")
	for tick: int in CONTINUATION_TICKS:
		check(a.world.simulation_tick() and control.world.simulation_tick(),"both real native continuation owners advance")
		check(a.world.get_physical_state_hash()==control.world.get_physical_state_hash(),"continued physical hash matches at tick "+str(tick+1))
	var continued := capture(a)
	var reference := capture(control)
	check(continued.bytes==reference.bytes and continued.completed_tick==EVOLUTION_TICKS+CONTINUATION_TICKS,
		"WARM-resumed and uninterrupted native control match every serialized byte after 32 more ticks")
	check(continued.bytes!=evolved.bytes,"continued native state really advances after restoration")
	var continued_samples := sample_new_cells(a,"continued A")
	check(continued_samples==sample_new_cells(control,"continued control"),"continued six-identity compact-state observations match")
	events.append({"stage":"CONTINUATION","ticks":CONTINUATION_TICKS,"completed_tick":continued.completed_tick,
		"capsule_sha256":continued.sha256,"control_sha256":reference.sha256,"physical_hash":continued.physical_hash,
		"samples":continued_samples,"evolved_samples":samples,"byte_exact":continued.bytes==reference.bytes,
		"control":"uninterrupted authored-start native owner"})
	store.close_profile()
	return failures.is_empty()

func run() -> void:
	check(Engine.get_version_info().string=="4.7-stable (official)","exact pinned Godot4.7 runtime")
	var exact_runtime := check(OS.get_name() in ["Linux","Windows"] and Store._hex(expected_native_sha,64) \
		and runtime_sha==expected_native_sha,"actual target-platform runtime matches the supplied candidate SHA256")
	if exact_runtime and check(ClassDB.class_has_method(&"CyberDemoBridge",&"resident_activate"),"actual native residency API is available"):
		laboratory_cache_boundary()
	for path: String in sources: check(FileAccess.get_sha256(path)==sources[path],"probe/helper source remains unchanged: "+path)
	check(FileAccess.get_sha256(runtime_path)==runtime_sha,"native runtime remains unchanged")
	var result := {"schema":"cybersand.material-renaissance-002.ramcache","schema_version":1,
		"status":"passed" if failures.is_empty() else "failed","checks":checks,"failures":failures,
		"native_backend":native_backend,"native_sha256":runtime_sha,"expected_native_sha256":expected_native_sha,
		"test_sha256":sources["res://tests/material_renaissance_002_ramcache_test.gd"],
		"godot":Engine.get_version_info().string,"display":DisplayServer.get_name(),"os":OS.get_name(),
		"sources":sources,"events":events,"configured_workers":1,"extent":[512,512],"material_ids":[161,162,163,164,165,166],
		"scope":"Actual native evolution, Godot RAMCACHE ledger, HOT registry, filesystem Store reopen, private WARM restoration and 32 further exact continuation ticks for six experimental identities.",
		"excluded":["Simulation-worker/Main handoff-ticket matrix; predecessor probe retains that scope",
			"Graphical rendering or physical-owner acceptance","Showcase-sized or actorful persistence",
			"Cross-process HOT residency","Godot worker4 parity; separate native proof owns that scope"]}
	var file := FileAccess.open(output,FileAccess.WRITE)
	if file!=null: file.store_string(JSON.stringify(result,"\t")+"\n")
	else:
		check(false,"successor native readback evidence is writable")
		result.status = "failed"
		result.checks = checks
	print("MATERIAL_RENAISSANCE_002_RAMCACHE_RESULT ",JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)
