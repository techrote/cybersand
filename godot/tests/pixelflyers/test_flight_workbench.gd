extends SceneTree

# Actual --pixelflyers launcher, Main, cellular worker and Rapier integration.
# Headless input overrides only the OS focused-window predicate, matching the
# existing Workbench input harness. No body, material or World is a mock.
const Setup = preload("res://scripts/workbench_setup.gd")
const Baseline = preload("res://scripts/workbench_material_baseline.gd")
const INPUT_KEYS := [KEY_W,KEY_S,KEY_A,KEY_D,KEY_CTRL,KEY_SPACE,KEY_SHIFT,KEY_F,KEY_V,KEY_C]
class FocusHost extends "res://scripts/main.gd":
	func _actor_window_has_focus() -> bool: return true
var host: Control
var ui: Control
var checks := 0
var failures: Array[String] = []
var stages: Array = []
var started_usec := 0
var save_name := ""

func _initialize() -> void: run.call_deferred()

func check(ok: bool,label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("PIXELFLYERS_WORKBENCH: "+label)
	return ok

func until(predicate: Callable,label: String,timeout_ms: int = 20000) -> bool:
	print("PIXELFLYERS_WORKBENCH_WAIT "+label)
	var deadline := Time.get_ticks_msec()+timeout_ms
	while Time.get_ticks_msec()<deadline:
		if predicate.call(): return true
		if is_instance_valid(host) and host.simulation_worker!=null and host.simulation_worker.has_failed(): break
		await process_frame
	var detail := ""
	if is_instance_valid(ui): detail += " / "+str(ui.message)
	if is_instance_valid(host): detail += " / "+str(host.microscenario_error)+" / "+str(host._workbench_frame_error)
	return check(false,label+" deadline/native failure"+detail)

func key(code: Key,down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func release_keys() -> void:
	for code: Key in INPUT_KEYS: key(code,false)

func ready() -> bool:
	return is_instance_valid(ui) and not ui.applied.is_empty() and not ui.busy() \
		and host.pending_microscenario_apply.is_empty() and host.physical_actor_session!=null \
		and host._physical_terrain_ready and ui.pixel_flight.pending.is_empty()

func physics_steps(count: int,label: String) -> bool:
	if host.physical_actor_session==null: return check(false,label+" has physical session")
	var epoch: int = host._physical_epoch
	var target: int = host.physical_actor_session.tick+count
	return await until(func() -> bool: return host._physical_epoch==epoch and host.physical_actor_session.tick>=target,label)

func pause() -> bool:
	release_keys()
	if not host.paused and not ui.toggle_pause(): return check(false,"pause request accepted")
	host.update_worker_frame_state()
	var serial: int = host.simulation_worker.workbench_pause_request_serial()
	return await until(func() -> bool: return host.latest_snapshot!=null and host.latest_snapshot.paused \
		and int(host.latest_snapshot.lab_context.get("workbench_pause_ack_serial",-1))>=serial,"native paused transfer boundary")

func install(id: String,extent: Vector2i,model: String) -> bool:
	var epoch: int = host._physical_epoch
	var start := Time.get_ticks_usec()
	if not check(ui.pixelflyers_environment(id,extent,model),"request "+id+" "+str(extent)): return false
	if not await until(func() -> bool: return ready() and host._physical_epoch>epoch and host.world_extent==extent,
		"install "+id+" "+str(extent),90000): return false
	var snapshot: Dictionary = ui.pixelflyers_snapshot()
	check(snapshot.observation.get("model","")==model,"requested aircraft installed in "+id)
	check(host.image!=null and host.image.get_size()==extent,"actual native material publication dimensions "+id)
	stages.append({"stage":"install","environment":id,"extent":[extent.x,extent.y],"aircraft":model,
		"wall_seconds":float(Time.get_ticks_usec()-start)/1000000.0,"epoch":host._physical_epoch,
		"body_count":host.physical_actor_session.bodies().size(),"presentation_policy":host.workbench_presentation_frame.get("policy","")})
	return true

func edit(operation: String,values: Dictionary = {}) -> bool:
	var epoch: int = host._physical_epoch
	if not check(ui.pixelflyers_edit(operation,values),"request safe edit "+operation): return false
	return await until(func() -> bool: return ready() and host._physical_epoch>epoch,"completed retained edit "+operation,30000)

func launcher() -> bool:
	if not check("--pixelflyers" in OS.get_cmdline_user_args(),"test launched through explicit --pixelflyers argument"): return false
	if not check(change_scene_to_file("res://feature_launcher.tscn")==OK,"actual launcher scene requested"): return false
	if not await until(func() -> bool: return root.get_node_or_null("Main")!=null,"actual launcher routes to Main",60000): return false
	host = root.get_node("Main")
	ui = host.shared_workbench
	if not await until(ready,"PixelFlyers launcher installs native AEROLAB",90000): return false
	check(get_meta("pixelflyers_requested",false) and ui.applied.get("pixelflyers_environment",{}).get("id","")=="aerolab",
		"launcher metadata produces actual PixelFlyers environment")
	check(ui.pixelflyers_snapshot().observation.get("model","")=="pxf_wisp","launcher preserves accessible thrust flyer")
	var old_worker = host.simulation_worker
	var old_id := host.get_instance_id()
	host.queue_free()
	await process_frame
	await process_frame
	check(not is_instance_id_valid(old_id) and not old_worker._thread.is_started(),"launcher scene teardown joins worker and retires Main")
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	current_scene = host
	ui = host.shared_workbench
	return await until(ready,"fresh Main with headless focus override",90000)

func compact_flight() -> bool:
	print("PIXELFLYERS_WORKBENCH_STAGE compact flight / payload / geometry")
	ui.pixel_flight.open()
	await process_frame
	check(is_instance_valid(ui.pixel_flight.panel) and ui.pixel_flight.panel.visible,"integrated Flight Lab is accessible")
	ui.pixel_flight.panel._close()
	var before: Dictionary = ui.pixelflyers_snapshot()
	if host.paused and not check(ui.toggle_pause(),"start WISP physical flight"): return false
	if not await physics_steps(3,"neutral input rearm"): return false
	key(KEY_W,true)
	if not await physics_steps(18,"WISP thrust through production input"): return false
	var flown: Dictionary = ui.pixelflyers_snapshot()
	check(Vector2(flown.observation.pixelflyers.forces.get("thrust",Vector2.ZERO)).length()>0.0,"W produces actual bounded propulsion")
	check(Vector2(flown.observation.position).distance_to(before.observation.position)>0.1,"thrust aircraft moves through actual Rapier integration")
	key(KEY_CTRL,true)
	if not await physics_steps(3,"Pump input"): return false
	check(float(ui.pixelflyers_snapshot().observation.pixelflyers.forces.get("gravity_multiplier",0.0))>1.0,"Pump changes effective loading")
	key(KEY_SPACE,true)
	if not await physics_steps(3,"simultaneous weight controls"): return false
	check(is_equal_approx(float(ui.pixelflyers_snapshot().observation.pixelflyers.forces.get("gravity_multiplier",0.0)),1.0),"Pump and Unweight together restore neutral effective loading")
	if not await pause(): return false
	if not await edit("replace",{"model":"pxf_nimbus"}): return false
	var cargo_before: Dictionary = ui.pixelflyers_snapshot()
	if not check(ui.toggle_pause(),"resume carrier"): return false
	if not await physics_steps(3,"carrier input rearm"): return false
	key(KEY_V,true)
	if not await until(func() -> bool:
		return int(ui.pixelflyers_snapshot().state.payload.stock)<int(cargo_before.state.payload.stock),"actual native Water release",10000): return false
	if not await pause(): return false
	var cargo_after: Dictionary = ui.pixelflyers_snapshot()
	var payload: Dictionary = cargo_after.state.payload
	check(int(payload.stock)==int(payload.supplied)+int(payload.collected)-int(payload.released),"live cargo ledger closes after release")
	check(float(cargo_after.observation.pixelflyers.mass)<float(cargo_before.observation.pixelflyers.mass),"acknowledged material release changes actual body mass")
	stages.append({"stage":"payload","before":cargo_before.state.payload,"after":payload,
		"mass_before":cargo_before.observation.pixelflyers.mass,"mass_after":cargo_after.observation.pixelflyers.mass,
		"native_receipt":cargo_after.observation.pixelflyers.payload_receipt})
	var stock := int(payload.stock)
	if not await edit("ballast",{"value":1.0}): return false
	check(int(ui.pixelflyers_snapshot().state.payload.stock)==stock,"retained reconstruction cannot refill acknowledged cargo")
	if not await edit("replace",{"model":"pxf_icarus"}): return false
	var intact: Dictionary = ui.pixelflyers_snapshot()
	if not await edit("damage_wing"): return false
	var damaged: Dictionary = ui.pixelflyers_snapshot()
	check(int(damaged.observation.pixelflyers.structure.occupied_cells)<int(intact.observation.pixelflyers.structure.occupied_cells),"Workbench material operation removes actual structure cells")
	check(float(damaged.observation.pixelflyers.mass)<float(intact.observation.pixelflyers.mass),"material geometry changes mechanical mass")
	stages.append({"stage":"geometry","before":intact.observation.pixelflyers.structure,"after":damaged.observation.pixelflyers.structure})
	if not await edit("cut_tail"): return false
	check(host.physical_actor_session.bodies().size()>1 and ui.applied.actors.size()>1,"disconnected aircraft material becomes independent physical fragments")
	return await persistence()

func persistence() -> bool:
	print("PIXELFLYERS_WORKBENCH_STAGE snapshot persistence")
	if not await pause(): return false
	var before: Dictionary = ui.pixelflyers_snapshot()
	var actors: int = ui.applied.actors.size()
	save_name = "pxf-integration-"+str(Time.get_ticks_usec())
	if not check(ui.pixelflyers_save_snapshot(save_name),"material flight snapshot queued"): return false
	if not await until(func() -> bool: return ui.pixel_flight.pending.is_empty() and ui.pixel_flight._save_name.is_empty() \
		and not ui.is_flatten_pending() and ui.message.begins_with("Saved"),"native material and aircraft snapshot saved",90000): return false
	var loaded: Dictionary = Baseline.read_named(save_name)
	if not check(loaded.get("flattened",false) and not loaded.has("error"),"saved checksummed material document independently readable"): return false
	var expected: Dictionary = ui.actor(loaded.setup,ui.selected_id()).pixelflyers
	check(expected.payload.stock==before.state.payload.stock,"saved material payload retains acknowledged stock")
	var epoch: int = host._physical_epoch
	ui._name.text = save_name
	if not check(ui.load_setup(),"saved flight snapshot reopen requested"): return false
	if not await until(func() -> bool: return ready() and host._physical_epoch>epoch,"saved snapshot reconstructed",90000): return false
	var after: Dictionary = ui.pixelflyers_snapshot()
	check(ui.applied.actors.size()==actors,"fragment population survives snapshot reconstruction")
	check(after.state.payload==expected.payload,"cargo ledger survives save and reopen exactly")
	check(after.state.structure==expected.structure,"damaged local material and ownership outbox survive save and reopen")
	check(after.state.atmosphere==expected.atmosphere,"authored atmosphere survives save and reopen")
	check(host.paused,"reopened mechanical relationships start paused")
	stages.append({"stage":"persistence","actors":actors,"baseline_bytes":loaded.baseline.cells.size(),
		"sha256":loaded.baseline.sha256,"payload":after.state.payload,"paused":host.paused})
	return true

func large_worlds() -> bool:
	print("PIXELFLYERS_WORKBENCH_STAGE principal large worlds")
	for recipe: Array in [["skyline",Vector2i(8192,1024),"pxf_kestrel"],["stratos",Vector2i(4096,2048),"pxf_stratus"]]:
		if not await install(recipe[0],recipe[1],recipe[2]): return false
		var before: Dictionary = ui.pixelflyers_snapshot()
		var start := Time.get_ticks_usec()
		if not check(ui.toggle_pause(),"start principal world physical flight"): return false
		if not await physics_steps(3,"principal world input rearm"): return false
		key(KEY_W,true)
		key(KEY_F,true)
		if not await physics_steps(90,"principal world sustained actual flight"): return false
		if not await pause(): return false
		var after: Dictionary = ui.pixelflyers_snapshot()
		check(Vector2(after.observation.position).is_finite() and Vector2(after.observation.velocity).is_finite(),"large-world physical values remain finite")
		check(Vector2(after.observation.position).distance_to(before.observation.position)>20.0,"principal world has meaningful aircraft movement")
		check(not host.simulation_worker.has_failed() and host._workbench_frame_error.is_empty(),"principal world retains native/presentation consistency")
		stages.append({"stage":"large_world_flight","environment":recipe[0],"extent":[recipe[1].x,recipe[1].y],
			"start_position":[before.observation.position.x,before.observation.position.y],
			"end_position":[after.observation.position.x,after.observation.position.y],
			"velocity":[after.observation.velocity.x,after.observation.velocity.y],
			"physical_steps":int(after.semantic_tick)-int(before.semantic_tick),
			"native_steps":int(after.native_tick)-int(before.native_tick),
			"wall_seconds":float(Time.get_ticks_usec()-start)/1000000.0,
			"note":"Short integrated principal-world flight witness, not full-world traversal or a soak."})
	return true

func run() -> void:
	started_usec = Time.get_ticks_usec()
	root.size = Vector2i(1920,1080)
	root.gui_embed_subwindows = true
	if await launcher():
		if await compact_flight(): await large_worlds()
	await finish()

func finish() -> void:
	release_keys()
	if is_instance_valid(host):
		var worker = host.simulation_worker
		var owner_id := host.get_instance_id()
		host.queue_free()
		await process_frame
		await process_frame
		check(not is_instance_id_valid(owner_id) and not worker._thread.is_started(),"final teardown joins actual simulation owner")
	var result := {"checks":checks,"failures":failures,"stages":stages,
		"wall_seconds":float(Time.get_ticks_usec()-started_usec)/1000000.0,
		"runtime":Engine.get_version_info().string,"display":DisplayServer.get_name(),
		"native_sha256":FileAccess.get_sha256("res://addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so"),
		"scope":"Actual launcher and Workbench/native/Rapier integration; only input focus predicate overridden for headless operation. No Windows physical qualification or rendered screenshot."}
	var path := OS.get_environment("PIXELFLYERS_WORKBENCH_EVIDENCE")
	if not path.is_empty():
		var file := FileAccess.open(path,FileAccess.WRITE)
		if file!=null: file.store_string(JSON.stringify(result,"\t")); file.close()
	print("PIXELFLYERS_WORKBENCH_RESULT "+JSON.stringify(result))
	quit(1 if not failures.is_empty() else 0)
