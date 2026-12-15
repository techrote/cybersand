extends "res://tests/test_water_dynamics_profiles.gd"

# Real ordinary Workbench; one scene per process, every original profile.
# CI software graphics is NOT a physical owner-machine acceptance.
const Starts = preload("res://scripts/workbench_water_renaissance_scenes.gd")

func _run() -> void:
	var scene_id := OS.get_environment("WATER_DYNAMICS_SCENE")
	var output := OS.get_environment("WATER_DYNAMICS_OUTPUT")
	if not require(Starts.STARTS.has(scene_id) and not output.is_empty() and DisplayServer.get_name() != "headless","graphical scene / output / display"):
		quit(1)
		return
	if not require(DirAccess.make_dir_recursive_absolute(output) == OK,"create output"):
		quit(1)
		return
	root.size = Vector2i(1280,720)
	change_scene_to_file("res://feature_launcher.tscn")
	await scene_changed
	current_scene.launch("shared_workbench")
	await scene_changed
	main = current_scene
	panel = main.shared_workbench
	if not await until(installed,"initial ordinary Workbench"):
		quit(1)
		return
	var results: Array = []
	# Optional longer capture (default 60 ticks); e.g. 240 shows a developed waterfall.
	var capture_ticks := maxi(60,int(OS.get_environment("WATER_DYNAMICS_TICKS"))) if not OS.get_environment("WATER_DYNAMICS_TICKS").is_empty() else 60
	for index: int in range(ProfilePanel.WATER_PROFILES.size()):
		main.paused = true
		var before := generation()
		var started := Time.get_ticks_msec()
		if not require(panel.water_spray.stage_water_profile(index),"stage "+str(index)): break
		if not require(generation() == before,"staging changed World"): break
		if index != 0 and not bool(ProfilePanel.WATER_PROFILES[index][1]):
			panel.water_spray._set_pressure_gas(false)
		if not require(panel.load_water_comparison(scene_id),"load "+scene_id+" / "+str(panel.message)): break
		if not await until(func() -> bool: return matches_profile(index,before),"native readback "+str(index)): break
		var accepted: Dictionary = main.tower_context.get("wave_flow",{}).duplicate(true)
		var elapsed := Time.get_ticks_msec()-started
		if not require(bool(accepted.get("healthy",false)),"initial native health"): break
		var first := int(main.latest_snapshot.tick_index)
		var began := Time.get_ticks_msec()
		main.paused = false
		if not await until(func() -> bool: return main.latest_snapshot != null and int(main.latest_snapshot.tick_index) >= first+capture_ticks,str(capture_ticks)+" ticks "+str(index)): break
		main.paused = true
		await process_frame
		var final: Dictionary = main.tower_context.get("wave_flow",{}).duplicate(true)
		if not require(bool(final.get("healthy",false)) and str(main.microscenario_error).is_empty(),"native health "+str(index)): break
		if not require(final.has("water_quantity") and accepted.has("water_quantity"),"quantity readback"): break
		if scene_id in ["lip-006","gorge-006","reservoir-006","spillway-006","coast-006","cavern-006","mountain-006","canal-006"]:
			if not require(str(final.water_quantity) == str(accepted.water_quantity),"inert quantity "+str(index)): break
		panel.water_lab.window.hide()
		await process_frame
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		if not require(frame != null and not frame.is_empty() and frame.get_width() > 0,"rendered frame "+str(index)): break
		var name := "%02d.png" % index
		if not require(frame.save_png(output.path_join(name)) == OK,"capture "+name): break
		var result := {"scene":scene_id,"profile":index,"label":str(ProfilePanel.WATER_PROFILES[index][0]),
			"native_ticks":int(main.latest_snapshot.tick_index)-first,"load_ms":elapsed,"elapsed_ms":Time.get_ticks_msec()-began,
			"generation":generation(),"display":DisplayServer.get_name(),"adapter":RenderingServer.get_video_adapter_name(),
			"initial":accepted,"final":final,"frame":name}
		results.append(result)
		print("WATER_DYNAMICS_GRAPHICAL_ROW ",JSON.stringify(result))
	main.queue_free()
	await process_frame
	await process_frame
	print("WATER_DYNAMICS_GRAPHICAL_RESULT ",JSON.stringify({"scene":scene_id,"completed":results.size(),"required":ProfilePanel.WATER_PROFILES.size(),"failures":failures}))
	quit(0 if failures.is_empty() and results.size() == ProfilePanel.WATER_PROFILES.size() else 1)
