extends Node
# A hand and an eye at the Workbench. Every click goes through the window's own input at the place the control
# is drawn; what is hidden, disabled or covered cannot be used, and says so.
var host: Node
var ui: Control
var root: Window
var out := OS.get_environment("OUT_")
var n := 0
signal process_frame
func _process(_d: float) -> void: process_frame.emit()
var _first := {}
func _ready() -> void:
	_first["autoload"] = Time.get_ticks_msec()
	root = get_tree().root
	while not fresh():
		if get_tree().current_scene != null and not _first.has(get_tree().current_scene.name): _first[get_tree().current_scene.name] = Time.get_ticks_msec()
		await process_frame
	await wait(30); var role: String = "guest_" if ui.test_play.child else "play_"
	if role == "guest_": out += "-guest"
	var ok: bool = await call(role+OS.get_environment("PLAY_"))
	print("HAND done ",ok); get_tree().quit()
func fresh() -> bool:
	var s: Node = get_tree().current_scene
	if s == null or s.get("shared_workbench") == null or s.shared_workbench.applied.is_empty() or s.shared_workbench.busy(): return false
	host = s; ui = s.shared_workbench; return true
func wait(frames: int) -> void:
	for i: int in frames: await process_frame
func until(what: Callable, label: String, ms: int = 30000) -> bool:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec()-t < ms:
		if what.call(): return true
		await process_frame
	return say(false,label)
func note(line: String) -> void: # A test copy's own log goes with it, so its notes are kept beside ours.
	print(line)
	if "-guest" in out:
		var f := FileAccess.open(out+".log",FileAccess.READ_WRITE if FileAccess.file_exists(out+".log") else FileAccess.WRITE); f.seek_end(); f.store_line(line); f.close()
func say(ok: bool, label: String) -> bool:
	note("HAND %s %s   | %s" % ["ok  " if ok else "FAIL",label,str(ui.message).left(150) if is_instance_valid(ui) else ""]); return ok
func shot(name_: String) -> void:
	await wait(8); await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s-%02d-%s.png" % [out,n,name_]); n += 1
func controls(kind: String = "") -> Array:
	return root.find_children("*",kind,true,false).filter(func(c: Node) -> bool: return c is Control and c.is_visible_in_tree() and c.get_window().visible)
func find(text: String, kind: String = "BaseButton") -> Control:
	var all := controls(kind)
	for exact: bool in [true,false]:
		for c: Control in all:
			var t: String = str(c.get("text")) if c.get("text") != null else ""
			if t == text or (not exact and (t.begins_with(text) or c.tooltip_text.begins_with(text) or c.name == text)): return c
	return null
func click_at(at: Vector2, window: Window = null, button: int = MOUSE_BUTTON_LEFT, double: bool = false) -> void:
	var w: Window = window if window != null else root
	for step: int in 3:
		if step == 0:
			var m := InputEventMouseMotion.new(); m.position = at; m.global_position = at; w.push_input(m)
		else:
			var e := InputEventMouseButton.new(); e.button_index = button; e.position = at; e.global_position = at; e.pressed = step == 1; e.button_mask = MOUSE_BUTTON_MASK_LEFT if step == 1 else 0; e.double_click = double; w.push_input(e)
		await process_frame
func click(text: String, kind: String = "BaseButton") -> bool:
	var c := find(text,kind)
	if c == null: return say(false,"no visible control '"+text+"'")
	if c is BaseButton and c.disabled: return say(false,"'"+text+"' is disabled  "+c.tooltip_text.left(80))
	var p: Node = c.get_parent()
	while p != null:
		if p is ScrollContainer: p.ensure_control_visible(c)
		p = p.get_parent()
	await process_frame
	var at: Vector2 = c.get_global_transform_with_canvas()*(c.size*0.5); var w := c.get_window()
	if not Rect2(Vector2.ZERO,w.size).has_point(at): return say(false,"'"+text+"' lies outside its window at "+str(at))
	click_at(at,w); await wait(2)
	var over: Control = w.gui_get_hovered_control()
	if over != null and over != c and not c.is_ancestor_of(over): say(false,"'"+text+"' is covered by "+str(over.name)+" ("+over.get_class()+")")
	await wait(4); return true
func pick(option: String, text: String) -> bool: # An option button: opened, then the row chosen.
	var c: OptionButton = null
	for o: Control in controls("OptionButton"):
		for i: int in o.item_count: if o.get_item_text(i).begins_with(text) and (option.is_empty() or o.name == option or o.tooltip_text.begins_with(option) or option in str(o.get_parent().name)): c = o
	if c == null: return say(false,"no option '"+text+"'")
	for i: int in c.item_count: if c.get_item_text(i).begins_with(text): c.select(i); c.item_selected.emit(i)
	await wait(4); return true
func key(code: Key, ctrl: bool = false, shift: bool = false) -> void:
	for down: bool in [true,false]: press(code,down,ctrl,shift); await process_frame
	await wait(2)
func press(code: Key, down: bool, ctrl: bool = false, shift: bool = false) -> void:
	var k := InputEventKey.new(); k.keycode = code; k.physical_keycode = code; k.ctrl_pressed = ctrl; k.shift_pressed = shift; k.pressed = down; Input.parse_input_event(k)
func typed(text: String, field: Control) -> void:
	click_at(field.get_global_transform_with_canvas()*(field.size*0.5),field.get_window()); await wait(2)
	await key(KEY_A,true); 
	for ch: String in text:
		var k := InputEventKey.new(); k.unicode = ch.unicode_at(0); k.keycode = OS.find_keycode_from_string(ch.to_upper()); k.pressed = true; field.get_window().push_input(k); await process_frame
func cell(at: Vector2) -> Vector2: # Where a World cell is on screen.
	var content: Rect2 = host.view_content_rect()
	return host.world_view.get_global_transform_with_canvas()*(content.position+(at+Vector2(0.5,0.5)-host.camera_origin)*content.size/Vector2(host.current_view_size))
func stroke(from: Vector2, to: Vector2, steps: int = 12) -> void:
	for i: int in steps+3:
		var at := cell(from.lerp(to,clampf((i-1)/float(steps),0,1)))
		if i == 1 or i == steps+2:
			var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.position = at; e.global_position = at; e.pressed = i == 1; e.button_mask = MOUSE_BUTTON_MASK_LEFT if i == 1 else 0; root.push_input(e)
		else:
			var m := InputEventMouseMotion.new(); m.position = at; m.global_position = at; m.button_mask = 0 if i == 0 else MOUSE_BUTTON_MASK_LEFT; root.push_input(m)
		await process_frame
func dialogs() -> Array:
	return root.find_children("*","Window",true,false).filter(func(w: Window) -> bool: return w.visible and w != root).map(func(w: Window) -> String: return w.title+": "+(str(w.get("dialog_text")).left(120) if w.get("dialog_text") != null else ""))
func click_wheel(at: Vector2, up: bool) -> void:
	for down: bool in [true,false]:
		var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_WHEEL_UP if up else MOUSE_BUTTON_WHEEL_DOWN; e.position = at; e.global_position = at; e.pressed = down; root.push_input(e); await process_frame
