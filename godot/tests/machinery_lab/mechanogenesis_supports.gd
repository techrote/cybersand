extends "res://tests/pixeltanks/equipment_outriggers.gd"

# Run every original loaded-floor/support-removal assertion against the new
# ordinary machinery owner. The inherited specimen, thresholds and terminal
# result remain unchanged; only its explicit equipment factory is replaced.
const MachineryEquipment = preload("res://scripts/machinery_lab/equipment.gd")

func _create_equipment() -> Node2D:
	return MachineryEquipment.new()
