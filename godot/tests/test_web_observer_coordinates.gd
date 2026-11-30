extends SceneTree
## Regression for real browser input into compensated embedded Lab windows.
## This verifies engine input routing, not a second copy of transform arithmetic.
const Platform = preload("res://scripts/web_platform.gd")
var checks := 0
var failures: Array[String] = []
var root_hits := 0
var lab_hits := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		push_error(message)


func _settle() -> void:
	for frame: int in range(3): await process_frame


func _click(physical: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = physical
	event.pressed = true
	root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)
	await _settle()


func _run() -> void:
	root.content_scale_size = Vector2i(1280,800)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.gui_embed_subwindows = true
	var scene := Control.new()
	root.add_child(scene)
	var plain := Button.new()
	plain.text = "Root target"
	plain.position = Vector2(20,20)
	plain.size = Vector2(120,32)
	scene.add_child(plain)
	plain.pressed.connect(func() -> void: root_hits += 1)
	var lab := Window.new()
	lab.position = Vector2i(280,64)
	lab.size = Vector2i(800,500)
	scene.add_child(lab)
	var target := Button.new()
	target.text = "Lab target"
	target.position = Vector2(200,150)
	target.size = Vector2(100,32)
	lab.add_child(target)
	target.pressed.connect(func() -> void: lab_hits += 1)
	lab.show()
	var observer := Platform.new()
	for scale: float in [1.25,1.5]:
		root.size = Vector2i(Vector2(1280,800)*scale)
		lab.content_scale_factor = 1.0/scale
		await _settle()
		_check(root.get_stretch_transform().get_scale().is_equal_approx(Vector2.ONE*scale),
			"fixture has the requested root stretch")
		var controls: Array = []
		observer._collect_controls(scene,controls)
		for button: Button in [plain,target]:
			var rows := controls.filter(func(row: Dictionary) -> bool: return row.text == button.text)
			_check(rows.size()==1,"observer supplies the exact visible button once")
			if rows.size()!=1: continue
			var values: Array = rows[0].rect
			var logical := Rect2(values[0],values[1],values[2],values[3])
			var before: int = root_hits if button == plain else lab_hits
			await _click(root.get_screen_transform()*logical.get_center())
			var after: int = root_hits if button == plain else lab_hits
			_check(after==before+1,"observed root-logical center reaches the engine button input route")
		var before_wrong := lab_hits
		# This is the previously failing additive coordinate route. Its point
		# must miss the target, proving the fixture distinguishes the regression.
		var wrong := Vector2(lab.position)+target.get_global_rect().get_center()
		await _click(root.get_screen_transform()*wrong)
		_check(lab_hits==before_wrong,"unscaled embedded-window coordinate is demonstrably incorrect")
	observer.free()
	scene.queue_free()
	await _settle()
	print(JSON.stringify({"schema":"cybersand-web-observer-coordinates-v1",
		"checks":checks,"failures":failures,"root_hits":root_hits,"lab_hits":lab_hits}))
	quit(0 if failures.is_empty() else 1)
