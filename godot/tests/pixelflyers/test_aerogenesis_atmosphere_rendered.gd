extends "res://tests/pixelflyers/test_flight_rendered.gd"

# Additional actual-application gallery. The retained eight-capture gate stays
# unchanged. Only initial specimen pose/velocity are authored; every later pose
# comes from ordinary native World / Rapier progress and the Flight Lab controls.
const Experiments = preload("res://scripts/pixelflyers/lab_experiments.gd")
var weather_runs: Array[Dictionary] = []
var native_sha256_start: String = ""
var test_source_sha256: String = ""

func run() -> void:
	native_sha256_start = FileAccess.get_sha256(atmosphere_native_path())
	test_source_sha256 = str(get_script().source_code).sha256_text()
	directory = OS.get_environment("PIXELFLYERS_ATMOSPHERE_EVIDENCE")
	if directory.is_empty() or DisplayServer.get_name()=="headless":
		push_error("Atmospheric application capture requires a real display and explicit output directory.")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(directory)
	root.size = Vector2i(1920,1080)
	root.gui_embed_subwindows = true
	if not require(change_scene_to_file("res://feature_launcher.tscn")==OK,"production launcher requested"):
		await finish()
		return
	if await wait_for(func() -> bool:
		host = root.get_node_or_null("Main")
		return ready()
		,"ordinary PixelFlyers launcher ready",90000):
		for specimen: Dictionary in [
			{"label":"skyline-cloud-bank","environment":"skyline","weather":"expedition","model":"pxf_kestrel",
				"position":Vector2(4300,280),"velocity":Vector2(100,0),"experiment":"crosswind_traverse","powered":true},
			{"label":"thermal-frontier-glide","environment":"thermal_frontier","weather":"thermal_frontier","model":"pxf_zephyr",
				"position":Vector2(2949,430),"velocity":Vector2(90,0),"experiment":"thermal_ascent","powered":false},
			{"label":"canyon-air-corridor","environment":"canyon_run","weather":"canyon","model":"pxf_kestrel",
				"position":Vector2(1900,480),"velocity":Vector2(85,0),"experiment":"crosswind_traverse","powered":true}]:
			if not await weather_specimen(specimen): break
	await finish()

