extends SceneTree

# Actual Compatibility renderer and production launcher. Sparse GPU probes
# inspect the published texture, never the mutable worker-owned native World.
var host: Control
var directory := ""
var failures: Array[String] = []
var captures: Array = []
var principal_runs: Array = []

func _initialize() -> void: run.call_deferred()

func require(value: bool, label: String) -> bool:
	if not value: failures.append(label)
	return value

static func xy(value: Vector2) -> Array:
	return [value.x,value.y]

static func transform_json(value: Transform2D) -> Dictionary:
	return {"x":xy(value.x),"y":xy(value.y),"origin":xy(value.origin)}

func wait_for(predicate: Callable, label: String, timeout_ms: int) -> bool:
	var deadline := Time.get_ticks_msec()+timeout_ms
	while Time.get_ticks_msec()<deadline:
		if predicate.call(): return true
		if is_instance_valid(host) and host.simulation_worker!=null and host.simulation_worker.has_failed(): break
		if is_instance_valid(host) and not host._workbench_frame_error.is_empty(): break
		await process_frame
	return require(false,label+" timed out or encountered native/presentation failure")

func ready() -> bool:
	if not is_instance_valid(host) or host.shared_workbench==null: return false
	var ui = host.shared_workbench
	return not ui.applied.is_empty() and not ui.busy() and ui.pixel_flight.pending.is_empty() \
		and host.pending_microscenario_apply.is_empty() and host.physical_actor_session!=null \
		and host._physical_terrain_ready and host.latest_snapshot!=null

func completed_draw() -> bool:
	var state := {"completed":false}
	var callback := func() -> void: state.completed=true
	RenderingServer.frame_post_draw.connect(callback,CONNECT_ONE_SHOT)
	var accepted: bool = await wait_for(func() -> bool: return bool(state.completed),"actual rendered frame",45000)
	if RenderingServer.frame_post_draw.is_connected(callback): RenderingServer.frame_post_draw.disconnect(callback)
	return accepted

func publication(label: String) -> Dictionary:
	var first_failure := failures.size()
	if not require(ready(),"World and physical session ready for "+label): return {"valid":false}
	var ui = host.shared_workbench
	var session = host.physical_actor_session
	var bridge = session.bridge
	var frame: Dictionary = host.workbench_presentation_frame
	var extent: Vector2i = host.world_extent
	require(host.image!=null and host.image.get_size()==extent,"Published CPU material dimensions: "+label)
	require(host.texture!=null and Vector2i(host.texture.get_width(),host.texture.get_height())==extent,
		"Actual material texture dimensions: "+label)
	require(host.world_view.texture==host.texture,"World view binds the published material texture: "+label)
	require(bool(frame.get("valid",false)) and frame.get("actor_authority","")=="completed_physics",
		"Completed physics owns the submitted actor frame: "+label)
	require(int(frame.get("session",-1))==bridge._session and int(frame.get("epoch",-1))==bridge._epoch \
		and bridge._epoch==host._physical_epoch,"Submitted session and epoch match actual owner: "+label)
	require(int(frame.get("world_generation",-1))==host.last_uploaded_world_generation \
		and host.last_uploaded_world_generation==host.latest_snapshot.render_world_generation,
		"Submitted and native material world generations match: "+label)
	require(int(frame.get("material_revision",-1))==host.last_uploaded_revision \
		and int(frame.get("upload_serial",-1))==host.last_uploaded_render_snapshot_serial,
		"Submitted material revision and upload serial match: "+label)
	require(host.workbench_physical_frame_owned(host._workbench_actor_frame),
		"Existing completed-body ownership predicate accepts capture: "+label)
	require(not host.simulation_worker.has_failed() and host._workbench_frame_error.is_empty(),
		"No native or presentation failure at capture: "+label)
	var slot: int = session.slot_for_instance(ui.selected_id())
	var body_index: int = bridge.actor_body_index(slot) if slot>=0 else -1
	var pose: Variant = frame.get("poses",{}).get(body_index)
	var camera: Variant = frame.get("camera_mapping")
	var screen: Variant = frame.get("screen_transform")
	var origin: Variant = frame.get("camera_origin")
	var content: Variant = frame.get("content_rect")
	var view_size: Variant = frame.get("view_size")
	require(body_index>=0 and pose is Transform2D and pose.is_finite(),
		"Selected aircraft has a finite submitted physical pose: "+label)
	require(not frame.get("parts",[]).is_empty(),"Actual aircraft render parts are submitted: "+label)
	require(camera is Transform2D and camera.is_finite() and not is_zero_approx(camera.determinant()) \
		and screen is Transform2D and screen.is_finite() and origin is Vector2 and origin.is_finite() \
		and content is Rect2 and content.has_area() and view_size is Vector2i and view_size.x>0 and view_size.y>0,
		"Submitted camera mapping and content rectangle are valid: "+label)
	require(host.world_shader!=null and host.world_shader.get_shader_parameter("world_size_px")==Vector2(extent),
		"Rendered shader addresses the actual complete World extent: "+label)
	var navigation: Control = ui.pixel_flight._navigation
	require(is_instance_valid(navigation) and navigation.visible and navigation.extent==extent,
		"Visible destination chart uses the actual World extent: "+label)
	var result := {"valid":failures.size()==first_failure,"extent":[extent.x,extent.y],
		"cpu_image_extent":[host.image.get_width(),host.image.get_height()] if host.image!=null else [],
		"texture_extent":[host.texture.get_width(),host.texture.get_height()] if host.texture!=null else [],
		"session":frame.get("session",-1),"epoch":frame.get("epoch",-1),"physical_epoch":host._physical_epoch,
		"world_generation":frame.get("world_generation",-1),"native_world_generation":host.latest_snapshot.render_world_generation,
		"material_revision":frame.get("material_revision",-1),"upload_serial":frame.get("upload_serial",-1),
		"terrain_ready":host._physical_terrain_ready,"actor_authority":frame.get("actor_authority",""),
		"instance_id":ui.selected_id(),"body_index":body_index,"part_count":frame.get("parts",[]).size(),
		"selected_step":frame.get("selected_steps",{}).get(body_index,-1),"physical_step":session.tick,
		"native_tick":host.latest_snapshot.tick_index,"native_snapshot_serial":host.latest_snapshot.serial,
		"policy":frame.get("policy",""),"material_publication":host.material_publication_status()}
	if pose is Transform2D: result["pose"] = transform_json(pose)
	if camera is Transform2D: result["camera_mapping"] = transform_json(camera)
	if screen is Transform2D: result["screen_transform"] = transform_json(screen)
	if origin is Vector2: result["camera_origin"] = xy(origin)
	if content is Rect2: result["content_rect"] = [content.position.x,content.position.y,content.size.x,content.size.y]
	if view_size is Vector2i: result["view_size"] = [view_size.x,view_size.y]
	if pose is Transform2D and camera is Transform2D: result["aircraft_screen"] = xy(camera*pose.origin)
	return result

