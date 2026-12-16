extends SceneTree
# The first process authors a wet, loaded vessel with released equipment. After
# its owners shut down, another real Godot process opens the saved voyage.
const Voyage = preload("res://scripts/pixelboats_persistence.gd")
const Catalog = preload("res://scripts/workbench_actor_catalog.gd")
const Scenes = preload("res://scripts/pixelboats_scenes.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const PRINCIPAL_EXTENT := Vector2i(8192,1024)
const PRINCIPAL_EDIT := Vector2i(8064,498)
class FocusHost extends "res://scripts/main.gd":
	func _actor_window_has_focus() -> bool:
		return DisplayServer.get_name()=="headless" or super._actor_window_has_focus()
var host: Control
var ui: Control
var rig: Variant
var checks := 0
var failures: Array[String] = []
var keys: Dictionary = {}
var phases: Array[Dictionary] = []
var started := 0
var path := ""
var child_mode := false
var principal_world := false
var far_edge_paint_acknowledged := false
var restored_far_edge_confirmed := false
var create_only := false
var fresh_process := false
var child_result: Dictionary = {}
var saved_native_tick := -1
var saved_physical_tick := -1
var saved_extent := Vector2i.ZERO
var process_nonce := ""
var parent_nonce := ""
var parent_pid := -1
var source_revision := ""
var native_sha256 := ""
var voyage_sha256 := ""
var witness_sha256 := ""
var checkpoint_comparison: Dictionary = {}

func _initialize() -> void:
	started = Time.get_ticks_usec()
	process_nonce = Crypto.new().generate_random_bytes(16).hex_encode()
	source_revision = OS.get_environment("CYBERSAND_SOURCE_REVISION")
	# Capture the loaded build identity before any lengthy world work. Another
	# development process may atomically replace the disk library later.
	var native_path := "res://addons/cybersand_native/bin/" + ("cybersand_native.windows.x86_64.dll" if OS.get_name()=="Windows" else "libcybersand_native.linux.x86_64.so")
	native_sha256 = FileAccess.get_sha256(native_path)
	var arguments := OS.get_cmdline_user_args()
	principal_world = arguments.has("--voyage-principal")
	var marker := arguments.find("--voyage-reopen")
	if marker>=0 and marker+1<arguments.size():
		child_mode = true
		path = arguments[marker+1]
	marker = arguments.find("--voyage-create")
	if marker>=0 and marker+1<arguments.size():
		create_only = true
		path = arguments[marker+1]
	run.call_deferred()

func check(ok: bool,label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("PIXELBOATS VOYAGE: "+label)
	return ok

func native_tick() -> int:
	return int(host.latest_snapshot.tick_index) if host!=null and host.latest_snapshot!=null else -1

func physics_tick() -> int:
	return int(host.physical_actor_session.tick) if host!=null and host.physical_actor_session!=null else -1

func until(predicate: Callable,label: String) -> bool:
	var deadline := Time.get_ticks_msec()+(600000 if principal_world else 120000)
	while Time.get_ticks_msec()<deadline:
		if bool(predicate.call()): return true
		if host!=null and host.simulation_worker!=null and host.simulation_worker.has_failed(): break
		await process_frame
	return check(false,label+" / "+str(ui.message if ui!=null else "startup"))

func installed() -> bool:
	return ui!=null and not ui.applied.is_empty() and not ui.busy() and host.pending_microscenario_apply.is_empty() and not ui.pixelboats.pending()

func key(code: Key,pressed: bool) -> void:
	if bool(keys.get(code,false))==pressed: return
	keys[code]=pressed
	var event := InputEventKey.new()
	event.keycode=code
	event.physical_keycode=code
	event.pressed=pressed
	Input.parse_input_event(event)

func release_keys() -> void:
	for code: Key in [KEY_CTRL,KEY_SPACE,KEY_SHIFT,KEY_X,KEY_G,KEY_C,KEY_V]: key(code,false)

func advance(label: String,ticks: int) -> bool:
	var begin_native := native_tick()
	var begin_physics := physics_tick()
	var begin := Time.get_ticks_usec()
	var ok: bool = await until(func() -> bool: return native_tick()>=begin_native+maxi(1,ticks-1) and physics_tick()>=begin_physics+ticks,label)
	var body: Dictionary = ui.body_state(1)
	phases.append({"phase":label,"native_ticks":native_tick()-begin_native,"physical_ticks":physics_tick()-begin_physics,
		"elapsed_usec":Time.get_ticks_usec()-begin,"body":body,"mechanics":rig.pixelboat_state()})
	check(Vector2(body.get("position",Vector2.INF)).is_finite(),"finite body pose / "+label)
	check(str(ui.actor_observation(1).get("fault","")).is_empty(),"no physical actor fault / "+label)
	check(str(host.tower_context.get("workbench_refusal","")).is_empty(),"accepted native coupling / "+label)
	return ok

func pulse(code: Key) -> void:
	key(code,true)
	var tick := physics_tick()
	await until(func() -> bool: return physics_tick()>=tick+2,"consume equipment edge")
	key(code,false)

func save_voyage(destination: String) -> bool:
	if not check(ui.pixelboats.persistence.request_save(destination),"ordinary live-voyage Save admitted"): return false
	if not await until(func() -> bool: return str(ui.pixelboats.persistence.last_report.get("status","")) in ["saved","failed"],"live voyage capture completes"): return false
	return check(ui.pixelboats.persistence.last_report.get("status")=="saved","live voyage saved / "+str(ui.pixelboats.persistence.last_report))

func read_voyage(source: String) -> Dictionary:
	var file := FileAccess.open(source,FileAccess.READ)
	if not check(file!=null,"saved voyage file exists"): return {}
	var result := Voyage.decode(file.get_buffer(file.get_length()))
	file.close()
	if not check(bool(result.get("ok",false)),"saved voyage checksum and schema / "+str(result.get("error",""))): return {}
	return result.packet

func make_host() -> bool:
	root.size=Vector2i(1920,1080)
	set_meta("cybersand_feature","shared_workbench")
	set_meta("cybersand_pixelboats_start","mechanical_basin")
	host=load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	if not await until(func() -> bool: return host.shared_workbench!=null,"ordinary Workbench opened"): return false
	ui=host.shared_workbench
	if not await until(installed,"initial owner acknowledged"): return false
	rig=ui.pixelboats.selected_rig()
	return check(rig!=null,"real Pixelboat rig selected")

func run() -> void:
	if not await make_host():
		await finish()
		return
	if child_mode:
		await reopen()
	else:
		await author_and_save()
	await finish()

func paint_principal_edge() -> bool:
	ui._camera.select(0)
	ui._zoom=1
	ui.set_camera(0)
	host.camera_origin=Vector2(PRINCIPAL_EXTENT.x-480,420)
	host.update_worker_frame_state()
	ui.paint_editor.select_material(Setup.WALL)
	ui._tool.select(0)
	var before := int(ui.paint_editor.completed_actions)
	await process_frame
	await process_frame
	var content: Rect2 = host.view_content_rect()
	var local: Vector2 = content.position+(Vector2(PRINCIPAL_EDIT)+Vector2(0.5,0.5)-host.camera_origin.floor())*content.size/Vector2(host.current_view_size)
	if not check(content.has_point(local),"principal distant edit fits actual viewport"): return false
	var position: Vector2 = host.world_view.get_global_transform_with_canvas()*local
	for pressed: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.position=position
		event.global_position=position
		event.button_index=MOUSE_BUTTON_LEFT
		event.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.pressed=pressed
		host.world_view.get_viewport().push_input(event,true)
		await process_frame
	if not await until(func() -> bool: return ui.paint_editor.completed_actions>before and not ui.paint_editor.busy() and ui._save_block_reason().is_empty(),"principal brush native receipt settled"): return false
	var receipt: Dictionary = ui.paint_editor.last_receipt
	if not check(receipt.get("status")=="completed" and int(receipt.get("applied",0))>0 and receipt.get("applied")==receipt.get("requested_cells"),"principal complete native paint receipt"): return false
	var cells: PackedInt32Array = receipt.get("cells",PackedInt32Array())
	var after: PackedInt32Array = receipt.get("after",PackedInt32Array())
	if cells.size()==after.size()*3:
		for index: int in after.size():
			if Vector2i(cells[index*3],cells[index*3+1])==PRINCIPAL_EDIT and after[index]==Setup.WALL:
				far_edge_paint_acknowledged=true
	if not check(far_edge_paint_acknowledged,"principal distant cell became actual native Wall"): return false
	ui._camera.select(1)
	ui.set_camera(1)
	return true

func inspect_restored_principal_edge() -> bool:
	ui.paint_editor.selection=Rect2i(PRINCIPAL_EDIT,Vector2i.ONE)
	if not check(ui.paint_editor.copy_selection(),"ordinary native capture of restored far-edge cell admitted"): return false
	if not await until(func() -> bool: return not ui.paint_editor.busy(),"restored far-edge capture completes"): return false
	var receipt: Dictionary = ui.paint_editor.last_receipt
	var values: PackedInt32Array = receipt.get("materials",PackedInt32Array())
	restored_far_edge_confirmed=receipt.get("status")=="completed" and receipt.get("kind")=="capture" and receipt.get("region")==Rect2i(PRINCIPAL_EDIT,Vector2i.ONE) and values.size()==1 and values[0]==Setup.WALL
	return check(restored_far_edge_confirmed,"exact far-edge native edit survives principal save/reopen")

func author_and_save() -> void:
	# Both sizes use the same ordinary owners. Principal mode qualifies large
	# UI checkpoint/authoring transport; full-route piloting is a separate test.
	var selected: bool = ui.pixelboats.load_scene("long_coast" if principal_world else "flooding_lab",{},PRINCIPAL_EXTENT if principal_world else Vector2i(512,512))
	if not check(selected,"select requested voyage world through ordinary UI / "+str(ui.message)): return
	if not await until(installed,"voyage world owners acknowledged"): return
	rig=ui.pixelboats.selected_rig()
	if not check(host.world_extent==(PRINCIPAL_EXTENT if principal_world else Vector2i(512,512)),"actual requested canvas installed"): return
	if principal_world and not await paint_principal_edge(): return
	var directory := OS.get_environment("CYBERSAND_PIXELBOATS_OUTPUT")
	if directory.is_empty(): directory=OS.get_cache_dir().path_join("cybersand-pixelboats-voyage-"+str(OS.get_process_id()))
	if not path.is_empty(): directory=path.get_base_dir()
	DirAccess.make_dir_recursive_absolute(directory)
	if path.is_empty(): path=directory.path_join("wet-voyage.cyboat")
	check(rig.set_pixelboat_parameters({"valve_mask":0,"bilge":false,"ingress_per_second":32.0,"bilge_per_second":32.0,
		"anchor_mode":"laboratory","ballast":0.5,"trim":-0.35}),"bounded ballast, trim and flood configuration")
	if not check(ui.toggle_pause(),"Play ordinary Flooding Lab"): return
	if not await advance("loaded dry equilibrium",120): return
	await pulse(KEY_X)
	check(rig.set_pixelboat_parameters({"valve_mask":1}),"open actual aft valve")
	key(KEY_CTRL,true)
	if not await advance("anchored Pump and cellular ingress",180): return
	key(KEY_CTRL,false)
	check(rig.set_pixelboat_parameters({"valve_mask":0}),"close valve before checkpoint")
	await pulse(KEY_G)
	await pulse(KEY_C)
	if not await advance("released payload and deployed drogue",20): return
	var state: Dictionary = rig.pixelboat_state()
	check(float(state.get("water_mass",0))>0.1,"voyage contains real internal Water")
	check(int(state.get("payload_count",2))==1,"payload physically released")
	check(str(state.get("anchor_state",""))=="laboratory","anchor remains deployed")
	check(str(state.get("drogue_state",""))=="deployed","drogue physically deployed")
	var markers: Array[Dictionary] = Scenes.landmarks("long_coast" if principal_world else "flooding_lab",host.world_extent)
	ui.pixelboats.navigation.visited[str(markers[0].id)]=true
	key(KEY_CTRL,true)
	if not await advance("held Pump before save",6): return
	check(float(rig.pixelboat_state().get("gravity_multiplier",1.0))>1.1,"active weight modifier before save")
	if not await save_voyage(path): return
	release_keys()
	var packet := read_voyage(path)
	if packet.is_empty(): return
	saved_native_tick=int(packet.capsule.completed_tick)
	saved_physical_tick=int(packet.physical_tick)
	saved_extent=packet.extent
	state=rig.pixelboat_state()
	check(not rig._parts[1].get_collision_exceptions().has(rig._parts[0]) \
		and not rig._parts[0].get_collision_exceptions().has(rig._parts[1]),"mature released payload has ordinary hull collision before save")
	voyage_sha256 = FileAccess.get_sha256(path)
	var expected := {"pid":OS.get_process_id(),"process_nonce":process_nonce,
		"principal_world":principal_world,"far_edge_paint_acknowledged":far_edge_paint_acknowledged,
		"source_revision":source_revision,"native_sha256":native_sha256,"voyage_sha256":voyage_sha256,
		"saved_native_tick":saved_native_tick,"saved_extent":saved_extent,"hull_mass":state.hull_mass,"inertia":state.inertia,
		"center_of_mass_local":state.center_of_mass_local,"attached_mass":state.attached_mass,
		"body_count":host.physical_actor_session.bodies().size(),"joint_count":rig.physical_joint_count(),
		"quantity":int(packet.capsule.flooding.quantity),"saved_physical_tick":physics_tick()}
	var file := FileAccess.open(path+".witness",FileAccess.WRITE)
	if not check(file!=null,"write independent process expectation"): return
	file.store_buffer(var_to_bytes(expected))
	file.close()
	witness_sha256 = FileAccess.get_sha256(path+".witness")
	packet.clear()
	await release_host()
	if create_only: return
	if principal_world:
		check(false,"Principal voyage requires sequential --voyage-create and --voyage-reopen invocations.")
		return
	var output: Array = []
	var arguments := PackedStringArray(["--headless","--path",ProjectSettings.globalize_path("res://"),
		"--script","res://tests/test_pixelboats_voyage.gd","--","--voyage-reopen",path])
	var code := OS.execute(OS.get_executable_path(),arguments,output,true,false)
	check(code==0,"fresh Godot process exited successfully: "+str(code))
	for chunk: Variant in output:
		for line: String in str(chunk).split("\n"):
			if line.begins_with("PIXELBOATS_VOYAGE_RESULT "):
				var parsed: Variant = JSON.parse_string(line.trim_prefix("PIXELBOATS_VOYAGE_RESULT "))
				if parsed is Dictionary: child_result=parsed
	check(not child_result.is_empty(),"fresh process emitted complete result")
	fresh_process=bool(child_result.get("fresh_process",false))
	check(fresh_process and bool(child_result.get("passed",false)),"separate process reopened and continued saved voyage")
	if not failures.is_empty():
		for chunk: Variant in output: print(str(chunk))

func reopen() -> void:
	var packet := read_voyage(path)
	if packet.is_empty(): return
	saved_native_tick=int(packet.capsule.completed_tick)
	saved_physical_tick=int(packet.physical_tick)
	saved_extent=packet.extent
	var file := FileAccess.open(path+".witness",FileAccess.READ)
	if not check(file!=null,"parent expectation file available"): return
	var expected: Dictionary = bytes_to_var(file.get_buffer(file.get_length()))
	file.close()
	if not check(saved_extent==(PRINCIPAL_EXTENT if principal_world else Vector2i(512,512)),"saved voyage matches explicitly requested canvas class"): return
	if not check(bool(expected.get("principal_world",false))==principal_world,"creator and reopener agree on principal scope"): return
	far_edge_paint_acknowledged=bool(expected.get("far_edge_paint_acknowledged",false))
	if principal_world and not check(far_edge_paint_acknowledged,"principal creator confirmed its native distant edit"): return
	parent_pid = int(expected.get("pid",-1))
	parent_nonce = str(expected.get("process_nonce",""))
	# A PID can be reused after a process exits, especially across isolated
	# executor namespaces. The external qualifier also requires two successful
	# sequential process receipts; this nonce binds their independent runtimes.
	fresh_process = parent_nonce.length()==32 and process_nonce!=parent_nonce
	check(fresh_process,"independent process lifetime nonce")
	voyage_sha256 = FileAccess.get_sha256(path)
	witness_sha256 = FileAccess.get_sha256(path+".witness")
	check(voyage_sha256==str(expected.get("voyage_sha256","")),"original voyage bytes match creator witness")
	check(source_revision==str(expected.get("source_revision","")),"same recorded source revision across processes")
	check(not native_sha256.is_empty() and native_sha256==str(expected.get("native_sha256","")),"same actual native runtime across processes")
	check(saved_native_tick==int(expected.get("saved_native_tick",-1)) and saved_physical_tick==int(expected.get("saved_physical_tick",-1)),"saved owner clocks match independent witness")
	check(saved_extent==expected.get("saved_extent",Vector2i.ZERO),"saved canvas matches independent witness")
	# A valid checksum and matching public loading fields cannot authorize
	# mass that disagrees with the actual native compartment cells.
	var malformed := packet.duplicate(true)
	malformed.capsule.flooding.owners[0].mass += 0.25
	malformed.bodies[1].boat.flood_loading.mass += 0.25
	var invalid_path := path+".invalid-loading.cyboat"
	file=FileAccess.open(invalid_path,FileAccess.WRITE)
	if not check(file!=null,"write well-formed but inconsistent loading fixture"): return
	file.store_buffer(Voyage.encode(malformed))
	file.close()
	malformed.clear()
	var prior_generation := int(host.last_uploaded_world_generation)
	var prior_extent: Vector2i = host.world_extent
	var prior_mass := float(ui.body_state(1).mass)
	check(ui.pixelboats.persistence.request_open(invalid_path),"loading-corrupt file reaches native prepared validation")
	if not await until(func() -> bool: return ui.pixelboats.persistence.last_report.get("status")=="failed","native derived-loading rejection completes"): return
	check(int(host.last_uploaded_world_generation)==prior_generation and host.world_extent==prior_extent,"refused checkpoint retains existing native owner")
	check(absf(float(ui.body_state(1).mass)-prior_mass)<0.0001,"refused checkpoint retains existing physical owner")
	if not check(ui.pixelboats.persistence.request_open(path),"ordinary Open voyage admitted"): return
	if not await until(func() -> bool: return str(ui.pixelboats.persistence.last_report.get("status","")) in ["restored","failed"],"prepared restore acknowledged"): return
	if not check(ui.pixelboats.persistence.last_report.get("status")=="restored","voyage restored / "+str(ui.pixelboats.persistence.last_report)): return
	if not await until(installed,"restored ownership settled"): return
	rig=ui.pixelboats.selected_rig()
	if not check(rig!=null,"restored physical rig"): return
	check(host.paused,"reopened voyage starts paused")
	check(ui.message.begins_with("Live voyage restored."),"shared status confirms voyage restore")
	check(ui.applied==packet.setup,"authored canvas, material recipe and vessel configuration preserved")
	var state: Dictionary = rig.pixelboat_state()
	for field: String in ["hull_mass","inertia","attached_mass"]:
		check(absf(float(state.get(field,NAN))-float(expected[field]))<0.0001,"real "+field+" restored")
	check(Vector2(state.center_of_mass_local).distance_to(expected.center_of_mass_local)<0.00001,"actual center of mass restored")
	check(host.physical_actor_session.bodies().size()==int(expected.body_count),"all bodies restored without duplicate owners")
	check(rig.physical_joint_count()==int(expected.joint_count),"carry-joint topology restored without orphan constraints")
	check(int(state.get("payload_count",-1))==1,"remaining payload count preserved")
	check(state.get("anchor_state")=="laboratory" and state.get("drogue_state")=="deployed","live anchor and drogue state reconstructed")
	check(absf(float(state.get("gravity_multiplier",0))-1.0)<0.00001,"held Pump not persisted")
	var saved: Dictionary = packet.bodies.get(1,{})
	check(rig.export_pixelboat_state().parameters==saved.boat.parameters,"all lab parameters restored")
	check(rig.export_pixelboat_state().flood_settings==saved.boat.flood_settings,"valves and bilge configuration restored")
	var saved_equipment: Dictionary = saved.boat.equipment
	var restored_equipment: Dictionary = rig.export_pixelboat_state().equipment
	check(saved_equipment.has("detached_grace_elapsed") and restored_equipment.has("detached_grace_elapsed"),"detached collision-grace state captured")
	if saved_equipment.has("detached_grace_elapsed") and restored_equipment.has("detached_grace_elapsed"):
		check(saved_equipment.detached_grace_elapsed==restored_equipment.detached_grace_elapsed,"release collision-grace elapsed time preserved")
	check(not rig._parts[1].get_collision_exceptions().has(rig._parts[0]) \
		and not rig._parts[0].get_collision_exceptions().has(rig._parts[1]),"mature released payload receives no new hull-collision immunity on reopen")
	check(ui.pixelboats.navigation.visited==packet.visited,"navigation progress restored")
	var parts: Array = host.physical_actor_session.capture_workbench_assembly(1).get("parts",[])
	check(parts.size()==saved.parts.size(),"complete independent body roster restored")
	for i: int in mini(parts.size(),saved.parts.size()):
		check(Vector2(parts[i].position).distance_to(saved.parts[i].position)<0.001,"part "+str(i)+" position preserved")
		check(absf(wrapf(float(parts[i].rotation)-float(saved.parts[i].rotation),-PI,PI))<0.0001,"part "+str(i)+" angle preserved")
		check(Vector2(parts[i].linear_velocity).distance_to(saved.parts[i].linear_velocity)<0.001,"part "+str(i)+" linear momentum state preserved")
		check(absf(float(parts[i].angular_velocity)-float(saved.parts[i].angular_velocity))<0.0001,"part "+str(i)+" angular velocity preserved")
	# Re-capture the paused native owner through the normal Save transaction.
	# This observes exact internal cells without requesting mutable World access.
	var verification := path+".reopened.cyboat"
	if not await save_voyage(verification): return
	var again := read_voyage(verification)
	if again.is_empty(): return
	check(int(again.capsule.completed_tick)==int(packet.capsule.completed_tick),"native completed tick retained across process")
	checkpoint_comparison = {
		"saved_sha256":str(packet.capsule.sha256),"restored_sha256":str(again.capsule.sha256),
		"saved_physical_hash":str(packet.capsule.physical_hash),"restored_physical_hash":str(again.capsule.physical_hash),
		"saved_native_tick":int(packet.capsule.completed_tick),"restored_native_tick":int(again.capsule.completed_tick),
		"saved_bytes":packet.capsule.bytes.size(),"restored_bytes":again.capsule.bytes.size(),
		"bytes_equal":again.capsule.sha256==packet.capsule.sha256,
		"physical_state_equal":again.capsule.physical_hash==packet.capsule.physical_hash}
	check(bool(checkpoint_comparison.bytes_equal),"exact paused native checkpoint bytes retained")
	check(bool(checkpoint_comparison.physical_state_equal),"exact paused native physical-state hash retained")
	check(again.capsule.water_driver.settings==packet.capsule.water_driver.settings
		and again.capsule.water_driver.phase_ticks==packet.capsule.water_driver.phase_ticks
		and again.capsule.driver_last_tick==packet.capsule.driver_last_tick,"wave driver settings and semantic phase retained")
	check(int(again.capsule.flooding.quantity)==int(expected.quantity) and int(expected.quantity)>0,"exact owned Water quantity restored")
	var owners: Array = packet.capsule.flooding.owners
	var new_owners: Array = again.capsule.flooding.owners
	check(owners.size()==new_owners.size(),"same number of native compartment owners")
	for i: int in mini(owners.size(),new_owners.size()):
		check(owners[i].cells==new_owners[i].cells,"exact internal cellular state "+str(i))
		check(owners[i].cumulative_ingress==new_owners[i].cumulative_ingress and owners[i].cumulative_discharge==new_owners[i].cumulative_discharge,"water transfer ledger preserved "+str(i))
	# These are private decoded expectations. Release large checkpoint blobs
	# before resumed simulation; only the actual prepared owners remain live.
	packet.clear()
	again.clear()
	owners.clear()
	new_owners.clear()
	if principal_world and not await inspect_restored_principal_edge(): return
	if not check(ui.toggle_pause(),"continue reopened voyage through Play"): return
	if not await advance("fresh-process continued navigation",120): return
	state=rig.pixelboat_state()
	check(int(state.get("flooding",{}).get("quantity",-1))==int(expected.quantity),"closed compartments retain Water while continuing")
	check(absf(float(state.get("gravity_multiplier",0))-1.0)<0.00001,"resumed held controls remain neutral")
	check(host.physical_actor_session.bodies().size()==int(expected.body_count),"continued body count remains bounded")

func release_host() -> void:
	release_keys()
	if host!=null:
		host.queue_free()
		await process_frame
		await process_frame
	host=null
	ui=null
	rig=null

func finish() -> void:
	var result := {"suite":"pixelboats_voyage","passed":failures.is_empty(),"checks":checks,"failures":failures,
		"fresh_process":fresh_process,"child_mode":child_mode,"pid":OS.get_process_id(),"path":path,
		"creation_only":create_only,"principal_world":principal_world,
		"far_edge_paint_acknowledged":far_edge_paint_acknowledged,"restored_far_edge_confirmed":restored_far_edge_confirmed,
		"elapsed_usec":Time.get_ticks_usec()-started,"native_tick":native_tick(),"physical_tick":physics_tick(),
		"saved_native_tick":saved_native_tick,"saved_physical_tick":saved_physical_tick,
		"saved_extent":[saved_extent.x,saved_extent.y],
		"source_revision":source_revision,"native_sha256":native_sha256,"platform":OS.get_name(),
		"voyage_sha256":voyage_sha256,"witness_sha256":witness_sha256,
		"process_nonce":process_nonce,"parent_nonce":parent_nonce,"parent_pid":parent_pid,
		"checkpoint_comparison":checkpoint_comparison,
		"headless":DisplayServer.get_name()=="headless","phases":phases,"child":child_result,
		"physical_windows_qualification":"pending"}
	var encoded: Dictionary = Catalog._json_value(result)
	var output := OS.get_environment("CYBERSAND_PIXELBOATS_OUTPUT")
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
		var file := FileAccess.open(output.path_join("pixelboats-voyage-reopened.json" if child_mode else "pixelboats-voyage.json"),FileAccess.WRITE)
		if file!=null:
			file.store_string(JSON.stringify(encoded,"\t"))
			file.close()
	print("PIXELBOATS_VOYAGE_RESULT ",JSON.stringify(encoded))
	await release_host()
	quit(0 if failures.is_empty() else 1)