func weather_specimen(specimen: Dictionary) -> bool:
	var ui = host.shared_workbench
	var extent := Vector2i(8192,1024)
	var prepared: Dictionary = Experiments.definition(specimen.experiment,extent)
	prepared.initial_position = specimen.position
	prepared.initial_velocity = specimen.velocity
	prepared.initial_angle = 0.0
	prepared.weather = specimen.weather
	var previous_epoch: int = host._physical_epoch
	if not require(ui.pixel_flight.load_environment(specimen.environment,extent,specimen.model,prepared),"author atmospheric specimen "+specimen.label): return false
	if not await wait_for(func() -> bool: return ready() and host._physical_epoch>previous_epoch and host.world_extent==extent,
		"install atmospheric native World "+specimen.label,120000): return false
	ui.zoom_by(2-int(ui._zoom))
	ui._camera.select(1)
	ui.set_camera(1)
	var weather = ui.pixel_flight.weather
	if not require(weather!=null and weather.configured and weather.transport_enabled,"ordinary shared weather installed"): return false
	var first_cloud_digest: String = weather.clouds.state_digest()
	var first_step: int = host.physical_actor_session.tick
	var first_seconds: float = weather.seconds
	var first_native: int = host.latest_snapshot.tick_index
	var started: int = Time.get_ticks_usec()
	if not require(ui.pixel_flight.experiment_control(specimen.experiment,"run"),"ordinary scripted physical controls run "+specimen.label): return false
	if not await wait_for(func() -> bool: return ready() and host.physical_actor_session.tick>=first_step+30,
		"first thirty actual atmospheric flight steps",60000): return false
	var halfway: Array = weather.plumes.snapshot_particles()
	if not await wait_for(func() -> bool: return ready() and host.physical_actor_session.tick>=first_step+60,
		"sixty actual atmospheric flight steps",60000): return false
	if not host.paused and not require(ui.toggle_pause(),"pause actual atmospheric specimen"): return false
	host.update_worker_frame_state()
	var pause_serial: int = host.simulation_worker.workbench_pause_request_serial()
	if not await wait_for(func() -> bool: return ready() and host.latest_snapshot.paused \
		and int(host.latest_snapshot.lab_context.get("workbench_pause_ack_serial",-1))>=pause_serial,
		"acknowledged atmospheric capture pause",60000): return false
	host.apply_latest_rigid_body_results(host.latest_snapshot)
	ui.pixel_flight.cancel_experiment()
	var completed: int = host.physical_actor_session.tick-first_step
	var airframe: Dictionary = ui.pixelflyers_snapshot().observation.pixelflyers
	var force: Dictionary = airframe.forces
	var final_particles: Array = weather.plumes.snapshot_particles()
	var travelled: float = matched_particle_motion(halfway,final_particles)
	require(completed>=60 and host.latest_snapshot.tick_index>first_native,"both ordinary native and physical simulation advanced")
	require(absf(weather.seconds-first_seconds-completed*host.physical_actor_session.bridge.fixed_delta())<0.000001,"one shared weather clock follows actual completed physics")
	require(weather.clouds.state_digest()!=first_cloud_digest and int(weather.clouds.diagnostics().steps)>0,"bounded cloud scalars actually transported")
	require(bool(force.get("valid",false)) and bool(airframe.atmosphere.get("shared_weather",false)),"actual applied flight samples shared spatial air")
	if specimen.powered:
		require(Vector2(force.get("thrust",Vector2.ZERO)).length()>0.5,"actual propulsion produces engine observation")
		require(not final_particles.is_empty() and travelled>0.1,"admitted engine puffs continue physical proxy transport")
	else:
		require(Vector2(force.get("thrust",Vector2.ZERO)).length()<0.00001,"glider specimen remains unpowered")
		require(Vector2(airframe.atmosphere.wind).y < -3.0,"glider actually encounters authored rising air")
	var visible_cloud_cells: int = 0
	for cell: Dictionary in weather.clouds.snapshot_cells():
		if float(cell.cloud_density)>0.02: visible_cloud_cells+=1
	require(visible_cloud_cells>8,"resident nonzero transported cloud cells are present")
	var view = ui.pixel_flight._weather_view
	require(is_instance_valid(view) and view.visible and view.diagnostics().active,"ordinary mounted atmospheric renderer is active")
	var visual: Dictionary = await compare_atmospheric_pixels(view)
	require(int(visual.changed_pixels)>64 and float(visual.maximum_rgb_delta)>0.01,"actual rendered weather changes visible world pixels")
	if specimen.powered:
		require(int(view.diagnostics().rendered_puffs)>0,"actual admitted exhaust puffs are visibly drawn")
		require(int(visual.particle_changed_pixels)>4 and float(visual.particle_maximum_rgb_delta)>0.007,"actual engine puffs independently change visible pixels")
	await capture(root,specimen.label,true)
	weather_runs.append({"label":specimen.label,"environment":specimen.environment,"aircraft":specimen.model,
		"extent":[extent.x,extent.y],"initial_position":xy(specimen.position),"initial_velocity":xy(specimen.velocity),
		"physical_steps":completed,"native_steps":host.latest_snapshot.tick_index-first_native,
		"weather_seconds":weather.seconds,"wall_seconds":float(Time.get_ticks_usec()-started)/1000000.0,
		"cloud_cells_over_002":visible_cloud_cells,"engine_puffs":final_particles.size(),"matching_puff_motion":travelled,
		"wind":xy(airframe.atmosphere.wind),"actual_thrust":xy(force.get("thrust",Vector2.ZERO)),
		"weather_pixels":visual,"weather_diagnostics":weather.diagnostics(),"view_diagnostics":view.diagnostics(),
		"scope":"Actual authored initial state followed by ordinary force-driven flight; hosted elapsed time is not owner hardware FPS."})
	return failures.is_empty()

func matched_particle_motion(before: Array, after: Array) -> float:
	var positions: Dictionary = {}
	for puff: Dictionary in before: positions[int(puff.id)] = puff.position
	var largest: float = 0.0
	for puff: Dictionary in after:
		if positions.has(int(puff.id)): largest=maxf(largest,Vector2(positions[int(puff.id)]).distance_to(puff.position))
	return largest

