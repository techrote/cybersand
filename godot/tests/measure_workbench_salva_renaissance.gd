extends SceneTree
# Common experimental baseline/candidate apparatus derived from measure_workbench_salva.gd.
# Actual ordinary application; all physical advancement remains in Main.
const Setup = preload("res://scripts/workbench_setup.gd")
const SAMPLE_LIMIT := 32768
# Observes a completed owner interval and invokes its existing Pause control.
# This node never advances a solver, changes dt or creates a timer.
class IntervalStopper:
	extends Node
	var owner_host: Control
	var workbench: Control
	var target := 0
	var reached := false
	var pause_accepted := false
	var observed_interval := -1
	var boundary_usec := 0
	func _physics_process(_delta: float) -> void:
		if reached or owner_host.rapier_bridge.manual_step_count() < target: return
		reached = true
		observed_interval = owner_host.rapier_bridge.manual_step_count()
		boundary_usec = Time.get_ticks_usec()
		pause_accepted = owner_host.paused or workbench.toggle_pause()
var host: Control
var bench: Control
var failures: Array[String] = []
var report: Dictionary = {}
var output := ""
func _initialize() -> void: run.call_deferred()
func arg(name: String, fallback: String) -> String:
	for value: String in OS.get_cmdline_user_args():
		if value.begins_with(name+"="): return value.substr(name.length()+1)
	return fallback
func wait_for(predicate: Callable, label: String, seconds: float = 90.0) -> bool:
	var deadline := Time.get_ticks_usec()+int(seconds*1000000)
	while not predicate.call() and Time.get_ticks_usec()<deadline: await process_frame
	if predicate.call(): return true
	failures.append(label)
	return false
func installed() -> bool:
	return bench != null and not bench.applied.is_empty() and not bench.busy() and host.pending_microscenario_apply.is_empty()
func distribution(values: PackedFloat64Array) -> Dictionary:
	if values.is_empty(): return {"samples":0}
	var ordered := values.duplicate()
	ordered.sort()
	return {"samples":values.size(),"p50":ordered[maxi(0,ceili(values.size()*0.5)-1)],
		"p95":ordered[maxi(0,ceili(values.size()*0.95)-1)],"p99":ordered[maxi(0,ceili(values.size()*0.99)-1)],"maximum":ordered[-1]}
func clock() -> Dictionary:
	var fluid: Dictionary = host.workbench_salva.telemetry()
	return {"wall_usec":Time.get_ticks_usec(),"native_tick":host.latest_snapshot.tick_index,
		"mechanical_intervals":host.rapier_bridge.manual_step_count(),"solver_segments":host.rapier_bridge.solver_segment_count(),
		"mechanical_seconds":host.rapier_bridge.manual_step_count()*host.rapier_bridge.fixed_delta(),
		"rendered_frames":Engine.get_frames_drawn(),"fluid_seconds":float(fluid.get("advanced_seconds",0.0))}
