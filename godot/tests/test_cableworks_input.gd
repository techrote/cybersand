extends "res://tests/test_cumulative_mechanical_workbench.gd"

# --script res://tests/test_cableworks_input.gd -- --map=cableworks
# Scripted keyboard, mouse and focus. Exercise the real Workbench handlers,
# presentation-space aim, actor packet, lease and articulated rig.
const Session = preload("res://scripts/physical_actor_session.gd")

class FocusHost extends Main:
	var focused := true
	func _actor_window_has_focus() -> bool:
		return focused

var rig: Node
var session: Node
var strip: Control
var previous_pointer: Vector2
var peak_tension := 0.0

func sample_line() -> void:
	if rig.rope_attached: peak_tension = maxf(peak_tension,rig.tension)

func key_event(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func tap(code: Key) -> void:
	key_event(code,true)
	key_event(code,false)

func point_at(cell: Vector2) -> void:
	var content: Rect2 = host.view_content_rect()
	var local: Vector2 = content.position + (cell-host.camera_origin.floor()) * content.size / Vector2(host.current_view_size)
	root.warp_mouse(host.world_view.get_global_transform_with_canvas() * local)

func turns(count: int) -> void:
	var target: int = session.tick + count
	await until(func() -> bool: return session.tick >= target,"advance input turns",5000)

func run() -> void:
	root.size = Vector2i(1280,800)
	set_meta("cybersand_feature","shared_workbench")
	var scene := load("res://main.tscn").instantiate() as Node
	scene.set_script(FocusHost)
	root.add_child(scene)
	current_scene = scene
	if not await until(func() -> bool: return current_scene != null and current_scene.get("shared_workbench") != null, "open Workbench"):
		finish(); return
	host = current_scene
	bench = host.shared_workbench
	if not await until(func() -> bool: return bench.breakable.awake and not bench.busy(), "Breakable ready",120000):
		finish(); return
	session = host.physical_actor_session
	controller = host.workbench_mechanics
	rig = session._rigs[0]
	strip = bench.cableworks
	if not check(str(rig.rig_id) == "cw_pure","comparison ride"):
		finish(); return
	check(Session.normalized_action({"cw_slot":2}).is_empty(),"stock schema closed")
	check(Session.normalized_action({"cw_slot":2},false,"cw_winchbug").is_empty(),"Winchbug cannot swap")
	check(Session.normalized_action({"cw_tuning":{"reel":INF}},false,"cw_pure").is_empty(),"invalid tuning refused")
	check(strip.visible and strip.size.x <= root.get_visible_rect().size.x,"pilot strip fits")
	previous_pointer = root.get_mouse_position()
	if host.paused: bench.toggle_pause()
	await turns(4)
	var camera = preload("res://scripts/cableworks_camera.gd")
	var size := Vector2(320,192)
	var rail := Vector2(7,-102)
	var lead: Vector2 = camera.frame_catch(Vector2(10,24),rail,size)
	check(lead.x==10 and absf(rail.y-lead.y)<size.y*0.40,"fast fall lead leaves the overhead catch in frame")
	check(camera.frame_catch(Vector2.ZERO,Vector2(32,48),size)==Vector2.ZERO,"nearby aim leaves the camera still")
	point_at(Vector2(48,217))
	await turns(3)
	strip.refresh()
	check("No hit" in strip._range.text and rig.observation().cable.clear_end.is_finite(),"empty cast limit in unobstructed air")
	await capture("cableworks-reach")
	point_at(Vector2(150,158))
	await turns(3)
	strip.refresh()
	check(strip._range.text.begins_with("Catch ") and strip._range.text.ends_with("/112") and not strip._reserve.visible,"reachable surface and range, no Pure jet tank")
	check("Hold Space" in strip._state.text and strip._latch.text=="Latch off","first cast hint")
	await capture("cableworks-aim")
	var actor: int = bench.pilot_id()
	var generation: int = session._generations[0]
	check(bench._submitted_pick_frame_valid(host.workbench_presentation_frame),"submitted aim frame")
	# The line can go slack between loaded samples. Check actual force
	# over the same eight turns, independent of render and capture timing.
	controller.turn_finished.connect(sample_line)
	key_event(KEY_SPACE,true)
	key_event(KEY_X,true)
	key_event(KEY_Q,true)
	check(session._commands[0].get("primary",false) and session._commands[0].get("reel",0) == 1.0,"cast and reel admitted together")
	await turns(8)
	controller.turn_finished.disconnect(sample_line)
	print("CW_INPUT catch peak ",peak_tension," ",rig.centre()," ",rig.observation().action.get('aim')," ",rig.rope_attached," ",rig.tension," ",rig.rope_length)
	if not check(rig.rope_attached and peak_tension > 0.0 and absf(rig.anchor.y-158.0)<1.0,"real keyboard taut catch on the indicated beam"):
		root.warp_mouse(previous_pointer)
		finish(); return
	strip.refresh()
	check("Let go of Space" in strip._state.text and not rig.observation().cable.latched,"momentary release cue")
	var first: Vector2 = rig.anchor
	var initial: float = rig.rope_length
	tap(KEY_Y)
	await turns(2)
	check(strip.bank_b and rig.observation().cable.reach == 96.0 and rig.anchor == first,"live Physical bank with a held line")
	tap(KEY_Y)
	await turns(2)
	check(not strip.bank_b and rig.observation().cable.reach == 112.0 and rig.anchor == first,"live Free bank without rehook")
	tap(KEY_2)
	await turns(2)
	var view: Dictionary = rig.observation().cable
	check(is_zero_approx(rig._smoothed_trim) and view.slot == 2 and view.jet == 0 and view.reserve == view.capacity, "held Q did not fire on swap")
	check(rig.rope_attached and rig.anchor == first and rig.rope_length < initial,"continuous reel through switch")
	await capture("cableworks-sidejet-held")
	key_event(KEY_Q,false)
	tap(KEY_E)
	await turns(2)
	view = rig.observation().cable
	check(view.reserve < view.capacity and view.jet > 0,"fresh tap through edge and regular sample")
	await capture("cableworks-sidejet-burst")
	var reserve: float = rig.observation().cable.reserve
	for slot: int in [3,1]:
		tap(KEY_1+slot-1)
		await turns(2)
		view = rig.observation().cable
		check(session._generations[0] == generation and bench.pilot_id() == actor and session._rigs[0] == rig,"no handoff")
		check(view.slot == slot and rig.rope_attached and rig.anchor == first,"held through slot "+str(slot))
		check(is_equal_approx(view.reserve,reserve),"no refill")
		print("CW_INPUT slot ",view.slot," reserve ",view.reserve," length ",rig.rope_length," anchor ",rig.anchor)
	key_event(KEY_X,false)
	key_event(KEY_SPACE,false)
	await turns(2)
	check(not rig.rope_attached,"release after swap")
	point_at(Vector2(150,158))
	await turns(2)
	tap(KEY_2)
	key_event(KEY_SPACE,true)
	tap(KEY_E)
	await turns(3)
	view = rig.observation().cable
	check(view.slot == 2 and view.jet == 1 and rig.rope_attached,"fresh cast and jet after 2 within one sample")
	key_event(KEY_SPACE,false)
	await turns(2)
	check(not strip.rebind(KEY_SPACE,KEY_1),"reserved fleet numbers")
	host.focused = false
	await turns(2)
	tap(KEY_2)
	check(bench.pilot_id() == actor and not bench.busy() and session._commands[0].is_empty(),"unfocused number does not select a fleet actor or profile")
	key_event(KEY_SPACE,true)
	await turns(2)
	host.focused = true
	await turns(2)
	check(host._actor_input_rearm and not rig.rope_attached,"window loss and held-key rearm")
	key_event(KEY_SPACE,false)
	await turns(2)
	check(not host._actor_input_rearm,"neutral rearms")
	check(strip.open_tuning(),"tuning opens")
	await process_frame
	var panel: Window = strip.panel
	panel._select(1)
	panel._boost.pressed.emit()
	check(strip.tuning.cw_sidejet.jet == 75.0,"Overdrive applied")
	check(not strip.rebind(KEY_SPACE,KEY_P),"reserved binding refused")
	panel.keys[KEY_SPACE].pressed.emit()
	var remap := InputEventKey.new()
	remap.keycode = KEY_I
	remap.pressed = true
	panel.window_input.emit(remap)
	check(strip.bindings.get(KEY_SPACE) == KEY_I,"capture new cast key")
	check(strip.rebind(KEY_Q,KEY_E) and strip.bindings[KEY_E] == KEY_Q,"occupied bindings swap")
	check(strip.rebind(KEY_Q,KEY_Q) and strip.bindings[KEY_E] == KEY_E,"swap back")
	await process_frame
	await capture("cableworks-tune",panel)
	tap(KEY_2)
	check(bench.modal_input_blocked() and session._commands[0].is_empty(),"dialog owns keyboard")
	panel.hide()
	await turns(3)
	point_at(Vector2(150,158))
	strip.latch = true
	tap(KEY_SPACE)
	await turns(2)
	check(not rig.rope_attached,"former binding inactive")
	tap(KEY_I)
	await turns(3)
	check(rig.rope_attached,"remapped quick tap latches")
	strip.refresh()
	check("Latched" in strip._state.text and "C/Shift release" in strip._state.text and strip._latch.text=="Latch on","latch confirmation follows rig and bindings")
	var fixed: Vector2 = rig.anchor
	strip._adjust.pressed.emit()
	await process_frame
	var pop: PanelContainer = strip._live
	check(pop.is_visible_in_tree() and Rect2(Vector2.ZERO,Vector2(root.size)).encloses(pop.get_global_rect()),"live panel fits")
	pop.rows.jet.minus.pressed.emit()
	pop.rows.assist.plus.pressed.emit()
	await turns(3)
	check(rig.rope_attached and rig.anchor == fixed and rig.observation().action.cw_tuning.jet == 70 and rig.observation().cable.assist == 1,"live adjustment on actual rig")
	await capture("cableworks-live")
	pop.undo.pressed.emit()
	await turns(2)
	check(rig.rope_attached and rig.anchor == fixed and rig.observation().action.cw_tuning.jet == 75 and rig.observation().cable.assist == 0,"undo while hanging")
	var menu := InputEventMouseButton.new()
	menu.button_index = MOUSE_BUTTON_RIGHT
	menu.pressed = true
	strip._tools.gui_input.emit(menu)
	await turns(2)
	check(rig.rope_attached and strip._picker.visible and not pop.visible, "tool chooser keeps a live latch")
	check(strip._choices[0].button_pressed and "×10" in strip._choices[4].text,"selected tool and unspent brace stock")
	await capture("cableworks-tools")
	strip._pick.pressed.emit()
	check(not strip._picker.visible,"visible selector also dismisses")
	strip._pick.pressed.emit()
	strip._choices[4].pressed.emit()
	tap(KEY_O)
	await turns(2)
	check(rig.rope_attached and strip.brace == 1 and rig.observation().action.cw_brace == 1,"brace shape and held hook")
	strip._choose_tool(0)
	tap(KEY_C)
	await turns(2)
	check(not rig.rope_attached,"C detaches latch")
	tap(KEY_2)
	await turns(2)
	check(rig.observation().action.cw_tuning.get("jet") == 75.0,"tuned packet reaches rig")
	tap(KEY_T)
	tap(KEY_M)
	tap(KEY_T)
	host._publish_workbench_keyboard()
	await turns(3)
	var cargo: RefCounted = session._equipment[0].salvage
	check(cargo.stock[1] == 7 and cargo.stock[2] == 6 and cargo.selected == 2,"tool and aim captured on trigger edge")
	bench.toggle_pause()
	check(not rig.rope_attached and session._commands[0].is_empty(),"pause revokes pending input")
	root.warp_mouse(previous_pointer)
	finish()
