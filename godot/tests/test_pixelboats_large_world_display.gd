extends "res://tests/test_pixelboats_large_world.gd"

# Actual graphical principal-world coverage, separate from the full physical
# route. Camera panning never changes a body transform, velocity or world cell.
const Scenes = preload("res://scripts/pixelboats_scenes.gd")
const DISPLAY_TICKS := 180
var views: Array[Dictionary] = []
var view_hashes: Dictionary = {}
var motion_samples: Array[Dictionary] = []
var play_elapsed_usec := 0
var play_rendered_frames := 0
var offscreen_native_ticks := 0
var offscreen_physical_ticks := 0
var counts_stable := false
var owners_retired := false
var frame_wall_ms: Array[float] = []
var native_step_ms: Array[float] = []
var coupled_step_ms: Array[float] = []
var upload_ms: Array[float] = []
var publication_trace: Array[Dictionary] = []
var performance: Dictionary = {}
var measured_native_ticks := 0
var measured_physical_ticks := 0
var _metric_frame := -1
var _metric_time := 0
var _metric_native := -1
var _metric_physical := -1
var _metric_physical_time := 0
var _metric_uploaded := -1

func pending_compactor_status() -> Dictionary:
	# The selected donor had an optional experimental publication compactor.
	# Cumulative publication keeps its own acknowledged delta pipeline. Report
	# capability absence explicitly; do not invent production worker members or
	# let obsolete optional telemetry prevent the original physical/display run.
	var fields := {
		"_render_pending_compact":"enabled", "_render_pending_compactions":"compactions",
		"_render_pending_removed_rectangles":"removed_rectangles",
		"_render_pending_compaction_usec":"usec"}
	var found := {}
	for property: Dictionary in host.simulation_worker.get_property_list():
		var name: String = str(property.name)
		if fields.has(name): found[fields[name]]=host.simulation_worker.get(name)
	if found.size()!=fields.size(): return {"available":false}
	found["available"]=true
	return found

func distribution(values: Array[float]) -> Dictionary:
	if values.is_empty(): return {"count":0}
	var sorted := values.duplicate()
	sorted.sort()
	var total := 0.0
	for value: float in sorted: total+=value
	return {"count":sorted.size(),"mean":total/sorted.size(),"p50":sorted[ceili(sorted.size()*0.5)-1],
		"p95":sorted[ceili(sorted.size()*0.95)-1],"p99":sorted[ceili(sorted.size()*0.99)-1],"maximum":sorted[-1]}

func sample_performance() -> void:
	var now := Time.get_ticks_usec()
	var drawn := Engine.get_frames_drawn()
	if drawn!=_metric_frame:
		if _metric_time>0 and frame_wall_ms.size()<16384: frame_wall_ms.append(float(now-_metric_time)/1000.0)
		_metric_frame=drawn
		_metric_time=now
	var snapshot: CyberSimulationSnapshot=host.latest_snapshot
	if snapshot.tick_index!=_metric_native:
		_metric_native=snapshot.tick_index
		native_step_ms.append(snapshot.simulation_time_ms)
	var physical := physical_tick()
	if physical!=_metric_physical:
		if _metric_physical_time>0:
			coupled_step_ms.append(float(now-_metric_physical_time)/1000.0/maxi(1,physical-_metric_physical))
		_metric_physical=physical
		_metric_physical_time=now
	if host.last_uploaded_revision!=_metric_uploaded:
		_metric_uploaded=host.last_uploaded_revision
		upload_ms.append(host.upload_time_ms)

func run() -> void:
	if not check(DisplayServer.get_name()!="headless","actual graphical renderer required"):
		await finish()
		return
	if not check(RenderingServer.get_current_rendering_driver_name() in ["opengl3","opengl3_angle"],"supported Compatibility renderer"):
		await finish()
		return
	await super.run()