func population_frontier(size: int, basin: int) -> Dictionary:
	var snapshot: Dictionary = host.workbench_salva.snapshot()
	var positions: PackedVector2Array = snapshot.get("positions",PackedVector2Array())
	var outside_world := 0
	var outside_basin := 0
	var nonfinite := 0
	var visible_in_view := 0
	var visible_in_framebuffer := 0
	var view := Rect2(Vector2(host.camera_origin).floor(),Vector2(host.current_view_size))
	var canvas_rect: Rect2 = host.world_view.get_global_rect()
	var texture := root.get_texture()
	var framebuffer_size: Vector2i = Vector2i(texture.get_size()) if texture != null else Vector2i.ZERO
	var framebuffer := Rect2(Vector2.ZERO,Vector2(framebuffer_size))
	var canvas_to_framebuffer: Transform2D = root.get_stretch_transform()*root.global_canvas_transform
	for point: Vector2 in positions:
		if not point.is_finite():
			nonfinite += 1
			continue
		if not Rect2(Vector2.ZERO,Vector2(host.world_extent)).has_point(point): outside_world += 1
		var basin_extent := Vector2(host.world_extent) if report.has("canvas_git_blob") else Vector2(basin,basin)
		if not Rect2(Vector2.ZERO,basin_extent).has_point(point): outside_basin += 1
		var canvas: Vector2 = bench.salva.presentation.get_global_transform_with_canvas() \
			* bench.salva.presentation.world_to_local(point.floor()+Vector2(0.5,0.5))
		if view.has_point(point) and canvas_rect.has_point(canvas):
			visible_in_view += 1
			if framebuffer.has_point(canvas_to_framebuffer*canvas): visible_in_framebuffer += 1
	var viewport: Rect2 = root.get_visible_rect()
	return {"count":int(snapshot.get("count",0)),"observed_positions":positions.size(),
		"outside_world":outside_world,"outside_basin":outside_basin,"nonfinite":nonfinite,
		"visible_in_view":visible_in_view,
		"visible_in_framebuffer":visible_in_framebuffer if report.graphical else null,
		"submitted_population":bench.salva.presentation.presented_count,
		"camera_origin":[host.camera_origin.x,host.camera_origin.y],
		"view_size":[host.current_view_size.x,host.current_view_size.y],
		"window_size":[root.size.x,root.size.y],"framebuffer_size":[framebuffer_size.x,framebuffer_size.y],
		"logical_viewport_rect":[viewport.position.x,viewport.position.y,viewport.size.x,viewport.size.y],
		"canvas_to_framebuffer":str(canvas_to_framebuffer),
		"committed_view_size":str(host.workbench_presentation_frame.get("view_size",Vector2i.ZERO))}
# The recovered rectangle export is an authentic material plane, not an
# original complete Workbench save. A new deterministic particle lattice is
# intentionally labelled as such and shared across boundary alternatives.
const ADV2_BLOB := "d110d929791429817e41068fdcdb7d59779314ef"
func load_adv2(path: String, radius: int, population: int) -> Dictionary:
	var raw := FileAccess.get_file_as_bytes(path)
	var hash := HashingContext.new()
	if hash.start(HashingContext.HASH_SHA1) != OK: return {"error":"canvas hash unavailable"}
	var prefix := ("blob %d" % raw.size()).to_utf8_buffer()
	prefix.append(0)
	hash.update(prefix)
	hash.update(raw)
	var identity := hash.finish().hex_encode()
	if identity != ADV2_BLOB: return {"error":"canvas blob identity mismatch","observed_blob":identity}
	var lines := raw.get_string_from_utf8().strip_edges().split("\n",false)
	if lines.size()!=1531 or lines[0]!="1280 1024": return {"error":"unexpected authenticated export layout"}
	var extent := Vector2i(1280,1024)
	var material := PackedByteArray()
	material.resize(extent.x*extent.y)
	var hard: Array = []
	var water: Array = []
	var counts := {1:0,3:0}
	for line_index: int in range(1,lines.size()):
		var words := lines[line_index].strip_edges().split(" ",false)
		if words.size()!=5: return {"error":"rectangle arity"}
		for word: String in words:
			if not word.is_valid_int(): return {"error":"rectangle field"}
		var x := int(words[0])
		var y := int(words[1])
		var w := int(words[2])
		var h := int(words[3])
		var id := int(words[4])
		if id not in [1,3] or w<1 or h<1 or x<0 or y<0 or x+w>extent.x or y+h>extent.y: return {"error":"rectangle bounds or material"}
		for yy: int in range(y,y+h):
			for xx: int in range(x,x+w):
				var at: int = yy*extent.x+xx
				if material[at]!=0: return {"error":"rectangle overlap"}
				material[at]=id
		counts[id]+=w*h
		if id==1: hard.append([x,y,w,h,id])
		else: water.append([x,y,w,h,id])
	if counts[1]!=138272 or counts[3]!=115001: return {"error":"material population mismatch"}
	var candidates := PackedVector2Array()
	var padding: int = radius+6
	for y: int in range(radius,extent.y-radius,radius*2):
		for x: int in range(radius,extent.x-radius,radius*2):
			if material[y*extent.x+x]!=3: continue
			var blocked := false
			for dy: int in range(-padding,padding+1):
				if blocked: break
				for dx: int in range(-padding,padding+1):
					if dx*dx+dy*dy>padding*padding or x+dx<0 or y+dy<0 or x+dx>=extent.x or y+dy>=extent.y: continue
					if material[(y+dy)*extent.x+x+dx]==1:
						blocked=true
						break
			if not blocked: candidates.append(Vector2(x,y))
	if candidates.size()<population: return {"error":"matched population does not fit authenticated Water plane","eligible":candidates.size()}
	var points := PackedVector2Array()
	# Evenly distribute the selected rows over the complete raster-ordered
	# candidate roster; selection is independent of the actual collider policy.
	for i: int in range(population):
		points.append(candidates[floori(float(i)*candidates.size()/population)])
	return {"extent":extent,"hard":hard,"water":water,"points":points,"eligible":candidates.size(),
		"blob":identity,"sha256":FileAccess.get_sha256(path),"hard_cells":counts[1],"water_cells":counts[3]}

