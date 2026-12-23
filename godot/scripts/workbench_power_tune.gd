extends RefCounted

## Optional overpowered setups. An actor opts in through its own saved options
## ("tune":"hot"); without that key every machine keeps its stock definition,
## byte for byte. Nothing here is global and no catalogue entry changes.
##
## Each number does one job. Grip, engine, brakes, deck friction and weight are
## separate, so more shove never quietly means more hold. Weight matters most:
## loose rubble weighs one per cell, so a stock three unit hull cannot move it.
const HOT := "hot"

## Tracked hulls. The definition keys replace the stock ones; "throttle" shapes
## how long a held key takes to become full power.
const TRACKS := {
	"pixeltank_scout_virtual": {
		"definition": {
			"chassis_mass":80.0, "spring_stiffness":1900.0, "spring_damping":100.0, "damping_scale":2.8, "ballast_capacity":16.0,
			"traction":2.0,          # Track bite: holds 2 g of push, on slopes and rubble alike.
			"drive_force":25800.0,   # Engine: just past the bite, so flooring it always lifts the nose.
			"target_speed":132.0, "drive_response":20.0, "drive_slew":1000.0,
			"brake_force":25000.0, "brake_power":5000000.0, "brake_response":30.0,
			"deck_friction":0.8},    # Cargo only. Holds a level or gently climbing load, not a launch.
		"throttle": {"crawl":0.10, "cruise":0.34, "crawl_time":0.35, "cruise_time":1.0, "shove_time":0.22,
			"gentle":34.0, "hard":900.0, "coast":0.10},
		"line":{"tether_max_force":26000.0, "tether_break_force":60000.0}, # Winch: V hooks and lets go, Z and X reel.
		"air":26.0, "righting":44.0},
	# Two hulls and one hinge: it bends over what the Scout has to climb. Its way
	# to overdo it is length: the back half keeps coming when the front stops.
	"pixeltank_centipede_virtual": {
		"definition": {
			"chassis_mass":46.0, "spring_stiffness":1115.0, "spring_damping":100.0, "damping_scale":1.65, "ballast_capacity":5.0,
			"traction":2.0, "drive_force":13800.0,
			"target_speed":112.0, "drive_response":20.0, "drive_slew":850.0,
			"brake_force":12600.0, "brake_power":2800000.0, "brake_response":28.0,
			"deck_friction":0.62},
		"throttle": {"crawl":0.12, "cruise":0.38, "crawl_time":0.35, "cruise_time":1.0, "shove_time":0.3,
			"gentle":34.0, "hard":700.0, "coast":0.10},
		"air":24.0, "righting":40.0}}

## Articulated rigs. "mass" scales every part and the joints that carry it, so a
## heavier machine moves the same way and hits far harder.
const RIGS := {
	"gyrocrate": {"mass":40.0, "friction":0.9, "profile":{"speed":70.0, "accel":240.0, "jump":95.0, "gyro":60.0, "damping":1.0},
		"flywheel":{"spin_up":0.62, "spin_down":0.34, "grind":1.5, "force":2400.0, "speed":112.0}},
	"stuntbuggy": {"mass":10.0, "profile":{"speed":160.0}, "throttle":{"crawl":0.12, "cruise":0.42, "crawl_time":0.2, "cruise_time":0.8, "shove_time":0.2,
			"gentle":90.0, "hard":560.0, "coast":0.0},
		"vehicle":{"brake":1000.0, "climb":620.0, "face":120.0, "hop":92.0, "lift":15.0, "lean":6.5, "lean_accel":92.0}},
	"trialsbike": {"mass":10.0, "profile":{"speed":130.0}, "throttle":{"crawl":0.12, "cruise":0.36, "crawl_time":0.2, "cruise_time":0.9, "shove_time":0.16,
			"gentle":80.0, "hard":640.0, "coast":0.0},
		"vehicle":{"brake":1100.0, "climb":620.0, "face":130.0, "hop":34.0, "preload":74.0, "lift":19.0, "lean":7.5, "lean_accel":98.0, "flip":13.0}},
	"acrobat": {"mass":6.0, "profile":{"speed":150.0, "accel":900.0, "jump":104.0}},
	"arcadelander": {"mass":8.0, "profile":{"thrust":880.0, "speed":260.0}},
	"jetbarrel": {"mass":30.0, "profile":{"thrust":1050.0, "speed":230.0}},
	"winchbug": {"mass":38.0, "profile":{"speed":34.0, "accel":420.0}, "winch":{"reel":70.0, "pull":900.0}},
	"magpie": {"mass":20.0, "profile":{"speed":60.0, "accel":620.0, "jump":100.0}},
	"bellows": {"mass":20.0, "profile":{"speed":60.0, "accel":520.0, "jump":100.0}, "blast":2.2},
	"springjack": {"mass":14.0, "profile":{"speed":56.0, "accel":520.0, "jump":88.0}, "pogo":1.35},
	"skatesail": {"mass":10.0, "profile":{"speed":170.0, "accel":420.0, "jump":84.0}}}


