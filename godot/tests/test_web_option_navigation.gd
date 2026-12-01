extends SceneTree

# Exercise the pinned engine's real mouse-opened OptionButton/PopupMenu input
# contract used by the browser envelope route. No application or native state
# is changed through a test hook, and no browser latency is claimed here.
const CASES: Array[Dictionary] = [
	{"target":130,"key":KEY_UP,"presses":1},
	{"target":0,"key":KEY_DOWN,"presses":1},
	{"target":65,"key":KEY_DOWN,"presses":66},
	{"target":129,"key":KEY_UP,"presses":2},
	{"target":1,"key":KEY_DOWN,"presses":2},
]
var checks := 0
var failures: Array[String] = []
var observations: Array[Dictionary] = []

func _initialize() -> void:
	_run.call_deferred()

func check(value: bool, explanation: String) -> void:
	checks += 1
	if not value:
		failures.append(explanation)
		push_error("WEB_OPTION_NAVIGATION: "+explanation)

func _click(option: OptionButton) -> void:
	var point: Vector2 = option.get_global_transform_with_canvas()*(option.size*0.5)
	for pressed: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		# The point already includes the Control's canvas transform. Preserve
		# project stretch; do not apply screen-to-viewport conversion twice.
		root.push_input(event,true)

func _key(code: Key) -> void:
	for pressed: bool in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		root.push_input(event,true)

func _run() -> void:
	root.size = Vector2i(1280,800)
	root.gui_embed_subwindows = true
	var option := OptionButton.new()
	option.position = Vector2(30,20)
	option.size = Vector2(300,40)
	for index: int in range(131):
		option.add_item("Material · "+str(index+1),index+1)
	root.add_child(option)
	await process_frame
	await process_frame
	for entry: Dictionary in CASES:
		var target: int = int(entry.target)
		var key: Key = entry.key
		var presses: int = int(entry.presses)
		var previous: int = option.selected
		_click(option)
		await process_frame
		var popup: PopupMenu = option.get_popup()
		check(popup.visible,"mouse opens ordinary option popup for target "+str(target))
		check(popup.get_focused_item() == -1,
			"mouse opening does not reuse the selected row as keyboard focus: "+str(previous))
		for step: int in range(presses): _key(key)
		check(popup.get_focused_item() == target,
			"ordinary arrow sequence reaches exact target "+str(target))
		_key(KEY_ENTER)
		await process_frame
		check(option.selected == target and option.get_selected_id() == target+1 and not popup.visible,
			"Enter commits the exact material ID and closes the popup: "+str(target+1))
		observations.append({"previous":previous,"target":target,"key":OS.get_keycode_string(key),
			"presses":presses,"selected":option.selected,"selected_id":option.get_selected_id()})
	option.free()
	print("WEB_OPTION_NAVIGATION_RESULT ",JSON.stringify({"checks":checks,"failures":failures,
		"observations":observations,"root_final_transform":str(root.get_final_transform()),
		"scope":"Actual OptionButton and embedded PopupMenu with ordinary engine input; no browser timing claim"}))
	quit(int(not failures.is_empty()))
