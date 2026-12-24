extends "res://tests/test_megaflora_app.gd"

const RenaissanceStarts = preload("res://scripts/megaflora002_starts.gd")
const CasePart = preload("res://tests/support/case_part.gd")

func identity() -> Dictionary:
	var observed: Dictionary = super.identity()
	for name: String in ["megaflora002_starts.gd","megaflora002_woody_starts.gd", "megaflora002_colony_starts.gd","megaflora002_fungal_starts.gd"]:
		observed[name] = FileAccess.get_sha256("res://scripts/"+name)
	observed.megaflora002_app_sha256 = FileAccess.get_sha256("res://tests/test_megaflora002_app.gd")
	observed.selected_scenes = OS.get_environment("MEGAFLORA_APP_SCENES")
	observed.case_part = str(CasePart.selection())
	return observed

func scene_entries() -> Array:
	var all: Array = RenaissanceStarts.descriptions()
	var requested := OS.get_environment("MEGAFLORA_APP_SCENES")
	if requested.is_empty(): return CasePart.of(all)
	if requested == "authoring-only": return []
	var selected: Array = []
	for id: String in requested.split(",",false):
		var found := false
		for row: Dictionary in all:
			if str(row.id) == id:
				selected.append(row)
				found = true
		check(found,"requested landscape exists: "+id)
	return selected

func expected_scene_count() -> int:
	var requested := OS.get_environment("MEGAFLORA_APP_SCENES")
	if requested.is_empty(): return CasePart.of(range(13)).size()
	return 0 if requested == "authoring-only" else requested.split(",",false).size()

func megaflora_play_target(id: String) -> int:
	if id in ["megaflora002-redwood-forest","megaflora002-tree-sanctuary","megaflora002-temperate-woodland","megaflora002-tropical-megaforest"]: return 4096
	if id == "megaflora002-megatransect": return 2048
	return 2048

func megaflora_play_timeout(id: String) -> int:
	# These are bounded capture watchdogs, not throughput acceptance criteria.
	# Retain the full measured tick window and every frame/semantic timing.
	if id == "megaflora002-megatransect": return 1200
	return 600 if megaflora_play_target(id) == 4096 else 480
