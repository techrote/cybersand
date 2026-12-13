extends SceneTree

# Seven-area recovery planning and actual healthy G publication. The native
# failed-owner injection remains covered by the separate legacy recovery gate;
# this oracle qualifies exact expedition membership and durable preservation.
const Fixture = preload("res://tests/fixtures/persistent_area_native_fixture.gd")
const Store = preload("res://scripts/persistent_area_store.gd")
const Recovery = preload("res://scripts/persistent_area_recovery.gd")
const Clock = preload("res://scripts/persistent_area_clock.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const COMPAT := "gen006-expedition-recovery-plan-v1"
var profile := ""
var output := ""
var checks := 0
var failures := 0
var store: RefCounted
var observations := {}


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--recovery-profile="): profile=arg.trim_prefix("--recovery-profile=")
		elif arg.begins_with("--recovery-output="): output=arg.trim_prefix("--recovery-output=")
	run.call_deferred()


func check(value: bool, label: String) -> bool:
	checks+=1
	if not value:
		failures+=1
		push_error("GEN006 expedition recovery: "+label)
	return value


func authoring(fixture: Dictionary) -> Dictionary:
	return {"setup":Setup.fresh(fixture.bridge.default_liquid_policy(),Vector2i(512,512)),
		"definition":fixture.checked.definition.duplicate(true),"generated_packet":{},"material_baseline":{},
		"camera":{"origin":Vector2i.ZERO,"view_size":Vector2i(256,256),"zoom":1.0,"mode":"overview"}}


func run() -> void:
	if not check(not profile.is_empty() and not output.is_empty(),"explicit isolated profile and evidence paths"): finish(); return
	var fixture := Fixture.create(1)
	if not check(not fixture.has("error"),"real supported native fixture constructs"): finish(); return
	var initial: Dictionary=fixture.bridge.capture_workbench_continuation(fixture.world)
	if not check(not initial.is_empty() and int(initial.completed_tick)==0,"actual initial native capsule captured"): finish(); return
	store=Store.new()
	var opened: Dictionary=store.open_profile(profile,Clock.EXPEDITION_PROFILE_ID,COMPAT)
	if not check(opened.get("ok",false) and opened.get("fresh",false),"fresh seven-area storage profile opens"): finish(); return
	var updates := {}
	for id: String in Clock.EXPEDITION_IDS:
		updates[id]={"capture":initial,"authoring":authoring(fixture),"incarnation":Store.new_nonce(),"mutation_generation":0}
	var owner := {"operation_id":Store.new_nonce(),"source_area":"a",
		"world_generation":int(fixture.world.get_liquid_policy_session_generation()),
		"mutation_generation":int(fixture.world.get_revision()),"completed_tick":0,"physical_hash":initial.physical_hash}
	var staged: Dictionary=store.prepare_commit({"active_area":"a","clock":Clock.fresh(Clock.EXPEDITION_IDS)},
		updates,0,Store.new_nonce(),owner)
	if not check(staged.get("ok",false),"all seven original native records stage"): finish(); return
	var committed: Dictionary=store.commit_prepared(staged.receipt,owner)
	if not check(committed.get("ok",false),"all seven original native records become durable"): finish(); return
	var manifest: Dictionary=committed.manifest.duplicate(true)
	for _tick: int in 3:
		if not check(fixture.world.simulation_tick(),"actual healthy native G advancement"): finish(); return
	var captured: Dictionary=fixture.bridge.capture_workbench_continuation(fixture.world)
	if not check(int(captured.completed_tick)==3 and captured.sha256!=initial.sha256,"healthy G has a distinct completed native frontier"): finish(); return
	var resident: Dictionary=Clock.active(manifest.clock,"g",3).clock
	var healthy := {"g":{"capture":captured,"authoring":authoring(fixture),
		"incarnation":manifest.areas.g.incarnation,"mutation_generation":1}}
	var original_resident := resident.duplicate(true)
	var planned: Dictionary=Recovery.plan(manifest,resident,"a",healthy,Store.new_nonce())
	if not check(planned.get("ok",false),"exact seven-area profile plans preservation of healthy G"): finish(); return
	check(planned.summary.saved_areas==["g"] and int(planned.state.clock.game_ticks)==3
		and int(planned.state.clock.areas.g.native_ticks)==3 and not planned.summary.ordinary_save_all
		and not planned.summary.failed_world_reset and not planned.summary.failed_world_discarded,
		"recovery credits only observed G work and never claims failed A was saved or reset")
	for id: String in Clock.EXPEDITION_IDS:
		if id!="g": check(planned.state.clock.areas[id]==manifest.clock.areas[id],"unchanged durable frontier retained for "+id)
	check(not Recovery.plan(manifest,Clock.fresh(),"a",healthy,Store.new_nonce()).get("ok",false),
		"three-area resident clock cannot enter the seven-area recovery profile")
	var wrong_profile := manifest.duplicate(true)
	wrong_profile.profile_id="legacy-three-area-recovery"
	check(not Recovery.plan(wrong_profile,resident,"a",healthy,Store.new_nonce()).get("ok",false),
		"legacy profile identity cannot admit seven-area records")
	check(not Recovery.plan(manifest,resident,"a",{"h":healthy.g},Store.new_nonce()).get("ok",false),
		"unknown H cannot be published by expedition recovery")
	check(not Recovery.plan(manifest,resident,"a",{"a":healthy.g},Store.new_nonce()).get("ok",false),
		"failed A cannot be substituted with a healthy G capture")
	check(store.current_manifest()==manifest and resident==original_resident,
		"accepted and refused plans leave input authority unchanged")
	var nonce:=Store.new_nonce()
	var fence:=Store.snapshot_fence(manifest,planned.state,planned.updates,nonce)
	if not check(fence.get("ok",false),"healthy seven-area recovery has a complete immutable fence"): finish(); return
	print("GEN006_EXPEDITION_RECOVERY_FENCE ",JSON.stringify({"encoded_bytes":var_to_bytes(fence.fence).size(),
		"metadata_preflight":Store.metadata_size(fence.fence,16384,1024),"area_count":fence.fence.areas.size()}))
	var oversized: Dictionary=fence.fence.duplicate(true)
	var padding:=PackedByteArray()
	padding.resize(16384)
	oversized["qualification_padding"]=padding
	check(var_to_bytes(oversized).size()>16384 and not store.prepare_commit(planned.state,planned.updates,
		manifest.revision,Store.new_nonce(),oversized).get("ok",false) and store.current_manifest()==manifest,
		"seven-area recovery preserves the serialized 16 KiB owner-fence refusal without changing durable state")
	var published: Dictionary=store.publish_snapshot(planned.state,planned.updates,manifest.revision,nonce,fence.fence)
	if not check(published.get("ok",false),"actual native storage publishes the healthy G recovery capsule: "+str(published.get("error",""))): finish(); return
	for id: String in Clock.EXPEDITION_IDS:
		if id!="g": check(published.manifest.areas[id]==manifest.areas[id],"durable record remains byte-identified for "+id)
	check(published.manifest.areas.g.native_sha256==captured.sha256 and int(published.manifest.areas.g.completed_tick)==3,
		"durable G record binds the actual complete native capture")
	var durable: Dictionary=published.manifest.duplicate(true)
	store.close_profile()
	store=Store.new()
	var reopened: Dictionary=store.open_profile(profile,Clock.EXPEDITION_PROFILE_ID,COMPAT)
	if not check(reopened.get("ok",false) and reopened.manifest==durable,"new storage owner revalidates the exact seven-area recovery manifest"): finish(); return
	var restored: Dictionary=store.read_area("g")
	check(restored.get("ok",false) and restored.capture.sha256==captured.sha256 and int(restored.capture.completed_tick)==3,
		"new storage owner reads the actual healthy G native bytes")
	observations={"before":manifest,"after":durable,"summary":planned.summary,"healthy_capture_sha256":captured.sha256,
		"scope":"Seven-area planner and actual G storage publication; failed native owner injection is a separate gate"}
	finish()


func finish() -> void:
	if store!=null: store.close_profile()
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output.get_base_dir())
		var file:=FileAccess.open(output,FileAccess.WRITE)
		if check(file!=null,"qualification evidence opens"):
			file.store_string(JSON.stringify({"schema":"gen006-expedition-recovery-v1","pid":OS.get_process_id(),
				"source":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"checks":checks,"failures":failures,
				"observations":observations},"\t"))
			file.close()
	print("GEN006_EXPEDITION_RECOVERY ",JSON.stringify({"checks":checks,"failures":failures,"pid":OS.get_process_id()}))
	quit(0 if failures==0 else 1)
