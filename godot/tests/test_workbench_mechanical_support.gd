extends "res://tests/test_cumulative_mechanical_workbench.gd"

# Only ordinary Workbench tools enter the lease. Unsupported and supported
# timber are compared after an actual gravity interval, not just on wake.
func _select_region(region: Rect2i) -> void:
	controller.open_panel()
	controller._select_support.pressed.emit()
	await process_frame
	check(bench.paint_editor.tool_name() == "Select" and not controller._pick.button_pressed,
		"selection reuses PAINT and disarms body inspection")
	var area: Rect2 = host.view_content_rect()
	for pressed: bool in [true,false]:
		var cell: Vector2i = region.end - Vector2i.ONE if pressed else region.position
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = area.position + (Vector2(cell) + Vector2(0.5,0.5) - host.presentation_camera_origin()) * area.size / Vector2(host.current_view_size)
		bench._world_input(event)
	check(bench.paint_editor.selection == region and controller._support_region == region,
		"selection matches PAINT's submitted camera and inclusive rectangle")
	controller.open_panel()
	await process_frame

func _advance(count: int) -> bool:
	controller._panel.hide()
	var start: int = controller.completed_intervals
	if not check(bench.toggle_pause(), "ordinary play starts"): return false
	if not await until(func() -> bool: return controller.completed_intervals >= start + count or not controller.active(),
		"actual mechanical intervals complete",10000): return false
	if not check(controller.active(),"no held interval " + controller.fault): return false
	if not check(bench.toggle_pause(), "ordinary pause"): return false
	return await until(func() -> bool:
		var state: Dictionary = host.simulation_worker.paint_state()
		return state.get("paused",false) and int(state.tick) == int(host.latest_snapshot.tick_index) \
			and int(state.revision) == int(host.latest_snapshot.simulation_world_revision),
		"paused terrain is current",5000)