func material_probe(label: String) -> Dictionary:
	var first_failure := failures.size()
	var extent: Vector2i = host.world_extent
	var gpu: Image = host.texture.get_image()
	if not require(gpu!=null and not gpu.is_empty() and gpu.get_size()==extent,
			"Actual GPU material history is readable at complete extent: "+label):
		return {"valid":false,"samples":[]}
	var rows: Array = []
	# Both production publishers initialize the whole material history.
	# Blit _new_plane marks every tile pending; _setup submits both full planes.
	# Fixed sky/base samples therefore remain valid outside the current camera.
	for x: int in [4,extent.x/2,extent.x-5]:
		for source: Array in [[4,0],[extent.y-2,58]]:
			var cell := Vector2i(x,int(source[0]))
			var expected := int(source[1])
			var cpu_id := roundi(host.image.get_pixelv(cell).r*255.0)
			var gpu_id := roundi(gpu.get_pixelv(cell).r*255.0)
			require(cpu_id==expected,"Known authored sky/base material remains present: "+label+" "+str(cell))
			require(gpu_id==cpu_id,"GPU material publication equals actual CPU cell: "+label+" "+str(cell))
			rows.append({"cell":[cell.x,cell.y],"expected_material":expected,"cpu_material":cpu_id,"gpu_material":gpu_id})
	return {"valid":failures.size()==first_failure,"samples":rows,"scope":"Six actual GPU material-history readback samples spanning near/middle/far world columns; no full-world scan or live World read."}

func capture(viewport: Viewport, label: String, probe_material: bool = false) -> void:
	if viewport==root:
		if not await wait_for(func() -> bool:
			var ui = host.shared_workbench
			return ui._flight_status.visible and is_instance_valid(ui.pixel_flight._navigation) \
				and ui.pixel_flight._navigation.visible
			,"Pilot instruments and destination chart: "+label,5000): return
	if not await completed_draw(): return
	var published := publication(label)
	var image := viewport.get_texture().get_image()
	if image==null or image.is_empty():
		failures.append("No rendered image: "+label)
		return
	var colors := {}
	for y: int in range(0,image.get_height(),12):
		for x: int in range(0,image.get_width(),12): colors[image.get_pixel(x,y).to_rgba32()] = true
	require(colors.size()>=16,"Rendered image has expected UI/material variety: "+label)
	var path := directory.path_join(label+".png")
	require(image.save_png(path)==OK,"Rendered image retained: "+label)
	var result := {"name":label,"width":image.get_width(),"height":image.get_height(),"sampled_colors":colors.size(),
		"sha256":FileAccess.get_sha256(path),"publication":published}
	if probe_material: result["material_probe"] = material_probe(label)
	captures.append(result)

