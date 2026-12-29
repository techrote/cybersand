extends "res://tests/test_workbench_session_lifetime.gd"

func _at(pos: Vector2) -> Vector2:
	var content: Rect2 = host.view_content_rect()
	var local: Vector2 = content.position+(pos-host.camera_origin.floor())*content.size/Vector2(host.current_view_size)
	return host.world_view.get_global_transform_with_canvas()*local

func _press(pos: Vector2) -> void:
	for down: bool in [true,false]:
		var e := InputEventMouseButton.new()
		e.position = pos
		e.global_position = pos
		e.button_index = MOUSE_BUTTON_LEFT
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		e.pressed = down
		host.world_view.get_viewport().push_input(e,true)
		await process_frame

func _wait_layout() -> void:
	for i: int in 8: await process_frame

func exercise() -> bool:
	if not check(ui.yard.create("twins"),"Load Twin Scouts") or not await until(paused_publication,"quay"): return false
	ui.workspace_layout.open_scene()
	await _wait_layout()
	var editor: RefCounted = ui.scene_composer
	if not check(editor!=null and editor.active and editor.cast.item_count==4,"Scene mode sees all four actors"): return false
	await capture("scene-library")
	editor.library.search.text = "scout crawler"
	editor.library.search.text_changed.emit("scout crawler")
	await _wait_layout()
	if not check(editor.library.selected_model()=="pixeltank_scout","Filter catalogue for Scout"): return false
	await _press(editor.library.place.get_global_rect().get_center())
	if not check(editor.stamp.is_armed(),"Arm place on canvas · "+str(ui.message)): return false
	var point := _at(Vector2(464,192))
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	host.world_view.get_viewport().push_input(motion,true)
	await _wait_layout()
	if not check(not ui.actor_interaction.stamp_preview.get("valid",true) and "#2" in editor.stamp.error,"Scout #2 blocks overlapping placement"): return false
	point = _at(Vector2(531,192))
	motion = InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	host.world_view.get_viewport().push_input(motion,true)
	await _wait_layout()
	await capture("scene-placement")
	if not check(ui.actor_interaction.stamp_preview.get("valid",false),"Clear mask · "+str(editor.stamp.error)): return false
	await _press(point)
	if not await until(paused_publication,"placed Scout"): return false
	if not check(ui.applied.actors.size()==5 and ui.selected_id()==5,"New actor accepted · "+str(ui.message)): return false
	await _wait_layout()
	editor.refresh()
	editor._mass.value = 1.25
	editor.refresh()
	await _press(editor.actions["Apply mass / inertia"].get_global_rect().get_center())
	if not await until(paused_publication,"tuned Scout"): return false
	if not check(is_equal_approx(ui.actor(ui.applied,5).options.mass_multiplier,1.25),"Tune inspected body only"): return false
	editor.refresh()
	await _press(editor.actions.Pilot.get_global_rect().get_center())
	if not check(ui.pilot_id()==5 and ui.applied.get("start_pilot")==5,"Possess the new actor"): return false
	await _press(editor.actions.Duplicate.get_global_rect().get_center())
	await _press(_at(Vector2(382,192)))
	if not await until(paused_publication,"clone acknowledged"): return false
	if not check(ui.applied.actors.size()==6 and ui.pilot_id()==5 and ui.selected_id()==6,"Copy preserves pilot"): return false
	editor.refresh()
	editor._xyz[0].text = "382.25"
	editor._xyz[1].text = "154.5"
	editor._xyz[2].text = "15"
	editor.actions.Set.pressed.emit()
	if not await until(paused_publication,"exact authored position"): return false
	var copy: Dictionary = ui.actor(ui.applied,6)
	if not check(copy.spawn == [382.25,154.5] and is_equal_approx(copy.spawn_rotation_degrees,15.0) and ui.pilot_id()==5,"Arrange the copy without taking control / "+str(ui.message)): return false
	# Reclaim the authored Scout after Observer, inspect its twin and hand
	# back live control. The authored human configuration must still load.
	editor.refresh()
	editor.actions.Pilot.pressed.emit()
	if not check(ui.pilot_id()==6 and editor._inspect(5),"Inspect first Scout while the twin drives"): return false
	editor.actions.Pilot.pressed.emit()
	var original: Dictionary = ui.actor(ui.applied,5).control.duplicate(true)
	editor.actions.Observer.pressed.emit()
	if not check(ui.pilot_id()==0 and ui.applied.get("start_pilot")==5,"Observer keeps Scout start"): return false
	editor.actions.Pilot.pressed.emit()
	if not check(ui.pilot_id()==5 and editor._inspect(6),"Reclaim first Scout and inspect twin"): return false
	editor.actions["Hand back"].pressed.emit()
	var start: Dictionary = ui.authored_start()
	if not check(ui.pilot_id()==0 and host.physical_actor_session.workbench_control(5).source!="human" \
			and start.get("start_pilot")==5 and ui.actor(start,5).control==original,
			"Hand back releases only the live Scout, preserving its authored control"): return false
	ui._name.text = "scene-pair"
	if not check(ui.save_setup() and ui.load_setup(),"Save and reopen two copies / "+ui.message): return false
	if not await until(paused_publication,"pair reopened"): return false
	if not check(ui.pilot_id()==5 and ui.selected_id()==6 and ui.actor(ui.applied,6).spawn==copy.spawn,"Start is independent of inspection"): return false
	if DisplayServer.get_name()=="headless":
		if not check(ui.test_play.request(),"Test the pair / "+ui.message): return false
		if not await until(func() -> bool: return not ui.test_play.running(),"pair returned"): return false
		if not check(ui.test_play.last_result.get("start_pilot")==5 and ui.test_play.last_result.ok,"Test pilots the exact chosen Scout"): return false
	root.size = Vector2i(1280,720)
	await _wait_layout()
	editor.refresh()
	await capture("scene-small")
	editor.actions.Remove.pressed.emit()
	editor.actions.Remove.pressed.emit()
	if not await until(paused_publication,"removed actor"): return false
	check(ui.applied.actors.size()==5,"Remove only the inspected actor")
	if not check(ui.select_instance(2),"Inspect the first Scout"): return false
	editor.studio.kits_button.pressed.emit()
	await _wait_layout()
	var kits: Control = editor.kits
	kits.members.select(3,false)
	kits.members.multi_selected.emit(3,true)
	kits.title.text = "Pier team"
	kits.save_kit()
	if not check(not kits.place.disabled and kits.stored.get_item_text(kits.stored.selected)=="Pier team","Two tuned members saved · "+str(ui.message)): return false
	if not check(ui.yard.create("quay"),"Switch to unpaired quay") or not await until(paused_publication,"quay rebuild"): return false
	ui._set_view(Vector2(96,34),Vector2i(670,342))
	await _wait_layout()
	var next := int(ui.applied.next_id)
	await _press(kits.place.get_global_rect().get_center())
	if not check(editor.stamp.is_armed(),"Arm group · "+str(ui.message)): return false
	point = _at(Vector2(372,105))
	motion = InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	host.world_view.get_viewport().push_input(motion,true)
	await _wait_layout()
	await capture("scene-kit")
	if not check(ui.actor_interaction.stamp_preview.get("valid",false),"Preview both Scouts · "+str(editor.stamp.error)): return false
	await _press(point)
	if not await until(paused_publication,"Placed kit"): return false
	check(ui.applied.actors.size()==5 and ui.selected_id()==next and ui.applied.next_id==next+2
		and is_equal_approx(float(ui.actor(ui.applied,next+1).spawn[0])-float(ui.actor(ui.applied,next).spawn[0]),134.0),"Transfer kit and retain both offsets · "+str(ui.message))
	editor.studio.paint_button.pressed.emit()
	check(not editor.active and ui.paint_editor.paint_mode_active(),"Return to the same World for painting")
	return true