func traverse() -> void:
	begun_usec=Time.get_ticks_usec()
	var first_frame := Engine.get_frames_drawn()
	start_native=native_tick()
	start_physical=physical_tick()
	first_x=float(ui.body_state(1).get("position",Vector2.ZERO).x)
	furthest_x=first_x
	initial_counts=counts()
	initial_memory=memory()
	key(KEY_W,true)
	key(KEY_SHIFT,true)
	var previous_tick := -1
	var next_publication_tick := 0
	# Rapier completion and the copied native snapshot can become visible on
	# different rendered frames. Close the live play interval only after both
	# actual clocks have advanced; keep the original wall deadline unchanged.
	while (physical_tick()-start_physical<DISPLAY_TICKS or native_tick()-start_native<DISPLAY_TICKS) and Time.get_ticks_msec()<started_ms+WALL_LIMIT_MS:
		sample_performance()
		if host.simulation_worker.has_failed():
			check(false,"healthy native owner during graphical piloting")
			break
		var tick := physical_tick()
		if tick==previous_tick:
			await process_frame
			continue
		previous_tick=tick
		var body: Dictionary=ui.body_state(1)
		var position: Vector2=body.get("position",Vector2.INF)
		var velocity: Vector2=body.get("linear_velocity",Vector2.INF)
		if not check(position.is_finite() and velocity.is_finite() and is_finite(float(body.get("rotation",NAN))),"finite physical state"): break
		if not check(str(ui.actor_observation(1).get("fault","")).is_empty(),"no graphical piloting actor fault"): break
		furthest_x=maxf(furthest_x,position.x)
		var boat: Dictionary=ui.actor_observation(1).get("boat",{})
		if not host._actor_input_rearm and float(boat.get("throttle",0.0))>0.5 and bool(boat.get("brace",false)):
			pilot_control_acknowledged=true
		if tick-start_physical>=60 and not pilot_control_acknowledged:
			check(false,"real W and Brace telemetry after neutral rearm")
			break
		var heading := wrapf(float(body.get("rotation",0.0)),-PI,PI)+0.18*float(body.get("angular_velocity",0.0))
		key(KEY_A,heading>0.045)
		key(KEY_D,heading< -0.045)
		# A slow rendered frame can observe several completed physical steps.
		# Keep the first real observation after each boundary, without requiring
		# the displayed step to be exactly divisible by thirty.
		if tick-start_physical>=next_publication_tick:
			next_publication_tick=(floori(float(tick-start_physical)/30.0)+1)*30
			var snapshot: CyberSimulationSnapshot=host.latest_snapshot
			publication_trace.append({"frame":Engine.get_frames_drawn(),"snapshot_serial":snapshot.serial,
				"native_tick":snapshot.tick_index,"render_tick":snapshot.render_tick_index,"physical_tick":tick,
				"world_generation":snapshot.render_world_generation,"world_revision":snapshot.world_revision,
				"render_serial":snapshot.render_snapshot_serial,"acknowledged_serial":snapshot.render_acknowledged_serial,
				"rectangles":snapshot.render_patch_rectangles.size()/6,"bytes":snapshot.render_patch_cells.size(),
				"pending_rectangles":snapshot.render_pending_patch_count,"pending_bytes":snapshot.render_pending_patch_bytes,
				"full_refresh":snapshot.render_full_refresh,"camera_origin":host.camera_origin,
				"water":snapshot.lab_context.get("wave_flow",{}),"body":body,
				"publication":host.material_publication_status()})
			motion_samples.append({"native_tick":native_tick(),"physical_tick":tick,"position":position,
				"velocity":velocity,"throttle":boat.get("throttle",0.0),"wetness":boat.get("wetness",0.0),
				"frame_ms":host.frame_time_ms,"upload_ms":host.upload_time_ms,
				"native_ms":host.latest_snapshot.simulation_time_ms,"publication":host.material_publication_status()})
		await process_frame
	release_keys()
	play_elapsed_usec=maxi(1,Time.get_ticks_usec()-begun_usec)
	play_rendered_frames=Engine.get_frames_drawn()-first_frame
	measured_native_ticks=native_tick()-start_native
	measured_physical_ticks=physical_tick()-start_physical
	performance={"frame_wall_ms":distribution(frame_wall_ms),"native_step_ms":distribution(native_step_ms),
		"coupled_step_ms":distribution(coupled_step_ms),"upload_ms":distribution(upload_ms),
		"play_native_ticks":measured_native_ticks,"play_physical_ticks":measured_physical_ticks,
		"workers_requested":host.microscenario_liquid_setup.get("workbench_worker_threads",1),
		"workers_observed":host.latest_snapshot.lab_context.get("wave_flow",{}).get("workers_observed",-1),
		"startup_and_edit_usec":begun_usec-started_ms*1000,
		"semantic_steps_per_second":float(measured_native_ticks)*1000000.0/play_elapsed_usec,
		"physical_steps_per_second":float(measured_physical_ticks)*1000000.0/play_elapsed_usec,
		"optional_pending_compactor":pending_compactor_status(),
		"timing_scope":"observed production play; hosted renderer; no owner GPU inference"}
	check(physical_tick()-start_physical>=DISPLAY_TICKS,"180 actual physical ticks during graphical piloting")
	check(native_tick()-start_native>=DISPLAY_TICKS-1,"179 actual native ticks during graphical piloting")
	check(pilot_control_acknowledged,"actual thrust and Brace observed")
	if not check(ui.toggle_pause(),"pause for exact render/material comparison"): return
	var pause_serial: int=host.simulation_worker.workbench_pause_request_serial()
	if not await until(func() -> bool: return host.paused and host.physical_actor_session._suspended \
		and int(host.latest_snapshot.lab_context.get("workbench_pause_ack_serial",-1))>=pause_serial and installed(),"both owners acknowledge pause"): return
	await inspect_views()
	if views.size()!=10: return
	var before_native := native_tick()
	var before_physical := physical_tick()
	if not check(ui.toggle_pause(),"resume with camera at distant harbour"): return
	if await until(func() -> bool: return native_tick()>=before_native+11 and physical_tick()>=before_physical+12,"offscreen owners continue",60000):
		offscreen_native_ticks=native_tick()-before_native
		offscreen_physical_ticks=physical_tick()-before_physical
		check(float(ui.body_state(1).get("position",Vector2.INF).x)<WIDTH*0.25,"camera never teleported vessel")
		check(host.camera_origin.x>WIDTH*0.75,"continued simulation with distant camera")
	if not host.paused: check(ui.toggle_pause(),"pause before graphical teardown")
	final_counts=counts()
	final_memory=memory()
	counts_stable=initial_counts==final_counts
	check(counts_stable,"stable actual body and joint populations")

