extends VBoxContainer

# Build through PAINT before the Structures lease. A face-touching native
# Wall anchors timber during discovery. One clear row lets the beam become
# an independent body and then settle onto the piers under gravity.
const Setup = preload("res://scripts/workbench_setup.gd")
const ActorCopy = preload("res://scripts/workbench_actor_copy.gd")
const WALL := 1 # Ambient Wall used by Withdraw Wall, distinct from Setup.WALL.
const DEPTH := 6
const PIER := 4
const CLEARANCE := 1
var _controller: Node
var _bench: Control
var _fields: Array[SpinBox] = []
var _notice: Label
var _preview: Button
var _place: Button
var _cancel: Button
var _selection: Button
var _view: Button
var _ghost: Control
var _capture := 0
var _token := 0
var _pending := {}
var plan := {}
var last := {}

func mount(controller: Node) -> void:
	_controller = controller
	_bench = controller.bench
	var row: HFlowContainer = controller._row(self)
	for spec: Array in [["X",0,1023,220],["Y",0,1023,224],["Span",24,72,48],["Pier height",8,48,24]]:
		var pair := HBoxContainer.new()
		row.add_child(pair)
		var caption := Label.new()
		caption.text = spec[0]
		pair.add_child(caption)
		var field := SpinBox.new()
		field.min_value = spec[1]
		field.max_value = spec[2]
		field.value = spec[3]
		field.rounded = true
		field.custom_minimum_size.x = 78
		field.value_changed.connect(_changed)
		pair.add_child(field)
		_fields.append(field)
	row = controller._row(self)
	_selection = controller._button(row,"Use selection",_use_selection)
	_selection.tooltip_text = "Use the top left of the PAINT selection for the beam's X and Y."
	_preview = controller._button(row,"Preview",preview)
	_view = controller._button(row,"View on canvas",controller._panel.hide)
	_view.tooltip_text = "Reopen Structures to place or cancel the preview."
	_place = controller._button(row,"Place span",commit)
	_cancel = controller._button(row,"Cancel",cancel)
	_notice = controller._label(self,"")
	_ghost = Control.new()
	_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ghost.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ghost.z_index = 41
	_ghost.draw.connect(_draw_preview)
	controller.host.world_view.add_child(_ghost)
	_bench.paint_editor.cells_operation_finished.connect(_finished)
	_changed(0)

func _status(status: String, message: String) -> void:
	last = {"status":status,"reason":message}
	_notice.text = message
	_place.disabled = plan.is_empty()
	_view.disabled = plan.is_empty()
	var locked := _capture != 0 or _token != 0
	_preview.disabled = locked
	_selection.disabled = locked
	for field: SpinBox in _fields: field.editable = not locked
	_cancel.disabled = _token != 0 or (_capture == 0 and plan.is_empty())
	set_process(not plan.is_empty())
	_ghost.visible = not plan.is_empty()
	_ghost.queue_redraw()

func _changed(_value: float) -> void:
	if _token != 0 or _capture != 0: return
	plan = {}
	_status("idle","X/Y is the top left of the 6-cell Wood beam. Keep one cell clear above and either side. For fixed piers build on edge-connected Wall. Pier base ends at Y %d (exclusive)." % (
		int(_fields[1].value) + DEPTH + CLEARANCE + int(_fields[3].value)))

func setup(origin: Vector2i, width: int, height: int) -> void:
	if _capture != 0 or _token != 0: return
	var values := [origin.x,origin.y,width,height]
	for i: int in _fields.size(): _fields[i].value = values[i]
	_changed(0)

func _use_selection() -> void:
	var region: Rect2i = _bench.paint_editor.selection
	if not region.has_area():
		_refuse("Use PAINT Select first, or enter the beam's X and Y.")
		return
	setup(region.position,int(_fields[2].value),int(_fields[3].value))

func _refuse(reason: String) -> bool:
	plan = {}
	_status("refused",reason)
	return _bench.refuse(reason)

