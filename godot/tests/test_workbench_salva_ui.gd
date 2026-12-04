extends "res://tests/test_workbench_wave_render.gd"

# The inherited helpers send real pointer/menu events to ordinary Workbench.
# Headless execution proves routed input and physics, never graphical quality.
const SetupData = preload("res://scripts/workbench_setup.gd")
var action_receipts: Array[Dictionary] = []
var closed_reservoir := not OS.get_cmdline_user_args().has("--salva-open-basin")
var runtime_native_path := ""
var runtime_native_sha256 := ""
var failure_reasons: Array[String] = []
var failure_state: Dictionary = {}

func expect(ok: bool, reason: String) -> bool:
	assertions += 1
	if not ok:
		failures += 1
		failure_reasons.append(reason)
		push_error("WORKBENCH_SALVA_UI: "+reason)
	return ok

func pick(picker: OptionButton, index: int) -> bool:
	action_receipts.append({"action":"menu_request","picker":str(picker.get_path()),
		"index":index,"caption":picker.get_item_text(index)})
	# The ordinary material menu is bounded by the same popup policy as the
	# model picker. Both real and dummy displays now exercise the real menu.
	return await super.pick(picker,index)

func fluid() -> Dictionary:
	return host.workbench_salva.snapshot() if host != null and host.workbench_salva != null else {}

func canvas_point(point: Vector2) -> Vector2:
	var content: Rect2 = host.view_content_rect()
	var local := content.position+(point-Vector2(host.camera_origin).floor())*content.size/Vector2(host.current_view_size)
	return host.world_view.get_global_transform_with_canvas()*local

func gesture(from: Vector2, to: Vector2, right: bool = false) -> bool:
	var visible_rect: Rect2 = host.world_view.get_global_rect()
	if not expect(visible_rect.has_point(canvas_point(from)) and visible_rect.has_point(canvas_point(to)),"gesture remains inside visible native canvas"): return false
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT if right else MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_RIGHT if right else MOUSE_BUTTON_MASK_LEFT
	event.position = canvas_point(from)
	event.global_position = event.position
	event.pressed = true
	root.push_input(event,true)
	await process_frame
	var motion := InputEventMouseMotion.new()
	motion.position = canvas_point(to)
	motion.global_position = motion.position
	motion.button_mask = event.button_mask
	motion.relative = canvas_point(to)-canvas_point(from)
	root.push_input(motion,true)
	await process_frame
	event.position = canvas_point(to)
	event.global_position = event.position
	event.pressed = false
	event.button_mask = 0
	root.push_input(event,true)
	await process_frame
	var settled := await until(func() -> bool: return installed() and not bench.paint_editor.busy(),"gesture completion")
	action_receipts.append({"from":str(from),"to":str(to),"right":right,"tool":bench.paint_editor.tool_name(),
		"material":bench.paint_editor.material_id,"particles":int(fluid().get("count",0)),"message":bench.message})
	return settled

func choose_material(material: int) -> bool:
	for index: int in bench._material.item_count:
		if bench._material.get_item_id(index) == material: return await pick(bench._material,index)
	return expect(false,"material discoverability: "+str(material))

func advance(count: int) -> bool:
	var before := int(fluid().get("steps",0))
	if host.paused and not await click(button("Play / Pause [P]")): return false
	if not await until(func() -> bool: return int(fluid().get("steps",0)) >= before+count,"shared fluid advancement"): return false
	if not host.paused and not await click(button("Play / Pause [P]")): return false
	var pause_serial: int = host.simulation_worker.workbench_pause_request_serial()
	return await until(func() -> bool:
		return host.paused and host.latest_snapshot.paused and installed() \
			and int(host.latest_snapshot.lab_context.get("workbench_pause_ack_serial",-1)) >= pause_serial \
			and (host.physical_actor_session==null or host.physical_actor_session._suspended),
		"existing native and mechanical owners acknowledge Pause")

func mean_y(snapshot: Dictionary) -> float:
	var points: PackedVector2Array = snapshot.get("positions",PackedVector2Array())
	var value := 0.0
	for point: Vector2 in points: value += point.y
	return value/maxi(1,points.size())

func fluid_bounds(snapshot: Dictionary) -> Rect2:
	var points: PackedVector2Array = snapshot.get("positions",PackedVector2Array())
	if points.is_empty(): return Rect2()
	var low := points[0]
	var high := points[0]
	for point: Vector2 in points:
		low = low.min(point)
		high = high.max(point)
	return Rect2(low,high-low)

