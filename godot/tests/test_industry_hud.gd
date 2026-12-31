extends "res://tests/test_deckwalker_input.gd"

# Real MenuButton, nested construction menu and native Workbench. The
# popup consumes in-viewport navigation. No signal or receipt is injected.
var hud: Control
var ctl: Node


func release_keys() -> void:
	for code: Key in [KEY_I,KEY_KP_4,KEY_QUOTELEFT,KEY_J,KEY_K,KEY_G,KEY_D]: _press(code,false)


func _lab_shortcut() -> void:
	for pressed: bool in [true,false]:
		var event := InputEventKey.new()
		event.keycode = KEY_E
		event.physical_keycode = KEY_E
		event.ctrl_pressed = true
		event.shift_pressed = true
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _row() -> Dictionary:
	var units: Array = _item().get("machines",{}).get("units",[])
	return units.front() if not units.is_empty() else {}


func _turns(count: int) -> bool:
	var start := physical_tick()
	if not await until(func() -> bool: return physical_tick()>=start+count or not ctl.active(),"HUD turn"): return false
	return check(ctl.active() and ctl.settle_for_pause(),"joined command owner / "+str(ctl.fault))


func _navigate(popup: PopupMenu, index: int, code: Key) -> void:
	if popup.is_embedded(): popup.grab_focus()
	popup.set_focused_item(index)
	for pressed: bool in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		var route: Viewport = root if popup.is_embedded() else popup
		route.push_input(event,true)


func _open() -> bool:
	hud.menu.show_popup()
	await process_frame
	await process_frame
	var popup: PopupMenu = hud.menu.get_popup()
	var id: int = hud.ACTIONS.keys().find("machine_use")
	check(popup.get_item_text(popup.get_item_index(id)).ends_with(OS.get_keycode_string(KEY_KP_4)),"rebound Toggle caption")
	return check(popup.visible,"construction menu visible")


func _select(kind: String) -> bool:
	if not await _open(): return false
	var popup: PopupMenu = hud.menu.get_popup()
	_navigate(popup,popup.get_item_index(100),KEY_RIGHT)
	await process_frame
	await process_frame
	var sub: PopupMenu = hud._select
	if not check(sub.visible,"submenu visible / parent="+str(popup.visible)+" path="+str(sub.get_path())): return false
	await capture("industry-construction-menu")
	var index: int = hud.Machines.KINDS.find(kind)
	if not check(index>=0 and sub.get_item_id(index)==index,"construction row identity"): return false
	_navigate(sub,index,KEY_ENTER)
	await process_frame
	await process_frame
	return check(not popup.visible and not sub.visible and host.industry_kind==kind and sub.is_item_checked(index),"selected "+kind)


func _command(operation: String) -> bool:
	if not await _open(): return false
	var popup: PopupMenu = hud.menu.get_popup()
	var id: int = hud.ACTIONS.keys().find(operation)
	var index := popup.get_item_index(id)
	if not check(index>0 and popup.get_item_id(index)==id,"action id for "+operation): return false
	_navigate(popup,index,KEY_ENTER)
	await process_frame
	await process_frame
	if not await _turns(9): return false
	var receipt: Dictionary = _item().last_receipt
	evidence.append({"operation":operation,"receipt":receipt.get("target",{}),"id":receipt.get("request_id","")})
	return check(not popup.visible and receipt.get("operation")==operation and receipt.get("accepted",false),"accepted via HUD "+operation)