func _guard(region: Rect2i) -> String:
	var host: Control = _bench.host
	if _controller.owns_world() or _controller._enable_pending or host.workbench_mechanical_replacement_required():
		return "Place timber before enabling Structures."
	if _bench.applied.is_empty() or not host.paused or _bench.busy() or _bench.step_requested \
			or _bench.paint_editor.dragging or _bench.paint_editor.recovery_required():
		return "Pause and finish the current edit before placing timber."
	if is_instance_valid(_bench.strata) and _bench.strata.borrows_play_palette():
		return "Use a single-plane canvas with Structures."
	var state: Dictionary = _bench.paint_editor.art_context_state()
	if state.busy or not state.paused: return "Wait for the paused World to finish the previous operation."
	var extent: Vector2i = state.extent
	if extent.x > 1024 or extent.y > 1024: return "Structures requires a canvas up to 1024 × 1024."
	if not Rect2i(Vector2i.ZERO,extent).encloses(region): return "Keep the whole span and its clearance inside the canvas."
	if _bench.applied.actors.is_empty(): return ""
	var session: Node = host.physical_actor_session
	if session == null or not session._suspended: return "Wait for the paused actor roster."
	if session.has_tracked_cargo(): return "Empty the bucket and finish the material transfer first."
	return ActorCopy.region_error(_bench,region)

func preview() -> bool:
	if _token != 0 or _capture != 0: return false
	for field: SpinBox in _fields:
		if field.get_line_edit().has_focus(): field.apply()
	plan = {}
	var at := Vector2i(int(_fields[0].value),int(_fields[1].value))
	var width := int(_fields[2].value)
	var height := int(_fields[3].value)
	var beam := Rect2i(at,Vector2i(width,DEPTH))
	var left := Rect2i(at+Vector2i(2,DEPTH+CLEARANCE),Vector2i(PIER,height))
	var right := Rect2i(left.position+Vector2i(width-4-PIER,0),left.size)
	var region := beam.merge(left).grow_individual(1,1,1,0)
	var reason := _guard(region)
	if not reason.is_empty(): return _refuse(reason)
	var proposed := {"beam":beam,"left":left,"right":right,"region":region,
		"source":_bench.paint_editor.art_context_state().source}
	var request: Dictionary = _bench.paint_editor.art_context_capture(region,_captured.bind(proposed))
	if not request.ok: return _refuse(request.error)
	_capture = request.operation_id
	_status("checking","Checking terrain, actor masks and the authored start…")
	return true

# A live cell may have drained since the start. Check the saved source too.
# Read only the bounded rectangle, replaying the actual disc and box stamps.
func _start_error(region: Rect2i) -> String:
	var extent := Setup.extent_of(_bench.applied)
	var flat: PackedByteArray = _bench._material_baseline.get("cells",PackedByteArray())
	var generated: PackedByteArray = _bench._generated_active.get("cells",PackedByteArray())
	var shape := PackedByteArray()
	shape.resize(region.get_area())
	if not flat.is_empty() or not generated.is_empty():
		if (not flat.is_empty() and flat.size() != extent.x*extent.y*2) \
				or (not generated.is_empty() and generated.size() != extent.x*extent.y):
			return "The starting layer cannot be verified."
		for i: int in shape.size():
			var k := (region.position.y+i/region.size.x)*extent.x+region.position.x+i%region.size.x
			shape[i] = int(flat.decode_u16(k*2) != 0) if not flat.is_empty() else int(generated[k] != 0)
	# Pathological histories can paint the entire crop thousands of times.
	# Cap the synchronous replay at PAINT's bounded capture workload.
	var remaining := int(_bench.paint_editor.MAX_CELLS)
	for stamp: Array in _bench.applied.edits:
		var center := Vector2i(int(stamp[0]),int(stamp[1]))
		var radius := int(stamp[2])
		var rect := Rect2i(center,Vector2i(radius,int(stamp[3]))) if stamp.size()==5 else Rect2i(center,Vector2i.ONE).grow(radius)
		rect = rect.intersection(region)
		if not rect.has_area(): continue
		remaining -= rect.get_area()
		if remaining < 0: return "Too many overlapping stamps here. Choose another area or Flatten first."
		for y: int in range(rect.position.y,rect.end.y):
			for x: int in range(rect.position.x,rect.end.x):
				if stamp.size()==4 and (Vector2i(x,y)-center).length_squared() > radius*radius: continue
				shape[(y-region.position.y)*region.size.x+x-region.position.x] = int(stamp[-1] != 0)
	return "The starting map contains material here. Choose a clear span." if shape.has(1) else ""

