extends "res://tests/test_player_acrobat_physics.gd"

# Compare the three banks against the same Rapier assembly, contact surface
# and commands. Distances are deliberately ranges, not a golden replay.
const Handling = preload("res://scripts/deckwalker_handling.gd")
const HandlingPanel = preload("res://scripts/deckwalker_handling_panel.gd")
const Motor = preload("res://scripts/player_acrobat_controller.gd")


func test_config() -> void:
	var base := Handling.stock()
	expect(Handling.valid(base),"Arcade is the authored default")
	expect(Handling.valid(JSON.parse_string(JSON.stringify(base))),"saved numeric fields import")
	var variant := Handling.compare(base)
	variant.physical.jump = 72
	var returned := Handling.compare(variant)
	expect(returned.profile == "arcade" and returned.arcade == base.arcade and returned.physical.jump == 72,
		"comparison keeps edits and the applied source copy independent")
	var bad := variant.duplicate(true)
	bad.physical.jump = 97
	expect(not Handling.valid(bad),"reject out-of-range speed")
	bad.physical.jump = NAN
	expect(not Handling.valid(bad),"reject nonfinite value")
	bad = base.duplicate(true)
	bad.bindings.drop = KEY_SPACE
	expect(not Handling.valid(bad),"reject duplicate binding")
	bad = base.duplicate(true)
	bad.bindings.trigger = KEY_R
	expect(not Handling.valid(bad),"Workbench reset stays reserved")
	var swap := Handling.rebind(base,"jump",KEY_M)
	expect(Handling.valid(swap) and swap.bindings.trigger == KEY_SPACE and base.bindings.trigger == KEY_M,
		"binding collision exchanges actions on a copy")
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = KEY_M
	expect(Handling.matches(swap,"jump",event) and not Handling.matches(swap,"trigger",event),
		"one edge, one binding")
	event.ctrl_pressed = true
	expect(not Handling.matches(swap,"jump",event),"shortcut chord excluded")
	var panel := HandlingPanel.new()
	panel.configure(variant)
	root.add_child(panel)
	await process_frame
	metrics.panel_width = panel.get_combined_minimum_size().x
	expect(metrics.panel_width <= 390,"handling controls fit 390 cells of UI")
	expect(panel._profile.selected == 1 and panel._fields.jump[1].value == 72,"applied bank and readback")
	panel._reset.pressed.emit()
	expect(panel._value.physical == base.physical,"stock reset")
	panel._section.select(2)
	panel._refresh()
	expect(panel._keys.visible and panel._codes.get_selected_id() == KEY_A,"keys show the bound action")
	panel.free()


func test_pad() -> void:
	# Send genuine button and axis events without pretending a controller
	# was connected or disturbing an attached device.
	var device := 31
	if Input.get_connected_joypads().has(device): return
	var button := InputEventJoypadButton.new()
	button.device = device
	button.button_index = JOY_BUTTON_DPAD_LEFT
	for down: bool in [true,false]:
		button.pressed = down
		Input.parse_input_event(button.duplicate())
		Input.flush_buffered_events()
		expect(Handling.pad_held("cycle",device) == down,"D-pad cycle press and release")
		expect(not Handling.pad_held("interact",device),"cycle cannot also operate")
	var axis := InputEventJoypadMotion.new()
	axis.device = device
	axis.axis = JOY_AXIS_TRIGGER_RIGHT
	for value: float in [0.1,0.9,0.0]:
		axis.axis_value = value
		Input.parse_input_event(axis.duplicate())
		Input.flush_buffered_events()
		expect(Handling.pad_held("trigger",device) == (value > 0.3),"trigger dead zone, action and release")
		expect(not Handling.pad_held("alternate",device),"triggers are independent")