func run() -> void:
	output = OS.get_environment("CYBERSAND_TEST_ARTIFACT_DIR")
	if output.is_empty(): output = ProjectSettings.globalize_path("user://workbench-salva-profile")
	DirAccess.make_dir_recursive_absolute(output)
	var radius := int(arg("--profile-radius","8"))
	var boundary_mode := int(arg("--profile-boundary","4"))
	var segments := int(arg("--profile-segments","2"))
	var terrain := arg("--profile-terrain","detailed")
	var population := int(arg("--profile-particles",str(maxi(1, floori(65536.0 / (4.0*maxi(1,radius)*maxi(1,radius)))))))
	var size := int(arg("--profile-extent","1024"))
	var basin := int(arg("--profile-basin",str(size)))
	var mode := arg("--profile-mode","salva")
	var bodies := int(arg("--profile-bodies","0"))
	var native_water := arg("--profile-native-water","false") == "true"
	var seconds := float(arg("--profile-seconds","10"))
	var intervals := int(arg("--profile-intervals","120"))
	var workers := int(arg("--profile-workers","0"))
	var horizon := arg("--profile-horizon","fixed_intervals")
	if radius not in [4,5,8,12,16] or boundary_mode not in [0,1,2,4,8,16] or segments not in [1,2,3,4,6,8] or terrain not in ["simple","detailed"]:
		failures.append("invalid radius, boundary, segments or terrain"); await finish(); return
	if population<0 or population>8192 or size not in [512,1024,2048] or basin<128 or basin>size \
		or mode not in ["native","salva"] or bodies<0 or bodies>8 or seconds<0 or seconds>120 or intervals<1 or intervals>7200 \
		or horizon not in ["dual_minimum","fixed_intervals"] or (mode=="native" and population!=0) \
		or (horizon=="dual_minimum" and seconds<1) or (horizon=="fixed_intervals" and population==0 and bodies==0):
		failures.append("bounded profile arguments"); await finish(); return
	var canvas_path := arg("--profile-canvas","")
	var recovered: Dictionary = {}
	var authored_extent := Vector2i(size,size)
	var authored_view := Vector2i(basin,basin)
	if not canvas_path.is_empty():
		if mode!="salva" or native_water or bodies!=0 or boundary_mode not in [0,1,2,4]:
			failures.append("adv2 matched profile requires external particle Water, no actors or native Water, and boundary 0/1/2/4"); await finish(); return
		recovered=load_adv2(canvas_path,radius,population)
		if recovered.has("error"):
			failures.append(str(recovered)); await finish(); return
		authored_extent=recovered.extent
		authored_view=authored_extent
	ProjectSettings.set_setting("cybersand/native_worker_threads",workers)
	report = {"schema":"workbench-salva-renaissance-profile-v1","population_requested":population,
		"particle_radius":radius,"boundary_mode":boundary_mode,"solver_segments_requested":segments,"terrain":terrain,
		"nominal_particle_lattice_area_cells":population*4*radius*radius,
		"automatic_coupling_disabled":OS.get_cmdline_user_args().has("--salva-no-coupling"),
		"calm_steps_disabled":OS.get_cmdline_user_args().has("--salva-no-calm-steps"),"extent":size,"basin_extent":basin,
		"mode":mode,"bodies":bodies,"native_water":native_water,"requested_native_workers":workers,
		"graphical":DisplayServer.get_name() != "headless","display":DisplayServer.get_name(),
		"engine":Engine.get_version_info().string,"processor":OS.get_processor_name(),"processors":OS.get_processor_count(),
		"pid":OS.get_process_id(),"project_path":ProjectSettings.globalize_path("res://"),"executable_path":OS.get_executable_path(),
		"target_wall_seconds":seconds if horizon=="dual_minimum" else 0.0,"target_intervals":intervals,
		"horizon":horizon,"effective_rayon_num_threads":OS.get_environment("RAYON_NUM_THREADS"),
		"operating_recommendations_eligible":false,
		"physical_owner_acceptance":false}
	if not recovered.is_empty():
		report["terrain"]="authenticated_adv2_export"
		report["canvas_git_blob"]=recovered.blob
		report["canvas_sha256"]=recovered.sha256
		report["actual_extent"]=[authored_extent.x,authored_extent.y]
		report["eligible_lattice_candidates"]=recovered.eligible
		report["original_material_counts"]={"hard":recovered.hard_cells,"water":recovered.water_cells}
		report["canvas_scope"]="original rectangle plane; regenerated particle initialization, not original complete Workbench save"
	var ready := FileAccess.open(output.path_join("profile-process.json"),FileAccess.WRITE)
	ready.store_string(JSON.stringify(report)); ready.close()
	root.size = Vector2i(1920,1080)
	report["requested_window_size"] = [1920,1080]
	report["renderer"] = {"method":RenderingServer.get_current_rendering_method(),
		"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),
		"vendor":RenderingServer.get_video_adapter_vendor(),"api_version":RenderingServer.get_video_adapter_api_version()}
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	root.add_child(host)
	if not await wait_for(func() -> bool: return host.shared_workbench != null,"Workbench opens"):
		await finish(); return
	bench = host.shared_workbench
	host.simulation_worker.set_worker_participation_sampling(true)
	if not await wait_for(installed,"initial native installation"):
		await finish(); return
	var setup := Setup.fresh(PackedInt32Array(bench.applied.liquid_policy),authored_extent)
	setup.edits = [[8,8,12,basin-16,Setup.WALL],[basin-20,8,12,basin-16,Setup.WALL],[8,basin-20,basin-16,12,Setup.WALL]]
	if native_water: setup.edits.append([basin-160,basin-120,112,80,Setup.WATER])
	# Deterministic irregular floor, not a copy of the owner adv2 canvas.
	var relief: int = 16 if terrain == "detailed" else 0
	if relief > 0:
		for x: int in range(20,basin-20):
			var height: int = 1 + absi((x % 31)-15)
			setup.edits.append([x,basin-20-height,1,height,Setup.WALL])
	var spacing: int = radius*2
	var margin: int = 20+radius+4
	var lowest_initial_y: int = basin-20-relief-radius-4
	var initial_columns: int = maxi(1,floori(float(basin-2*margin)/spacing)+1)
	var highest_initial_y: int = lowest_initial_y-floori(float(maxi(population,1)-1)/initial_columns)*spacing
	if not recovered.is_empty(): setup.edits=recovered.hard
	report["fixture_edit_count"] = setup.edits.size()
	report["fixture_geometry"] = "authenticated adv2 hard material plane" if not recovered.is_empty() else "deterministic synthetic basin; not owner adv2"
	var initial_body_y: int = mini(basin-70,highest_initial_y-32) if population>0 else basin-70
	for index: int in range(bodies): setup.actors.append(Setup.instance(Setup.BARREL,index+1,Vector2(100+index*46,initial_body_y)))
	report["initial_bodies"] = {"first_x":100,"spacing_x":46,"center_y":initial_body_y,
		"minimum_vertical_separation_from_initial_liquid":32 if population>0 else null}
	setup.next_id = bodies+1
	if not bench.apply(setup) or not await wait_for(installed,"profile World installation"):
		failures.append("profile setup refused"); await finish(); return
	# The ordinary environment camera frames the same local basin in every
	# World-size control. It does not alter the native active region or physics.
	bench._set_view(Vector2.ZERO,authored_view)
	if mode == "salva":
		if not bool(host.salva_set_particle_radius(float(radius)).get("accepted",false)) \
				or not bool(host.salva_set_boundary_block(boundary_mode).get("accepted",false)) \
				or not bool(host.salva_set_steps(segments).get("accepted",false)):
			failures.append("requested Salva policy unavailable on this source"); await finish(); return
		host.salva_set_enabled(true)
		if not await wait_for(func() -> bool: return host.workbench_salva.is_enabled() and host.rapier_bridge.pending_hard_surface_chunks()==0 \
				and (boundary_mode==0 or bool(host._workbench_salva_host.boundary_telemetry().get("ready",false))),"shared Salva owner and liquid boundary"):
			await finish(); return
		host.workbench_salva.particle_limit = 8192
		var points := PackedVector2Array()
		var columns: int = initial_columns
		for index: int in range(population): points.append(Vector2(margin+(index%columns)*spacing,lowest_initial_y-floori(float(index)/columns)*spacing))
		if not recovered.is_empty(): points=recovered.points
		if recovered.is_empty() and not points.is_empty() and points[-1].y<24:
			failures.append("population does not fit bottom-supported authored basin"); await finish(); return
		report["initial_condition"] = {"kind":"deterministic_lattice_above_relief","spacing":spacing,"columns":columns,
			"floor_top_y":basin-20-relief,"lowest_center_y":lowest_initial_y,"rows_extend_upward":true,
			"highest_center_y":points[-1].y if not points.is_empty() else null,
			"initial_velocity":[0,0],"same_local_basin_for_extent_comparisons":basin==512}
		if not recovered.is_empty():
			report["initial_condition"]={"kind":"matched_regenerated_adv2_water_lattice","spacing":spacing,"hard_clearance_cells":radius+6,"eligible":recovered.eligible,"requested":population,"initial_velocity":[0,0]}
			var initial := FileAccess.open(output.path_join("initial-particle-centres.json"),FileAccess.WRITE)
			if initial==null: failures.append("initial particle witness unavailable"); await finish(); return
			var serialized: Array = []
			for point: Vector2 in points: serialized.append([point.x,point.y])
			initial.store_string(JSON.stringify(serialized)+"\n")
			initial.close()
		for start: int in range(0,points.size(),2048):
			var batch := points.slice(start,mini(start+2048,points.size()))
			var receipt: Dictionary = host.workbench_salva.admit(batch)
			if not receipt.get("accepted",false) or int(receipt.get("admitted",0))!=batch.size():
				failures.append("bounded admission: "+str(receipt)); await finish(); return
	if not await wait_for(func() -> bool:
		return host.workbench_presentation_frame.get("view_size",Vector2i.ZERO)==authored_view \
			and host.workbench_presentation_frame.get("camera_requested",Vector2.INF)==Vector2.ZERO \
			and bench.salva.presentation.presented_count==population,
		"local basin camera and detached population presentation committed before warmup"):
		await finish(); return
	var before := clock()
	report["warmup_begin"] = before
	report["population_before_warmup"] = population_frontier(size,basin)
	if host.paused and not bench.toggle_pause():
		failures.append("existing Play control refused"); await finish(); return
	var key := "mechanical_intervals" if population>0 or bodies>0 else "native_tick"
	if not await wait_for(func() -> bool: return int(clock()[key])-int(before[key])>=30,"30 completed warmup intervals",120):
		await finish(); return
	await measure(seconds,intervals,key,size,horizon)
	if report.graphical: await capture_final_frame()
	await finish()