func inspect_views() -> void:
	var landmarks: Array[Dictionary]=Scenes.landmarks("long_coast",Vector2i(WIDTH,HEIGHT))
	if not check(landmarks.size()==10,"ten authored landmarks"): return
	ui._camera.select(0)
	ui._zoom=2
	ui.set_camera(0)
	var output := OS.get_environment("CYBERSAND_PIXELBOATS_OUTPUT")
	if output.is_empty(): output=OS.get_cache_dir().path_join("pixelboats-principal-display-"+str(OS.get_process_id()))
	if not check(DirAccess.make_dir_recursive_absolute(output)==OK,"graphical evidence directory"): return
	var paused_native := native_tick()
	var paused_physical := physical_tick()
	for index: int in landmarks.size():
		var marker: Dictionary=landmarks[index]
		var size: Vector2i=host.current_view_size
		var origin := Vector2(clampf(float(marker.x)-size.x*0.5,0.0,float(WIDTH-size.x)),
			float(maxi(0,HEIGHT-size.y)))
		host.camera_origin=origin
		host.update_worker_frame_state()
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		if not check(host.camera_origin.distance_to(origin)<1.5,"stable bounded landmark camera"): return
		if not check(host.world_extent==Vector2i(WIDTH,HEIGHT) and host.image.get_size()==Vector2i(WIDTH,HEIGHT),"principal CPU material plane retained"): return
		check(host.texture.get_width()==WIDTH and host.texture.get_height()==HEIGHT,"principal GPU material dimensions")
		var probe := Vector2i(clampi(int(marker.x),0,WIDTH-1),HEIGHT-8)
		var probe_in_view := Rect2(host.camera_origin,Vector2(size)).has_point(Vector2(probe)+Vector2(0.5,0.5))
		if not check(probe_in_view,"known static bed probe is inside this rendered view"): return
		ui.paint_editor.selection=Rect2i(probe,Vector2i.ONE)
		if not check(ui.paint_editor.copy_selection(),"ordinary native material probe admitted"): return
		if not await until(func() -> bool: return not ui.paint_editor.busy(),"native view probe completes"): return
		var receipt: Dictionary=ui.paint_editor.last_receipt
		var materials: PackedInt32Array=receipt.get("materials",PackedInt32Array())
		var confirmed: bool = receipt.get("status")=="completed" and receipt.get("kind")=="capture" \
			and receipt.get("region")==Rect2i(probe,Vector2i.ONE) and materials.size()==1 \
			and materials[0]==Setup.WALL and materials[0]==host.image.get_pixelv(probe).r8
		if not check(confirmed,"native and presented material agree"): return
		# Read after a completed draw and crop out the surrounding HUD; different
		# navigation labels alone cannot satisfy distinct material-view evidence.
		await process_frame
		await RenderingServer.frame_post_draw
		var frame: Image=root.get_texture().get_image()
		if not check(frame!=null and not frame.is_empty(),"actual post-draw framebuffer"): return
		var content: Rect2=host.world_view.get_global_transform_with_canvas()*host.view_content_rect()
		var area := Rect2i(Vector2i(content.position.ceil()),Vector2i(content.size.floor()))
		area=area.intersection(Rect2i(Vector2i.ZERO,frame.get_size()))
		if not check(area.size.x>=128 and area.size.y>=128,"substantial actual world viewport"): return
		var crop: Image=frame.get_region(area)
		var colours := {}
		for y: int in range(1,16):
			for x: int in range(1,24):
				colours[crop.get_pixel(clampi(crop.get_width()*x/24,0,crop.get_width()-1),
					clampi(crop.get_height()*y/16,0,crop.get_height()-1)).to_rgba32()]=true
		if not check(colours.size()>1,"rendered material contrast"): return
		var file := output.path_join("principal-view-%02d.png"%index)
		if not check(crop.save_png(file)==OK,"actual viewport screenshot saved"): return
		var digest := FileAccess.get_sha256(file)
		check(digest.length()==64,"screenshot byte identity")
		view_hashes[digest]=true
		views.append({"id":marker.id,"label":marker.label,"camera_origin":host.camera_origin,
			"view_size":host.current_view_size,"native_probe":probe,"native_material":materials[0],
			"native_probe_confirmed":confirmed,"probe_in_view":probe_in_view,"screenshot":file.get_file(),"screenshot_sha256":digest,
			"framebuffer_size":crop.get_size(),"sampled_colours":colours.size(),
			"native_tick":native_tick(),"physical_tick":physical_tick(),"publication":host.material_publication_status()})
		check(native_tick()==paused_native and physical_tick()==paused_physical,"camera/probes do not step paused owners")
	check(views.size()==10 and view_hashes.size()>=8,"ten landmark views and eight distinct material images")

