extends SceneTree

const Controller = preload("res://scripts/persistent_areas_controller.gd")
const Storage = preload("res://scripts/web_persistent_storage.gd")
const Archive = preload("res://scripts/web_profile_archive.gd")
const Store = preload("res://scripts/persistent_area_store.gd")
const Clock = preload("res://scripts/persistent_area_clock.gd")
const Fixture = preload("res://tests/fixtures/persistent_area_native_fixture.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
var checks := 0
var failures := 0
var fixture: Dictionary
var compatibility := Archive.DOMAIN_ID+":"+"a".repeat(64)


# Exercise real browser staging, native envelopes and controller dispatch. Only
# the asynchronous IndexedDB boundary is substituted in this headless test.
class ObservedStore extends Store:
	var attempts := 0
	var completed := 0
	var durable := {}
	var refuse := false

	func flush_web_storage() -> Dictionary:
		attempts += 1
		var pending: Dictionary = _io._files.duplicate()
		await (Engine.get_main_loop() as SceneTree).process_frame
		if refuse: return {"ok":false,"error":"Injected transaction failure"}
		durable = pending
		completed += 1
		return {"ok":true,"generation":completed}


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("WEB_PROFILE_ARCHIVE: "+label)


func authoring() -> Dictionary:
	var setup := Setup.fresh(fixture.bridge.default_liquid_policy(),Vector2i(512,512))
	setup.edits = [[65,60,0,0]]
	return {"setup":setup,"definition":fixture.checked.definition.duplicate(true),"generated_packet":{},
		"material_baseline":{},"camera":{"origin":[12,24],"size":[256,256],"zoom":1.5,"mode":2}}


func capture() -> Dictionary:
	return fixture.bridge.capture_workbench_continuation(fixture.world)


func fence() -> Dictionary:
	return {"operation_id":Store.new_nonce(),"source_area":"a",
		"world_generation":int(fixture.world.get_liquid_policy_session_generation()),
		"mutation_generation":int(fixture.world.get_revision()),"completed_tick":int(fixture.world.get_tick_index()),
		"physical_hash":str(fixture.world.get_physical_state_hash())}


func commit(store: RefCounted, state: Dictionary, updates: Dictionary, revision: int) -> Dictionary:
	var owner := fence()
	var prepared: Dictionary = store.prepare_commit(state,updates,revision,Store.new_nonce(),owner)
	if not prepared.get("ok",false): return prepared
	return store.commit_prepared(prepared.receipt,owner)


func check_browser_publication(fresh: Dictionary, updates: Dictionary) -> void:
	var controller := Controller.new()
	var storage := Storage.new()
	storage._prepared = true
	storage._root = "/qualification"
	check(storage.acquire(storage._root).ok,"isolated browser staging owner acquired")
	var store := ObservedStore.new()
	store._io = storage
	store._profile_id = Archive.PROFILE_ID
	store._compatibility = compatibility
	store._manifest = fresh.duplicate(true)
	controller._store = store
	var state := {"active_area":"a","clock":Clock.fresh()}
	var owner := fence()
	var stage := await controller._run_web_io("prepare_commit",[state,updates,0,Store.new_nonce(),owner])
	check(stage.ok and storage._files.size()==4 and not storage._files.has(Store.CURRENT),
		"three area envelopes and temporary manifest staged in memory")
	check(store.attempts==0 and store.durable.is_empty(),"interruption before the owner fence cannot orphan a newly seeded profile")
	var stale := await controller._run_web_io("commit_prepared",[stage.receipt,fence()])
	check(not stale.ok and store.attempts==0,"stale owner fence cannot publish any files")
	var aborted := await controller._run_web_io("abort_prepared",[stage.receipt])
	check(aborted.ok and store.attempts==0 and storage._files.is_empty(),"aborted first seed leaves the database untouched")
	stage = await controller._run_web_io("prepare_commit",[state,updates,0,Store.new_nonce(),owner])
	var committed := await controller._run_web_io("commit_prepared",[stage.receipt,owner])
	check(committed.ok and store.attempts==1 and store.completed==1 and committed.browser_storage.generation==1,
		"controller awaited one completed publication for the entire seed")
	var checked := Store.inspect_profile_files(store.durable,Archive.PROFILE_ID,compatibility)
	check(checked.ok and checked.manifest==committed.manifest,"only exact current manifest and referenced native bytes published")
	var saved: PackedByteArray = store.durable[Store.CURRENT]
	stage = await controller._run_web_io("prepare_commit",[state,{},1,Store.new_nonce(),owner])
	check(stage.ok and store.attempts==1 and store.durable[Store.CURRENT]==saved,
		"prepared metadata cannot replace an existing durable current")
	store.refuse = true
	var failed := await controller._run_web_io("commit_prepared",[stage.receipt,owner])
	check(not failed.ok and failed.quarantined and failed.publication_uncertain and store.completed==1,
		"transaction failure never acknowledges the in-memory manifest")
	check(store.durable[Store.CURRENT]==saved and storage._files[Store.PREVIOUS]==saved,
		"failed replacement retains the acknowledged profile and stages previous before current")
	store.close_profile()
	controller.free()


func rewrite_header(archive: PackedByteArray, header: Dictionary) -> PackedByteArray:
	var old_size := archive.decode_u32(12)
	var encoded := JSON.stringify(header).to_utf8_buffer()
	var result := archive.slice(0,16)
	result.encode_u32(12,encoded.size())
	result.append_array(encoded)
	result.append_array(archive.slice(16+old_size,archive.size()-32))
	result.append_array(Store.digest(result).hex_decode())
	return result


func run() -> void:
	fixture = Fixture.create()
	check(fixture.has("world"),"actual native fixture constructed")
	if not fixture.has("world"): quit(1); return
	var path := ProjectSettings.globalize_path("user://web-profile-archive-test-"+Store.new_nonce())
	var store := Store.new()
	var opened := store.open_profile(path,Archive.PROFILE_ID,compatibility)
	check(opened.get("ok",false) and opened.get("fresh",false),"isolated original profile opens")
	var first := capture()
	var updates := {}
	for id: String in Clock.AREA_IDS:
		updates[id] = {"capture":first,"authoring":authoring(),"incarnation":Store.new_nonce(),"mutation_generation":1}
	await check_browser_publication(opened.manifest,updates)
	var seeded := commit(store,{"active_area":"a","clock":Clock.fresh()},updates,0)
	check(seeded.get("ok",false),"original three-area native profile published")
	if not seeded.get("ok",false): print(seeded); store.close_profile(); quit(1); return
	fixture.world.paint_disc(65,60,0,0)
	for index: int in 12: check(fixture.world.simulation_tick(),"real native tick "+str(index))
	var current := store.current_manifest()
	var evolved := capture()
	var accounted := Clock.active(current.clock,"a",int(evolved.completed_tick))
	var saved := commit(store,{"active_area":"a","clock":accounted.clock},
		{"a":{"capture":evolved,"authoring":authoring(),"incarnation":current.areas.a.incarnation,"mutation_generation":2}},
		1)
	check(saved.get("ok",false),"evolved profile and previous generation published")
	var exported := store.export_profile_files()
	check(exported.get("ok",false),"read-only original checkpoint export")
	if not exported.get("ok",false): print(exported);store.close_profile();quit(1);return
	var before_sha := FileAccess.get_sha256(path.path_join(Store.CURRENT))
	var packed := Archive.encode(exported.files,compatibility)
	check(packed.get("ok",false),"bounded archive encoder preserves original envelopes")
	if not packed.get("ok",false): print(packed);store.close_profile();quit(1);return
	var bytes: PackedByteArray = packed.bytes
	var restored := Archive.decode(bytes,compatibility)
	check(restored.get("ok",false) and restored.manifest==exported.manifest,"archive carries exact current manifest")
	for name: String in exported.files:
		check(restored.files[name]==exported.files[name],"byte-identical original file "+name)
	check(restored.files.has(Store.PREVIOUS),"previous durable generation retained")
	check(not Archive.decode(bytes,Archive.DOMAIN_ID+":"+"b".repeat(64)).ok,"different exact native runtime refuses")
	for count: int in [0,8,16,48,bytes.size()-1]:
		check(not Archive.decode(bytes.slice(0,count),compatibility).ok,"truncated transport refuses "+str(count))
	var corrupt := bytes.duplicate()
	corrupt[-1] ^= 1
	check(not Archive.decode(corrupt,compatibility).ok,"archive integrity corruption refuses")
	corrupt = bytes.duplicate();corrupt.encode_u32(12,Archive.MAX_HEADER+1)
	check(not Archive.decode(corrupt,compatibility).ok,"oversized header refuses before parsing")
	var header: Dictionary = JSON.parse_string(bytes.slice(16,16+bytes.decode_u32(12)).get_string_from_utf8())
	for mutation: String in ["path","duplicate","size","runtime","unknown"]:
		var changed: Dictionary = header.duplicate(true)
		match mutation:
			"path": changed.files[0].name = "../current.cypm"
			"duplicate": changed.files[1].name = changed.files[0].name
			"size": changed.files[0].bytes = -1
			"runtime": changed.compatibility = "unrelated"
			"unknown": changed.files[0].name = "unrecognized.bin"
		check(not Archive.decode(rewrite_header(bytes,changed),compatibility).ok,"checksum-valid malicious "+mutation+" refuses")
	var extra: Dictionary = exported.files.duplicate()
	extra["area-a-"+Store.new_nonce()+".cypa"] = first.bytes
	check(not Store.inspect_profile_files(extra,Archive.PROFILE_ID,compatibility).ok,"unreferenced native payload refuses")
	check(FileAccess.get_sha256(path.path_join(Store.CURRENT))==before_sha,"every export/refusal leaves original durable profile unchanged")
	var copy_path := path+"-copy"
	var io: Object = ClassDB.instantiate("CyberPersistentAreaStorage")
	check(io.acquire(copy_path).ok,"independent copy has its own storage owner")
	for name: String in restored.files: check(io.write_new(name,restored.files[name]).ok,"original bytes copied to independent path")
	io.close_profile()
	var copy := Store.new()
	var readback := copy.open_profile(copy_path,Archive.PROFILE_ID,compatibility)
	check(readback.get("ok",false) and not readback.get("fresh",true),"ordinary Store opens copied original profile without regeneration")
	for id: String in Clock.AREA_IDS:
		var area := copy.read_area(id)
		check(area.get("ok",false),"original area decoder accepts copied "+id)
		var token := Fixture.prepare(fixture,Fixture.restore_options(fixture,area.capture,Store.new_nonce()))
		check(token>0,"actual native private restoration accepts "+id)
		if token>0:
			var native: Dictionary = fixture.bridge.capture_prepared_workbench_continuation(fixture.world,token)
			check(native.sha256==area.capture.sha256 and native.physical_hash==area.capture.physical_hash \
				and native.completed_tick==area.capture.completed_tick,"exact native hash/physical state/tick restored "+id)
			check(fixture.bridge.commit_liquid_world(fixture.world,token),"one-use native adoption for "+id)
	copy.close_profile();store.close_profile()
	print("WEB_PROFILE_ARCHIVE ",JSON.stringify({"checks":checks,"failures":failures,"bytes":bytes.size(),
		"sha256":Store.digest(bytes),"scope":"Real native evolution, original envelope/transport refusal, independent copy and all-area native restore; browser file/IndexedDB paths qualified separately"}))
	quit(0 if failures==0 else 1)