func test_contact() -> void:
	var controller := Motor.new()
	controller.configure("arcade",Handling.stock().arcade)
	var floor_view := {"grounded":true,"contact_normal":Vector2.UP}
	var air := {"velocity":Vector2(0,60),"clearance":1.7}
	for i: int in 5: controller.calculate(floor_view,{},DT)
	controller.calculate({}, {}, DT)
	var edge := controller.calculate({},{"primary":true},DT)
	expect(edge.mode == "jump" and edge.delta_velocity.y < -85,"late ledge jump")
	controller.calculate({}, {}, DT)
	for i: int in 12: controller.calculate({}, {}, DT)
	var pending := controller.calculate(air,{"primary":true},DT)
	expect(pending.delta_velocity.y >= 0.0 and controller.observation().air_jump_available,
		"falling one step from the floor queues ground jump instead of spending double")
	controller.calculate(floor_view,{},DT)
	var buffered := controller.calculate(floor_view,{},DT)
	expect(buffered.mode == "jump" and buffered.delta_velocity.y < -85,"confirmed support consumes buffer")
	var short := controller.calculate({"velocity":Vector2(0,-85)}, {}, DT)
	expect(short.delta_velocity.y > 0,"early release applies even when jump was buffered")
	controller.calculate({},{"primary":true},DT)
	controller.configure("physical",Handling.stock().physical)
	expect(not controller.observation().air_jump_available,"changing profiles never refills an air jump")
	controller.depart_support()
	var dropped := controller.calculate({},{"primary":true,"move":Vector2.DOWN},DT)
	expect(dropped.delta_velocity.y == 0.0 and controller.observation().bullet_jump_available,
		"held drop never replays as an airborne burst")
	controller.cancel()
	expect(controller.observation().jump_buffer_remaining == 0.0,"cancel clears pending jump")
	var adversarial := controller.calculate({"velocity":Vector2(40,155)},{"move":Vector2.RIGHT,"primary":true,"secondary":true},DT)
	expect(adversarial.delta_velocity.length() <= Motor.MAX_DELTA_SPEED + 0.0001,"total impulse bounded")


func compare_motion(name: String, banks := Handling.stock()) -> void:
	if not setup():
		await close_fixture()
		return
	rig._player_controller.configure(name,banks.get(name,{}))
	rig.enable_traversal()
	settle()
	var start: Vector2 = rig.centre()
	for i: int in 6: step({"move":Vector2.RIGHT})
	var early: float = rig.observation().velocity.x
	for i: int in 25: step({"move":Vector2.RIGHT})
	var run: float = rig.observation().velocity.x
	var let_go: float = rig.centre().x
	for i: int in 24: step()
	var coast: float = rig.centre().x-let_go
	for i: int in 30: step({"move":Vector2.RIGHT})
	var reverse := 0
	while rig.observation().velocity.x > 0.0 and reverse < 40:
		reverse += 1
		step({"move":Vector2.LEFT})
	for i: int in 36: step()
	var heights: Array[float] = []
	var land := 0.0
	var descent := 0.0
	for duration: int in [3,60]:
		var initial: float = rig.centre().y
		var rise := 0.0
		for i: int in 90:
			var view := step({"primary":i < duration})
			rise = maxf(rise,initial - rig.centre().y)
			land = maxf(land,view.player_movement.landing_compression)
			descent = maxf(descent,view.velocity.y)
			if not check_finite(view): break
		heights.append(rise)
	expect(heights[1] > heights[0]+5.0 and heights[0] > 3.0,name+" jump duration changes real apex")
	expect(start.distance_to(rig.centre()) > 48.0,name+" ground traversal")
	expect(name == "original" or land > 0.2,name+" landing bends the articulated legs")
	metrics[name] = {"speed_at_100ms":early, "speed_at_517ms":run, "coast":coast, "reverse_ticks":reverse,
		"tap_rise":heights[0],"hold_rise":heights[1],"landing":land,"fall_speed":descent}
	await close_fixture()


func check_finite(view: Dictionary) -> bool:
	var valid: bool = view.velocity.is_finite() and str(view.fault).is_empty()
	if not valid: expect(false,"rig must remain finite and fault free")
	return valid


func run() -> void:
	owner = Node2D.new()
	root.add_child(owner)
	await test_config()
	test_pad()
	test_contact()
	for profile: String in Handling.PROFILES:
		await compare_motion(profile)
	expect(metrics.arcade.speed_at_100ms > metrics.physical.speed_at_100ms + 25.0,"Arcade takes off quickly")
	expect(metrics.arcade.reverse_ticks < metrics.physical.reverse_ticks,"Arcade reverses sooner")
	expect(metrics.arcade.coast < metrics.physical.coast,"Physical carries momentum farther")
	expect(metrics.arcade.hold_rise > metrics.physical.hold_rise + 4.0,"Arcade reaches higher decks")
	owner.free()
	print("DECKWALKER_HANDLING_METRICS ",JSON.stringify(metrics))
	print("DECKWALKER_HANDLING: %d assertions, %d failures" % [assertions, failures])
	quit(0 if failures == 0 else 1)
