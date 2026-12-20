extends RefCounted

# Namespaced because "scout" already identifies a different Workbench actor.
const ID := "pixeltank_scout"
const Definitions = preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")

static func definition() -> Dictionary:
	var spec := Definitions.entry("scout", "sampled")
	var size: Vector2 = spec.chassis_size
	return {"id":ID, "name":"Scout crawler", "description":"Light crawler with four sampled suspension stations.",
		"controls":"A/D drive · hold S to brake. Place above a hard surface.",
		"limitations":["One solid chassis. Sampled rollers are not collision bodies.",
			"Hard contacts only. No granular bearing, equipment or amphibious drive."],
		"equipment_preparation":"none", "bounds":Rect2(-size * 0.5, size),
		"profile":{"movement":"sampled tracks", "gravity":spec.gravity}, "vehicle":spec,
		"parts":[{"id":"chassis", "offset":Vector2.ZERO, "size":size, "mass":spec.chassis_mass,
			"shape":"rectangle", "color":spec.tint}], "joints":[], "mounts":[]}
