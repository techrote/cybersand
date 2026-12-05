extends "res://tests/test_megaflora_app.gd"

const LivingStarts = preload("res://scripts/living_landscapes_006.gd")

func identity() -> Dictionary:
	var observed: Dictionary = super.identity()
	observed.living_landscapes_006_sha256 = FileAccess.get_sha256("res://scripts/living_landscapes_006.gd")
	observed.living_landscapes_006_app_sha256 = FileAccess.get_sha256("res://tests/test_living_landscapes_006_app.gd")
	return observed

func scene_entries() -> Array:
	return LivingStarts.descriptions()

func expected_scene_count() -> int:
	return 8

func megaflora_play_target(id: String) -> int:
	return 4096 if id in ["megaflora006-redwood-valley","megaflora006-redwood-ravine"] else 2048

func megaflora_play_timeout(id: String) -> int:
	return 1200 if id in ["megaflora006-redwood-valley","megaflora006-redwood-ravine"] else 600
