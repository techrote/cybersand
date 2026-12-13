extends "res://tests/test_megaflora_app.gd"

# Execute the original ten scene recipes, targets and watchdogs unchanged.
# This adds explicit source/selection custody to their retained qualification.
func identity() -> Dictionary:
	var observed: Dictionary = super.identity()
	observed.selected_scenes = OS.get_environment("MEGAFLORA_APP_SCENES")
	observed.legacy_convergence_app_sha256 = FileAccess.get_sha256("res://tests/test_material_convergence_legacy_app.gd")
	return observed
