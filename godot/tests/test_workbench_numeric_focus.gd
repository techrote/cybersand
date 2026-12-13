extends SceneTree

# Actual GUI dispatch, including Godot's initial mouse focus ordering. The
# scoped helper is the production Workbench helper; this fixture needs no World.
const Policy = preload("res://scripts/workbench_input_policy.gd")
class Bench extends Control:
	var host: Control = self
	var _pan := false
	var cancellations := 0
	func _cancel() -> void:
		cancellations += 1
		_pan = false

var checks := 0
var failures: Array[String] = []
var bench: Control
var policy: Node

func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures.append(label); push_error("WB_NUMERIC_FOCUS: " + label)

func mouse(viewport: Viewport, position: Vector2, pressed: bool, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.position = position
	event.global_position = position
	event.button_index = button
	event.button_mask = (1 << (button-1)) if pressed else 0
	event.pressed = pressed
	viewport.push_input(event,true)

func key_event(viewport: Viewport, code: Key, unicode_value: int = 0, shift: bool = false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.unicode = unicode_value
	event.shift_pressed = shift
	event.pressed = true
	viewport.push_input(event,true)
	event.pressed = false
	viewport.push_input(event,true)

func make_spin(parent: Node, position: Vector2) -> SpinBox:
	var spin := SpinBox.new()
	spin.position = position
	spin.size = Vector2(180,36)
	spin.min_value = -500
	spin.max_value = 500
	spin.step = 0.1
	spin.value = 123.4
	parent.add_child(spin)
	return spin

func exercise(spin: SpinBox, label: String) -> void:
	var edit := spin.get_line_edit()
	var viewport := edit.get_viewport()
	var point: Vector2 = edit.get_global_transform_with_canvas() * Vector2(25,edit.size.y*0.5)
	edit.release_focus()
	mouse(viewport,point,true)
	check(edit.has_focus() and edit.get_selected_text()==edit.text,label+": first press selects complete numeric value")
	mouse(viewport,point,false)
	check(edit.get_selected_text()==edit.text,label+": first release retains complete selection")
	await process_frame
	mouse(viewport,point+Vector2(18,0),true)
	mouse(viewport,point+Vector2(18,0),false)
	check(not edit.has_selection(),label+": subsequent click places caret without selecting all")
	var caret := edit.caret_column
	key_event(viewport,KEY_LEFT)
	check(edit.caret_column==maxi(0,caret-1),label+": arrow key retains normal caret motion")
	key_event(viewport,KEY_RIGHT,0,true)
	check(edit.has_selection(),label+": Shift arrow selects text normally")
	# Subsequent drag selection must keep its native range at release.
	mouse(viewport,point-Vector2(18,0),true)
	var motion := InputEventMouseMotion.new()
	motion.position = point+Vector2(10,0)
	motion.relative = Vector2(28,0)
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	viewport.push_input(motion,true)
	mouse(viewport,motion.position,false)
	check(edit.has_selection() and edit.get_selected_text()!=edit.text,label+": subsequent drag keeps intentional partial selection")
	edit.release_focus()
	edit.grab_focus()
	check(edit.get_selected_text()==edit.text,label+": keyboard/programmatic focus selects complete value")
	key_event(viewport,KEY_7,55)
	check(edit.text=="7",label+": typing replaces the previous value")
	key_event(viewport,KEY_ENTER)
	await process_frame
	check(is_equal_approx(spin.value,7),label+": Enter validates replacement")
	# Enter ends native text editing. Re-enter through ordinary focus before
	# the next independent entry, preserving SpinBox's standard convention.
	edit.release_focus()
	edit.grab_focus()
	key_event(viewport,KEY_X,120)
	key_event(viewport,KEY_ENTER)
	await process_frame
	check(is_equal_approx(spin.value,7),label+": invalid entry preserves last valid value")
	edit.release_focus()
	edit.grab_focus()
	for index: int in 4: key_event(viewport,KEY_9,57)
	key_event(viewport,KEY_ENTER)
	await process_frame
	check(is_equal_approx(spin.value,500),label+": ordinary range validation clamps high input")
	await process_frame

func run() -> void:
	root.size = Vector2i(960,640)
	root.gui_embed_subwindows = true
	bench = Bench.new()
	root.add_child(bench)
	bench.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var first := make_spin(bench,Vector2(24,24))
	policy = Policy.new()
	bench.add_child(policy)
	policy.mount(bench)
	var second := make_spin(bench,Vector2(24,80))
	var normal := LineEdit.new()
	normal.text = "Keep intentional text editing"
	normal.position = Vector2(24,140)
	bench.add_child(normal)
	var numeric := LineEdit.new()
	numeric.set_meta("workbench_numeric_field",true)
	numeric.text = "42"
	numeric.position = Vector2(24,185)
	bench.add_child(numeric)
	await process_frame
	await process_frame
	check(first.get_line_edit().select_all_on_focus and second.get_line_edit().select_all_on_focus,"existing and dynamically added SpinBoxes receive one shared policy")
	check(not normal.select_all_on_focus and numeric.select_all_on_focus,"only numeric-only marked LineEdits join the policy")
	await exercise(first,"main field")
	first.get_line_edit().focus_next = first.get_line_edit().get_path_to(second.get_line_edit())
	first.get_line_edit().grab_focus()
	key_event(root,KEY_TAB)
	check(second.get_line_edit().has_focus() and second.get_line_edit().get_selected_text()==second.get_line_edit().text,"Tab into next numeric field selects complete value")
	var window := Window.new()
	window.hide()
	window.transient = true
	window.exclusive = false
	window.position = Vector2i(400,120)
	window.size = Vector2i(300,220)
	bench.add_child(window)
	var child := make_spin(window,Vector2(24,32))
	window.show()
	await process_frame
	await process_frame
	await exercise(child,"secondary field")
	check(not policy.modal_blocked(),"visible nonmodal secondary window permits canvas navigation")
	var modal := ConfirmationDialog.new()
	window.add_child(modal)
	await process_frame
	modal.popup_centered(Vector2i(240,130))
	await process_frame
	check(policy.modal_blocked(),"modal nested in nonmodal Lab blocks main navigation")
	modal.hide()
	check(not policy.modal_blocked(),"closing nested modal restores main navigation")
	window.queue_free()
	await process_frame
	check(policy._windows.is_empty(),"retired windows are removed from bounded policy registry")
	print("WB_NUMERIC_FOCUS ",JSON.stringify({"checks":checks,"failures":failures,"headless":DisplayServer.get_name()=="headless"}))
	bench.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
