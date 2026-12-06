extends "res://tests/test_pixelboats_large_world_display.gd"

# Same principal maritime population with only the bounded pressure compactor
# enabled. Adaptive publishers and their transition rules are not admitted.
func _initialize() -> void:
	OS.set_environment("CYBERSAND_RENDER_PENDING_COMPACT","1")
	super._initialize()
