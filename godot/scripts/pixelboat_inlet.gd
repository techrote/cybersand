extends RefCounted

# Launch-only surface-boat review. These are ordinary authored controls.
# No added righting force or position correction, no water-solver changes.
const Boat = preload("res://scripts/pixelboat_profile.gd")
const Config = preload("res://scripts/pixelboats_config.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const PUSH := "workbench_wave_body_push_by_mass"
const SURFACE := ["inlet","flotation","wave_tank","impacts","current_channel","overtopping","mechanical_basin","wave_lab","channel_run"]
# Heave seconds, pitch seconds, bow-rise gain, thrust multiplier, throttle slew.
const TRIM := {
	"pixelboat_motor":      [0.60,0.10,1.50,1.30,3.40],
	"pixelboat_skiff":      [0.65,0.10,1.30,1.20,3.80],
	"pixelboat_hydrocraft": [0.55,0.10,1.25,1.15,3.60],
	"pixelboat_rescue":     [0.60,0.10,1.25,1.15,3.50],
	"pixelboat_survey":     [0.50,0.10,1.40,1.20,3.30],
	"pixelboat_tug":        [0.80,0.15,1.10,1.10,2.80],
	"pixelboat_platform":   [0.60,0.10,1.30,1.20,2.75],
	"pixelboat_barge":      [0.60,0.10,1.30,1.15,2.70],
	"pixelboat_flood_test": [0.60,0.10,1.10,1.40,2.80],
}

static func launch(args: PackedStringArray, trial: bool) -> Dictionary:
	if "--pixelboats" not in args or "--pixelboats-expedition" in args: return {}
	var hull := ""
	for arg: String in args:
		if arg.begins_with("--boat-hull="):
			var value := arg.trim_prefix("--boat-hull=")
			if not hull.is_empty() or StringName(value) not in Boat.IDS:
				return {"error":"Select one known PixelBoats hull."}
			hull = value
	if not trial and hull.is_empty() and "--boat-harbour" not in args: return {}
	return {"harbour":"--boat-harbour" in args,"trial":trial,"model":StringName(hull)}

static func options(feel: String, model: StringName, trial: bool) -> Dictionary:
	var profile := Config.item(Config.FEELS,feel)
	var value := Setup.DEFAULT_OPTIONS.duplicate(true)
	value.mass_multiplier = profile.get("mass",1.0)
	value.inertia_multiplier = profile.get("inertia",1.0)
	value["hydromechanics"] = Boat.hydro_defaults(model)
	value.hydromechanics.drag = profile.get("drag",1.0)
	value.hydromechanics.slam = profile.get("slam",1.0)
	value["boat"] = Boat.definition(model).get("boat",Boat.boat_defaults()).duplicate(true)
	value.boat.thrust_multiplier = profile.get("thrust",1.0)
	if trial and TRIM.has(str(model)):
		var trim: Array = TRIM[str(model)]
		value["flotation_damping"] = trim[0]
		value["flotation_pitch_damping"] = trim[1]
		value.boat.thrust_pitch = trim[2]
		value.boat.thrust_multiplier *= trim[3]
		value.boat.throttle_slew = trim[4]
		# These shallow sterns ventilated during sustained reverse. Use
		# actual movable ballast, leaving dry propulsors powerless.
		if str(model) in ["pixelboat_survey","pixelboat_rescue","pixelboat_hydrocraft"]:
			value.boat.ballast = 0.4
			value.boat.trim = -0.8
	return value
