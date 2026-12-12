extends "res://tests/test_pixelboats_large_world_display.gd"

# Retain the original principal display population with its historical switch
# as an adverse control: the accepted Q9 worker must not reactivate the retired
# compactor. Its complete actual current publication route still runs below.
func _initialize() -> void:
	OS.set_environment("CYBERSAND_RENDER_PENDING_COMPACT","1")
	super._initialize()

func traverse() -> void:
	var compactor := pending_compactor_status()
	if not check(not bool(compactor.get("available",false)),
		"historical compactor switch cannot reactivate rejected production machinery"):
		return
	await super.traverse()