static func offers(model: String) -> bool:
	return TRACKS.has(model) or RIGS.has(model)


static func valid(model: String, value: Variant) -> bool:
	return value is String and value == HOT and offers(model)


## The tuned copy of an already validated stock definition.
static func applied(definition: Dictionary) -> Dictionary:
	var model := str(definition.get("id",""))
	var result := definition.duplicate(true)
	if TRACKS.has(model):
		var row: Dictionary = TRACKS[model]
		result.vehicle.merge(row.definition,true)
		for part: Dictionary in result.parts: if str(part.id) in ["chassis","rear_chassis"]: part.mass = float(row.definition.chassis_mass)
		if row.has("line"):
			# A line and its drum add no body, joint or mask, only the winch.
			var tool: Dictionary = preload("res://scripts/pixeltanks/pixeltanks_equipment.gd").default_spec("none")
			tool.merge(row.line,true)
			tool.merge({"gravity":float(result.vehicle.gravity),"tool_enabled":false},true)
			result["tracked_equipment"] = tool
		result.vehicle["tune"] = {"throttle":row.throttle,"air":row.air,"righting":row.righting}
	elif RIGS.has(model):
		var row: Dictionary = RIGS[model]
		var heavier := float(row.mass)
		for part: Dictionary in result.parts:
			part.mass = float(part.mass)*heavier
			if row.has("friction"): part.friction = float(row.friction)
		for joint: Dictionary in result.joints:
			joint["max_force"] = minf(float(joint.get("max_force",180.0))*heavier,5000.0)
			joint["stiffness"] = minf(float(joint.get("stiffness",45.0))*heavier,800.0)
			if joint.has("damping"): joint.damping = float(joint.damping)*heavier
		result.profile.merge(row.profile,true)
		result.profile["tune"] = row
	return result


## One held key is a whole throttle. It gives a slow crawl at once, eases up to a
## cruise, and only a deliberate long hold reaches the shove. Letting go resets
## it. Moving machines start from their present speed, so feathering is smooth.
class Throttle extends RefCounted:
	var held := 0.0
	var way := 0.0
	var _law: Dictionary

	func _init(law: Dictionary) -> void: _law = law

	## Returns {drive, slew, brake, heat}. heat reaches 1 as the shove begins.
	func step(axis: float, along: float, top: float, gentle: bool, delta: float) -> Dictionary:
		if absf(axis) < 0.05:
			held = 0.0
			way = 0.0
			return {"drive":0.0,"slew":_law.hard,"brake":_law.coast,"heat":0.0}
		if signf(axis) != way:
			way = signf(axis)
			held = 0.0
		# Asking to go back while still rolling forward is a brake first.
		if along*way < -9.0: return {"drive":0.0,"slew":_law.hard,"brake":0.8,"heat":0.0}
		held += delta
		var early := lerpf(_law.crawl,_law.cruise,smoothstep(_law.crawl_time,_law.cruise_time,held))
		var shove := 0.0 if gentle else smoothstep(_law.cruise_time,_law.cruise_time+_law.shove_time,held)
		if gentle: early = minf(early,_law.crawl*1.6)
		var rolling := clampf(along*way/top,0.0,_law.cruise if not gentle else _law.crawl*1.6)
		var demand := lerpf(maxf(early,rolling),1.0,shove)*absf(axis)
		return {"drive":demand*way,"slew":lerpf(_law.gentle,_law.hard,shove),"brake":0.0,
			"heat":0.0 if gentle else clampf(held/float(_law.cruise_time),0.0,1.0)+shove}
