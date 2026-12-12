extends "res://tests/test_pixelboats_large_world_display.gd"

# Same principal maritime population with only the bounded pressure compactor
# enabled. Adaptive publishers and their transition rules are not admitted.
func _initialize() -> void:
	OS.set_environment("CYBERSAND_RENDER_PENDING_COMPACT","1")
	super._initialize()

func traverse() -> void:
	var compactor := pending_compactor_status()
	if not check(bool(compactor.get("available",false)) and bool(compactor.get("enabled",false)),
		"experimental pending compactor must be implemented and active for this optional fixture"):
		return
	await super.traverse()
