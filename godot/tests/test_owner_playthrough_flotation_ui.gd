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
	await finish()
