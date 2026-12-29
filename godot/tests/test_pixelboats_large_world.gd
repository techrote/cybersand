extends SceneTree

# Genuine Workbench / Rapier / native-world keyboard traversal. The controller
# never assigns body position or velocity. Timeouts report measured shortfall.
const Config = preload("res://scripts/pixelboats_config.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Catalog = preload("res://scripts/workbench_actor_catalog.gd")
const WIDTH := 8192
const HEIGHT := 1024
const WALL_LIMIT_MS := 1800000
const MIN_TICKS := 4000
const CasePart = preload("res://tests/support/case_part.gd")
# "--case-part=N/3" sails one leg of the same coast. Legs overlap, so every region
# crossing of the whole voyage still happens in one of them.
const LEG_OVERLAP := 160.0
class FocusHost extends "res://scripts/main.gd":
	func _actor_window_has_focus() -> bool:
		return DisplayServer.get_name()=="headless" or super._actor_window_has_focus()
var host: Control
var ui: Control
var failures: Array[String] = []
var samples: Array[Dictionary] = []
var crossings: Array[Dictionary] = []
var keys: Dictionary = {}
var checks := 0
var started_ms := 0
var begun_usec := 0
var start_native := 0
var start_physical := 0
var expedition_route := "long_coast"
var expedition_model: StringName = &"pixelboat_motor"
var leg := Vector2i.ONE
var destination_x := float(WIDTH-208)
var first_x := 0.0
var furthest_x := 0.0
var edit_acknowledged := false
var neutral_input_rearmed := false
var pilot_control_acknowledged := false
var pilot_control_evidence: Dictionary = {}
var paint_evidence: Dictionary = {}
var paint_events := 0
var initial_counts: Dictionary = {}
var final_counts: Dictionary = {}
var initial_memory: Dictionary = {}
var final_memory: Dictionary = {}
func _initialize() -> void:
	started_ms=Time.get_ticks_msec()
	run.call_deferred()
func check(ok: bool,label: String) -> bool:
	checks+=1
	if not ok:
		failures.append(label)
		push_error("PIXELBOATS LONG COAST: "+label)
	return ok
func native_tick() -> int:
	return int(host.latest_snapshot.tick_index) if host!=null and host.latest_snapshot!=null else -1
func physical_tick() -> int:
	return int(host.physical_actor_session.tick) if host!=null and host.physical_actor_session!=null else -1
func installed() -> bool:
	return ui!=null and not ui.applied.is_empty() and not ui.busy() and host.pending_microscenario_apply.is_empty() and not ui.pixelboats.pending()
func until(predicate: Callable,label: String,timeout_ms: int = 120000) -> bool:
	var deadline := mini(started_ms+WALL_LIMIT_MS,Time.get_ticks_msec()+timeout_ms)
	while Time.get_ticks_msec()<deadline:
		if bool(predicate.call()): return true
		if host!=null and host.simulation_worker!=null and host.simulation_worker.has_failed(): break
		await process_frame
	return check(false,label+" / "+str(ui.message if ui!=null else "startup"))
func key(code: Key,pressed: bool) -> void:
	if bool(keys.get(code,false))==pressed: return
	keys[code]=pressed
	var event := InputEventKey.new()
	event.keycode=code
	event.physical_keycode=code
	event.pressed=pressed
	Input.parse_input_event(event)
func release_keys() -> void:
	for code: Key in [KEY_W,KEY_S,KEY_A,KEY_D,KEY_CTRL,KEY_SPACE,KEY_SHIFT,KEY_F]: key(code,false)
func counts() -> Dictionary:
	if host.physical_actor_session==null: return {}
	var session: Variant = host.physical_actor_session
	var joints := 0
	for rig: Variant in session._rigs: joints+=rig.physical_joint_count()
	return {"bodies":session.bodies().size(),"joints":joints,"actors":session._rigs.size()}
func memory() -> Dictionary:
	var out := {"godot_static_bytes":OS.get_static_memory_usage()}
	if OS.get_name()=="Linux" and FileAccess.file_exists("/proc/self/status"):
		for line: String in FileAccess.get_file_as_string("/proc/self/status").split("\n"):
			if line.begins_with("VmRSS:"):
				var fields := line.replace("\t"," ").split(" ",false)
				if fields.size()>=2: out.process_rss_bytes=int(fields[1])*1024
	return out
func start_leg() -> bool:
	# The vessel is authored further along the same world, as a user places it, before Play.
	var harbour: Vector2 = Setup.point(ui.actor(ui.applied,1).spawn)
	var stride := (float(WIDTH-208)-harbour.x)/leg.y
	if leg.x<leg.y: destination_x=harbour.x+stride*leg.x+LEG_OVERLAP
	if leg.x==1: return true
	var candidate: Dictionary = ui.applied.duplicate(true)
	for actor: Dictionary in candidate.actors:
		if int(actor.id)==1: actor.spawn=[harbour.x+stride*(leg.x-1),harbour.y]
	if not check(ui.apply(candidate),"leg start admitted / "+str(ui.message)): return false
	if not await until(installed,"leg start acknowledged",180000): return false
	return check(is_equal_approx(float(ui.actor(ui.applied,1).spawn[0]),harbour.x+stride*(leg.x-1)),"vessel authored at its leg start")
func paint_far_edge() -> bool:
	ui._camera.select(0)
	ui._zoom=1
	ui.set_camera(0)
	host.camera_origin=Vector2(WIDTH-480,420)
	host.update_worker_frame_state()
	ui.paint_editor.select_material(Setup.WALL)
	ui._tool.select(0)
	var before_edits: Array = ui.applied.edits.duplicate(true)
	var before_actions := int(ui.paint_editor.completed_actions)
	await process_frame
	await process_frame
	var cell := Vector2i(8064,498)
	var content: Rect2 = host.view_content_rect()
	var local: Vector2 = content.position+(Vector2(cell)+Vector2(0.5,0.5)-host.camera_origin.floor())*content.size/Vector2(host.current_view_size)
	if not check(content.has_point(local),"far-edge brush target in actual viewport"): return false
	var position: Vector2 = host.world_view.get_global_transform_with_canvas()*local
	var event_before := paint_events
	for pressed: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.position=position
		event.global_position=position
		event.button_index=MOUSE_BUTTON_LEFT
		event.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.pressed=pressed
		host.world_view.get_viewport().push_input(event,true)
		await process_frame
	if not check(paint_events>=event_before+2,"real viewport receives brush press/release"): return false
	# A successful exact paint receipt can compact the complete authored recipe
	# into fewer rectangles. Record count is not a native completion signal.
	var settled: bool = await until(func() -> bool: return int(ui.paint_editor.completed_actions)>before_actions \
		and ui.applied.edits!=before_edits and not ui.paint_editor.busy() \
		and not ui.paint_editor.recovery_required() and ui._save_block_reason().is_empty(),"far-edge edit receipts settled")
	var receipt: Dictionary = ui.paint_editor.last_receipt
	paint_evidence={"completed_actions_before":before_actions,"completed_actions_after":ui.paint_editor.completed_actions,
		"recipe_rectangles_before":before_edits.size(),"recipe_rectangles_after":ui.applied.edits.size(),
		"recipe_changed":ui.applied.edits!=before_edits,"editor_busy":ui.paint_editor.busy(),
		"recovery_required":ui.paint_editor.recovery_required(),"save_block_reason":ui._save_block_reason(),
		"native_status":receipt.get("status","missing"),"native_applied":receipt.get("applied",0),
		"native_requested":receipt.get("requested_cells",0),"native_generation":receipt.get("generation",-1)}
	if not settled: return false
	if not check(receipt.get("status")=="completed" and int(receipt.get("applied",0))>0 \
		and int(receipt.get("applied",0))==int(receipt.get("requested_cells",-1)),"complete native far-edge paint receipt"): return false
	var cells: PackedInt32Array = receipt.get("cells",PackedInt32Array())
	var after: PackedInt32Array = receipt.get("after",PackedInt32Array())
	var confirmed_target := false
	if cells.size()==after.size()*3:
		for index: int in after.size():
			if Vector2i(cells[index*3],cells[index*3+1])==cell and after[index]==Setup.WALL:
				confirmed_target=true
	paint_evidence["exact_target_cell_confirmed"]=confirmed_target
	if not check(confirmed_target,"native readback confirms the actual distant target cell became Wall"): return false
	edit_acknowledged=true
	ui._camera.select(1)
	ui.set_camera(1)
	return true

func traverse() -> void:
	var body: Dictionary = ui.body_state(1)
	first_x=float(body.position.x)
	furthest_x=first_x
	start_native=native_tick()
	start_physical=physical_tick()
	begun_usec=Time.get_ticks_usec()
	initial_counts=counts()
	initial_memory=memory()
	var last_tick := -1
	var last_chunk := -1
	var progress_tick := start_physical
	var progress_x := first_x
	var recovery_until := -1
	var rough_requested := false
	var destination := false
	var next_report := Time.get_ticks_msec()+10000
	while Time.get_ticks_msec()<started_ms+WALL_LIMIT_MS and physical_tick()-start_physical<24000:
		if host.simulation_worker.has_failed():
			check(false,"native owner failed during journey")
			break
		var tick := physical_tick()
		if tick==last_tick:
			await process_frame
			continue
		last_tick=tick
		body=ui.body_state(1)
		var position: Vector2 = body.get("position",Vector2.INF)
		var velocity: Vector2 = body.get("linear_velocity",Vector2.INF)
		var angle := float(body.get("rotation",NAN))
		var omega := float(body.get("angular_velocity",NAN))
		if not check(position.is_finite() and velocity.is_finite() and is_finite(angle) and is_finite(omega),"finite physical state"): break
		if not check(position.x>=0 and position.x<WIDTH and position.y>=-128 and position.y<HEIGHT+64,"vessel inside finite world bounds"): break
		if not check(str(host.tower_context.get("workbench_refusal","")).is_empty(),"no regional coupling refusal"): break
		var observation: Dictionary = ui.actor_observation(1)
		if not check(str(observation.get("fault","")).is_empty(),"no actor fault"): break
		if not pilot_control_acknowledged and tick-start_physical>=30:
			var boat: Dictionary=observation.get("boat",{})
			var action: Dictionary=observation.get("action",{})
			pilot_control_evidence={"physical_steps":tick-start_physical,"rearm_pending":host._actor_input_rearm,
				"throttle":boat.get("throttle",0.0),"brace":boat.get("brace",false),
				"move":action.get("move",Vector2.ZERO),"force":boat.get("force",Vector2.ZERO),
				"propulsor_wetness":boat.get("wetness",0.0)}
			pilot_control_acknowledged=not host._actor_input_rearm and float(boat.get("throttle",0.0))>0.5 \
				and bool(boat.get("brace",false)) and Vector2(action.get("move",Vector2.ZERO)).y< -0.9
			if not check(pilot_control_acknowledged,"ordinary keyboard W and Brace reach the actual physical vessel after neutral rearm"): break
		furthest_x=maxf(furthest_x,position.x)
		var chunk := int(floor(position.x/64.0))
		if chunk!=last_chunk:
			if last_chunk>=0 and not check(absi(chunk-last_chunk)<=1,"continuous64-pixel region crossing"): break
			if crossings.size()<512: crossings.append({"from":last_chunk,"to":chunk,"x":position.x,"native_tick":native_tick(),"physical_tick":tick,"velocity":velocity})
			last_chunk=chunk
		if not rough_requested and position.x>WIDTH*0.55:
			rough_requested=true
			check(ui.pixelboats.change_sea("rough_inlet"),"live rough-water command admitted")
		if tick-progress_tick>=180:
			if position.x-progress_x<12.0: recovery_until=tick+120
			progress_tick=tick
			progress_x=position.x
		destination=destination or position.x>=destination_x
		if destination: release_keys()
		else:
			# Ordinary bounded torque, Brace, Kick and Unweight inputs; no
			# alternate physics, direct velocity setting or scripted teleport.
			var heading := wrapf(angle,-PI,PI)+0.18*omega
			key(KEY_W,true)
			key(KEY_A,heading>0.045)
			key(KEY_D,heading< -0.045)
			key(KEY_SHIFT,true)
			key(KEY_SPACE,tick<recovery_until)
			key(KEY_F,(tick-start_physical)%180<2)
		if tick%30==0 and samples.size()<1200:
			samples.append({"native_tick":native_tick(),"physical_tick":tick,"elapsed_usec":Time.get_ticks_usec()-begun_usec,
				"position":position,"velocity":velocity,"angle":angle,"omega":omega,"frame_ms":host.frame_time_ms,"upload_ms":host.upload_time_ms,
				"camera_origin":host.camera_origin,"hydromechanics":observation.get("hydromechanics",{}),"boat":observation.get("boat",{})})
		if Time.get_ticks_msec()>=next_report:
			print("PIXELBOATS_TRAVERSAL_PROGRESS ",JSON.stringify({"x":position.x,"furthest_x":furthest_x,"native_steps":native_tick()-start_native,"physical_steps":tick-start_physical,"elapsed_ms":Time.get_ticks_msec()-started_ms}))
			next_report+=10000
		if destination and native_tick()-start_native>=MIN_TICKS and tick-start_physical>=MIN_TICKS: break
		await process_frame
	release_keys()
	final_counts=counts()
	final_memory=memory()
	check(destination,"physical traversal reaches distant harbour")
	check(native_tick()-start_native>=MIN_TICKS,"at least4000 real native semantic ticks")
	check(physical_tick()-start_physical>=MIN_TICKS,"at least4000 real physical ticks")
	check(initial_counts==final_counts,"owned body and joint populations stable")

func run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var index: int = args.find("--expedition")
	if index>=0:
		if not check(index+1<args.size() and args.count("--expedition")==1 and Config.EXPEDITIONS.has(args[index+1]),"explicit valid expedition request"):
			finish()
			return
		expedition_route=args[index+1]
		expedition_model=StringName(Config.EXPEDITIONS[expedition_route])
	root.size=Vector2i(1920,1080)
	set_meta("cybersand_feature","shared_workbench")
	set_meta("cybersand_pixelboats_start","mechanical_basin")
	host=load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	# Qualification may compare the same complete scene under an explicit
	# execution count. Production admission and all physical thresholds remain
	# unchanged; omission exercises the ordinary scenario selection.
	var worker_comparison := OS.get_environment("CYBERSAND_PIXELBOATS_QUALIFICATION_WORKERS")
	if not worker_comparison.is_empty():
		if not check(worker_comparison in ["1","4"],"explicit supported worker comparison"):
			await finish()
			return
		host.workbench_water_options["workbench_worker_threads"] = int(worker_comparison)
	root.add_child(host)
	if not await until(func() -> bool: return host.shared_workbench!=null,"ordinary Workbench startup"):
		finish()
		return
	ui=host.shared_workbench
	host.world_view.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton: paint_events+=1)
	# Includes the first palette shader compile, which takes about two minutes on a software renderer.
	if not await until(installed,"compact baseline acknowledged",300000):
		finish()
		return
	var settings := Config.defaults(expedition_route)
	settings.enabled=false
	var selected: bool = ui.pixelboats.load_scene(expedition_route,settings,Vector2i(WIDTH,HEIGHT),expedition_model if expedition_route!="long_coast" else &"")
	if not check(selected,"principal "+expedition_route+" selected through normal UI / "+str(ui.message)):
		finish()
		return
	if not await until(installed,"principal world and physical roster acknowledged",180000):
		finish()
		return
	check(host.world_extent==Vector2i(WIDTH,HEIGHT),"actual owner principal dimensions")
	check(ui.pilot_id()==1,"actual human pilot selected")
	if not check(str(ui.actor(ui.applied,1).get("model",""))==str(expedition_model),"exact requested expedition vessel admitted"):
		finish()
		return
	leg=CasePart.selection()
	if not check(leg!=Vector2i.ZERO and (leg.y==1 or expedition_route=="long_coast"),"valid voyage leg"):
		finish()
		return
	if leg.y>1 and not await start_leg():
		finish()
		return
	check(host.paused,"new world starts paused")
	if await paint_far_edge():
		release_keys()
		if check(ui.toggle_pause(),"normal Play starts both owners"):
			# Pause/authoring revokes the input lease. Let the ordinary publisher
			# observe neutral before holding pilot controls, as a user must.
			neutral_input_rearmed=await until(func() -> bool: return not host._actor_input_rearm and physical_tick()>0,
				"normal keyboard publisher rearms from released controls",30000)
			if neutral_input_rearmed: await traverse()
	finish()

