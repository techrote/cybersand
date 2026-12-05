extends Node

# Scoped UI policy for the ordinary Workbench and its lazily constructed Labs.
# Bind at construction time, not by polling/scanning the scene tree each frame.
# Godot's built-in focus selection owns keyboard traversal and undo/caret
# behavior. A one-shot first-click release guard handles 4.7's selection collapse.
class NumericBinding extends Node:
	var edit: LineEdit
	var _focus_serial := 0
	var _fresh_focus := false
	var _first_release := false
	var _press_position := Vector2.ZERO

	func mount(field: LineEdit) -> void:
		edit = field
		edit.select_all_on_focus = true
		edit.focus_entered.connect(_entered)
		edit.focus_exited.connect(_exited)
		edit.gui_input.connect(_gui_input)

	func _entered() -> void:
		_focus_serial += 1
		_fresh_focus = true
		_finish_focus_entry.call_deferred(_focus_serial)

	func _finish_focus_entry(serial: int) -> void:
		if serial == _focus_serial: _fresh_focus = false

	func _exited() -> void:
		_focus_serial += 1
		_fresh_focus = false
		_first_release = false

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_first_release = _fresh_focus
				_fresh_focus = false
				_press_position = event.position
			elif _first_release:
				_first_release = false
				# A first click focuses and selects all. Suppressing only this
				# release prevents native LineEdit from collapsing that selection.
				# Subsequent clicks/dragging retain native caret and undo behavior.
				edit.select_all()
				edit.accept_event()
		elif event is InputEventMouseMotion and _first_release \
				and event.position.distance_squared_to(_press_position) > 16.0:
			_first_release = false
		elif event is InputEventKey and event.pressed:
			_first_release = false

var bench: Control
var scope: Node
var _windows: Dictionary = {}

func mount(workbench: Control) -> void:
	bench = workbench
	scope = workbench.host
	get_tree().node_added.connect(_node_added)
	_bind_subtree(scope)

func _exit_tree() -> void:
	if get_tree() != null and get_tree().node_added.is_connected(_node_added):
		get_tree().node_added.disconnect(_node_added)
	_windows.clear()

func _node_added(node: Node) -> void:
	# Modal coverage starts immediately, including a disclosure created and
	# opened during one input callback. Numeric controls wait until construction
	# finishes so rebuilt parameter forms receive their final LineEdit.
	if node is Window: _bind_node(node)
	else: _bind_node_id.call_deferred(node.get_instance_id())

func _bind_node_id(id: int) -> void:
	# Dynamic forms may remove a field before this idle turn. Resolve the ID
	# before entering the typed binding function; a freed queued Object cannot
	# be converted to Node even when the callee starts with is_instance_valid.
	var node: Object = instance_from_id(id)
	if is_instance_valid(node) and node is Node: _bind_node(node)

func _bind_subtree(node: Node) -> void:
	_bind_node(node)
	for child: Node in node.get_children(true): _bind_subtree(child)

func _bind_node(node: Node) -> void:
	if not is_instance_valid(node) or not is_instance_valid(scope) \
			or (node != scope and not scope.is_ancestor_of(node)): return
	if node is SpinBox:
		_bind_numeric(node.get_line_edit())
	elif node is LineEdit and (node.get_parent() is SpinBox or node.has_meta("workbench_numeric_field")):
		_bind_numeric(node)
	if node is Window and not _windows.has(node.get_instance_id()):
		var id := node.get_instance_id()
		_windows[id] = weakref(node)
		node.tree_exiting.connect(_forget_window.bind(id), CONNECT_ONE_SHOT)
		if not node.gui_focus_changed.is_connected(_focus_changed): node.gui_focus_changed.connect(_focus_changed)
		if not node.focus_entered.is_connected(_window_focused): node.focus_entered.connect(_window_focused)
		var receiver := _window_input.bind(node)
		if not node.window_input.is_connected(receiver): node.window_input.connect(receiver)

func _bind_numeric(edit: LineEdit) -> void:
	if edit.get_node_or_null("WorkbenchNumericFocus") != null: return
	var binding := NumericBinding.new()
	binding.name = "WorkbenchNumericFocus"
	edit.add_child(binding)
	binding.mount(edit)
	# Non-numeric text (names, keys, prompts and identifiers) is untouched.

func _forget_window(id: int) -> void:
	var reference: WeakRef = _windows.get(id)
	var window: Window = reference.get_ref() if reference != null else null
	if is_instance_valid(window):
		if window.gui_focus_changed.is_connected(_focus_changed): window.gui_focus_changed.disconnect(_focus_changed)
		if window.focus_entered.is_connected(_window_focused): window.focus_entered.disconnect(_window_focused)
		var receiver := _window_input.bind(window)
		if window.window_input.is_connected(receiver): window.window_input.disconnect(receiver)
	_windows.erase(id)

func _focus_changed(control: Control) -> void:
	if control is LineEdit or control is TextEdit: bench._cancel()

func _window_focused() -> void:
	# A secondary native/embedded window must release a held canvas gesture.
	# This runs on a real focus transition, never merely because a Lab is open.
	bench._cancel()

func _window_input(event: InputEvent, window: Window) -> void:
	if not event is InputEventMouse: return
	var middle: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE
	var wheel: bool = event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]
	if not middle and not wheel and not (event is InputEventMouseMotion and bench._pan): return
	if middle and not event.pressed: bench._pan = false
	# Godot forwards pointer events outside a focused embedded nonmodal Window
	# to that Window. Only deliberate camera gestures may cross that boundary;
	# paint, actor actions, keys and tool events retain ordinary GUI ownership.
	if not window.is_embedded() or modal_blocked(): return
	var screen_point: Vector2 = window.get_screen_transform()*event.position
	if _covered_by_window(screen_point):
		if event is InputEventMouseMotion: bench._pan = false
		return
	var mapping: Transform2D = bench.host.world_view.get_global_transform_with_canvas().affine_inverse() \
		* bench.get_window().get_screen_transform().affine_inverse() * window.get_screen_transform()
	var local_event: InputEventMouse = event.duplicate()
	local_event.position = mapping * event.position
	if not bench.host.view_content_rect().has_point(local_event.position):
		bench._pan = false
		return
	if local_event is InputEventMouseMotion:
		local_event.relative = mapping.basis_xform(event.relative)
	if bench._camera_world_input(local_event,true): window.set_input_as_handled()

func _covered_by_window(screen_point: Vector2) -> bool:
	for reference: WeakRef in _windows.values():
		var window: Window = reference.get_ref()
		if not is_instance_valid(window) or not window.visible: continue
		var point: Vector2 = window.get_screen_transform().affine_inverse()*screen_point
		# Include title bar and resize borders. A small conservative border may
		# withhold navigation beside chrome; it can never leak through it.
		var border := maxf(4.0,float(window.get_theme_constant("resize_margin")))
		var title := 0.0 if window.borderless else float(window.get_theme_constant("title_height"))
		if window.get_visible_rect().grow_individual(border,title+border,border,border).has_point(point): return true
	return false

func modal_blocked(except_window: Window = null) -> bool:
	var root_window := bench.get_window()
	var exclusive := root_window.get_last_exclusive_window()
	if exclusive != root_window and exclusive != except_window: return true
	# An exclusive disclosure nested in a nonexclusive Lab blocks that Lab's
	# native parent, so root.get_last_exclusive_window() alone misses it.
	for reference: WeakRef in _windows.values():
		var window: Window = reference.get_ref()
		if is_instance_valid(window) and window != except_window and window.visible and window.exclusive: return true
	return false
