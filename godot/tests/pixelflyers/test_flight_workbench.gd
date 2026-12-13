extends SceneTree

# Actual --pixelflyers launcher, Main, cellular worker and Rapier integration.
# Headless input overrides only the OS focused-window predicate, matching the
# existing Workbench input harness. No body, material or World is a mock.
const Setup = preload("res://scripts/workbench_setup.gd")
const Baseline = preload("res://scripts/workbench_material_baseline.gd")
const Structure = preload("res://scripts/pixelflyers/aircraft_structure.gd")
const Payload = preload("res://scripts/pixelflyers/payload.gd")
const Atmosphere = preload("res://scripts/pixelflyers/atmosphere.gd")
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
var save_names: Array[String] = []
var diagnostics: Array = []
var native_sha256_start := ""

func native_path() -> String:
	return "res://addons/cybersand_native/bin/"+("cybersand_native.windows.x86_64.dll" if OS.get_name()=="Windows" else "libcybersand_native.linux.x86_64.so")

func _initialize() -> void: run.call_deferred()

func check(ok: bool,label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("PIXELFLYERS_WORKBENCH: "+label)
		write_checkpoint()
	return ok

func until(predicate: Callable,label: String,timeout_ms: int = 20000) -> bool:
	print("PIXELFLYERS_WORKBENCH_WAIT "+label)
	var deadline := Time.get_ticks_msec()+timeout_ms
	while Time.get_ticks_msec()<deadline:
		if predicate.call(): return true
		if is_instance_valid(host) and host.simulation_worker!=null and host.simulation_worker.has_failed(): break
		if is_instance_valid(host) and (not host._workbench_frame_error.is_empty() \
				or (not host.microscenario_error.is_empty() and host.pending_microscenario_apply.is_empty())): break
		await process_frame
	var detail := ""
	if is_instance_valid(ui): detail += " / "+str(ui.message)
	if is_instance_valid(host): detail += " / "+str(host.microscenario_error)+" / "+str(host._workbench_frame_error)
	if is_instance_valid(host) and is_instance_valid(ui):
		diagnostics.append({"wait":label,"epoch":host._physical_epoch,"paused":host.paused,
			"pending_request_keys":host.pending_microscenario_apply.keys(),
			"physical_candidate":host._pending_physical_candidate!=null,"physical_terrain_ready":host._physical_terrain_ready,
			"flight_pending":ui.pixel_flight.pending.duplicate(true),"workbench_busy":ui.busy(),
			"latest_native_tick":host.latest_snapshot.tick_index if host.latest_snapshot!=null else -1,
			"latest_paused":host.latest_snapshot.paused if host.latest_snapshot!=null else false,
			"material_apply_serial":host._microscenario_request_serial})
	return check(false,label+" deadline/native failure"+detail)

func write_checkpoint() -> void:
	var path := OS.get_environment("PIXELFLYERS_WORKBENCH_EVIDENCE")
	if path.is_empty(): return
	var file := FileAccess.open(path+".partial",FileAccess.WRITE)
	if file!=null:
		file.store_string(JSON.stringify({"complete":false,"checks":checks,"failures":failures,
			"diagnostics":diagnostics,"stages":stages,"wall_seconds":float(Time.get_ticks_usec()-started_usec)/1000000.0},"\t"))
		file.close()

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
	var settled: bool = await until(func() -> bool: return host.latest_snapshot!=null and host.latest_snapshot.paused \
		and int(host.latest_snapshot.lab_context.get("workbench_pause_ack_serial",-1))>=serial,"native paused transfer boundary")
	# Match the production edit fence: consume the acknowledged copied payload
	# before treating UI telemetry as the stable pre-transaction state.
	if settled: host.apply_latest_rigid_body_results(host.latest_snapshot)
	return settled

func install(id: String,extent: Vector2i,model: String) -> bool:
	var epoch: int = host._physical_epoch
	var start := Time.get_ticks_usec()
	if not check(ui.pixelflyers_environment(id,extent,model),"request "+id+" "+str(extent)): return false
	if not await until(func() -> bool: return ready() and host._physical_epoch>epoch and host.world_extent==extent,
		"install "+id+" "+str(extent),90000): return false
	var snapshot: Dictionary = ui.pixelflyers_snapshot()
	check(snapshot.observation.get("model","")==model,"requested aircraft installed in "+id)
	check(host.image!=null and host.image.get_size()==extent,"actual native material publication dimensions "+id)
	var expected_view := (Vector2i(960,540) if model=="pxf_kestrel" else Vector2i(480,270)).min(extent)
	check(host.current_view_size==expected_view,"new flight environment installs aircraft-appropriate camera framing")
	stages.append({"stage":"install","environment":id,"extent":[extent.x,extent.y],"aircraft":model,
		"wall_seconds":float(Time.get_ticks_usec()-start)/1000000.0,"epoch":host._physical_epoch,
		"body_count":host.physical_actor_session.bodies().size(),"camera_view_size":[host.current_view_size.x,host.current_view_size.y],
		"presentation_policy":host.workbench_presentation_frame.get("policy","")})
	return true

func edit(operation: String,values: Dictionary = {}) -> bool:
	var epoch: int = host._physical_epoch
	var generation: int = host.latest_snapshot.render_world_generation
	var started := Time.get_ticks_usec()
	var retune := operation in ["flight","model","atmosphere","trim","flaps","airbrake","glide","assistance","unlimited_energy","environment_damage"]
	if not check(ui.pixelflyers_edit(operation,values),"request safe edit "+operation): return false
	if not await until(func() -> bool:
		if not ready(): return false
		if not retune: return host._physical_epoch>epoch
		var state: Dictionary = ui.pixelflyers_snapshot().state
		match operation:
			"flight": return is_equal_approx(float(state.flight.get(str(values.field),INF)),float(values.value))
			"model": return str(state.flight.model)==str(values.model)
			"atmosphere": return state.atmosphere==values.configuration
			"trim": return is_equal_approx(float(state.trim),float(values.value))
			"assistance": return str(state.assistance)==str(values.value)
			_: return bool(state.get(operation,not bool(values.enabled)))==bool(values.enabled)
		,"completed safe edit "+operation,30000): return false
	stages.append({"stage":"aircraft_edit","operation":operation,"retune":retune,
		"epoch_before":epoch,"epoch_after":host._physical_epoch,
		"world_generation_before":generation,"world_generation_after":host.latest_snapshot.render_world_generation,
		"wall_seconds":float(Time.get_ticks_usec()-started)/1000000.0})
	return true

func aircraft_material_counts() -> Dictionary:
	var counts: Dictionary = {}
	for actor: Dictionary in ui.applied.actors:
		var state: Dictionary = host.physical_actor_session.capture_aircraft_state(int(actor.id))
		if state.is_empty(): continue
		for value: Variant in state.structure.get("cells",[]):
			var material := int(value)
			if material>0: counts[material] = int(counts.get(material,0))+1
		for parcel: Dictionary in state.structure.get("pending",[]):
			var material := int(parcel.material)
			counts[material] = int(counts.get(material,0))+1
		var cargo: Dictionary = state.get("payload",{})
		if int(cargo.get("stock",0))>0:
			var material := int(cargo.material)
			counts[material] = int(counts.get(material,0))+int(cargo.stock)
	return counts

func material_ledger(label: String) -> Dictionary:
	# Request an owned native material copy through the existing worker mailbox.
	# Never read the mutable World from this main-thread test. Retry only if an
	# outbox acknowledgement changed source ownership during that bounded copy.
	for attempt: int in 8:
		if not await pause(): return {}
		var owned_before := aircraft_material_counts()
		var worker = host.simulation_worker
		var request: Dictionary = worker.material_capture_request(int(host.latest_snapshot.render_world_generation))
		if not check(request.get("ok",false),"native material accounting copy requested: "+label): return {}
		var token := int(request.token)
		if not await until(func() -> bool: return not worker.material_capture_poll(token).is_empty(),"native material accounting copy: "+label):
			worker.material_capture_cancel(token)
			return {}
		var capture: Dictionary = worker.material_capture_poll(token)
		worker.material_capture_finish(token,false)
		if not check(capture.get("ok",false),"complete native material accounting plane: "+label): return {}
		await process_frame
		await process_frame
		host.apply_latest_rigid_body_results(host.latest_snapshot)
		var owned_after := aircraft_material_counts()
		if owned_before!=owned_after: continue
		var cells: PackedByteArray = capture.cells
		var counts: Dictionary = {}
		for offset: int in range(0,cells.size(),2):
			var material := int(cells.decode_u16(offset))
			if material>0: counts[material] = int(counts.get(material,0))+1
		var total := counts.duplicate()
		for material: int in owned_after: total[material] = int(total.get(material,0))+int(owned_after[material])
		return {"label":label,"world":counts,"aircraft_and_pending":owned_after,"total":total,
			"world_sha256":capture.sha256,"world_generation":capture.generation,"native_tick":host.latest_snapshot.tick_index,
			"capture_attempts":attempt+1}
	check(false,"source ownership settles for material accounting: "+label)
	return {}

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
	old_worker = null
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
	var world_before_ballast: Dictionary = await material_ledger("before ballast")
	ui._camera.select(0)
	ui._zoom = 0
	ui.set_camera(0)
	ui._set_view(Vector2(32,240),Vector2i(240,135))
	var retained_camera_origin: Vector2 = host.camera_origin
	var retained_camera_size: Vector2i = host.current_view_size
	if not await edit("ballast",{"value":1.0}): return false
	var world_after_ballast: Dictionary = await material_ledger("after ballast")
	check(ui._camera.selected==0 and host.current_view_size==retained_camera_size and host.camera_origin==retained_camera_origin,
		"retained ballast reconstruction preserves manual camera framing")
	stages.append({"stage":"retained_cargo","before":payload,"after":ui.pixelflyers_snapshot().state.payload})
	check(int(ui.pixelflyers_snapshot().state.payload.stock)==stock,"retained reconstruction cannot refill acknowledged cargo")
	if world_before_ballast.is_empty() or world_after_ballast.is_empty(): return false
	check(world_before_ballast.world==world_after_ballast.world and world_before_ballast.total==world_after_ballast.total,
		"actual World and aircraft material counts survive ballast reconstruction")
	stages.append({"stage":"ballast_material_conservation","before":world_before_ballast,"after":world_after_ballast})
	if not await edit("replace",{"model":"pxf_icarus"}): return false
	var intact: Dictionary = ui.pixelflyers_snapshot()
	check(intact.state.structure.cells.has(107),"ICARUS contains its explicit native GypsumBoard reaction specimen")
	var world_before_geometry: Dictionary = await material_ledger("before geometry removal")
	ui._camera.select(2)
	ui.set_camera(2)
	if not await edit("damage_wing"): return false
	var damaged: Dictionary = ui.pixelflyers_snapshot()
	check(ui._camera.selected==2 and host.current_view_size==host.world_extent,
		"retained material geometry change preserves overview camera")
	var world_after_geometry: Dictionary = await material_ledger("after geometry removal")
	check(int(damaged.observation.pixelflyers.structure.occupied_cells)<int(intact.observation.pixelflyers.structure.occupied_cells),"Workbench material operation removes actual structure cells")
	check(float(damaged.observation.pixelflyers.mass)<float(intact.observation.pixelflyers.mass),"material geometry changes mechanical mass")
	stages.append({"stage":"geometry","before":intact.observation.pixelflyers.structure,"after":damaged.observation.pixelflyers.structure})
	if world_before_geometry.is_empty() or world_after_geometry.is_empty(): return false
	check(world_before_geometry.total==world_after_geometry.total,"World plus local structure, pending debris and cargo conserve actual material identities after wing removal")
	stages.append({"stage":"geometry_material_conservation","before":world_before_geometry,"after":world_after_geometry})
	if not await edit("cut_tail"): return false
	check(host.physical_actor_session.bodies().size()>1 and ui.applied.actors.size()>1,"disconnected aircraft material becomes independent physical fragments")
	return await persistence()

func persistence() -> bool:
	print("PIXELFLYERS_WORKBENCH_STAGE snapshot persistence")
	if not await pause(): return false
	var before: Dictionary = ui.pixelflyers_snapshot()
	var saved_extent: Vector2i = host.world_extent
	var actors: int = ui.applied.actors.size()
	save_name = "pxf-integration-"+str(OS.get_process_id())+"-"+str(Time.get_ticks_usec())
	save_names.append(save_name)
	if not check(ui.pixelflyers_save_snapshot(save_name),"material flight snapshot queued"): return false
	if not await until(func() -> bool: return ui.pixel_flight.pending.is_empty() and ui.pixel_flight._save_name.is_empty() \
		and not ui.is_flatten_pending() and ui.message.begins_with("Saved"),"native material and aircraft snapshot saved",90000): return false
	var loaded: Dictionary = Baseline.read_named(save_name)
	if not check(loaded.get("flattened",false) and not loaded.has("error"),"saved checksummed material document independently readable / "+str(loaded.get("error",""))): return false
	var expected_actor: Dictionary = ui.actor(loaded.setup,ui.selected_id())
	var expected: Dictionary = expected_actor.pixelflyers
	check(expected.payload.stock==before.state.payload.stock,"saved material payload retains acknowledged stock")
	var epoch: int = host._physical_epoch
	if not check(ui.pixelflyers_load_snapshot(save_name),"named flight snapshot reopen requested through owner facade"): return false
	if not await until(func() -> bool: return ready() and host._physical_epoch>epoch,"saved snapshot reconstructed",90000): return false
	var after: Dictionary = ui.pixelflyers_snapshot()
	check(host.world_extent==saved_extent and host.image!=null and host.image.get_size()==saved_extent,
		"live World and native material publication retain saved canvas dimensions")
	# The file contains JSON arrays/numbers, while native export contains packed
	# byte/int arrays. Compare canonical admitted native state, not Variant types.
	var persisted_structure := Structure.new()
	check(persisted_structure.restore(expected.structure).get("accepted",false),"saved local structure independently restores through native validation")
	var canonical_structure: Dictionary = persisted_structure.export_state()
	stages.append({"stage":"persistence_local_state",
		"expected_structure_sha256":JSON.stringify(canonical_structure,"",true,true).sha256_text(),
		"actual_structure_sha256":JSON.stringify(after.state.structure,"",true,true).sha256_text(),
		"expected_pending_cells":canonical_structure.get("pending",[]).size(),
		"actual_pending_cells":after.state.structure.get("pending",[]).size(),
		"expected_payload":expected.payload,"actual_payload":after.state.payload})
	check(ui.applied.actors.size()==actors,"fragment population survives snapshot reconstruction")
	check(after.state.payload==expected.payload,"cargo ledger survives save and reopen exactly")
	check(after.state.structure==canonical_structure,"damaged local material and ownership outbox survive save and reopen")
	var persisted_atmosphere := Atmosphere.new()
	check(persisted_atmosphere.configure(expected.atmosphere),"saved atmosphere independently restores through field validation")
	check(after.state.atmosphere==persisted_atmosphere.configuration(),"canonical authored atmosphere survives save and reopen")
	var expected_position := Vector2(float(expected_actor.spawn[0]),float(expected_actor.spawn[1]))
	var expected_motion: Dictionary = expected_actor.get("pixelflyers_motion",{})
	check(not expected_motion.is_empty(),"saved mechanical state includes actual rigid-body motion")
	if not expected_motion.is_empty():
		var expected_velocity := Vector2(float(expected_motion.velocity[0]),float(expected_motion.velocity[1]))
		check(Vector2(after.observation.position).distance_to(expected_position)<0.001 \
			and Vector2(after.observation.velocity).distance_to(expected_velocity)<0.001,
			"reopened rigid-body position and velocity preserve saved motion")
		check(absf(angle_difference(float(after.observation.rotation),deg_to_rad(float(expected_actor.get("spawn_rotation_degrees",0.0)))))<0.00001 \
			and absf(float(after.observation.angular_velocity)-float(expected_motion.angular_velocity))<0.00001,
			"reopened attitude and angular velocity preserve saved motion")
	check(after.observation.pixelflyers.held.is_empty(),"held controls do not survive save/reopen as latched inputs")
	check(host.paused,"reopened mechanical relationships start paused")
	stages.append({"stage":"persistence","actors":actors,"extent":[saved_extent.x,saved_extent.y],"baseline_bytes":loaded.baseline.cells.size(),
		"sha256":loaded.baseline.sha256,"payload":after.state.payload,"paused":host.paused})
	if saved_extent.x*saved_extent.y==8388608:
		return await verify_principal_reopened_material(loaded.baseline)
	return true

func verify_principal_reopened_material(expected: Dictionary) -> bool:
	# This is an owned worker copy of the reconstructed native World.
	# Compare packed bytes directly; do not scan/count sixteen MiB in GDScript.
	if not await pause(): return false
	var state: Dictionary = ui.pixelflyers_snapshot().state
	if not check(state.structure.get("pending",[]).is_empty(),
			"principal reopen comparison has no pending structural transfer"): return false
	var worker = host.simulation_worker
	var generation: int = host.latest_snapshot.render_world_generation
	var tick_before: int = host.latest_snapshot.tick_index
	var request: Dictionary = worker.material_capture_request(generation)
	if not check(request.get("ok",false),"reopened principal native plane copy requested"): return false
	var token := int(request.token)
	if not await until(func() -> bool: return not worker.material_capture_poll(token).is_empty(),
			"reopened principal native plane copied",20000):
		worker.material_capture_cancel(token)
		return false
	var captured: Dictionary = worker.material_capture_poll(token)
	worker.material_capture_finish(token,false)
	if not check(captured.get("ok",false) and captured.get("cells") is PackedByteArray,
			"reopened principal native copy is complete and owned"): return false
	var shape_matches: bool = captured.extent==expected.extent and captured.generation==generation
	var hash_matches: bool = str(captured.sha256)==str(expected.sha256)
	var bytes_match: bool = captured.cells==expected.cells
	check(shape_matches,"reopened native material copy matches the saved shape and current generation")
	check(hash_matches and bytes_match,"actual reopened principal native plane equals every saved material byte and SHA")
	stages.append({"stage":"principal_reopened_material","extent":[expected.extent.x,expected.extent.y],
		"payload_bytes":captured.cells.size(),"saved_sha256":expected.sha256,"native_plane_sha256":captured.sha256,
		"world_generation":generation,"native_tick_before_request":tick_before,
		"native_tick_after_capture":host.latest_snapshot.tick_index,"shape_matches":shape_matches,
		"hash_matches":hash_matches,"bytes_match":bytes_match,
		"scope":"Paused worker-owned material capture after actual full World reconstruction; exact packed-byte equality, no live World access or GDScript per-cell loop."})
	return shape_matches and hash_matches and bytes_match

func large_worlds() -> bool:
	print("PIXELFLYERS_WORKBENCH_STAGE principal large worlds")
	if not await install("skyline",Vector2i(8192,1024),"pxf_kestrel"): return false
	# Explicit Flight Lab tuning; native world, CCD and timestep stay ordinary.
	if not await edit("flight",{"field":"max_thrust","value":210.0}): return false
	if not await edit("trim",{"value":0.20}): return false
	if not await edit("assistance",{"value":"manual"}): return false
	if not await trajectory("skyline_horizontal","x",8192.0*0.96,3600): return false
	if not await stock_high_speed_skyline(): return false
	if not await persistence(): return false
	if not await install("stratos",Vector2i(4096,2048),"pxf_helix"): return false
	if not await edit("assistance",{"value":"attitude"}): return false
	if not await trajectory("stratos_vertical","y",204.8,1200): return false
	return await persistence()

func stock_high_speed_skyline() -> bool:
	# Author initial conditions through the ordinary World reconstruction path.
	# No transform/velocity corrections occur after actual flight begins.
	if not await pause(): return false
	var candidate: Dictionary = ui.applied.duplicate(true)
	var initial_position := Vector2(8192.0*0.08,280.0)
	candidate.actors = [Setup.instance("pxf_kestrel",1,initial_position)]
	candidate.actors[0].spawn_rotation_degrees = 0.0
	candidate.actors[0]["pixelflyers_motion"] = {"velocity":[0.0,0.0],"angular_velocity":0.0}
	candidate.actors[0].pixelflyers.atmosphere = ui.pixelflyers_snapshot().state.atmosphere.duplicate(true)
	candidate.actors[0].pixelflyers.trim = 0.74
	candidate.actors[0].pixelflyers.assistance = "altitude"
	candidate.selected = 1
	candidate.next_id = 2
	var epoch: int = host._physical_epoch
	var started := Time.get_ticks_usec()
	if not check(ui.apply(candidate),"author stock-thrust SKYLINE at initial altitude280"): return false
	if not await until(func() -> bool: return ready() and host._physical_epoch>epoch and host.world_extent==Vector2i(8192,1024),
			"stock-thrust principal initial conditions installed",90000): return false
	if not check(ui.pilot_instance(1),"production input pilot owns stock high-speed aircraft"): return false
	var initial: Dictionary = ui.pixelflyers_snapshot()
	check(is_equal_approx(float(initial.state.flight.max_thrust),2100.0),"high-speed case retains stock KESTREL thrust2100")
	check(Vector2(initial.observation.position).distance_to(initial_position)<0.001,
		"high-speed aircraft starts at its admitted authored initial position")
	check(Vector2(initial.observation.velocity).length()<0.001,"high-speed case begins with its authored zero velocity")
	stages.append({"stage":"stock_high_speed_initial_conditions","extent":[8192,1024],
		"aircraft":"pxf_kestrel","authored_position":[initial_position.x,initial_position.y],"authored_velocity":[0.0,0.0],
		"position":[initial.observation.position.x,initial.observation.position.y],"velocity":[initial.observation.velocity.x,initial.observation.velocity.y],
		"maximum_thrust":initial.state.flight.max_thrust,"trim":initial.state.trim,"assistance":initial.state.assistance,
		"physics_epoch":host._physical_epoch,"world_generation":host.latest_snapshot.render_world_generation,
		"install_wall_seconds":float(Time.get_ticks_usec()-started)/1000000.0,
		"scope":"Ordinary complete native SKYLINE with stock aircraft, authored initial conditions and bounded flight-model assistance; subsequent movement comes only from actual forces."})
	return await trajectory("skyline_stock_high_speed","x",8192.0*0.96,1200)

func environmental_failure() -> bool:
	print("PIXELFLYERS_WORKBENCH_STAGE containment / environmental reactions")
	if not await install("aerolab",Vector2i(512,512),"pxf_icarus"): return false
	if not await edit("breach_cargo"): return false
	var before: Dictionary = ui.pixelflyers_snapshot()
	check(bool(before.observation.pixelflyers.leaking),"native exterior connectivity reports breached cargo containment")
	var actor_id: int = ui.selected_id()
	var stock := int(before.state.payload.stock)
	ui.release_pilot()
	if not check(ui.select_instance(0),"observer can leave the leaking aircraft unselected"): return false
	if not check(ui.toggle_pause(),"resume unpiloted containment witness"): return false
	if not await until(func() -> bool:
		return int(host.physical_actor_session.capture_aircraft_state(actor_id).payload.stock)<=stock-4,
		"unselected breached compartment releases actual Water",10000): return false
	if not await pause(): return false
	if not check(ui.select_instance(actor_id),"inspect leaking aircraft after autonomous transfer"): return false
	var after: Dictionary = ui.pixelflyers_snapshot()
	var cargo: Dictionary = after.state.payload
	check(ui.pilot_id()==0 and after.observation.pixelflyers.held.is_empty(),"leakage does not require a pilot or held dispensing input")
	check(int(cargo.stock)==int(cargo.supplied)+int(cargo.collected)-int(cargo.released),"autonomous leakage maintains exact material ownership ledger")
	check(after.observation.pixelflyers.payload==cargo,"paused leakage telemetry exposes the acknowledged cargo ledger")
	check(is_equal_approx(float(after.observation.pixelflyers.mass),float(ui.body_state(actor_id).mass)),"paused leakage mass telemetry matches the live physical body")
	check(float(after.observation.pixelflyers.mass)<float(before.observation.pixelflyers.mass),"acknowledged leakage reduces actual mechanical mass")
	check(int(after.observation.pixelflyers.payload_receipt.get("requested",0))==1,"breach leakage remains bounded to one cell per accepted sample")
	stages.append({"stage":"compartment_leak","stock_before":stock,"stock_after":cargo.stock,
		"mass_before":before.observation.pixelflyers.mass,"mass_after":after.observation.pixelflyers.mass,
		"compartments":after.observation.pixelflyers.structure.compartments,"receipt":after.observation.pixelflyers.payload_receipt,
		"unpiloted":true,"unselected_during_release":true})
	# A finite, actual native Fire reservoir surrounds an initially stationary
	# aircraft. Zero base gravity and zero initial velocity are authored initial
	# conditions; all contact observations, reactions and rebuilds use production
	# owners. No direct World read, injected contact or runtime pose correction.
	if not await install("aerolab",Vector2i(512,512),"pxf_icarus"): return false
	var candidate: Dictionary = ui.applied.duplicate(true)
	candidate.edits = [[0,500,512,12,1],[100,120,100,140,6]]
	candidate.actors[0].spawn = [150.0,160.0]
	candidate.actors[0]["pixelflyers_motion"] = {"velocity":[0.0,0.0],"angular_velocity":0.0}
	candidate.actors[0].pixelflyers.flight.gravity = 0.0
	candidate.actors[0].pixelflyers.flight.model = "thrust"
	candidate.actors[0].pixelflyers.environment_damage = true
	candidate.actors[0].pixelflyers.atmosphere = Atmosphere.default_config()
	var empty_cargo := Payload.new()
	empty_cargo.configure({"capacity":64,"stock":0})
	candidate.actors[0].pixelflyers.payload = empty_cargo.snapshot()
	var epoch: int = host._physical_epoch
	if not check(ui.apply(candidate),"author actual finite Fire contact fixture"): return false
	if not await until(func() -> bool: return ready() and host._physical_epoch>epoch,"native Fire fixture installed"): return false
	var intact: Dictionary = ui.pixelflyers_snapshot()
	check(intact.state.structure.cells.has(107),"ICARUS contains its explicit native GypsumBoard reaction specimen")
	var world_before: Dictionary = await material_ledger("before environmental reaction")
	if world_before.is_empty(): return false
	check(int(world_before.world.get(6,0))>0,"environmental fixture contains actual native Fire cells")
	if not check(ui.toggle_pause(),"run actual source-preserving environmental reaction"): return false
	var reaction_deadline := Time.get_ticks_msec()+20000
	var reaction_found := false
	var contact_trace: Array = []
	var last_scan := -2
	while Time.get_ticks_msec()<reaction_deadline:
		var copied: Dictionary = host.latest_snapshot.lab_context.get("pixelflyers_payload",{})
		for receipt: Dictionary in copied.get("actors",[]):
			var scanned_sample := int(receipt.get("contacts_sample",-1))
			if scanned_sample!=last_scan and contact_trace.size()<40:
				contact_trace.append({"sample":copied.get("sample",-1),"contacts_sample":scanned_sample,
					"contacts_scanned":receipt.get("contacts_scanned",0),"contacts":receipt.get("contacts",[]).duplicate(true),
					"semantic_tick":host.physical_actor_session.tick,"native_tick":host.latest_snapshot.tick_index,
					"body":ui.body_state(ui.selected_id()).duplicate(true)})
				last_scan = scanned_sample
		for row: Dictionary in ui.pixel_flight.environment_reactions:
			if int(row.contact.get("environment_material",-1))==6 and bool(row.result.get("accepted",false)) and int(row.result.get("changed_cells",0))>0:
				reaction_found = true
		if reaction_found and ready(): break
		if host.simulation_worker.has_failed() or not host._workbench_frame_error.is_empty(): break
		await process_frame
	check(reaction_found,"actual worker Fire contact commits native structural material reaction")
	if not await until(ready,"environmental geometry reconstruction settles"): return false
	if not await pause(): return false
	var damaged: Dictionary = ui.pixelflyers_snapshot()
	check(int(damaged.observation.pixelflyers.structure.occupied_cells)<int(intact.observation.pixelflyers.structure.occupied_cells),"native Fire reaction changes real aircraft geometry")
	check(float(damaged.observation.pixelflyers.mass)<float(intact.observation.pixelflyers.mass),"native Fire reaction changes actual rigid-body mass")
	var world_after: Dictionary = await material_ledger("after environmental reaction")
	stages.append({"stage":"environmental_reaction","reactions":ui.pixel_flight.environment_reactions.duplicate(true),
		"before":intact.observation.pixelflyers.structure,"after":damaged.observation.pixelflyers.structure,
		"contact_trace":contact_trace,"environment_damage":intact.state.environment_damage,
		"start_position":intact.observation.position,"end_position":damaged.observation.position,
		"world_before":world_before,"world_after":world_after,
		"scope":"Finite native Fire evolves normally; sampled source-preserving pair reaction changes local geometry through the acknowledged pause boundary. No full thermodynamic aircraft model."})
	return reaction_found

func native_timing_sample() -> Dictionary:
	# Read only completed publications and cached bridge timers; no World query,
	# geometry traversal or full aircraft snapshot enters the per-step profile.
	var latest = host.latest_snapshot
	if latest==null: return {}
	var result: Dictionary = {"native_usec":latest.simulation_time_ms*1000.0,
		"worker_step_usec":latest.worker_step_time_ms*1000.0,
		"snapshot_copy_usec":latest.snapshot_copy_time_ms*1000.0,
		"active_blocks":latest.active_blocks_last_tick,"scanned_cells":latest.scanned_last_tick}
	result.merge(preload("res://scripts/pixelflyers/timing_observation.gd").snapshot_fields(latest,Time.get_ticks_usec()))
	var session = host.physical_actor_session
	if session!=null and session.bridge!=null:
		result.merge({"step_usec":session.bridge.last_step_time_ms()*1000.0,
			"flush_usec":session.bridge.last_flush_time_ms()*1000.0,
			"collider_update_usec":session.bridge.last_hard_surface_build_time_ms()*1000.0})
	return result

func copied_wave_profile() -> Dictionary:
	var latest = host.latest_snapshot
	if latest==null: return {}
	var wave: Dictionary = latest.lab_context.get("wave_flow",{})
	var result: Dictionary = {"world_generation":latest.physics_world_generation,
		"rigid_epoch":latest.rigid_body_epoch,"native_tick":latest.tick_index,"column_probe":{}}
	for key_name: String in ["enabled","completed_tick","ticks","rounds","last_tasks","last_solved_chunks",
			"chunks","active_chunks","resident_cell_bytes","workers_requested","workers_observed"]:
		var value: Variant = wave.get(key_name)
		if value is bool or ((value is int or value is float) and is_finite(float(value))): result[key_name] = value
	var probe: Dictionary = wave.get("column_probe",{})
	for key_name: String in probe:
		var value: Variant = probe[key_name]
		if value is bool or ((value is int or value is float) and is_finite(float(value))): result.column_probe[key_name] = value
	if probe.get("schema","")=="PUBPRES-WAVE-COLUMNS-V1": result.column_probe["schema"] = probe.schema
	return result

func check_wave_interval(before: Dictionary,after: Dictionary,label: String) -> void:
	var valid: bool = before.get("world_generation",-1)==after.get("world_generation",-2) \
		and before.get("rigid_epoch",-1)==after.get("rigid_epoch",-2)
	var stage_keys: Array[String] = ["prepare_ns","column_ns","flux_ns","apply_ns","merge_ns","launch_ns"]
	for endpoint: Dictionary in [before,after]:
		var probe: Dictionary = endpoint.get("column_probe",{})
		valid = valid and endpoint.get("enabled",false)==true and probe.get("schema","")=="PUBPRES-WAVE-COLUMNS-V1" \
			and endpoint.get("completed_tick",-1)==endpoint.get("native_tick",-2) \
			and probe.get("ticks",-1)==endpoint.get("ticks",-2)
		for stage_key: String in stage_keys:
			var value: Variant = probe.get(stage_key)
			valid = valid and value is int and int(value)>=0
	if valid:
		valid = int(after.ticks)>int(before.ticks)
		for stage_key: String in stage_keys:
			valid = valid and int(after.column_probe[stage_key])>=int(before.column_probe[stage_key])
	check(valid,"actual monotone Wave stage counters span one completed owner interval "+label)

func observe_native_profiles(whole: Variant,later: Variant,middle: Dictionary,sample: Dictionary,label: String) -> void:
	whole.observe(sample)
	if not middle.is_empty():
		later.observe(sample)
		return
	var identity: Dictionary = sample.get("timing",{})
	if not bool(identity.get("native_completion_valid",false)) or int(identity.get("native_tick",-1))<90: return
	if later.begin({"case":label,"split_rule":"First valid observed native tick at least90; not a sleep-state detection."},identity):
		middle.merge(copied_wave_profile())

func check_profile_split(before: Dictionary,middle: Dictionary,after: Dictionary,later: Dictionary,label: String) -> void:
	check(int(later.get("accepted_native_samples",0))>10 and later.get("boundary_change",{}).is_empty()
		and int(later.get("baseline_native_tick",-1))==int(middle.get("native_tick",-2)),
		"later interval retains an explicit measured native baseline "+label)
	check_wave_interval(before,middle,label+" initial interval")
	check_wave_interval(middle,after,label+" later interval")

func trajectory(label: String,axis: String,target: float,maximum_steps: int) -> bool:
	var before: Dictionary = ui.pixelflyers_snapshot()
	var start := Time.get_ticks_usec()
	if not check(ui.toggle_pause(),"start principal trajectory "+label): return false
	if not await physics_steps(3,"principal world input rearm"): return false
	var native_profile = preload("res://scripts/pixelflyers/native_timing_profile.gd").new()
	check(native_profile.begin({"case":label,"extent":[host.world_extent.x,host.world_extent.y],
		"sampling_starts_after_input_rearm":true},native_timing_sample().get("timing",{})),"start bounded native profile "+label)
	var wave_profile_before := copied_wave_profile()
	var later_profile = preload("res://scripts/pixelflyers/native_timing_profile.gd").new()
	var wave_profile_middle: Dictionary = {}
	key(KEY_W,true)
	var deadline := Time.get_ticks_msec()+180000
	var reached := false
	var path: Array = []
	var bands: Dictionary = {}
	var observed_steps := -1
	var visible_observations := 0
	var missing_observations := 0
	var maximum_speed := 0.0
	var maximum_worker_ms := 0.0
	var maximum_copy_ms := 0.0
	var maximum_rapier_step_ms := 0.0
	var maximum_rapier_flush_ms := 0.0
	var peak_counts: Dictionary = {}
	var count_observations := 0
	var minimum_y := INF
	var maximum_y := -INF
	while Time.get_ticks_msec()<deadline:
		if host.simulation_worker.has_failed() or not host._workbench_frame_error.is_empty(): break
		var tick: int = host.physical_actor_session.tick
		var state: Dictionary = ui.body_state(ui.selected_id())
		if state.is_empty() or not Vector2(state.position).is_finite() or not Vector2(state.linear_velocity).is_finite(): break
		var point: Vector2 = state.position
		if point.x<0 or point.y<0 or point.x>host.world_extent.x or point.y>host.world_extent.y: break
		maximum_speed = maxf(maximum_speed,Vector2(state.linear_velocity).length())
		minimum_y = minf(minimum_y,point.y)
		maximum_y = maxf(maximum_y,point.y)
		maximum_worker_ms = maxf(maximum_worker_ms,float(host.latest_snapshot.worker_step_time_ms))
		maximum_copy_ms = maxf(maximum_copy_ms,float(host.latest_snapshot.snapshot_copy_time_ms))
		bands[int(floorf((point.x if axis=="x" else point.y)/64.0))] = true
		if tick!=observed_steps:
			observe_native_profiles(native_profile,later_profile,wave_profile_middle,native_timing_sample(),label)
			var bridge = host.physical_actor_session.bridge
			var counts: Dictionary = bridge.collider_counts()
			for metric: String in ["body_count","body_collider_count","terrain_collider_count","collider_count"]:
				if counts.has(metric): peak_counts[metric] = maxi(int(peak_counts.get(metric,counts[metric])),int(counts[metric]))
			count_observations += 1
			maximum_rapier_step_ms = maxf(maximum_rapier_step_ms,bridge.last_step_time_ms())
			maximum_rapier_flush_ms = maxf(maximum_rapier_flush_ms,bridge.last_flush_time_ms())
			if host.workbench_presentation_frame.get("poses",{}).has(0): visible_observations += 1
			else: missing_observations += 1
			if path.is_empty() or tick-int(path[-1].tick)>=60:
				path.append({"tick":tick,"position":[point.x,point.y],"velocity":[state.linear_velocity.x,state.linear_velocity.y],
					"native_tick":host.latest_snapshot.tick_index,"active_blocks":host.latest_snapshot.active_blocks_last_tick,
					"worker_step_ms":host.latest_snapshot.worker_step_time_ms,"hard_surface_revision":host.latest_snapshot.hard_surface_revision,
					"colliders":counts.duplicate(true),"rapier_step_ms":bridge.last_step_time_ms(),"rapier_flush_ms":bridge.last_flush_time_ms()})
			observed_steps = tick
		if (axis=="x" and point.x>=target) or (axis=="y" and point.y<=target): reached=true; break
		if tick-int(before.semantic_tick)>=maximum_steps: break
		await process_frame
	if not await pause(): return false
	var after: Dictionary = ui.pixelflyers_snapshot()
	var elapsed := float(Time.get_ticks_usec()-start)/1000000.0
	var final_native_sample := native_timing_sample()
	var native_timing: Dictionary = native_profile.finish(final_native_sample)
	var later_native_timing: Dictionary = later_profile.finish(final_native_sample)
	var wave_profile_after := copied_wave_profile()
	check_profile_split(wave_profile_before,wave_profile_middle,wave_profile_after,later_native_timing,label)
	check(int(native_timing.accepted_native_samples)>20 and native_timing.boundary_change.is_empty(),
		"principal route samples fresh native completions in one owner generation "+label)
	check_wave_interval(wave_profile_before,wave_profile_after,label)
	check(reached,"principal force-only trajectory reaches destination: "+label)
	if label=="skyline_stock_high_speed":
		check(maximum_speed>=700.0,"stock-thrust native World traversal exceeds700cells/s")
	check(Vector2(after.observation.position).is_finite() and Vector2(after.observation.velocity).is_finite(),"principal trajectory remains numerically finite: "+label)
	check(visible_observations>20,"principal trajectory publishes actual aircraft presentation poses: "+label)
	check(missing_observations==0,"principal trajectory never withholds an observed aircraft pose: "+label)
	check(not host.simulation_worker.has_failed() and host._workbench_frame_error.is_empty(),"principal trajectory retains native/presentation consistency: "+label)
	stages.append({"stage":"principal_world_traversal","case":label,"reached":reached,"extent":[host.world_extent.x,host.world_extent.y],
		"aircraft":after.observation.model,"force_model":after.state.flight.model,"maximum_thrust":after.state.flight.max_thrust,
		"trim":after.state.trim,"assistance":after.state.assistance,"pump":false,"unweight":false,"boost":false,
		"start_position":[before.observation.position.x,before.observation.position.y],"end_position":[after.observation.position.x,after.observation.position.y],
		"maximum_speed":maximum_speed,"minimum_y":minimum_y,"maximum_y":maximum_y,"spatial_bands_64_cells":bands.size(),
		"physical_steps":int(after.semantic_tick)-int(before.semantic_tick),"native_steps":int(after.native_tick)-int(before.native_tick),
		"wall_seconds":elapsed,"semantic_steps_per_wall_second":float(int(after.semantic_tick)-int(before.semantic_tick))/maxf(0.0001,elapsed),
		"native_timing_profile":native_timing,"later_native_timing_profile":later_native_timing,
		"wave_profile_before":wave_profile_before,"wave_profile_middle":wave_profile_middle,"wave_profile_after":wave_profile_after,
		"maximum_worker_step_ms":maximum_worker_ms,"maximum_snapshot_copy_ms":maximum_copy_ms,
		"maximum_rapier_step_ms":maximum_rapier_step_ms,"maximum_rapier_flush_ms":maximum_rapier_flush_ms,
		"peak_collider_counts":peak_counts,"collider_count_observations":count_observations,
		"performance_before":before.get("performance",{}),"performance_after":after.get("performance",{}),
		"visible_pose_observations":visible_observations,"missing_pose_observations":missing_observations,"path":path,
		"scope":"Actual force-only main/worker/Rapier traversal; explicit profile, ordinary native world, no pose steering. CPU publication evidence; headless rendering is not physical visual qualification."})
	return reached


func integrated_mixed_operation() -> bool:
	print("PIXELFLYERS_WORKBENCH_STAGE6000-step mixed native World operation")
	if not await install("aerolab",Vector2i(512,512),"pxf_wisp"): return false
	var candidate: Dictionary = ui.applied.duplicate(true)
	candidate.edits.append_array([[0,0,3,512,58],[509,0,3,512,58],[0,0,512,3,58]])
	candidate.actors = []
	var models: Array[String] = ["pxf_wisp","pxf_albatross","pxf_nimbus","pxf_icarus"]
	for index: int in models.size():
		var actor: Dictionary = Setup.instance(models[index],index+1,Vector2(90.0+100.0*index,170.0))
		actor["pixelflyers_motion"] = {"velocity":[0.0,0.0],"angular_velocity":0.0}
		actor.pixelflyers.atmosphere = Atmosphere.preset("gusts",Vector2(512,512))
		actor.pixelflyers.atmosphere.seed = 713
		actor.pixelflyers.assistance = "hover" if index in [0,2] else "attitude"
		candidate.actors.append(actor)
	candidate.selected = 4
	candidate.next_id = 5
	var epoch: int = host._physical_epoch
	if not check(ui.apply(candidate),"author mixed material aircraft in actual enclosed AEROLAB"): return false
	if not await until(func() -> bool: return ready() and host._physical_epoch>epoch,"install mixed aircraft population",30000): return false
	if not await edit("cut_tail"): return false
	var expected_bodies: int = host.physical_actor_session.bodies().size()
	check(expected_bodies>models.size(),"mixed workload includes actual independently owned native material fragments")
	if not check(ui.select_instance(3) and ui.pilot_instance(3),"pilot material carrier during mixed operation"): return false
	var before: Dictionary = ui.pixelflyers_snapshot()
	var initial_counts: Dictionary = host.physical_actor_session.bridge.collider_counts()
	var operation_epoch: int = host._physical_epoch
	var operation_session: int = host.physical_actor_session.get_instance_id()
	var identity_stable := true
	var initial_memory := int(Performance.get_monitor(Performance.MEMORY_STATIC))
	var maximum_memory := initial_memory
	var maximum_speed := 0.0
	var minimum_body_count := expected_bodies
	var maximum_body_count := expected_bodies
	var missing_poses := 0
	var observed_samples := 0
	var finite := true
	var faults: Array[String] = []
	var traces: Array = []
	var worker_times: Array[float] = []
	var physics_times: Array[float] = []
	var weather_before: float = ui.pixel_flight.weather.seconds
	var started := Time.get_ticks_usec()
	if not check(ui.toggle_pause(),"start6000-step mixed operation"): return false
	if not await physics_steps(3,"mixed operation input rearm"): return false
	var native_profile = preload("res://scripts/pixelflyers/native_timing_profile.gd").new()
	check(native_profile.begin({"case":"integrated_mixed_operation","extent":[512,512],
		"sampling_starts_after_input_rearm":true},native_timing_sample().get("timing",{})),"start bounded mixed native profile")
	var wave_profile_before := copied_wave_profile()
	var later_profile = preload("res://scripts/pixelflyers/native_timing_profile.gd").new()
	var wave_profile_middle: Dictionary = {}
	key(KEY_V,true)
	var deadline := Time.get_ticks_msec()+240000
	var observed_tick := -1
	var next_trace: int = int(before.semantic_tick)+300
	while host.physical_actor_session.tick-int(before.semantic_tick)<6000 and Time.get_ticks_msec()<deadline:
		if host._physical_epoch!=operation_epoch or host.physical_actor_session.get_instance_id()!=operation_session:
			identity_stable = false
			break
		var tick: int = host.physical_actor_session.tick
		if host.simulation_worker.has_failed() or not host._workbench_frame_error.is_empty(): break
		if tick!=observed_tick:
			observe_native_profiles(native_profile,later_profile,wave_profile_middle,native_timing_sample(),"mixed operation")
			observed_tick = tick
			observed_samples += 1
			var counts: Dictionary = host.physical_actor_session.bridge.collider_counts()
			minimum_body_count = mini(minimum_body_count,int(counts.body_count))
			maximum_body_count = maxi(maximum_body_count,int(counts.body_count))
			maximum_memory = maxi(maximum_memory,int(Performance.get_monitor(Performance.MEMORY_STATIC)))
			worker_times.append(float(host.latest_snapshot.worker_step_time_ms))
			physics_times.append(host.physical_actor_session.bridge.last_step_time_ms())
			for actor: Dictionary in ui.applied.actors:
				var body: Dictionary = ui.body_state(int(actor.id))
				if body.is_empty() or not Vector2(body.position).is_finite() or not Vector2(body.linear_velocity).is_finite() \
						or not is_finite(float(body.rotation)) or not is_finite(float(body.angular_velocity)) or not is_finite(float(body.mass)) or float(body.mass)<=0.0:
					finite = false
					break
				maximum_speed = maxf(maximum_speed,Vector2(body.linear_velocity).length())
				var slot: int = host.physical_actor_session.slot_for_instance(int(actor.id))
				var observation: Dictionary = host.physical_actor_session._view(slot,false)
				if not str(observation.get("fault","")).is_empty(): faults.append(str(observation.fault))
				if not host.workbench_presentation_frame.get("poses",{}).has(slot): missing_poses += 1
			if not finite or not faults.is_empty(): break
			if tick>=next_trace:
				traces.append({"physical_tick":tick,"native_tick":host.latest_snapshot.tick_index,
					"collider_counts":counts,"godot_tracked_static_bytes":int(Performance.get_monitor(Performance.MEMORY_STATIC)),
					"active_blocks":host.latest_snapshot.active_blocks_last_tick,"worker_step_ms":host.latest_snapshot.worker_step_time_ms})
				next_trace += 300
		await process_frame
	if not await pause(): return false
	var after: Dictionary = ui.pixelflyers_snapshot()
	var completed_steps: int = int(after.semantic_tick)-int(before.semantic_tick)
	var cargo: Dictionary = after.state.payload
	var final_native_sample := native_timing_sample()
	var native_timing: Dictionary = native_profile.finish(final_native_sample)
	var later_native_timing: Dictionary = later_profile.finish(final_native_sample)
	var wave_profile_after := copied_wave_profile()
	check_profile_split(wave_profile_before,wave_profile_middle,wave_profile_after,later_native_timing,"mixed operation")
	check(int(native_timing.accepted_native_samples)>100 and native_timing.boundary_change.is_empty(),
		"mixed workload samples fresh native completions in one physical owner")
	check_wave_interval(wave_profile_before,wave_profile_after,"mixed operation")
	worker_times.sort()
	physics_times.sort()
	check(completed_steps>=6000,"mixed native World completes6000physicalsteps")
	check(identity_stable and host._physical_epoch==operation_epoch and host.physical_actor_session.get_instance_id()==operation_session,
		"mixed operation retains one physical epoch and session")
	check(int(after.native_tick)-int(before.native_tick)>=completed_steps-2,"mixed physical operation advances the actual native World")
	check(finite and faults.is_empty(),"mixed aircraft and fragments retain finite valid mechanical state")
	check(minimum_body_count==expected_bodies and maximum_body_count==expected_bodies,"mixed operation retains exactly its admitted rigid bodies")
	check(missing_poses==0 and observed_samples>100,"mixed operation publishes every observed admitted body")
	check(int(cargo.released)>int(before.state.payload.released),"mixed operation dispenses actual native material")
	check(int(cargo.stock)==int(cargo.supplied)+int(cargo.collected)-int(cargo.released),"mixed operation cargo ledger closes")
	check(not host.simulation_worker.has_failed() and host._workbench_frame_error.is_empty(),"mixed operation preserves native and presentation owners")
	var weather_delta: float = ui.pixel_flight.weather.seconds-weather_before
	check(absf(weather_delta-completed_steps/60.0)<0.00001,"mixed damaged fleet and cargo share exactly the completed host weather time")
	var mixed_air_samples: Array = []
	var common_sample_time := -1.0
	for actor: Dictionary in ui.applied.actors:
		var slot: int = host.physical_actor_session.slot_for_instance(int(actor.id))
		var physical: Dictionary = host.physical_actor_session._view(slot,false).pixelflyers
		var air: Dictionary = physical.atmosphere
		check(bool(air.get("shared_weather",false)) and bool(physical.forces.get("valid",false)),
			"mixed actor uses actual shared air and valid applied forces #"+str(actor.id))
		if common_sample_time<0.0: common_sample_time = float(air.weather_seconds)
		check(absf(float(air.weather_seconds)-common_sample_time)<0.000001,"all aircraft and detached matter sample one weather phase")
		mixed_air_samples.append({"instance_id":actor.id,"model":actor.model,"weather_seconds":air.weather_seconds,
			"wind":air.wind,"control_authority":physical.structure.get("control_authority"),
			"propulsion_fraction":physical.structure.get("propulsion_fraction"),"mass":physical.mass})
	var elapsed := float(Time.get_ticks_usec()-started)/1000000.0
	var statistics := {}
	for item: Array in [["worker_step_ms",worker_times],["rapier_step_ms",physics_times]]:
		var values: Array = item[1]
		if not values.is_empty():
			statistics[item[0]] = {"samples":values.size(),"p50":values[int(floor(0.50*(values.size()-1)))],
				"p95":values[int(floor(0.95*(values.size()-1)))],"p99":values[int(floor(0.99*(values.size()-1)))],"maximum":values[-1]}
	stages.append({"stage":"integrated_mixed_operation","extent":[512,512],"aircraft":models,"weather":"gusts","seed":713,
		"weather_elapsed":weather_delta,"shared_air_samples":mixed_air_samples,"weather_transport_enabled":ui.pixel_flight.weather.transport_enabled,
		"physical_steps":completed_steps,"simulated_seconds":completed_steps/60.0,
		"native_steps":int(after.native_tick)-int(before.native_tick),"wall_seconds":elapsed,
		"semantic_steps_per_wall_second":completed_steps/maxf(elapsed,0.0001),
		"initial_collider_counts":initial_counts,"final_collider_counts":host.physical_actor_session.bridge.collider_counts(),
		"minimum_body_count":minimum_body_count,"maximum_body_count":maximum_body_count,
		"finite":finite,"faults":faults,"maximum_speed":maximum_speed,"identity_stable":identity_stable,
		"physical_epoch":operation_epoch,"session_instance_id":operation_session,
		"observed_samples":observed_samples,"missing_pose_observations":missing_poses,
		"payload_before":before.state.payload,"payload_after":cargo,
		"godot_tracked_static_initial_bytes":initial_memory,"godot_tracked_static_peak_bytes":maximum_memory,
		"godot_tracked_static_final_bytes":int(Performance.get_monitor(Performance.MEMORY_STATIC)),
		"native_timing_profile":native_timing,"later_native_timing_profile":later_native_timing,
		"wave_profile_before":wave_profile_before,"wave_profile_middle":wave_profile_middle,"wave_profile_after":wave_profile_after,
		"timings":statistics,"trace":traces,
		"scope":"Actual Main, native cellular AEROLAB, seeded atmosphere, four authored aircraft, detached native material fragments, actual cargo and Rapier/PUBPRES.100simulated seconds; measured wall duration, not a long-wall soak or owner-PC performance claim. Static allocator is not process RSS."})
	return failures.is_empty()

func collider_axis_bounds(body: RigidBody2D,axis: String) -> Dictionary:
	var minimum := INF
	var maximum := -INF
	var rectangle_count := 0
	var body_transform: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
	for child: Node in body.get_children():
		if child is CollisionShape2D and child.shape is RectangleShape2D and not child.disabled:
			var half_size: Vector2 = child.shape.size*0.5
			for sign_x: float in [-1.0,1.0]:
				for sign_y: float in [-1.0,1.0]:
					var point: Vector2 = body_transform*child.transform*Vector2(sign_x*half_size.x,sign_y*half_size.y)
					var coordinate: float = point.x if axis=="x" else point.y
					minimum = minf(minimum,coordinate)
					maximum = maxf(maximum,coordinate)
			rectangle_count += 1
	return {"valid":rectangle_count>0 and is_finite(minimum) and is_finite(maximum),
		"minimum":minimum,"maximum":maximum,"rectangles":rectangle_count}

func native_terrain_ccd() -> bool:
	print("PIXELFLYERS_WORKBENCH_STAGE high-speed native terrain / clear controls")
	for axis: String in ["x","y"]:
		var clear_forward_speed := 0.0
		for barrier: bool in [false,true]:
			if not await pause(): return false
			var start_point := Vector2(96.0,256.0) if axis=="x" else Vector2(256.0,96.0)
			var launch_velocity := Vector2(4000.0,0.0) if axis=="x" else Vector2(0.0,4000.0)
			var candidate := Setup.fresh(PackedInt32Array(ui.applied.liquid_policy),Vector2i(512,512))
			candidate.edits = ([[256,0,1,512,58]] if axis=="x" else [[0,256,512,1,58]]) if barrier else []
			candidate.actors = [Setup.instance("pxf_wisp",1,start_point)]
			candidate.actors[0]["pixelflyers_motion"] = {"velocity":[launch_velocity.x,launch_velocity.y],"angular_velocity":0.0}
			candidate.actors[0].pixelflyers.atmosphere = Atmosphere.preset("clear",Vector2(512,512))
			candidate.selected = 1
			candidate.next_id = 2
			var epoch: int = host._physical_epoch
			var label := axis+("_native_wall" if barrier else "_clear_control")
			if not check(ui.apply(candidate),"author "+label+" with 4,000 cells/s initial motion"): return false
			if not await until(func() -> bool: return ready() and host._physical_epoch>epoch and host.world_extent==Vector2i(512,512),
					"install native contact case "+label,30000): return false
			var initial: Dictionary = ui.pixelflyers_snapshot()
			check(Vector2(initial.observation.position).distance_to(start_point)<0.001,"actual initial position matches contact fixture "+label)
			check(Vector2(initial.observation.velocity).distance_to(launch_velocity)<0.001,"actual initial velocity matches contact fixture "+label)
			var body_node: RigidBody2D = host.physical_actor_session.bodies()[0]
			check(body_node.continuous_cd==RigidBody2D.CCD_MODE_CAST_SHAPE,"material aircraft uses local shape CCD "+label)
			var initial_bounds := collider_axis_bounds(body_node,axis)
			if not check(bool(initial_bounds.valid),"actual collider bounds are finite "+label): return false
			var counts: Dictionary = host.physical_actor_session.bridge.collider_counts()
			check(int(counts.terrain_collider_count)>0 if barrier else int(counts.terrain_collider_count)==0,
				"native terrain collider admission matches authored material "+label)
			var maximum_axis := start_point.x if axis=="x" else start_point.y
			var previous_axis := maximum_axis
			var maximum_leading_edge: float = initial_bounds.maximum
			var maximum_step_translation := 0.0
			var observed_tick: int = int(initial.semantic_tick)
			var unobserved_step_gaps := 0
			var observed_poses := 0
			var missing_poses := 0
			var finite := true
			var peak_speed := launch_velocity.length()
			var started := Time.get_ticks_usec()
			if not check(ui.toggle_pause(),"run native high-speed contact case "+label): return false
			var deadline := Time.get_ticks_msec()+20000
			while host.physical_actor_session.tick-int(initial.semantic_tick)<6 and Time.get_ticks_msec()<deadline:
				var tick: int = host.physical_actor_session.tick
				var body: Dictionary = ui.body_state(1)
				if body.is_empty() or not Vector2(body.position).is_finite() or not Vector2(body.linear_velocity).is_finite():
					finite = false
					break
				if host.simulation_worker.has_failed() or not host._workbench_frame_error.is_empty(): break
				var position: Vector2 = body.position
				var coordinate: float = position.x if axis=="x" else position.y
				maximum_axis = maxf(maximum_axis,coordinate)
				var bounds := collider_axis_bounds(body_node,axis)
				if not bool(bounds.valid): finite = false; break
				maximum_leading_edge = maxf(maximum_leading_edge,float(bounds.maximum))
				peak_speed = maxf(peak_speed,Vector2(body.linear_velocity).length())
				if tick>int(initial.semantic_tick) and tick!=observed_tick:
					unobserved_step_gaps += maxi(0,tick-observed_tick-1)
					maximum_step_translation = maxf(maximum_step_translation,absf(coordinate-previous_axis))
					previous_axis = coordinate
					if host.workbench_presentation_frame.get("poses",{}).has(0): observed_poses += 1
					else: missing_poses += 1
					observed_tick = tick
				await process_frame
			if not await pause(): return false
			var after: Dictionary = ui.pixelflyers_snapshot()
			var final_axis: float = after.observation.position.x if axis=="x" else after.observation.position.y
			var forward_speed: float = after.observation.velocity.x if axis=="x" else after.observation.velocity.y
			maximum_axis = maxf(maximum_axis,final_axis)
			var final_bounds := collider_axis_bounds(body_node,axis)
			maximum_leading_edge = maxf(maximum_leading_edge,float(final_bounds.maximum))
			unobserved_step_gaps += maxi(0,int(after.semantic_tick)-observed_tick-1)
			maximum_step_translation = maxf(maximum_step_translation,absf(final_axis-previous_axis))
			check(int(after.semantic_tick)-int(initial.semantic_tick)>=6,"native contact workload completes six physical steps "+label)
			check(finite and bool(final_bounds.valid) and Vector2(after.observation.position).is_finite() and Vector2(after.observation.velocity).is_finite(),
				"native high-speed contact remains finite "+label)
			check(unobserved_step_gaps==0,"contact observer sees every completed physics step "+label)
			check(maximum_step_translation>float(initial_bounds.maximum)-float(initial_bounds.minimum),
				"measured step travel exceeds the complete aircraft collider extent "+label)
			if barrier:
				check(maximum_axis>96.0+60.0,"barrier aircraft actually approaches the native contact plane "+label)
				check(maximum_leading_edge<=257.0,"transformed aircraft colliders cannot cross the one-cell native barrier "+label)
				check(absf(forward_speed)<clear_forward_speed*0.5,"native contact changes forward velocity beyond clear-control drag "+label)
			else:
				check(final_axis>288.0,"unobstructed positive control actually crosses the contact plane "+label)
				clear_forward_speed = absf(forward_speed)
			check(observed_poses>0 and missing_poses==0,"high-speed native contact preserves observed aircraft presentation "+label)
			check(not host.simulation_worker.has_failed() and host._workbench_frame_error.is_empty(),"native contact worker and presentation remain consistent "+label)
			stages.append({"stage":"native_terrain_ccd","case":label,"barrier":barrier,"axis":axis,"extent":[512,512],
				"material":58 if barrier else 0,"barrier_thickness_cells":1 if barrier else 0,
				"initial_position":[start_point.x,start_point.y],"initial_velocity":[launch_velocity.x,launch_velocity.y],
				"final_position":[after.observation.position.x,after.observation.position.y],
				"final_velocity":[after.observation.velocity.x,after.observation.velocity.y],
				"maximum_axis_position":maximum_axis,"maximum_leading_edge":maximum_leading_edge,
				"initial_collider_axis_extent":float(initial_bounds.maximum)-float(initial_bounds.minimum),
				"maximum_step_translation":maximum_step_translation,"unobserved_step_gaps":unobserved_step_gaps,
				"peak_speed":peak_speed,"finite":finite,
				"physical_steps":int(after.semantic_tick)-int(initial.semantic_tick),"native_steps":int(after.native_tick)-int(initial.native_tick),
				"wall_seconds":float(Time.get_ticks_usec()-started)/1000000.0,"collider_counts":counts,
				"observed_poses":observed_poses,"missing_poses":missing_poses,
				"scope":"Authored initial velocity, then ordinary stock WISP forces, real native material terrain, measured per-step travel beyond aircraft extent, actual Rapier shape CCD and Workbench publication. No test-authored postlaunch transform or velocity corrections; this qualifies combined native response and Rapier collision handling."})
	return failures.is_empty()

func run() -> void:
	started_usec = Time.get_ticks_usec()
	native_sha256_start = FileAccess.get_sha256(native_path())
	root.size = Vector2i(1920,1080)
	root.gui_embed_subwindows = true
	# Diagnostic counters only; must be selected before native World construction.
	ProjectSettings.set_setting("cybersand/pubpres_wave_column_probe",true)
	if await launcher():
		if "--pixelflyers-principal-only" in OS.get_cmdline_user_args(): await large_worlds()
		elif "--pixelflyers-failure-only" in OS.get_cmdline_user_args(): await environmental_failure()
		elif "--pixelflyers-contact-only" in OS.get_cmdline_user_args(): await native_terrain_ccd()
		elif "--pixelflyers-mixed-only" in OS.get_cmdline_user_args(): await integrated_mixed_operation()
		elif await compact_flight() and await native_terrain_ccd() and await integrated_mixed_operation() and await environmental_failure() and "--pixelflyers-compact-only" not in OS.get_cmdline_user_args(): await large_worlds()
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
	var removed_saves := 0
	for label: String in save_names:
		var saved_path := Setup._path(label)
		if FileAccess.file_exists(saved_path):
			if check(DirAccess.remove_absolute(saved_path)==OK,"remove temporary saved setup owned by this process "+label): removed_saves += 1
	stages.append({"stage":"test_save_cleanup","owned_names":save_names.size(),"removed_files":removed_saves})
	var result := {"complete":true,"checks":checks,"failures":failures,"stages":stages,"diagnostics":diagnostics,
		"wall_seconds":float(Time.get_ticks_usec()-started_usec)/1000000.0,
		"runtime":Engine.get_version_info().string,"display":DisplayServer.get_name(),
		"native_sha256":FileAccess.get_sha256(native_path()),"native_sha256_start":native_sha256_start,
		"principal_worlds_requested":"--pixelflyers-compact-only" not in OS.get_cmdline_user_args(),
		"scope":"Actual launcher and Workbench/native/Rapier integration; only input focus predicate overridden for headless operation. No Windows physical qualification or rendered screenshot."}
	var path := OS.get_environment("PIXELFLYERS_WORKBENCH_EVIDENCE")
	if not path.is_empty():
		var file := FileAccess.open(path,FileAccess.WRITE)
		if file!=null: file.store_string(JSON.stringify(result,"\t")); file.close()
	print("PIXELFLYERS_WORKBENCH_RESULT "+JSON.stringify(result))
	quit(1 if not failures.is_empty() else 0)