func _captured(receipt: Dictionary, proposed: Dictionary) -> void:
	if _capture == 0 or receipt.get("operation_id") != _capture: return
	_capture = 0
	if receipt.status != "completed":
		_refuse(str(receipt.get("reason","Capture refused.")))
		return
	var region: Rect2i = proposed.region
	if receipt.source != proposed.source or receipt.region != region or receipt.materials.size() != region.get_area():
		_refuse("World changed during capture. Preview again.")
		return
	for i: int in receipt.materials.size():
		if receipt.materials[i] != 0:
			_refuse("Material %d at %s. Choose a clear span." % [receipt.materials[i],
				region.position+Vector2i(i%region.size.x,i/region.size.x)])
			return
	var reason := _start_error(region)
	if not reason.is_empty():
		_refuse(reason)
		return
	plan = proposed
	_status("preview","Preview only · %d Wood, two %d-cell Wall piers. One air row lets gravity seat the beam after Enable. Reopen Structures after viewing to place or cancel." % [
		plan.beam.get_area(),plan.left.get_area()])

func cancel() -> void:
	if _token != 0: return
	if _capture != 0:
		_bench.paint_editor.art_context_cancel(_capture)
		_capture = 0
	plan = {}
	_status("cancelled","Preview cancelled. No cells changed.")

func commit() -> bool:
	if _token != 0 or _capture != 0: return false
	for field: SpinBox in _fields:
		if field.get_line_edit().has_focus(): field.apply()
	if plan.is_empty(): return _refuse("Preview this span before placing it.")
	var reason := _guard(plan.region)
	if not reason.is_empty(): return _refuse(reason)
	if plan.source != _bench.paint_editor.art_context_state().source:
		return _refuse("World changed. Preview again.")
	var cells := PackedInt32Array()
	var region: Rect2i = plan.region
	for y: int in range(region.position.y,region.end.y):
		for x: int in range(region.position.x,region.end.x):
			var p := Vector2i(x,y)
			var wood: bool = plan.beam.has_point(p)
			if not wood and not plan.left.has_point(p) and not plan.right.has_point(p): continue
			cells.append(x)
			cells.append(y)
			cells.append(Setup.WOOD if wood else WALL)
	_pending = plan
	plan = {}
	_token = get_instance_id()
	_status("placing","Awaiting PAINT confirmation…")
	# Same planner as commit_cells, with an additional expected-Empty
	# precondition checked at each destination before any native write.
	var empty := PackedInt32Array()
	empty.resize(cells.size()/3)
	var job := {"tool":"Cells","cells":cells,"expected_before":empty,"cells_completion_token":_token}
	if not _bench.paint_editor._begin_plan(job,"Timber span"):
		_pending = {}
		_token = 0
		return _refuse("PAINT refused placement. "+str(_bench.message))
	return true

func _finished(token: int, receipt: Dictionary) -> void:
	if _token == 0 or token != _token: return
	_token = 0
	var built := _pending
	_pending = {}
	var count: int = built.beam.get_area() + 2*built.left.get_area()
	if receipt.status != "completed" or receipt.get("applied",0) != count or not receipt.get("recorded",false):
		_refuse("PAINT confirmed %d of %d cells. %s" % [receipt.get("applied",0),count,
			str(receipt.get("reason","Check Undo or Restore start before continuing."))])
		return
	_status("placed","Placed %d cells · PAINT Undo while paused. Enable and play to seat the beam. Pause, select either pier at %s or %s (%d × %d), then Withdraw Wall." % [
		count,built.left.position,built.right.position,PIER,built.left.size.y])
	last["applied"] = count

func _process(_delta: float) -> void:
	if plan.is_empty(): return
	if not _bench.host.paused or _controller.owns_world() or _bench.paint_editor.art_context_state().source != plan.source:
		plan = {}
		_status("invalidated","World changed. Preview again.")
	else: _ghost.queue_redraw()

func _draw_preview() -> void:
	if plan.is_empty(): return
	var host: Control = _bench.host
	var content: Rect2 = host.view_content_rect()
	if not content.has_area() or host.current_view_size.x <= 0 or host.current_view_size.y <= 0: return
	var magnification := content.size/Vector2(host.current_view_size)
	var offset: Vector2 = content.position - host.presentation_camera_origin()*magnification
	for id: String in ["beam","left","right"]:
		var rect := Rect2(plan[id])
		var box := Rect2(offset + rect.position*magnification,rect.size*magnification).intersection(content)
		if not box.has_area(): continue
		_ghost.draw_rect(box,Color("efab5699") if id == "beam" else Color("78cef799"))
		_ghost.draw_rect(box,Color.WHITE,false,1.0)

func _exit_tree() -> void:
	if is_instance_valid(_ghost): _ghost.queue_free()