func finish() -> void:
	release_keys()
	var elapsed_usec := maxi(1,Time.get_ticks_usec()-begun_usec) if begun_usec>0 else 1
	var result := {"suite":"pixelboats_principal_physical_traversal","source_revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"passed":failures.is_empty(),"checks":checks,"failures":failures,"extent":[WIDTH,HEIGHT],"headless":DisplayServer.get_name()=="headless",
		"route":expedition_route,"vessel":str(expedition_model),
		"platform":OS.get_name(),"godot":Engine.get_version_info(),"first_x":first_x,"furthest_x":furthest_x,"destination_x":destination_x,"leg":[leg.x,leg.y],
		"semantic_ticks":native_tick()-start_native,"physical_ticks":physical_tick()-start_physical,"elapsed_usec":elapsed_usec,
		"semantic_steps_per_second":float(native_tick()-start_native)*1000000.0/elapsed_usec,"render_fps":Engine.get_frames_per_second(),
		"far_edge_paint_acknowledged":edit_acknowledged,"paint_evidence":paint_evidence,
		"neutral_input_rearmed":neutral_input_rearmed,"pilot_control_acknowledged":pilot_control_acknowledged,
		"pilot_control_evidence":pilot_control_evidence,"initial_counts":initial_counts,"final_counts":final_counts,
		"initial_memory":initial_memory,"final_memory":final_memory,"crossings":crossings,"samples":samples,"physical_windows_qualification":"pending"}
	var serialized: Dictionary = Catalog._json_value(result)
	var output := OS.get_environment("CYBERSAND_PIXELBOATS_OUTPUT")
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
		var file := FileAccess.open(output.path_join("pixelboats-large-world.json"),FileAccess.WRITE)
		if file!=null:
			file.store_string(JSON.stringify(serialized,"\t"))
			file.close()
	serialized.erase("samples")
	print("PIXELBOATS_LARGE_WORLD_RESULT ",JSON.stringify(serialized))
	if host!=null:
		host.queue_free()
		await process_frame
		await process_frame
	quit(0 if failures.is_empty() else 1)