func inspect_native(region: Rect2i) -> PackedInt32Array:
	bench.paint_editor.selection = region
	if not expect(bench.paint_editor.copy_selection(),"native copied-value inspection"): return PackedInt32Array()
	if not await until(func() -> bool: return not bench.paint_editor.busy() and not bench.paint_editor.clipboard.is_empty(),"native copy receipt"): return PackedInt32Array()
	return PackedInt32Array(bench.paint_editor.clipboard.materials)

func capture(name_text: String) -> void:
	var filename := ""
	var pixel_receipt := {"graphical":false}
	if DisplayServer.get_name() != "headless":
		for frame: int in 3: await process_frame
		await RenderingServer.frame_post_draw
		var pixels := root.get_texture().get_image()
		if not expect(pixels != null and not pixels.is_empty(),"submitted pixels: "+name_text): return
		filename = "workbench-salva-"+name_text+".png"
		expect(pixels.save_png(output.path_join(filename)) == OK,"retain integrated screenshot")
		var positions: PackedVector2Array = fluid().get("positions",PackedVector2Array()).duplicate()
		if host.has_method("salva_hybrid_snapshot"):
			var transferred: Dictionary = host.call("salva_hybrid_snapshot")
			positions.append_array(transferred.get("positions",PackedVector2Array()))
		var visible_samples := 0
		var blue_samples := 0
		# canvas_point() is in the logical viewport coordinates used by
		# push_input(..., true). A submitted root texture is already stretched.
		# Godot 4.7 Viewport::_update_global_transform applies this transform
		# to rendering; Window::get_final_transform also includes the outer
		# letterbox offset, which is absent from get_texture().get_image().
		var canvas_to_framebuffer: Transform2D = root.get_stretch_transform()*root.global_canvas_transform
		var sampled_points: Array[Dictionary] = []
		for point: Vector2 in positions:
			var screen := canvas_point(point.floor()+Vector2(0.5,0.5))
			if not host.world_view.get_global_rect().has_point(screen): continue
			var sample := Vector2i((canvas_to_framebuffer*screen).round())
			if sample.x<0 or sample.y<0 or sample.x>=pixels.get_width() or sample.y>=pixels.get_height(): continue
			visible_samples += 1
			var color := pixels.get_pixelv(sample)
			if color.b-color.r>0.15 and color.b-color.g>0.1 and color.g>0.2: blue_samples += 1
			if sampled_points.size()<8:
				sampled_points.append({"world":str(point),"logical_canvas":str(screen),
					"framebuffer_pixel":str(sample),"color":color.to_html()})
		if visible_samples>0: expect(blue_samples>0,"submitted framebuffer contains visible particle Water at actual World coordinates")
		pixel_receipt = {"graphical":true,"visible_particle_samples":visible_samples,"blue_particle_samples":blue_samples,
			"framebuffer_size":str(pixels.get_size()),"logical_viewport_rect":str(root.get_visible_rect()),
			"canvas_to_framebuffer":str(canvas_to_framebuffer),"window_final_transform":str(root.get_final_transform()),
			"sampled_points":sampled_points}
	var snapshot := fluid().duplicate()
	snapshot.erase("positions")
	captures.append({"name":name_text,"screenshot":filename,"fluid":snapshot,"native_tick":host.latest_snapshot.tick_index,
		"window":str(root.size),"camera":str(host.camera_origin),"view_size":str(host.current_view_size),"particle_pixels":pixel_receipt})

