extends RefCounted
## What the night shift drives past. Midnight in the west, sunrise in the east.
const Kit = preload("res://scripts/depth/strata_map_kit.gd")
const Profiles = preload("res://scripts/depth/strata_optical_profiles.gd")


static func furnish(kit: Kit) -> void:
	pass


static func light(document: Dictionary) -> Dictionary:
	document.presentation.enabled = true
	document.presentation.fog_strength = 0.2
	return Kit.Layers.with_optics(document, Profiles.configuration("architectural"))
