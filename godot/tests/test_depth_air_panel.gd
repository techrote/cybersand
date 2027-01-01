extends "res://tests/test_depth_field.gd"
# The panel's own controls, and what a saved start brings back: -- --map=night-garden --desk --pilot-by-instance --lighting
# With --panel-picture=FILE the open panel is photographed.
const ExemplarMaps := preload("res://scripts/workbench_exemplar_maps.gd")


func surfaces(panel: PopupPanel) -> void:
	var tuner: VBoxContainer = panel.tuner
	var relief: CyberMaterialRelief = host.material_relief
	var was: Image = CyberMaterialSurface.create_image()
	check(tuner.pick(Vector2i(480,441)) and tuner.stock == 62 and tuner.look == 44 and tuner.scope == "look","the floor is picked with its finish: %d %d" % [tuner.stock,tuner.look])
	tuner.tune(-0.3,"rough")
	for i: int in 2: await process_frame
	var now: Image = relief.material.get_shader_parameter("surfaces").get_image()
	check(now.get_pixel(44,2).r < was.get_pixel(44,2).r-0.05 and now.get_pixel(62,0) == was.get_pixel(62,0),"tuning a finish changes that finish and not its stock")
	tuner.scope = "family"
	tuner.refresh()
	tuner.tune(0.0,"shine")
	for i: int in 2: await process_frame
	now = relief.material.get_shader_parameter("surfaces").get_image()
	check(now.get_pixel(62,0).g == 0.0 and now.get_pixel(44,2).g == 0.0 and now.get_pixel(57,0) == was.get_pixel(57,0),"tuning a family changes its stocks and finishes and no others")
	check(tuner.keep_with_map() and panel.values.surfaces.is_empty() and wb.strata.surfaces().size() == 2,"the tuning goes to the map")
	for i: int in 2: await process_frame
	check(relief.material.get_shader_parameter("surfaces").get_image().get_pixel(62,0).g == 0.0,"and looks the same from there")
	var label := "surface-check-%d" % OS.get_process_id()
	var problem: String = Document.write_named(label,wb.authored_start(),{},wb._material_baseline,wb.strata.document(),false)
	if check(problem.is_empty(),"saved: "+problem):
		var back: Dictionary = Document.read_named(label)
		check(not back.has("error") and back.document.presentation.surfaces == wb.strata.surfaces(),"and reopened as it was")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(wb.Setup._path(label)))
	check(not wb.strata.set_scenery({"surfaces":{"stock:9999":{"rough":0.1}}}) and not wb.strata.set_scenery({"surfaces":{"family:steel":{"rough":7.0}}}),"what is not a surface or not in reach is refused")
	check(wb.strata.set_scenery({"surfaces":{}}) and wb.strata.surfaces().is_empty(),"and none leaves no trace")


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
	check(CyberAirPresets.LIGHT.size()+CyberAirPresets.SURFACE.size()+CyberAirPresets.ATMOSPHERE.size() == CyberAirPresets.RANGES.size(),"every value is light, surface or atmosphere")
	# One name, one value. Two controls that shared a key would overwrite each other without a word.
	var names := {}
	for some: Array in [panel.NIGHT.keys(),panel.MACHINES.keys(),panel.DEPTH.keys(),CyberAirPresets.RANGES.keys(),panel._torch().keys(),["quality","follow","atmosphere","surfaces","look"]]:
		for name_: String in some: names[name_] = names.get(name_,0)+1
	check(names.values().all(func(n: int) -> bool: return n == 1),"no two controls share a name: %s" % str(names.keys().filter(func(k: String) -> bool: return names[k] > 1)))
	# The map's own look after another choice: the sliders say what the picture has, and looking takes nothing over.
	var garden := CyberAirPresets.at(wb.strata.air(),Vector2(512,256),0.5)
	panel._pick_preset(ids.find("steam"))
	check(is_equal_approx(panel._air_rows.air[0].value,snappedf(CyberAirPresets.values("steam").air,0.05)),"a mood shows its own values")
	panel._pick_preset(ids.size()+1)
	check(panel.values.follow and is_equal_approx(panel.values.air,CyberAirPresets.values("steam").air),"the map is followed and the player's own choice is kept aside")
	if is_instance_valid(host.material_relief):
		for key: String in ["air","bounce","living","motes"]: check(absf(panel._air_rows[key][0].value-float(garden[key])) < 0.026,"%s reads %.2f, the map has %.2f" % [key,panel._air_rows[key][0].value,garden[key]])
		check(panel._air_rows.living[1].text == "%.2f" % garden.living and absf(panel._sliders.ambient[0].value-float(garden.ambient)) < 0.026,"figures and daylight too")
		# Across a zone, with nobody touching anything.
		var kept_air: Dictionary = wb.strata.air().duplicate(true)
		var zoned := kept_air.duplicate(true)
		zoned.zones = [{"box":[0,0,300,512],"edge":10.0,"preset":"clear","values":{"air":0.3}}]
		check(wb.strata.set_scenery({"air":zoned}),"a zone in the west")
		wb.set_camera(0)
		for place: Array in [[10,0.3],[700,garden.air]]:
			wb._set_view(Vector2(place[0],200),Vector2i(160,90))
			for i: int in 5: await process_frame
			panel._show_air()
			check(absf(panel._air_rows.air[0].value-float(place[1])) < 0.026 and panel.values.follow,"at %d the slider reads %.2f" % [place[0],panel._air_rows.air[0].value])
		# A hand on a slider takes over from where the picture stands, not from the old choice.
		panel._own()
		check(not panel.values.follow and absf(float(panel.values.living)-float(garden.living)) < 0.002 and absf(float(panel.values.air)-float(garden.air)) < 0.002,"taken over as shown")
		check(wb.strata.set_scenery({"air":kept_air}),"the zone is gone")
		panel.change("atmosphere",false)
		for i: int in 3: await process_frame
		check(host.material_relief.settings.area > 0.0 and panel.values.air > 0.0,"without atmosphere the light stays and the choice is remembered")
		# The older screen mist and beams hang in the air as well. The one switch holds them off and loses neither.
		panel.values.merge({"haze":0.7,"shafts":0.9,"bloom":0.0},true)
		panel.apply(false)
		for i: int in 3: await process_frame
		var finish_: ShaderMaterial = host.material_relief._post.material_
		check(float(finish_.get_shader_parameter("haze")) == 0.0 and float(finish_.get_shader_parameter("shafts")) == 0.0,"no mist or beams are drawn without atmosphere")
		check(panel.values.haze == 0.7 and panel.values.shafts == 0.9 and panel._sliders.haze[1].text == "off" and not panel._sliders.haze[0].editable,"their values are kept and the rows say they are held off")
		panel.change("atmosphere",true)
		for i: int in 3: await process_frame
		check(is_equal_approx(float(finish_.get_shader_parameter("haze")),0.7) and panel._sliders.haze[1].text == "0.70","and both return")
		await surfaces(panel)
	panel.values.ambient = 0.5
	panel._before.clear()
	panel.values.follow = true
	panel.apply(false)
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
	# The torch is a thing in the hand and not a setting. No file keeps it lit, and the next map starts as that map says.
	panel.change("flash",true)
	panel.change("flash_power",2.0)
	var written: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(panel.FILE))
	check(not written.has("flash") and written.flash_power == 2.0,"how strong the torch is goes to the file, that it is lit does not")
	var serial: int = host._microscenario_request_serial
	if check(serial > 0 and wb._pending_request_serial != serial,"nothing is on its way in"):
		var next := {"id":"night-garden","title":"Next","about":"","view":[0,0,512,288]}
		await ExemplarMaps._present(wb,next,serial)
		check(not panel.values.flash and (not is_instance_valid(host.material_relief) or not host.material_relief.pilot_light.lit),"the next map starts without it")
		await ExemplarMaps._present(wb,next.merged({"lighting":{"flash":true}}),serial)
		check(panel.values.flash,"unless it starts with it lit")
	panel.change("flash",false)
	for argument: String in OS.get_cmdline_user_args():
		if not argument.begins_with("--panel-picture="): continue
		panel.open()
		for i: int in 30: await process_frame
		await RenderingServer.frame_post_draw
		check(root.get_visible_rect().encloses(Rect2(panel.position,panel.size)),"the panel fits the window: %s %s" % [panel.position,panel.size])
		root.get_texture().get_image().save_png(argument.trim_prefix("--panel-picture="))
	finish()