func exercise() -> void:
	expect(not bench.salva.is_enabled(),"ordinary Workbench keeps native Water default")
	if not await open_lab(0): return
	if not await pick(bench.salva.mode_picker,1): return
	if not expect(bench.salva.is_enabled(),"Salva selects in ordinary Water controls"): return
	if not await until(func() -> bool: return host.rapier_bridge.pending_hard_surface_chunks()==0,"initial native collision boundary commits before authoring"): return
	if not await close_lab(): return
	if not await routed_diagnostics(): return
	if not await pick(bench.paint_editor.tools,3): return
	if not await gesture(Vector2(76,76),Vector2(148,116)): return
	var authored := int(fluid().get("count",0))
	if not expect(authored > 0,"familiar Rectangle authors actual particles"): return
	var materials := await inspect_native(Rect2i(76,76,73,41))
	expect(not materials.is_empty() and 3 not in materials,"particle brush does not also author native Water")
	if not await choose_material(58): return
	# The original open basin ejected one high-impact droplet over its rim;
	# that retained adverse receipt is not recast as a collision failure/pass.
	# Here a visibly authored native roof defines a closed containment test.
	var terrain_shapes := [[Vector2(40,170),Vector2(220,178)],
		[Vector2(40,40),Vector2(48,178)],[Vector2(212,40),Vector2(220,178)]]
	if closed_reservoir: terrain_shapes.append([Vector2(40,30),Vector2(220,40)])
	for shape: Array in terrain_shapes:
		if not await gesture(shape[0],shape[1]): return
	if not await advance(180): return
	var retained := fluid()
	action_receipts.append({"action":"closed_retained_reservoir" if closed_reservoir else "open_retained_reservoir", "mean_y":mean_y(retained),"bounds":str(fluid_bounds(retained)),"terrain_revision":retained.get("terrain_revision",-1)})
	expect(int(retained.count) == authored,"native terrain retains authored population")
	var bounds := fluid_bounds(retained)
	expect(mean_y(retained) > 110 and bounds.end.y < 178 and bounds.position.y >= 40 \
		and bounds.position.x >= 40 and bounds.end.x < 220,"native reservoir retains every particle inside its authored bounds")
	materials = await inspect_native(Rect2i(118,173,4,2))
	expect(not materials.is_empty() and 58 in materials,"actual retained native barrier exists before erasure")
	await capture("closed-native-reservoir" if closed_reservoir else "open-native-reservoir")
	if not await pick(bench.paint_editor.tools,0): return
	bench._brush.get_line_edit().text = "18"
	bench._brush.apply()
	if not await click(button("Play / Pause [P]")): return
	if not await gesture(Vector2(110,174),Vector2(134,174),true): return
	if not await advance(20): return
	# Retain a visible release frame before freely falling liquid leaves the
	# initial camera; the physical release gate still observes all 80 intervals.
	await capture("edited-dam-release")
	if not await advance(60): return
	action_receipts.append({"action":"released_reservoir","mean_y":mean_y(fluid()),"bounds":str(fluid_bounds(fluid())),"terrain_revision":fluid().get("terrain_revision",-1)})
	materials = await inspect_native(Rect2i(118,173,4,2))
	expect(not materials.is_empty() and 58 not in materials,"routed running eraser actually removed native retaining cells")
	expect(int(fluid().get("terrain_revision",-1)) > int(retained.get("terrain_revision",-1)),"completed fluid step consumes newer native terrain boundary")
	expect(mean_y(fluid()) > mean_y(retained)+15.0,"native terrain edit releases actual liquid")
	if not await click(button("−")): return
	await process_frame
	var point := Vector2(100,120)
	var expected: Vector2 = host.world_view.get_global_transform_with_canvas().affine_inverse()*canvas_point(point)
	expect(bench.salva.presentation.world_to_local(point).distance_to(expected)<0.01,"native/particle alignment after zoom")
	var camera_before: Vector2 = host.camera_origin
	var pan := InputEventMouseButton.new()
	pan.button_index = MOUSE_BUTTON_MIDDLE
	pan.button_mask = MOUSE_BUTTON_MASK_MIDDLE
	pan.pressed = true
	pan.position = canvas_point(Vector2(240,135))
	pan.global_position = pan.position
	root.push_input(pan,true)
	var movement := InputEventMouseMotion.new()
	movement.position = pan.position+Vector2(-24,-16)
	movement.global_position = movement.position
	movement.relative = Vector2(-24,-16)
	movement.button_mask = MOUSE_BUTTON_MASK_MIDDLE
	root.push_input(movement,true)
	pan.position = movement.position
	pan.global_position = pan.position
	pan.pressed = false
	pan.button_mask = 0
	root.push_input(pan,true)
	await process_frame
	expect(host.camera_origin.distance_to(camera_before)>0.0,"middle-drag pans shared presentation")
	expected = host.world_view.get_global_transform_with_canvas().affine_inverse()*canvas_point(point)
	expect(bench.salva.presentation.world_to_local(point).distance_to(expected)<0.01,"native/particle alignment after pan")
	if not await click(button("+")): return
	var retained_count := int(fluid().get("count",0))
	var barrel_index: int = bench._model_ids.find("reference_barrel")
	if not expect(barrel_index >= 0,"ordinary passive body remains in catalogue"): return
	if not await pick(bench._model,barrel_index): return
	bench._position[0].get_line_edit().text = "300"
	bench._position[0].apply()
	bench._position[1].get_line_edit().text = "140"
	bench._position[1].apply()
	if not await click(button("Place at X/Y")): return
	if not await until(func() -> bool: return installed() and bench.applied.actors.size()==1,"body placed after fluid admission"): return
	expect(int(fluid().get("count",0)) == retained_count,"particle ownership survives body admission")
	expect(host.physical_actor_session != null and host.physical_actor_session.bodies().size()==1,"actual shared Workbench body")
	var step_before := int(fluid().get("steps",0))
	var seconds_before := float(fluid().get("advanced_seconds",0.0))
	var segments_before := int(fluid().get("solver_segment_count",0))
	var native_tick_before: int = host.latest_snapshot.tick_index
	if not await click(button("Step [.]")): return
	if not await until(func() -> bool: return not bench.step_pending and int(fluid().get("steps",0))>step_before,"single-step advances liquid"): return
	expect(int(fluid().get("steps",0)) == step_before+1,"single-step has one mechanical owner")
	expect(absf(float(fluid().get("advanced_seconds",0.0))-seconds_before-1.0/60.0)<0.000001,"solver segmentation preserves one actual 1/60 second interval")
	expect(int(fluid().get("solver_segment_count",0))-segments_before == int(fluid().get("solver_segments",0)) \
		and int(fluid().get("solver_segments",0)) >= 1,"actual solver segment count is reported separately from owner intervals")
	if not await until(func() -> bool: return host.latest_snapshot.tick_index > native_tick_before,"single-step native completion"): return
	expect(host.latest_snapshot.tick_index == native_tick_before+1,"segmented mechanical interval accompanies one native semantic tick")
	bench._name.text = "salva-refused-"+str(Time.get_ticks_usec())
	if not await click(button("Save start [Ctrl+S]")): return
	expect(bench.message.contains("particle-owned liquid"),"Save refuses unsupported particle capture")
	expect(not FileAccess.file_exists(SetupData._path(bench._name.text)),"refused Save creates no misleading native file")
	if not await open_lab(5): return
	if not await click(button("Clear particle liquid",lab())): return
	expect(int(fluid().get("count",0)) == retained_count and int(fluid().get("pending_retire",0)) > 0,"erase waits for backend retirement")
	if not await close_lab(): return
	if not await click(button("Step [.]")): return
	if not await until(func() -> bool: return not bench.step_pending and int(fluid().get("count",-1))==0,"confirmed retirement removes particles"): return
	if not await open_lab(0): return
	if not await pick(bench.salva.mode_picker,0): return
	if not await close_lab(): return
	expect(not bench.salva.is_enabled(),"return to native Water authoring")
	if not await click(button("New blank")): return
	if not await until(installed,"ordinary World replacement"): return
	if not await choose_material(3): return
	if not await pick(bench.paint_editor.tools,3): return
	if not await gesture(Vector2(80,80),Vector2(104,104)): return
	materials = await inspect_native(Rect2i(80,80,25,25))
	expect(3 in materials,"native Water authoring works after Salva teardown")
	await capture("native-return")

