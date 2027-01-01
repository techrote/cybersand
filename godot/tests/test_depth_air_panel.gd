extends "res://tests/test_depth_field.gd"
# The panel's own controls, and what a saved start brings back: -- --map=night-garden --desk --pilot-by-instance --lighting
# With --panel-picture=FILE the open panel is photographed.
func run() -> void:
	set_meta("cybersand_feature","shared_workbench")
	root.size = Vector2i(1600,900)
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	current_scene = host
	if not check(await until(func() -> bool:
		wb = host.shared_workbench
		return wb != null and not wb.applied.is_empty() and not wb.busy(true) and not wb.presenting),"the garden opens"): finish(); return
	var panel: PopupPanel = wb.lighting
	var ids: Array = CyberAirPresets.NAMES.keys()
	panel.take(JSON.parse_string('{"relief":1.0,"air":0.9,"bounce":9.0,"mode":77.0,"gravity":1.0,"follow":false}'))
	check(panel.values.air == 0.9 and panel.values.bounce == 1.6 and panel.values.mode == 4.0 and not panel.values.has("gravity"),"a file from elsewhere is held to what the panel allows")
	panel.take({"mode":0.0,"follow":true})
	panel.apply(false)
	check(panel._preset.selected == ids.size()+1,"the map's own air is followed")
	# A mood brings its daylight and gives the former back.
	var daylight: float = panel.values.ambient
	panel._pick_preset(ids.find("night"))
	check(is_equal_approx(panel.values.ambient,0.06) and not panel.values.follow,"oppressive dark sets daylight")
	panel._pick_preset(ids.find("industrial"))
	check(is_equal_approx(panel.values.ambient,daylight),"and gives it back")
	# Off, and back to where it was.
	panel.change("rim",0.85)
	panel._switch(false,"rim")
	check(panel.values.rim == 0.0,"a row can be switched off")
	panel._switch(true,"rim")
	check(is_equal_approx(panel.values.rim,0.85),"and comes back as it was")
	# Kept with the map, written, read, and the same.
	panel.change("air",0.95)
	check(panel.keep_with_map() and panel.values.follow,"kept with the map")
	var kept: Dictionary = wb.strata.air()
	check(is_equal_approx(kept.values.air,0.95) and kept.values.has("day"),"with its daylight: %s" % kept)
	for i: int in 5: await process_frame
	check(is_equal_approx(host.material_relief._goal.get("air",0.0),0.95) if is_instance_valid(host.material_relief) else true,"and the picture goes on from it")
	var label := "air-check-%d" % OS.get_process_id()
	var problem: String = Document.write_named(label,wb.authored_start(),{},wb._material_baseline,wb.strata.document(),false)
	if check(problem.is_empty(),"saved: "+problem):
		var back: Dictionary = Document.read_named(label)
		check(not back.has("error") and back.document.presentation.air == kept,"and reopened as it was: %s %s" % [var_to_str(kept).replace("\n"," "),str(back.get("error",back.get("document",{}).get("presentation",{}).get("air",back.keys())))])
		DirAccess.remove_absolute(ProjectSettings.globalize_path(wb.Setup._path(label)))
	for argument: String in OS.get_cmdline_user_args():
		if not argument.begins_with("--panel-picture="): continue
		panel.open()
		for i: int in 30: await process_frame
		await RenderingServer.frame_post_draw
		check(root.get_visible_rect().encloses(Rect2(panel.position,panel.size)),"the panel fits the window: %s %s" % [panel.position,panel.size])
		root.get_texture().get_image().save_png(argument.trim_prefix("--panel-picture="))
	finish()
