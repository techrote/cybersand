extends "res://tests/test_workbench_test_play.gd"
## The tall map as an ordinary editable start: paint both planes, undo, redo,
## save, change it, reopen it, and lend a copy to Test play.
const Kettle = preload("res://scripts/workbench_kettle.gd")
const LABEL := "kettle-author-test"
const SPOT := Vector2i(300,520)


func paused_publication() -> bool:
	var snap: CyberSimulationSnapshot = host.latest_snapshot
	return installed() and host.paused and snap != null and snap.paused and not ui.step_pending \
		and int(host.simulation_worker.paint_state().get("tick",-1)) == int(snap.tick_index)


func _quiet() -> bool:
	return paused_publication() and not ui.paint_editor.busy() and ui._save_block_reason().is_empty()


func studio_case() -> void:
	# A session may have begun with another water. The map still opens on the one it was built on.
	ui.water_spray._set_wave(false)
	var begun: int = host.last_uploaded_world_generation
	var policy: PackedInt32Array = ui._liquids.bridge.default_liquid_policy()
	for choice: Dictionary in ui._liquids.bridge.liquid_policy_assignment_choices(policy,Setup.WATER):
		if choice.family == "pressure_flow_v1" and choice.variant == "cached_dormant" and choice.accepted:
			policy = choice.request
			break
	if not check(ui.apply(preload("res://scripts/workbench_lift_dock.gd").build(policy)),"put the session on another water / "+str(ui.message)): return
	if not await until(func() -> bool: return paused_publication() and host.last_uploaded_world_generation!=begun,"other water installed") or not check(_wave(false),"not on Wave Flow"): return
	check(ui.applied_water_label()=="PressureFlow","started on PressureFlow")
	var session := _water()
	var law: Array = ui.applied.liquid_policy.duplicate()
	var staged: Dictionary = host.workbench_water_options.duplicate(true)
	staged.workbench_worker_threads = 2
	host.workbench_water_options = staged.duplicate(true)
	if not check(ui.districts.create(),"open / "+str(ui.message)): return
	if not await until(func() -> bool: return Setup.extent_of(ui.applied)==Kettle.EXTENT and paused_publication(),"installed"): return
	check(host.microscenario_liquid_setup.get("workbench_wave_flow",false) and "Wave Flow" in ui._water_identity(host.tower_context),"opens on Wave Flow")
	var layers: Node = ui.strata
	if not check(ui.districts.visit(0),"frame Tin Row"): return
	await settle()
	var original: Array = ui.applied.edits.duplicate(true)
	var art: Dictionary = layers.document().duplicate(true)
	var edit: Control = ui.paint_editor
	if not check(layers.select_layer("play"),"Play target"): return
	edit.select_material(Setup.WALL)
	edit.select_tool("Brush")
	if not await _click_canvas(SPOT): return
	if not await until(func() -> bool: return ui.applied.edits!=original and edit.history_available("undo"),"paint Play"): return
	var painted: Array = ui.applied.edits.duplicate(true)
	check(painted.size() < original.size()+32 and painted.slice(0,original.size()) == original,"Small stroke preserves the ordered city recipe")
	if not check(edit.undo(),"undo Play") or not await until(func() -> bool: return edit.history_available("redo") and not edit.busy(),"undone"): return
	check(ui.applied.edits==original,"Undo keeps every authored row")
	if not check(edit.redo(),"redo Play") or not await until(func() -> bool: return edit.history_available("undo") and not edit.busy(),"redone"): return
	var low := Vector2i(7800,1000)
	var was: int = layers.layer_owner.material_at("scripted",low)
	if not check(layers.select_layer("scripted"),"rear target"): return
	if not check(layers.edit_cells("scripted",PackedInt32Array([low.x,low.y,Setup.BASALT])),"paint a rear plane at the far corner"): return
	if not await until(_quiet,"rear plane painted"): return
	check(layers.document()!=art and layers.undo_layer(),"undo rear plane / "+str(ui.message))
	if not await until(_quiet,"rear plane undone"): return
	check(layers.layer_owner.material_at("scripted",low)==was,"Undo restores the rear cell")
	check(layers.redo_layer(),"redo rear plane / "+str(ui.message))
	if not await until(_quiet,"rear plane redone"): return
	if not check(layers.select_layer("play"),"back to Play"): return
	ui._name.text = LABEL
	var saved: Array = ui.applied.edits.duplicate(true)
	var saved_art: Dictionary = layers.document().duplicate(true)
	if not check(ui.save_setup(),"save / "+str(ui.message)): return
	var file := Setup._path(LABEL)
	var digest := FileAccess.get_sha256(file)
	print("WW22 saved ",FileAccess.get_size(file)/1024," KiB")
	var trial: Node = ui.test_play
	var before := _editor()
	if not check(ui.actions.invoke("play.test"),"Test play / "+str(ui.message)): return
	var scratch: String = trial._root
	if not await until(func() -> bool: return not trial.running(),"Test play returns"): return
	await settle()
	var result: Dictionary = trial.last_result
	print("WW22 test play ",JSON.stringify(result).left(600))
	check(result.get("ok",false) and result.get("isolated",false) and result.get("tick",0)>=3
		and result.get("actors",0)==ui.applied.actors.size() and result.get("layered",false),"Tall copy ran in its own profile")
	check(_editor()==before and not DirAccess.dir_exists_absolute(scratch),"Editor untouched, scratch gone")
	if not await _click_canvas(SPOT+Vector2i(40,0)): return
	if not await until(func() -> bool: return ui.applied.edits!=saved and paused_publication(),"change after saving"): return
	var generation: int = host.last_uploaded_world_generation
	if not check(ui.load_setup(),"reopen / "+str(ui.message)): return
	if not await until(func() -> bool: return paused_publication() and host.last_uploaded_world_generation!=generation,"reopened"): return
	await settle()
	check(ui.applied.edits==saved and ui.strata.document()==saved_art and native_tick()==0,"Same ground and planes at tick zero")
	check(ui.route._rows.size()==14 and ui.fieldwork.rows.size()==4 and ui.applied.actors.size()>=4,"Jobs, surveys and crew return")
	check(FileAccess.get_sha256(file)==digest and saved==painted,"File unchanged by opening it")
	check(_wave(true),"a saved copy keeps its water")
	# The loan ends with the map: what follows gets the session's own water, setting for setting.
	if not check(ui.wideworld.create(true,true,true),"open Meridian"): return
	if not await until(func() -> bool: return Setup.extent_of(ui.applied)==Vector2i(8192,512) and paused_publication(),"Meridian installed"): return
	check(ui.applied.liquid_policy == law and host.workbench_water_options == staged,"Meridian restores applied law and separate staged controls")
	check(_wave(false) and _water()==session,"the next map runs on what the session had")
	if not await _open_copy(): return
	check(_wave(true),"the copy borrows it again")
	# A choice made here goes along, once off and once kept on by picking a profile.
	ui.water_spray._wave.button_pressed = false
	if not await _other("atlas"): return
	check(_wave(false),"switched off by hand stays off")
	if not await _open_copy(): return
	check(ui.water_spray.stage_water_profile(5),"pick a Wave profile")
	if not await _other("atlas"): return
	check(_wave(true),"a Wave profile picked by hand goes along")
	completed = true


func _wave(on: bool) -> bool:
	return bool(host.microscenario_liquid_setup.get("workbench_wave_flow",false))==on and bool(host.workbench_water_options.get("workbench_wave_flow",false))==on \
		and ("Wave Flow" in ui._water_identity(host.tower_context))==on


func _water() -> Dictionary:
	return ui.districts._water_of(host.microscenario_liquid_setup)


func _open_copy() -> bool:
	ui._name.text = LABEL
	if not check(ui.load_setup(),"open the copy from another map / "+str(ui.message)): return false
	if not await until(func() -> bool: return Setup.extent_of(ui.applied)==Kettle.EXTENT and paused_publication(),"copy opened"): return false
	await settle()
	return true


func _other(id: String) -> bool:
	if not check(ui.yard.create(id),"open "+id+" / "+str(ui.message)): return false
	if not await until(func() -> bool: return Setup.extent_of(ui.applied)!=Kettle.EXTENT and paused_publication(),id+" installed"): return false
	await settle()
	return true