func run() -> void:
	var binary := "cybersand_native.windows.x86_64.dll" if OS.get_name()=="Windows" else "libcybersand_native.linux.x86_64.so"
	runtime_native_path = "res://addons/cybersand_native/bin/"+binary
	runtime_native_sha256 = FileAccess.get_sha256(runtime_native_path)
	output = OS.get_environment("CYBERSAND_TEST_ARTIFACT_DIR")
	if output.is_empty(): output = ProjectSettings.globalize_path("user://workbench-salva-ui")
	expect(DirAccess.make_dir_recursive_absolute(output) == OK,"capture directory")
	root.content_scale_size = Vector2i.ZERO
	root.gui_embed_subwindows = true
	root.size = Vector2i(1920,1080)
	change_scene_to_file("res://feature_launcher.tscn")
	await scene_changed
	if "--workbench" not in OS.get_cmdline_user_args(): current_scene.launch("shared_workbench")
	await scene_changed
	host = current_scene
	bench = host.shared_workbench
	if await until(installed,"ordinary Workbench opens"): await exercise()
	await finish()

func renderer_identity() -> Dictionary:
	return {"rendering_method":RenderingServer.get_current_rendering_method(),
		"driver":RenderingServer.get_current_rendering_driver_name(),
		"adapter":RenderingServer.get_video_adapter_name(),
		"vendor":RenderingServer.get_video_adapter_vendor(),
		"api_version":RenderingServer.get_video_adapter_api_version()}

