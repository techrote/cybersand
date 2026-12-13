extends "res://scripts/workbench_physics_bridge.gd"

# Explicit route selection for the isolated donor qualification. The donor's
# mechanical routines and their existing assertions remain unchanged.
func _init() -> void:
	production_owned_requested = "--rapier-production-owned" in OS.get_cmdline_user_args()