func compare_atmospheric_pixels(view: Control) -> Dictionary:
	# Camera look-ahead smooths during pause. Freeze presentation framing for
	# paired readback so terrain motion cannot masquerade as atmospheric pixels.
	var ui = host.shared_workbench
	var mode: int = ui._camera.selected
	ui._camera.select(0)
	ui.set_camera(0)
	var held_camera: Vector2 = host.camera_origin
	var held_tick: int = host.physical_actor_session.tick
	var held_weather: float = ui.pixel_flight.weather.seconds
	view.clouds_visible = true
	view.particles_visible = true
	view.vectors_visible = false
	if not await completed_draw(): return {"changed_pixels":0,"maximum_rgb_delta":0.0,"particle_changed_pixels":0,"particle_maximum_rgb_delta":0.0}
	var visible: Image = root.get_texture().get_image()
	view.clouds_visible = false
	view.particles_visible = false
	view.queue_redraw()
	if not await completed_draw(): return {"changed_pixels":0,"maximum_rgb_delta":0.0,"particle_changed_pixels":0,"particle_maximum_rgb_delta":0.0}
	var absent: Image = root.get_texture().get_image()
	view.clouds_visible = true
	view.queue_redraw()
	await completed_draw()
	var no_particles: Image = root.get_texture().get_image()
	var content: Rect2 = host.view_content_rect()
	var screen: Transform2D = host._world_view_screen_transform()
	var rectangle := Rect2i(screen*content.position,content.size).intersection(Rect2i(Vector2i.ZERO,visible.get_size()))
	var changed: int = 0
	var samples: int = 0
	var maximum: float = 0.0
	var particle_changed: int = 0
	var particle_maximum: float = 0.0
	for y: int in range(rectangle.position.y,rectangle.end.y,8):
		for x: int in range(rectangle.position.x,rectangle.end.x,8):
			var a: Color = visible.get_pixel(x,y)
			var b: Color = absent.get_pixel(x,y)
			var delta: float = Vector3(a.r,a.g,a.b).distance_to(Vector3(b.r,b.g,b.b))
			if delta>0.003: changed+=1
			maximum=maxf(maximum,delta)
			var without: Color = no_particles.get_pixel(x,y)
			var particle_delta: float = Vector3(a.r,a.g,a.b).distance_to(Vector3(without.r,without.g,without.b))
			if particle_delta>0.003: particle_changed+=1
			particle_maximum=maxf(particle_maximum,particle_delta)
			samples+=1
	var letterbox_changed: int = 0
	var world_screen: Vector2 = screen*Vector2.ZERO
	for y: int in range(int(world_screen.y)+16,mini(rectangle.end.y,int(world_screen.y)+600),12):
		for span: Vector2i in [Vector2i(int(world_screen.x)+12,rectangle.position.x-12),
			Vector2i(rectangle.end.x+12,int(world_screen.x+host.world_view.size.x)-12)]:
			for x: int in range(span.x,span.y,12):
				var a: Color = visible.get_pixel(x,y)
				var b: Color = absent.get_pixel(x,y)
				if Vector3(a.r,a.g,a.b).distance_to(Vector3(b.r,b.g,b.b))>0.003: letterbox_changed+=1
	require(letterbox_changed==0,"atmosphere leaves actual outside-content letterbox pixels unchanged")
	view.clouds_visible = true
	view.particles_visible = true
	view.queue_redraw()
	await completed_draw()
	require(host.camera_origin==held_camera and host.physical_actor_session.tick==held_tick \
		and ui.pixel_flight.weather.seconds==held_weather,"paired atmospheric pixel readback preserves camera, actual physics and weather time")
	ui._camera.select(mode)
	ui.set_camera(mode)
	return {"changed_pixels":changed,"sampled_pixels":samples,"maximum_rgb_delta":maximum,"letterbox_changed_pixels":letterbox_changed,
		"particle_changed_pixels":particle_changed,"particle_maximum_rgb_delta":particle_maximum,
		"scope":"Actual paused viewport readback with only atmospheric cloud/puff visibility toggled; physical state unchanged."}

func finish() -> void:
	var context := {"display":DisplayServer.get_name(),"adapter":RenderingServer.get_video_adapter_name(),
		"vendor":RenderingServer.get_video_adapter_vendor(),"engine":Engine.get_version_info().string}
	if is_instance_valid(host):
		var worker = host.simulation_worker
		host.queue_free()
		await process_frame
		await process_frame
		require(not worker._thread.is_started(),"actual atmospheric gallery worker joins on teardown")
	var native_sha256_end: String = FileAccess.get_sha256(atmosphere_native_path())
	require(not native_sha256_start.is_empty() and native_sha256_start==native_sha256_end,"native runtime identity remains unchanged throughout atmospheric gallery")
	var result := {"schema":"aerogenesis-atmosphere-rendered-v1","source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"native_sha256":native_sha256_start,"native_sha256_at_end":native_sha256_end,"test_source_sha256":test_source_sha256,
		"engine_sha256":FileAccess.get_sha256(OS.get_executable_path()),"context":context,
		"passed":failures.is_empty() and captures.size()==3 and weather_runs.size()==3,
		"failures":failures,"captures":captures,"weather_runs":weather_runs,
		"scope":"Additional real application atmospheric gallery; retains original eight-capture qualification separately. Physical owner acceptance remains HOLD."}
	var file := FileAccess.open(directory.path_join("receipt.json"),FileAccess.WRITE)
	if file!=null: file.store_string(JSON.stringify(result,"\t",true,true)); file.close()
	print("AEROGENESIS_ATMOSPHERE_RENDERED_RESULT "+JSON.stringify(result,"",true,true))
	quit(0 if bool(result.passed) else 1)

func atmosphere_native_path() -> String:
	return "res://addons/cybersand_native/bin/"+("cybersand_native.windows.x86_64.dll" if OS.get_name()=="Windows" else "libcybersand_native.linux.x86_64.so")
