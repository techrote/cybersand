extends "res://scripts/machinery_lab/machinery_runtime.gd"
const MotionEquipment = preload("res://scripts/joint_machinery/motion_work_equipment.gd")

func _create_equipment() -> Node2D:
	return MotionEquipment.new()

func _create_continuation_candidate() -> Node:
	return get_script().new()
