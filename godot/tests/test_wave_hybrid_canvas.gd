extends "res://tests/test_water_dynamics_profiles.gd"

# #1015 owner route check: run with `-- --workbench --wave-hybrid`. Loads each
# showcase through the ordinary Water Lab gallery (other labels use named Load), proves the applied native law
# is Wave with the hybrid on and no parcel release, runs it and captures frames.
# WAVE_HYBRID_CANVASES=label1,label2  WAVE_HYBRID_OUTPUT=dir  WAVE_HYBRID_TICKS=n

func _run() -> void:
	var labels := OS.get_environment("WAVE_HYBRID_CANVASES").split(",",false)
	var output := OS.get_environment("WAVE_HYBRID_OUTPUT")
	var ticks := maxi(60,int(OS.get_environment("WAVE_HYBRID_TICKS"))) if not OS.get_environment("WAVE_HYBRID_TICKS").is_empty() else 300
	if not require(not labels.is_empty() and not output.is_empty() and DirAccess.make_dir_recursive_absolute(output) == OK,"labels / output"):
		quit(1)
		return
	if not require(DisplayServer.get_name() != "headless","graphical display required"):
		quit(1)
		return
	root.size = Vector2i(1280,720)
	change_scene_to_file("res://feature_launcher.tscn")
	await scene_changed
	current_scene.launch("shared_workbench")
	await scene_changed
	main = current_scene
	panel = main.shared_workbench
	if not await until(installed,"initial Workbench"):
		quit(1)
		return
	var w0: Dictionary = main.tower_context.get("wave_flow",{})
	require(int(w0.get("hybrid",{}).get("enabled",0)) == 1,"launch did not open on the hybrid: "+JSON.stringify(w0.get("hybrid",{})))
	for label: String in labels:
		main.paused = true
		var before := generation()
		var loaded: bool
		if label == "wave-hybrid-eval":
			loaded = panel.load_water_comparison(label)
		else:
			panel._name.text = label
			loaded = panel.load_setup()
		if not require(loaded,"load "+label+" / "+str(panel.message)): continue
		if not await until(func() -> bool: return installed() and generation() != before,"installed "+label): continue
		if label == "wave-hybrid-eval":
			var original: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://fixtures/water_fidelity/setup-wave-hybrid-eval.json"))
			var expected: Array = []
			for stamp: Array in original.edits: expected.append(Array(PackedInt32Array(stamp)))
			require(panel.applied.extent == [1024,1024] and panel.applied.edits == expected,label+" exact authored geometry")
		var w: Dictionary = main.tower_context.get("wave_flow",{}).duplicate(true)
		var spill: Dictionary = w.get("spill",{})
		var ok := bool(w.get("enabled",false)) and int(w.get("hybrid",{}).get("enabled",0)) == 1 \
			and bool(spill.get("enabled",false)) and int(spill.get("launch_budget",-1)) == 0
		require(ok,label+" applied law: wave=%s hybrid=%s spill=%s budget=%s" % [w.get("enabled"),w.get("hybrid",{}).get("enabled"),spill.get("enabled"),spill.get("launch_budget")])
		var first := int(main.latest_snapshot.tick_index)
		main.paused = false
		for step: int in [ticks/3, 2*ticks/3, ticks]:
			if not await until(func() -> bool: return int(main.latest_snapshot.tick_index) >= first+step,"%d ticks %s" % [step,label]): break
			main.paused = true
			await process_frame
			await RenderingServer.frame_post_draw
			require(root.get_texture().get_image().save_png(output.path_join("%s-t%04d.png" % [label,step])) == OK,label+" screenshot")
			main.paused = false
		main.paused = true
		var final: Dictionary = main.tower_context.get("wave_flow",{})
		require(bool(final.get("healthy",false)) and str(main.microscenario_error).is_empty(),label+" native health")
		require(w.has("water_quantity") and final.has("water_quantity") and str(w.get("water_quantity")) == str(final.get("water_quantity")),label+" conserved native water")
		print("WAVE_HYBRID_CANVAS ",JSON.stringify({"label":label,"ticks":int(main.latest_snapshot.tick_index)-first,"initial_water_quantity":w.get("water_quantity"),"display":DisplayServer.get_name(),"adapter":RenderingServer.get_video_adapter_name(),
			"native_tick_ms":final.get("native_tick_ms"),"water_quantity":final.get("water_quantity"),"hybrid":final.get("hybrid",{}).get("enabled")}))
	print("WAVE_HYBRID_CANVAS_RESULT ",JSON.stringify({"failures":failures}))
	quit(0 if failures.is_empty() else 1)
