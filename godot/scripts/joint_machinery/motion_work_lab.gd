extends "res://scripts/machinery_lab/laboratory.gd"
const MotionRuntime = preload("res://scripts/joint_machinery/motion_work_runtime.gd")

func _ready() -> void:
	_build_ui()
	open_specimen("bulldozer")

func _new_runtime() -> Node:
	return MotionRuntime.new()

func open_specimen(kind: String) -> bool:
	var ok: bool = super.open_specimen(kind)
	if ok and kind == "bulldozer":
		_grade.disabled = true
		_scope.text = "Native motion-work lab · hold tool while driving · actual transfer credit and approximate tool resistance"
		_help.text += "   ·   Esc return to Mechanical Workbench"
	return ok

func _update_hud() -> void:
	super._update_hud()
	if is_instance_valid(runtime) and runtime.active() and current == "bulldozer" and last_error.is_empty():
		var motion: Dictionary = runtime.equipment.refresh_observation().motion_work
		_mechanics.text += "\n\nMOTION-GATED WORK\nActual travel %.2f cells\nProposed / moved %d / %d\nPeak reaction proxy %.2f\nImpulse sum %.3f" % [
			float(motion.observed_forward_travel),int(motion.proposed_cells),int(motion.moved_cells),
			float(motion.peak_proxy_force),float(motion.proxy_impulse_sum)]

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		close_specimen()
		get_tree().change_scene_to_file("res://joint_machinery.tscn")
		get_viewport().set_input_as_handled()
