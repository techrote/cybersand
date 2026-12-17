extends "res://tests/observe_owner_playthrough_boats_graphical.gd"

func run() -> void:
	root.size = Vector2i(1920,1080)
	set_meta("cybersand_feature","shared_workbench")
	set_meta("cybersand_pixelboats_start","mechanical_basin")
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	if not await until(func() -> bool: return host.shared_workbench != null,"ordinary Workbench opens"):
		await finish()
		return
	ui = host.shared_workbench
	if not await until(installed,"authored neutral Basin installed"):
		await finish()
		return
	ui.pixelboats.open()
	for index: int in Config.SCENES.size():
		if str(Config.SCENES[index].id)=="neutral_flotation":
			ui.pixelboats.scenario.select(index)
			ui.pixelboats.scenario.item_selected.emit(index)
	check(str(Config.SOLVERS[ui.pixelboats.solver.selected].id)=="current", "ordinary neutral scene selection stages original Water visibly")
	check(ui.pixelboats.Canvas.PRESETS[ui.pixelboats.canvas.selected].extent==Vector2i(512,512),"neutral comparison selects the compact authored basin")
	for button: Button in ui.pixelboats.window.find_children("*","Button",true,false):
		if button.text=="Create selected world":
			button.pressed.emit()
			break
	if not await until(installed,"ordinary Create selected world commits the neutral control"):
		await finish()
		return
	check(str(ui.applied.pixelboats.scene)=="neutral_flotation" and not bool(host.tower_context.get("wave_flow",{}).get("enabled",true)) \
		and not bool(host.tower_context.get("water_spray",{}).get("settings",{}).get("enabled",true)),"ordinary created control acknowledges original Water and inactive spray")
	ui.pixelboats.close()
	ui.pixelboats.pilot_boat()
	ui._zoom = 3
	ui._camera.select(1)
	ui.set_camera(1)
	_sampling = true
	if not check(ui.toggle_pause(),"play actual unassisted vessel") or not await phase("neutral-readback",180):
		await finish()
		return
	check(ui.toggle_pause(),"pause to inspect current physical samples")
	ui.pixelboats.open_lab()
	var lab: Variant = ui.pixelboats.laboratory
	if not await until(func() -> bool: return lab.window != null and lab.window.visible,"ordinary Physics Lab opens"):
		await finish()
		return
	for index: int in lab.Laboratory.PRESETS.size():
		if str(lab.Laboratory.PRESETS[index].id)=="neutral_flotation": lab.preset.select(index)
	lab.start_experiment()
	check(lab.experiment_active,"ordinary Neutral Flotation preset starts")
	if not await phase("neutral-preset",120):
		await finish()
		return
	lab.stop_experiment()
	if not host.paused: check(ui.toggle_pause(),"pause recorded neutral comparison")
	var recorded: Dictionary = lab.laboratory.snapshot()
	check(not recorded.history.is_empty() and recorded.history.back().has("full_displacement_mass"),"completed physical intervals retain whole-assembly history")
	var tabs: TabContainer = lab.window.find_children("*","TabContainer",true,false)[0]
	tabs.current_tab = 5
	lab.refresh(host.tower_context)
	check(lab.measurements.selection_enabled,"flotation readback is selectable")
	check(lab.measurements.text.contains("Full displacement capacity / Water mass: 11.100") \
		and lab.measurements.text.contains("Actual coupled interval / seconds: 0.016667"),"ordinary Measurements shows assembly capacity and real physical interval")
	var scroll: ScrollContainer = lab.measurements.get_parent().get_parent()
	await process_frame
	scroll.scroll_vertical = 760
	await capture("flotation-measurements",lab.window)
	lab.close()
	await check_harbour_controls()
	await finish()

func check_harbour_controls() -> void:
	var boats = ui.pixelboats
	var water = ui.water_spray
	if not check(boats.load_scene("flotation",{},Vector2i(768,512),Boat.ID),"create Still-water harbour"): return
	if not await until(installed,"harbour ready"): return
	boats.open()
	check(boats.heave_calm.value == 0.0 and boats.pitch_calm.value == 0.0 and boats.bow_rise.value == 1.0,"original hull control defaults")
	boats.heave_calm.value = 0.8
	boats.pitch_calm.value = 0.2
	boats.bow_rise.value = 1.5
	var options: Dictionary = ui.actor(ui.applied,boats._first_boat()).options
	check(not options.has("flotation_damping") and not options.has("flotation_pitch_damping"),"hull controls stage edits")
	if not check(boats.apply_hull_fields(),"apply hull controls"): return
	if not await until(installed,"hull controls acknowledged"): return
	boats.close()
	boats.open()
	check(is_equal_approx(boats.heave_calm.value,0.8) and is_equal_approx(boats.pitch_calm.value,0.2) and boats.bow_rise.value == 1.5,"reopened controls reflect applied hull")
	var box: ScrollContainer = boats.window.find_children("*","ScrollContainer",true,false)[0]
	await process_frame
	box.ensure_control_visible(boats.response)
	await capture("harbour-controls",boats.window)
	boats.close()
	if not check(boats.change_feel("loaded"),"switch to Loaded / deliberate"): return
	if not await until(installed,"loaded hull acknowledged"): return
	options = ui.actor(ui.applied,boats._first_boat()).options
	check(is_equal_approx(options.mass_multiplier,1.6) and is_equal_approx(options.get("flotation_damping",0.0),0.8) and is_equal_approx(options.get("flotation_pitch_damping",0.0),0.2) and options.boat.get("thrust_pitch",1.0) == 1.5,"loaded profile preserves optional response")
	var preset := -1
	for index: int in water._wave_preset.item_count:
		if water._wave_preset.get_item_text(index) == "Harbour calm · whole World": preset = index
	if not check(preset >= 0,"Harbour calm available in Wave tuning"): return
	var before: Dictionary = host.tower_context.wave_flow.parameters.duplicate()
	water._wave_preset.select(preset)
	water._wave_preset.item_selected.emit(preset)
	check(host.tower_context.wave_flow.parameters == before and water._wave_fields["workbench_wave_body_push_by_mass"].value == 0,"harbour settings staged only")
	if not check(water._apply_wave(),"apply harbour settings"): return
	if not await until(installed,"harbour settings acknowledged"): return
	var applied: Dictionary = host.tower_context.wave_flow.parameters
	check(applied.body_push_by_mass == 0 and applied.calm == 512 and applied.stick == 512 and applied.sleep_after == 30 and applied.coast == 16 and applied.damp_shift == 7 and applied.deep_gain == 0 and applied.floor_gain == 0 and applied.flux_smoothing == 0 and applied.calm_damp_shift == 3,"native harbour settings")
	boats.open()
	boats.heave_calm.value = 0.0
	boats.pitch_calm.value = 0.0
	boats.bow_rise.value = 1.0
	if not check(boats.apply_hull_fields(),"restore hull defaults"): return
	if not await until(installed,"original hull response acknowledged"): return
	options = ui.actor(ui.applied,boats._first_boat()).options
	check(not options.has("flotation_damping") and not options.has("flotation_pitch_damping") and not options.boat.has("thrust_pitch"),"default fields absent again")
	boats.close()
