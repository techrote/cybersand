extends SceneTree
# The first process authors a wet, loaded vessel with released equipment. After
# its owners shut down, another real Godot process opens the saved voyage.
const Voyage = preload("res://scripts/pixelboats_persistence.gd")
const Catalog = preload("res://scripts/workbench_actor_catalog.gd")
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
var fresh_process := false
var child_result: Dictionary = {}
var saved_native_tick := -1
var saved_physical_tick := -1

func _initialize() -> void:
	started = Time.get_ticks_usec()
	var arguments := OS.get_cmdline_user_args()
	var marker := arguments.find("--voyage-reopen")
	if marker>=0 and marker+1<arguments.size():
		child_mode = true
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
	var deadline := Time.get_ticks_msec()+120000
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
	set_meta("cybersand_pixelboats_start","flooding_lab" if not child_mode else "mechanical_basin")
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

func author_and_save() -> void:
	var directory := OS.get_environment("CYBERSAND_PIXELBOATS_OUTPUT")
	if directory.is_empty(): directory=OS.get_cache_dir().path_join("cybersand-pixelboats-voyage-"+str(OS.get_process_id()))
	DirAccess.make_dir_recursive_absolute(directory)
	path=directory.path_join("wet-voyage.cyboat")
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
	ui.pixelboats.navigation.visited["starting_harbour"]=true
	key(KEY_CTRL,true)
	if not await advance("held Pump before save",6): return
	check(float(rig.pixelboat_state().get("gravity_multiplier",1.0))>1.1,"active weight modifier before save")
	if not await save_voyage(path): return
	release_keys()
	var packet := read_voyage(path)
	if packet.is_empty(): return
	saved_native_tick=int(packet.capsule.completed_tick)
	saved_physical_tick=int(packet.physical_tick)
	state=rig.pixelboat_state()
	var expected := {"pid":OS.get_process_id(),"hull_mass":state.hull_mass,"inertia":state.inertia,
		"center_of_mass_local":state.center_of_mass_local,"attached_mass":state.attached_mass,
		"body_count":host.physical_actor_session.bodies().size(),"joint_count":rig.physical_joint_count(),
		"quantity":int(packet.capsule.flooding.quantity),"saved_physical_tick":physics_tick()}
	var file := FileAccess.open(path+".witness",FileAccess.WRITE)
	if not check(file!=null,"write independent process expectation"): return
	file.store_buffer(var_to_bytes(expected))
	file.close()
	await release_host()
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
	var file := FileAccess.open(path+".witness",FileAccess.READ)
	if not check(file!=null,"parent expectation file available"): return
	var expected: Dictionary = bytes_to_var(file.get_buffer(file.get_length()))
	file.close()
	fresh_process=int(expected.get("pid",OS.get_process_id()))!=OS.get_process_id()
	check(fresh_process,"new operating-system process")
	if not check(ui.pixelboats.persistence.request_open(path),"ordinary Open voyage admitted"): return
	if not await until(func() -> bool: return str(ui.pixelboats.persistence.last_report.get("status","")) in ["restored","failed"],"prepared restore acknowledged"): return
	if not check(ui.pixelboats.persistence.last_report.get("status")=="restored","voyage restored / "+str(ui.pixelboats.persistence.last_report)): return
	if not await until(installed,"restored ownership settled"): return
	rig=ui.pixelboats.selected_rig()
	if not check(rig!=null,"restored physical rig"): return
	check(host.paused,"reopened voyage starts paused")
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
	check(int(again.capsule.flooding.quantity)==int(expected.quantity) and int(expected.quantity)>0,"exact owned Water quantity restored")
	var owners: Array = packet.capsule.flooding.owners
	var new_owners: Array = again.capsule.flooding.owners
	check(owners.size()==new_owners.size(),"same number of native compartment owners")
	for i: int in mini(owners.size(),new_owners.size()):
		check(owners[i].cells==new_owners[i].cells,"exact internal cellular state "+str(i))
		check(owners[i].cumulative_ingress==new_owners[i].cumulative_ingress and owners[i].cumulative_discharge==new_owners[i].cumulative_discharge,"water transfer ledger preserved "+str(i))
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
		"elapsed_usec":Time.get_ticks_usec()-started,"native_tick":native_tick(),"physical_tick":physics_tick(),
		"saved_native_tick":saved_native_tick,"saved_physical_tick":saved_physical_tick,
		"source_revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"platform":OS.get_name(),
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