func exercise() -> bool:
	if not await until(paused_publication,"initial"): return false
	var config := _fixture()
	config.actors[1] = Setup.instance("cw_hauler",2,Vector2(255,266))
	config.deckwalker.industry = Start.Industry.fresh()
	config.deckwalker.industry.tools.mode = "finite"
	config.deckwalker.industry.tools.stock.start = {"28":32}
	config.deckwalker.handling = Handling.rebind(Handling.stock(),"interact",KEY_KP_4)
	if not check(ui.apply(config),"Industry / "+str(ui.message)): return false
	if not await until(paused_publication,"installed"): return false
	hud = ui.deckwalker.industry_view
	ui.breakable.want(true)
	if not await until(func() -> bool: return ui.breakable.awake,"activated"): return false
	ctl = host.workbench_mechanics
	if not check(ui.toggle_pause(),"play"): return false
	if not await _turns(42): return false
	if not await _select("switch"): return false
	if not await _command("machine_place"): return false
	var first := _row()
	await capture("industry-hud-placed")
	if not check(first.get("kind")=="switch" and first.generation==1 and first.enabled,"chose and constructed one switch"): return false
	var metal: int = _item().stock.amounts.get(28,0)
	check(metal==17,"exactly 15 metal spent / "+str(metal))
	if not await _command("machine_use"): return false
	check(not _row().enabled,"HUD toggles the installed switch")
	_tap(KEY_I)
	if not await _turns(5): return false
	check(not _row().enabled,"old key cannot fire")
	_tap(KEY_KP_4)
	if not await _turns(7): return false
	check(_row().enabled,"rebound interaction reaches the same device")
	if not await _command("machine_recover"): return false
	check(_row().id==first.id and _row().generation==2 and _row().packed_by==0,"packed by this runner")
	if not await _command("machine_place"): return false
	check(_row().id==first.id and _row().generation==3 and _row().packed_by<0,"unpacked the same body")
	check(_item().stock.amounts[28]==metal,"packing and reusing do not buy or mint metal")
	var session: Node = host.physical_actor_session
	if not await _open(): return false
	_press(KEY_D,true)
	if not await _turns(3): return false
	check(host._actor_input_rearm and session.workbench_control(1).lease_remaining==0,"menu input cannot steer")
	hud.menu.get_popup().hide()
	if not await _turns(3): return false
	check(host._actor_input_rearm and session.workbench_control(1).lease_remaining==0,"still held across menu close")
	check(not host.industry_pulse("machine_recover"),"held direction prevents a fresh pulse until neutral")
	_press(KEY_D,false)
	if not await _turns(3): return false
	check(not host._actor_input_rearm,"neutral rearms")
	check(ui.cableworks.rebind(KEY_T,KEY_KP_4),"guest and runner share a key")
	_press(KEY_KP_4,true)
	if not await _turns(6): return false
	check(not _row().enabled,"last runner interaction before transfer")
	_tap(KEY_QUOTELEFT)
	if not await _turns(5): return false
	check(ui.pilot_id()==2 and session.workbench_control(2).lease_remaining==0,"held interaction cannot enter the cable lease")
	check(not host.industry_pulse("machine_place"),"guest cannot build with the runner")
	_press(KEY_KP_4,false)
	if not await _turns(5): return false
	var tool: int = ui.cableworks.tool
	_tap(KEY_KP_4)
	if not await _turns(4): return false
	check(ui.cableworks.tool!=tool,"fresh alias reaches Cableworks only")
	_lab_shortcut()
	await process_frame
	if not check(not host.paused and not ui.modal_input_blocked() and ui.pilot_id()==2,
			"guest keeps its controls on Ctrl+Shift+E"): return false
	if not check(ui.toggle_pause(),"pause as guest"): return false
	_lab_shortcut()
	await process_frame
	if not check(is_instance_valid(ui.deckwalker.lab) and ui.deckwalker.lab.visible,
			"paused guest can open Equipment Lab"): return false
	ui.deckwalker.lab.hide()
	await process_frame
	if not check(ui.toggle_pause(),"resume as guest"): return false
	if not await _turns(4): return false
	_tap(KEY_QUOTELEFT)
	if not await _turns(4): return false
	check(ui.pilot_id()==1 and not _row().enabled,"return preserves state")
	_lab_shortcut()
	await process_frame
	await process_frame
	var lab: Window = ui.deckwalker.lab
	if not check(is_instance_valid(lab) and lab.visible,"returned runner opens Equipment Lab on Ctrl+Shift+E"): return false
	check(ui.modal_input_blocked() and host.paused and not host.industry_pulse("machine_use"),"modal blocks actuation")
	_press(KEY_K,true)
	lab.hide()
	await process_frame
	if not check(ui.toggle_pause(),"resume"): return false
	if not await _turns(6): return false
	check(host._actor_input_rearm and _row().packed_by<0,"held editor key cannot pack")
	_press(KEY_K,false)
	if not await _turns(4): return false
	check(not host._actor_input_rearm,"lab neutral rearms")
	if not await _command("machine_recover"): return false
	check(_row().generation==4 and _row().packed_by==0,"one deliberate post-modal pack")
	return true