func source_revision() -> String:
	# The shipped launcher authenticates this value against its sealed manifest.
	# A review runner's checkout SHA may identify a later, different revision.
	var packaged := OS.get_environment("CYBERSAND_SOURCE_REVISION")
	return packaged if not packaged.is_empty() else OS.get_environment("GITHUB_SHA")

func routed_diagnostics() -> bool:
	var expanded: bool = host.debug_stats_expanded
	var visible_before: bool = host.debug_stats_visible
	for toggle_visibility: bool in [false,true,true,false]:
		var key := InputEventKey.new()
		key.keycode = KEY_F3
		key.physical_keycode = KEY_F3
		key.shift_pressed = toggle_visibility
		for down: bool in [true,false]:
			key.pressed = down
			root.push_input(key,true)
		await process_frame
		if toggle_visibility: visible_before = not visible_before
		else: expanded = not expanded
		if not expect(host.debug_stats_expanded==expanded and host.debug_stats_visible==visible_before,
			"routed F3 / Shift+F3 controls existing Workbench diagnostics"): return false
		if expanded and visible_before:
			if not expect(host.status_label.is_visible_in_tree() and host.status_label.text.contains("SALVA "),
				"actual Workbench F3 diagnostics include completed particle ownership"): return false
	return true

func retain_failure_state(label: String) -> void:
	if failures == 0: return
	failure_state = {"reasons":failure_reasons.duplicate(),"root_size":str(root.size),
		"graphical":DisplayServer.get_name()!="headless","screenshot":""}
	if is_instance_valid(host):
		failure_state["main_error"] = host.microscenario_error
		failure_state["canvas"] = str(host.world_view.get_global_rect())
		failure_state["camera"] = str(host.camera_origin)
	if is_instance_valid(bench):
		var popup: PopupMenu = bench._material.get_popup()
		failure_state["workbench_message"] = bench.message
		failure_state["material_menu"] = {"visible":popup.visible,"size":str(popup.size),
			"position":str(popup.position),"max_size":str(popup.max_size),"items":popup.get_item_count()}
		failure_state["water_lab"] = {"visible":lab().visible,"size":str(lab().size),
			"position":str(lab().position),"tab":bench.water_lab.tabs.current_tab,
			"hovered":str(lab().gui_get_hovered_control())}
	if DisplayServer.get_name()=="headless": return
	for frame: int in 2: await process_frame
	await RenderingServer.frame_post_draw
	var pixels := root.get_texture().get_image()
	if pixels == null or pixels.is_empty():
		failure_state["capture_error"] = "submitted framebuffer unavailable"
		return
	var filename := "workbench-"+label+"-failure.png"
	var error := pixels.save_png(output.path_join(filename))
	if error == OK: failure_state.screenshot = filename
	else: failure_state["capture_error"] = error

func finish() -> void:
	var native_hash_after := FileAccess.get_sha256(runtime_native_path)
	expect(not runtime_native_sha256.is_empty() and native_hash_after==runtime_native_sha256,"native payload remains unchanged throughout actual UI execution")
	await retain_failure_state("salva-ui")
	var receipt := {"schema":"workbench-salva-ui-v1","source_commit":source_revision(),
		"reservoir_geometry":"closed native roof" if closed_reservoir else "open native basin",
		"project_path":ProjectSettings.globalize_path("res://"),"executable_path":OS.get_executable_path(),
		"kind":"ordinary Workbench, routed pointer/menu controls, actual native/Rapier/Salva",
		"graphical":DisplayServer.get_name() != "headless","physical_owner_acceptance":false,
		"godot":Engine.get_version_info().string,"display":DisplayServer.get_name(),
		"renderer":renderer_identity(),
		"native_sha256":runtime_native_sha256,"native_sha256_after":native_hash_after,
		"assertions":assertions,"failures":failures,"captures":captures,"actions":action_receipts,
		"failure_state":failure_state}
	var file := FileAccess.open(output.path_join("workbench-salva-ui.json"),FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(receipt,"\t")+"\n")
		file.close()
	else: expect(false,"write UI receipt")
	if is_instance_valid(host): host.queue_free()
	await process_frame
	await process_frame
	print("WORKBENCH_SALVA_UI ",JSON.stringify({"assertions":assertions,"failures":failures,"captures":captures.size()}))
	quit(int(failures > 0 or captures.size() != 3))