func finish() -> void:
	release_keys()
	var final_native := native_tick()
	var final_physical := physical_tick()
	if final_counts.is_empty() and host!=null: final_counts=counts()
	if final_memory.is_empty() and host!=null: final_memory=memory()
	var old_worker: Variant=host.simulation_worker if host!=null else null
	var old_session: Variant=host.physical_actor_session if host!=null else null
	if host!=null:
		host.queue_free()
		await process_frame
		await process_frame
		owners_retired=not is_instance_valid(old_session) and old_worker!=null and not old_worker._thread.is_started()
	check(owners_retired,"physical owners retired and native thread joined")
	var result := {"suite":"pixelboats_principal_graphical_display","source_revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"passed":failures.is_empty(),"checks":checks,"failures":failures,"extent":[WIDTH,HEIGHT],
		"headless":DisplayServer.get_name()=="headless","platform":OS.get_name(),
		"rendering_driver":RenderingServer.get_current_rendering_driver_name(),
		"physical_ticks":maxi(0,final_physical-start_physical),"semantic_ticks":maxi(0,final_native-start_native),
		"neutral_input_rearmed":neutral_input_rearmed,"pilot_control_acknowledged":pilot_control_acknowledged,
		"far_edge_paint_acknowledged":edit_acknowledged,"paint_evidence":paint_evidence,
		"first_x":first_x,"furthest_x":furthest_x,"play_elapsed_usec":play_elapsed_usec,
		"play_rendered_frames":play_rendered_frames,
		"measured_play_render_fps":float(play_rendered_frames)*1000000.0/maxi(1,play_elapsed_usec),
		"offscreen_native_ticks":offscreen_native_ticks,"offscreen_physical_ticks":offscreen_physical_ticks,
		"views":views,"distinct_view_hashes":view_hashes.size(),"counts_stable":counts_stable,
		"initial_counts":initial_counts,"final_counts":final_counts,"owners_retired":owners_retired,
		"initial_memory":initial_memory,"final_memory":final_memory,"motion_samples":motion_samples,
		"performance":performance,"publication_trace":publication_trace,
		"physical_windows_qualification":"pending","full_route_qualified_by_this_fixture":false}
	var encoded: Dictionary=Catalog._json_value(result)
	var output := OS.get_environment("CYBERSAND_PIXELBOATS_OUTPUT")
	if not output.is_empty():
		var file := FileAccess.open(output.path_join("pixelboats-large-world-display.json"),FileAccess.WRITE)
		if file!=null:
			file.store_string(JSON.stringify(encoded,"\t"))
			file.close()
	print("PIXELBOATS_LARGE_WORLD_DISPLAY_RESULT ",JSON.stringify(encoded))
	quit(0 if failures.is_empty() else 1)
