extends "res://scripts/pixeltanks/pixeltanks_physics_bridge.gd"

func _init() -> void:
	production_owned_requested = "--rapier-production-owned" in OS.get_cmdline_user_args()