func measure(seconds: float, intervals: int, key: String, size: int, horizon: String) -> void:
	report["population_at_start"] = population_frontier(size,int(report.basin_extent))
	report["boundary_at_start"] = host._workbench_salva_host.boundary_telemetry()
	var begin := clock()
	var previous_usec := Time.get_ticks_usec()
	var frames := PackedFloat64Array()
	var native_ms := PackedFloat64Array()
	var solver_ms := PackedFloat64Array()
	var observation_ms := PackedFloat64Array()
	var presentation_ms := PackedFloat64Array()
	var boundary_native_ms := PackedFloat64Array()
	var boundary_install_ms := PackedFloat64Array()
	var coupling_ms := PackedFloat64Array()
	var previous_coupling := int(host.salva_diagnostics().get("coupling",{}).get("applied",0))
	var previous_boundary_rebuild := int(report.boundary_at_start.get("chunks_rebuilt",0))
	var previous_tick := int(begin.native_tick)
	var previous_step := int(begin.mechanical_intervals)
	var previous_upload := int(bench.salva.presentation.upload_count)
	var total := {"frames":0,"native":0,"solver":0,"presentation":0}
	var skipped := {"native":0,"solver":0,"presentation":0}
	var maxima := {"frames":0.0,"native":0.0,"solver":0.0,"observation":0.0,"presentation":0.0}
	var stopper: IntervalStopper
	if horizon == "fixed_intervals":
		stopper = IntervalStopper.new()
		stopper.owner_host = host
		stopper.workbench = bench
		stopper.target = int(begin.mechanical_intervals)+intervals
		stopper.process_physics_priority = 100000
		root.add_child(stopper)
	var end: Dictionary
	while true:
		await process_frame
		var now := Time.get_ticks_usec()
		var frame_ms := float(now-previous_usec)/1000.0
		total.frames += 1
		maxima.frames = maxf(maxima.frames,frame_ms)
		if frames.size()<SAMPLE_LIMIT: frames.append(frame_ms)
		previous_usec = now
		if host.latest_snapshot.tick_index != previous_tick:
			skipped.native += maxi(0,host.latest_snapshot.tick_index-previous_tick-1)
			previous_tick = host.latest_snapshot.tick_index
			total.native += 1
			maxima.native = maxf(maxima.native,host.latest_snapshot.simulation_time_ms)
			if native_ms.size()<SAMPLE_LIMIT: native_ms.append(host.latest_snapshot.simulation_time_ms)
			if boundary_native_ms.size()<SAMPLE_LIMIT: boundary_native_ms.append(float(host.latest_snapshot.fluid_boundary_time_ms))
		var coupling: Dictionary = host.salva_diagnostics().get("coupling",{})
		var applied: int = int(coupling.get("applied",0))
		if applied != previous_coupling:
			previous_coupling=applied
			if coupling_ms.size()<SAMPLE_LIMIT: coupling_ms.append(float(coupling.get("native_usec",0))/1000.0)
		var terrain_state: Dictionary = host._workbench_salva_host.boundary_telemetry()
		var rebuilt: int = int(terrain_state.get("chunks_rebuilt",0))
		if rebuilt != previous_boundary_rebuild:
			previous_boundary_rebuild = rebuilt
			if boundary_install_ms.size()<SAMPLE_LIMIT: boundary_install_ms.append(float(terrain_state.get("last_process_usec",0))/1000.0)
		if host.rapier_bridge.manual_step_count() != previous_step:
			skipped.solver += maxi(0,host.rapier_bridge.manual_step_count()-previous_step-1)
			previous_step = host.rapier_bridge.manual_step_count()
			total.solver += 1
			var completed_solver_ms: float = host.rapier_bridge.last_step_time_ms()
			var observed_ms := float(host.workbench_salva.telemetry().get("observation_usec",0))/1000.0
			maxima.solver = maxf(maxima.solver,completed_solver_ms)
			maxima.observation = maxf(maxima.observation,observed_ms)
			if solver_ms.size()<SAMPLE_LIMIT:
				solver_ms.append(completed_solver_ms)
				observation_ms.append(observed_ms)
		var upload := int(bench.salva.presentation.upload_count)
		if upload != previous_upload:
			skipped.presentation += maxi(0,upload-previous_upload-1)
			previous_upload = upload
			total.presentation += 1
			var rendered_ms := float(bench.salva.presentation.last_render_usec)/1000.0
			maxima.presentation = maxf(maxima.presentation,rendered_ms)
			if presentation_ms.size()<SAMPLE_LIMIT: presentation_ms.append(rendered_ms)
		end = clock()
		var elapsed: float = float(end.wall_usec-begin.wall_usec)/1000000.0
		if horizon == "fixed_intervals":
			if stopper.reached: break
		elif elapsed>=seconds and int(end[key])-int(begin[key])>=intervals: break
		if elapsed>180 or host.simulation_worker.has_failed() or not host.workbench_salva.telemetry().get("fault","").is_empty():
			failures.append("profile completion deadline or runtime fault"); break
	var duration: float = float(end.wall_usec-begin.wall_usec)/1000000.0
	if stopper != null:
		report["fixed_horizon_pause"] = {"target":stopper.target,"observed":stopper.observed_interval,
			"accepted":stopper.pause_accepted,"boundary_usec":stopper.boundary_usec,
			"observation_tail_usec":int(end.wall_usec)-stopper.boundary_usec}
		if not stopper.reached or not stopper.pause_accepted or int(end.mechanical_intervals)-int(begin.mechanical_intervals)!=intervals:
			failures.append("exact fixed completed interval horizon was not preserved")
		stopper.queue_free()
	report.merge({"begin":begin,"end":end,"wall_seconds":duration,"frame_duration_ms":distribution(frames),
		"graphical_fps":float(end.rendered_frames-begin.rendered_frames)/duration if report.graphical else null,
		"process_frames_per_second":float(total.frames)/duration,"native_ticks_per_second":float(end.native_tick-begin.native_tick)/duration,
		"mechanical_intervals_per_second":float(end.mechanical_intervals-begin.mechanical_intervals)/duration,
		"fluid_seconds_advanced":end.fluid_seconds-begin.fluid_seconds,
		"mechanical_seconds_advanced":end.mechanical_seconds-begin.mechanical_seconds,
		"native_semantic_seconds_advanced":float(end.native_tick-begin.native_tick)/CyberSimulationWorker.SIMULATION_HZ,
		"native_observed_tick_ms":distribution(native_ms),
		"whole_space_solver_ms":distribution(solver_ms),"particle_observation_ms":distribution(observation_ms),
		"presentation_cpu_command_ms":distribution(presentation_ms),"isolated_fluid_solver_ms":null,
		"coupling_native_observed_ms":distribution(coupling_ms),
		"boundary_native_observed_ms":distribution(boundary_native_ms),
		"boundary_install_changed_observed_ms":distribution(boundary_install_ms),
		"boundary_at_end":host._workbench_salva_host.boundary_telemetry(),
		"native_worker_participation":host.latest_snapshot.native_worker_participation,
		"native_worker_capacity":host.latest_snapshot.scheduler_thread_capacity_hint,"fluid":host.workbench_salva.telemetry(),
		"godot_tracked_memory_bytes":OS.get_static_memory_usage(),"sample_limit":SAMPLE_LIMIT,
		"observations_seen":total,"unobserved_completions":skipped,"maximum_observed_ms":maxima,
		"dropped_samples":{"frames":total.frames-frames.size(),"native":total.native-native_ms.size(),
			"solver":total.solver-solver_ms.size(),"presentation":total.presentation-presentation_ms.size()},
		"percentile_scope":"first bounded retained observations; maximum_observed_ms and rates include later observations",
		"sampling_scope":"process frames and latest completed native/space/upload observations; not GPU time or every native tick"})
	var final_fluid: Dictionary = host.workbench_salva.telemetry()
	if int(final_fluid.count)!=int(report.population_requested): failures.append("final particle count differs from admitted population")
	if not str(final_fluid.get("fault","")).is_empty(): failures.append("final fluid observation fault")
	if int(report.population_requested)==0 and bool(final_fluid.get("fluid_allocated",false)):
		failures.append("zero-population control unexpectedly allocated a Fluid2D node")
	var raw := FileAccess.open(output.path_join("profile-samples.json"),FileAccess.WRITE)
	if raw != null:
		raw.store_string(JSON.stringify({"units":"milliseconds","frame":frames,"native":native_ms,
			"solver":solver_ms,"observation":observation_ms,"presentation":presentation_ms,
			"boundary_native":boundary_native_ms,"boundary_install_changed":boundary_install_ms,"coupling_native":coupling_ms})+"\n")
		raw.close()
	else: failures.append("retained performance samples could not be written")
	report["population_at_end"] = population_frontier(size,int(report.basin_extent))
	report["particles_outside_world_before_warmup"] = report.population_before_warmup.outside_world
	report["particles_outside_world_at_start"] = report.population_at_start.outside_world
	report["particles_outside_world"] = report.population_at_end.outside_world
	var ineligible: Array[String] = []
	for frontier_name: String in ["population_before_warmup","population_at_start","population_at_end"]:
		var frontier: Dictionary = report[frontier_name]
		if int(frontier.count)!=int(report.population_requested) or int(frontier.observed_positions)!=int(report.population_requested):
			ineligible.append(frontier_name+": population differs from requested count")
		if int(frontier.nonfinite)>0 or int(frontier.outside_world)>0 or int(frontier.outside_basin)>0:
			ineligible.append(frontier_name+": nonfinite or escaped particle observed")
		if int(frontier.visible_in_view)!=int(report.population_requested) or int(frontier.submitted_population)!=int(report.population_requested):
			ineligible.append(frontier_name+": authored population not fully presented in the local basin view")
		if report.graphical and (int(frontier.visible_in_framebuffer)!=int(report.population_requested) \
			or frontier.framebuffer_size[0]<=0 or frontier.framebuffer_size[1]<=0):
			ineligible.append(frontier_name+": population not fully projected into a valid framebuffer")
	if not failures.is_empty(): ineligible.append("measurement did not complete without failures")
	report["operating_recommendations_eligible"] = ineligible.is_empty()
	report["operating_recommendations_ineligible_reasons"] = ineligible
	report["population_frontier_scope"] = "three bounded cached observations before warmup, at measurement start and at end; no continuous containment claim"
	report["containment_qualified"] = false
	if not host.paused: bench.toggle_pause()