func principal(id: String, extent: Vector2i, model: String) -> bool:
	var ui = host.shared_workbench
	var epoch: int = host._physical_epoch
	var started := Time.get_ticks_usec()
	if not require(ui.pixelflyers_environment(id,extent,model),"Principal environment requested: "+id): return false
	if not await wait_for(func() -> bool: return ready() and host._physical_epoch>epoch and host.world_extent==extent,
			"Principal native World installation: "+id,90000): return false
	require(ui.pixelflyers_snapshot().observation.get("model","")==model,"Actual requested principal aircraft installed: "+id)
	var first_step: int = host.physical_actor_session.tick
	var first_native: int = host.latest_snapshot.tick_index
	if host.paused and not require(ui.toggle_pause(),"Principal physical simulation started: "+id): return false
	if not await wait_for(func() -> bool: return host._physical_epoch>epoch and host.physical_actor_session.tick>=first_step+60,
			"Sixty actual principal physics steps: "+id,45000): return false
	if not host.paused and not require(ui.toggle_pause(),"Principal capture pause requested: "+id): return false
	host.update_worker_frame_state()
	var pause_serial: int = host.simulation_worker.workbench_pause_request_serial()
	if not await wait_for(func() -> bool: return ready() and host.latest_snapshot.paused \
			and int(host.latest_snapshot.lab_context.get("workbench_pause_ack_serial",-1))>=pause_serial,
			"Principal capture pause acknowledged: "+id,45000): return false
	host.apply_latest_rigid_body_results(host.latest_snapshot)
	principal_runs.append({"environment":id,"aircraft":model,"extent":[extent.x,extent.y],
		"physical_steps":host.physical_actor_session.tick-first_step,"native_steps":host.latest_snapshot.tick_index-first_native,
		"wall_seconds":float(Time.get_ticks_usec()-started)/1000000.0,"paused":host.paused,
		"scope":"Actual native World and force-driven Rapier simulation followed by a paused real renderer capture; no high-speed traversal or owner-hardware performance claim."})
	await capture(root,id+"-principal",true)
	return true

func run() -> void:
	directory = OS.get_environment("PIXELFLYERS_RENDERED_EVIDENCE")
	if directory.is_empty() or DisplayServer.get_name()=="headless":
		push_error("Rendered qualification requires a real display and explicit output directory.")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(directory)
	root.size = Vector2i(1920,1080)
	root.gui_embed_subwindows = true
	if change_scene_to_file("res://feature_launcher.tscn")!=OK:
		failures.append("Production launcher failed")
	else:
		if await wait_for(func() -> bool:
			host = root.get_node_or_null("Main")
			return ready()
			,"Production PixelFlyers installation",90000):
			await capture(root,"flight-depot")
			host.shared_workbench.pixel_flight.open()
			var lab = host.shared_workbench.pixel_flight.panel
			require(lab.visible,"Flight Lab opened")
			for tab: int in range(lab.tabs.get_tab_count()):
				lab.tabs.current_tab = tab
				lab.refresh()
				await capture(lab,"lab-%d" % tab)
			lab._close()
			if await principal("skyline",Vector2i(8192,1024),"pxf_kestrel"):
				await principal("stratos",Vector2i(4096,2048),"pxf_helix")
	await finish()

func finish() -> void:
	var context := {"display":DisplayServer.get_name(),"adapter":RenderingServer.get_video_adapter_name(),"vendor":RenderingServer.get_video_adapter_vendor(),"engine":Engine.get_version_info().string}
	if is_instance_valid(host):
		var worker = host.simulation_worker
		host.queue_free()
		await process_frame
		await process_frame
		require(not worker._thread.is_started(),"Native worker joins after renderer teardown")
	var native_name := "cybersand_native.windows.x86_64.dll" if OS.get_name()=="Windows" else "libcybersand_native.linux.x86_64.so"
	var result := {"schema":"pixelflyers-rendered-application-v2","source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"native_sha256":FileAccess.get_sha256("res://addons/cybersand_native/bin/"+native_name),"context":context,"passed":failures.is_empty() and captures.size()==8 and principal_runs.size()==2,"failures":failures,"captures":captures,"principal_runs":principal_runs,"scope":"Actual production launcher, five Flight Lab tabs and both principal eight-million-cell Worlds rendered with submitted-pose/texture identity and sparse GPU material readback. Owner physical playability remains HOLD."}
	var file := FileAccess.open(directory.path_join("receipt.json"),FileAccess.WRITE)
	if file!=null: file.store_string(JSON.stringify(result,"\t")); file.close()
	print("PIXELFLYERS_RENDERED_RESULT "+JSON.stringify(result))
	quit(0 if bool(result.passed) else 1)
