extends HFlowContainer

# An optional input surface for the existing pilot sampler. Fingers are
# independent, and no synthetic keys enter the editor, browser or OS.
const COMMON := {KEY_A:"Left", KEY_D:"Right", KEY_W:"Up", KEY_S:"Down"}
const RUNNER := {KEY_SPACE:"Jump", KEY_SHIFT:"Slide", KEY_M:"Tool", KEY_SLASH:"Alt", KEY_COMMA:"Next", KEY_I:"Use", KEY_N:"Drop", KEY_U:"Recover"}
const CABLE := {KEY_SPACE:"Cast", KEY_C:"Release", KEY_X:"Reel in", KEY_Z:"Out", KEY_M:"Tool"}
const FLIGHT := {KEY_F:"Boost", KEY_SHIFT:"Brace", KEY_R:"Brake", KEY_SPACE:"Unweight"}
const OTHER := {KEY_SPACE:"Space", KEY_SHIFT:"Shift", KEY_M:"Tool"}
var wb: Control
var _buttons := {}
var _contacts := {}
var _identity := []
var _toggler: Button


func mount(bench: Control, parent: Control) -> void:
	wb = bench
	name = "WebPilotPad"
	hide()
	wb.add_child(self)
	wb.move_child(self,1)
	_toggler = Button.new()
	_toggler.name = "TouchControls"
	_toggler.text = "Pad"
	_toggler.tooltip_text = "Show controls for the current pilot. Hold more than one button with touch. Aim in the world. Start play with P or Play."
	_toggler.focus_mode = FOCUS_NONE
	_toggler.toggle_mode = true
	_toggler.toggled.connect(set_open)
	parent.add_child(_toggler)
	get_window().focus_exited.connect(cancel)
	set_process(false)
	set_process_input(false)


func set_open(value: bool) -> void:
	cancel()
	visible = value
	set_process(value)
	set_process_input(value)
	if value: _refresh()


func _keys() -> Dictionary:
	if wb.applied.has("deckwalker") and wb.pilot_id() == int(wb.applied.deckwalker.actor): return RUNNER
	var actor: Dictionary = wb.actor(wb.applied,wb.pilot_id())
	var model := str(actor.get("model",""))
	if model in wb.cableworks.Settings.IDS: return CABLE
	if preload("res://scripts/pixelflyers/catalogue.gd").has_model(model): return FLIGHT
	return OTHER


func _refresh() -> void:
	var current: Array = [wb.host._physical_epoch,wb.pilot_id()]
	if _identity == current: return
	_identity = current
	cancel()
	for button: Button in _buttons.values(): button.queue_free()
	_buttons.clear()
	var keys := COMMON.merged(_keys())
	for key: Key in keys:
		var button := Button.new()
		button.text = keys[key]
		button.focus_mode = FOCUS_NONE
		button.custom_minimum_size = Vector2(50,42)
		button.toggle_mode = true
		button.disabled = true
		button.gui_input.connect(_press.bind(key))
		add_child(button)
		_buttons[key] = button


func _can_drive() -> bool:
	if not is_visible_in_tree() or wb.host.paused or wb.pilot_slot < 0 or wb.host._actor_input_rearm: return false
	if not wb.host._actor_window_has_focus() or wb.busy() or wb.modal_input_blocked(): return false
	var focus := get_viewport().gui_get_focus_owner()
	return not (focus is LineEdit or focus is TextEdit) and not wb.actor_interaction.blocks_human_input()


func _process(_dt: float) -> void:
	_refresh()
	var ready := _can_drive()
	if not ready: cancel()
	for key: Key in _buttons:
		var button: Button = _buttons[key]
		button.disabled = not ready
		button.set_pressed_no_signal(held(key))


func held(key: Key) -> bool:
	if _contacts.is_empty() or wb.host._actor_input_rearm or wb.host.paused: return false
	if _identity[0] != wb.host._physical_epoch or _identity[1] != wb.pilot_id(): return false
	for pointer: int in _contacts:
		if _contacts[pointer] == key: return true
	return false


func cancel() -> void:
	_contacts.clear()


func _press(event: InputEvent, key: Key) -> void:
	var pointer: int
	if event is InputEventScreenTouch and event.pressed:
		pointer = event.index
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		# A touch may also produce an emulated mouse press.
		if not _contacts.is_empty() or event.device == InputEvent.DEVICE_ID_EMULATION: return
		pointer = -1
	else: return
	if not _can_drive(): return
	_contacts[pointer] = key
	wb.host._publish_workbench_keyboard()


func _input(event: InputEvent) -> void:
	if _contacts.is_empty(): return
	# Consume the matching release even after dragging off the original key.
	# Leave GUI release propagation intact so Button's own pressed state clears.
	var pointer: int
	if event is InputEventScreenTouch and (not event.pressed or event.canceled):
		pointer = event.index
	elif event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pointer = -1
	else: return
	if _contacts.erase(pointer) and _can_drive(): wb.host._publish_workbench_keyboard()