func capture_final_frame() -> void:
	var pause_serial: int = host.simulation_worker.workbench_pause_request_serial()
	if not await wait_for(func() -> bool:
		return host.paused and host.latest_snapshot.paused \
			and int(host.latest_snapshot.lab_context.get("workbench_pause_ack_serial",-1))>=pause_serial \
			and (host.physical_actor_session==null or host.physical_actor_session._suspended),
		"ordinary native and mechanical Pause acknowledgement before final framebuffer",30): return
	for frame: int in 3: await process_frame
	await RenderingServer.frame_post_draw
	var pixels := root.get_texture().get_image()
	if pixels==null or pixels.is_empty():
		failures.append("final submitted framebuffer unavailable"); return
	var filename := "profile-final-frame.png"
	if pixels.save_png(output.path_join(filename))!=OK:
		failures.append("final submitted framebuffer could not be retained"); return
	report["final_frame"] = {"file":filename,"size":[pixels.get_width(),pixels.get_height()],
		"mechanical_intervals":host.rapier_bridge.manual_step_count(),
		"scope":"one framebuffer after timed measurement and ordinary Pause acknowledgement; no readback inside measurement"}
	if host.rapier_bridge.manual_step_count()!=int(report.end.mechanical_intervals):
		failures.append("mechanical owner advanced after the retained measurement endpoint")
func finish() -> void:
	if not failures.is_empty(): report["operating_recommendations_eligible"] = false
	report["failures"] = failures
	report["ok"] = failures.is_empty()
	report["scope"] = "actual ordinary Workbench performance observation, not physical qualification"
	var file := FileAccess.open(output.path_join("workbench-salva-profile.json"),FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(report,"\t")+"\n")
		file.close()
	if is_instance_valid(host): host.queue_free()
	await process_frame
	await process_frame
	print("WORKBENCH_SALVA_PROFILE ",JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
