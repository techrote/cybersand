extends RefCounted

## Ephemeral review. Nothing here is a paint authority. Keep just the proposed
## writes and their native before IDs, never a reference into World memory.
const History = preload("res://scripts/workbench_paint_editor_history.gd")

var plane := ""
var expected := {}
var spec := {}
var cells := PackedInt32Array()
var identical := 0
var occupied := 0
var skipped := 0
var frame: Control
var shown := false
var error := ""

func clear() -> void:
	if is_instance_valid(frame): frame.clear_material_proof()
	frame = null
	shown = false
	plane = ""
	spec = {}
	cells = PackedInt32Array()
	expected = {}

func refuse(text: String) -> bool:
	error = text
	clear()
	return false

func inspect(controller: Node, plan: Dictionary, blank_only: bool) -> bool:
	clear()
	error = ""
	if not plan.ok: return refuse(plan.error)
	plane = controller.active_layer()
	if plane not in controller.NONPLAY or not controller.wb.host.paused or not controller._edit_ready(plane):
		return refuse("Pause and select a visible, editable scenery plane.")
	expected = controller.authoring_plane_state(plane)
	if not expected.get("paint_allowed",false):
		return refuse(expected.get("error","No permission for this plane."))
	spec = plan
	var before := PackedInt32Array()
	var data: PackedInt32Array = plan.cells
	identical = 0
	occupied = 0
	skipped = 0
	for i: int in range(0,data.size(),3):
		var id: int = controller.layer_owner.material_at(plane,Vector2i(data[i],data[i+1]))
		if id < 0: return refuse("Cannot read this material from the current plane.")
		if id == data[i+2]:
			identical += 1
			continue
		if id != 0:
			if blank_only:
				skipped += 1
				continue
			occupied += 1
		before.append(id)
		cells.append(data[i])
		cells.append(data[i+1])
		cells.append(data[i+2])
	if before.is_empty(): return refuse("Nothing new · %d same · %d filled · %d protected." % [identical,skipped,plan.masked])
	var encoding := History.stamps(cells,controller.presenter.extent)
	if not encoding.accepted: return refuse(encoding.error)
	if expected.authored_rectangles + encoding.stamps.size() > expected.max_rectangles:
		return refuse("That pattern exceeds the plane's rectangle capacity. Choose less detail.")
	if expected.authored_layout_writes + before.size() > expected.max_layout_writes:
		return refuse("That pattern exceeds the plane's authored write budget.")
	expected.before = before
	frame = controller.presenter
	return display(true)

func display(show: bool) -> bool:
	if not is_instance_valid(frame): return refuse("The reviewed plane is no longer present.")
	if show:
		if not frame.show_material_proof(plane,cells): return refuse("Material preview unavailable. Nothing applied.")
	else:
		frame.clear_material_proof()
	shown = show
	return true

func apply(controller: Node) -> bool:
	if not is_instance_valid(frame) or controller.presenter != frame or plane != controller.active_layer():
		return refuse("The target changed. Review the pattern again.")
	frame.clear_material_proof()
	var accepted: bool = controller.apply_material_proof(plane,cells,expected)
	if not accepted: return refuse("Pattern refused · "+str(controller.wb.message))
	clear()
	return true