func run() -> void:
	root.size = Vector2i(1280,720)
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var start: Dictionary = Scenarios.create("authoring",bridge.default_liquid_policy())
	set_meta("cybersand_feature","shared_workbench")
	set_meta(Main.PLAYABLE_RECOVERY_META,{"workbench":start,"workbench_water_options":{"workbench_worker_threads":1}})
	if not check(change_scene_to_file("res://main.tscn") == OK,"ordinary Main opens"): finish();return
	if not await until(func() -> bool: return current_scene != null and current_scene.get("shared_workbench") != null,
		"Main initializes"): finish();return
	host = current_scene
	bench = host.shared_workbench
	if not await until(installed,"authoring canvas installed"): finish();return
	host.open_workbench_mechanics()
	controller = host.workbench_mechanics
	var world: Object = host.simulation_worker._world
	check(controller._withdraw.disabled and not controller.withdraw_support().accepted,"Structures off by default")
	controller._panel.hide()
	controller.enable()
	if not await until(func() -> bool: return controller.active() or not controller.fault.is_empty(),
		"Structures admitted"): finish();return
	bench._set_view(Vector2(0,384),Vector2i(128,128))
	if not await _advance(180): finish();return
	var frame: Dictionary = controller.material.frame()
	var bodies: Array = controller.material.presentation_bodies()
	bodies.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.position.x < b.position.x)
	if not check(bodies.size() == 4,"four timber blocks"): finish();return
	var resting: Dictionary = bodies.front()
	var control: Dictionary = bodies[1]
	var target := Rect2i(56,464,64,4)
	# These 48 × 12 blocks occupy the inner 48 × 12 of a 50 × 14 carrier.
	# Resting origin 451 + one guard row + twelve timber rows meets Wall at 464.
	check(resting.width == 50 and resting.height == 14 and control.height == 14,"carrier retains its one-cell margin")
	check(absf(float(resting.position.y) - 451.0) < 0.25 and absf(float(control.position.y) - 451.0) < 0.25, "timber rests on Wall floor")
	var original_revision: int = int(world.revision)
	var history: int = bench.applied.edits.size()
	controller._pick.button_pressed = true
	await _select_region(Rect2i(56,464,65,4))
	check(controller._withdraw.disabled and not controller.withdraw_support().accepted and bench.message.contains("256"),"capacity refusal before writing")
	await _select_region(Rect2i(56,463,4,2))
	if not check(bench.paint_editor.selection == Rect2i(56,463,4,2),"mixed target exact"): finish();return
	controller._withdraw.pressed.emit()
	check(not controller.last_action.accepted and controller._support_status.text.contains("refused") and int(world.revision) == original_revision,
		"mixed Wall plus empty selection visibly refused without edits")
	check(int(world.stored_material_at(56,464)) == 1,"mixed refusal retains Wall")
	await _select_region(target)
	if not await _advance(1): finish();return
	check(not controller.withdraw_support().accepted and bench.message.contains("changed"), "stale gesture refused after time advance")
	if not await paint_point(Vector2i(30,400),12): finish();return
	check(bench.paint_editor.history_available("undo"),"ordinary paint has history before live withdrawal")
	history = bench.applied.edits.size()
	await _select_region(target)
	var before: Dictionary = controller.material.frame()
	check(not controller._withdraw.disabled,"admitted PAINT selection enables explicit withdrawal")
	controller._withdraw.pressed.emit()
	var receipt: Dictionary = controller.last_action
	if not check(receipt.accepted and receipt.get("committed",false) and receipt.publication.accepted,
		"actual native loaded support withdrawal and publication"): finish();return
	var removed: Dictionary = controller.material.frame()
	check(receipt.removed_cells == target.get_area() and int(world.stored_material_at(80,464)) == 0
		and int(world.stored_material_at(80,468)) == 1 and int(world.stored_material_at(180,464)) == 1,
		"only selected cells withdrawn")
	check(actual_count(before,1) - actual_count(removed,1) == 256 and actual_count(frame,7) == actual_count(removed,7)
		and int(removed.accounting.authored_destroyed[1]) - int(before.accounting.authored_destroyed[1]) == 256,
		"exact native material debit and retained timber")
	check(removed.tick == before.tick and world == host.simulation_worker._world and bench.applied.edits.size() == history,
		"same World, same tick, no edit to saved start")
	check(controller._withdraw.disabled and controller._support_status.text.contains("Removed 256"), "receipt visible and no duplicate dispatch")
	check(not bench.paint_editor.history_available("undo"), "live operation invalidates obsolete undo history")
	if not await _advance(32): finish();return
	var moved: Dictionary = controller.material.body_summary(resting.id)
	var supported: Dictionary = controller.material.body_summary(control.id)
	var drop: float = moved.position_y - resting.position.y
	var control_drop: float = supported.position_y - control.position.y
	check(drop > 3.0 and drop < 5.0 and absf(control_drop) < 0.25, "unsupported block descends onto remaining Wall while matched control stays put")
	# Remove the lower half of the same rooted floor. The opening is now clear.
	await _select_region(Rect2i(56,468,64,4))
	controller._withdraw.pressed.emit()
	if not check(controller.last_action.accepted and int(controller.last_action.removed_cells) == 256,
		"second withdrawal passes after recontact"): finish();return
	if not await _advance(32): finish();return
	var released: Dictionary = controller.material.body_summary(resting.id)
	var second_drop: float = released.position_y - moved.position_y
	var retained: Dictionary = controller.material.body_summary(control.id)
	check(second_drop > 12.0 and absf(retained.position_y - control.position.y) < 0.25,
		"cleared opening permits continued fall, matched support remains")
	check(actual_count(controller.material.frame(),1) == actual_count(before,1) - 512,"each withdrawal debited exactly once")
	if not await paint_point(Vector2i(32,400),12): finish();return
	check(int(world.stored_material_at(32,400)) == 12 and controller.active(),"ordinary Acid brush still reaches same World")
	records.append({"phase":"support","receipt":receipt,"drop":drop,"control_drop":control_drop,"before_tick":before.tick,"after_tick":moved.native_tick,
		"second_drop":second_drop,"second_tick":released.native_tick,"initial_pose":resting.position,"carrier":[resting.width,resting.height]})
	await finish()
