extends RefCounted

# Copies for the Workbench only. RIG_IDS and the stock selections stay stable.
const NAMES := {
	"cw_pure":"Pure Rope", "cw_sidejet":"Sidejet", "cw_hauler":"Hotkey Hauler",
	"cw_winchbug":"Winchbug · salvage", "cw_trihex":"Trihex",
}
const NOTES := {
	"cw_pure":"Pump with A/D on a taut line. Release at the bottom for distance.",
	"cw_sidejet":"Tap Q/E for screen-relative lateral bursts. One shared reserve.",
	"cw_hauler":"Fast take-up. Hold S on a deck to brake the light chassis.",
	"cw_trihex":"W coils or bursts, S grips a nearby lip with one foot.",
	"cw_winchbug":"Ballasted winch with gripping shoes. Hold S to brace on the ground.",
}

static func definition(model: String, stock: Script) -> Dictionary:
	if model == "cw_trihex":
		return preload("res://scripts/cableworks_trihex.gd").definition(stock.entry(&"scrabbler"))
	var heavy := model == "cw_winchbug"
	var data: Dictionary = stock.entry(&"winchbug" if heavy else &"swinger")
	if heavy:
		# Stock Winchbug uses the same light geometry as Swinger. Keep its
		# hook linkage but spread its feet, lower its gearing and ballast it.
		for part: Dictionary in data.parts:
			part.mass *= 4.0
			if part.role == "foot":
				part.offset.x *= 1.34
				part.size.x += 2
				part.friction = 1.55
		data.parts[0].size.x = 10.0
		for joint: Dictionary in data.joints:
			if joint.role == "leg":
				joint.anchor.x *= 1.34
				joint.max_force *= 4.0
		data.profile.speed = 19.0
		data.bounds = data.bounds.grow_individual(3,0,3,0.2)
	data.id = StringName(model)
	data.name = NAMES[model]
	data.description = NOTES[model]
	data.controls = "Mouse aim · Space hold · X/Z reel · M tool · T cycle. " + NOTES[model]
	return data
