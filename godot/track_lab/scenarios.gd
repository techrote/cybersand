extends RefCounted
const Terrain = preload("res://track_lab/terrain.gd")

static func cases(suite: String = "full") -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var courses: Array = ["flat","step","drop","wall"] if suite == "smoke" else Terrain.COURSES.duplicate()
	for course: String in courses: result.append(_case(course,course,"drive",900))
	if suite == "smoke": return result
	result.append(_case("micro_position","flat","micro",600))
	for extra: Array in [["crawl","crawl",900],["forward_brake_reverse","reverse",1080],["rapid_throttle","rapid",900],["disturbance_recovery","disturb",900],["sleep_wake","sleep",1500]]:
		result.append(_case(extra[0],"flat",extra[1],extra[2]))
	var hill: Dictionary = _case("hill_hold_descent","gentle_slope","hold",900)
	hill.overrides = {"spawn":Vector2(270,126)}
	result.append(hill)
	for ground: String in ["step","rubble","bumps","ditch","drop"]:
		var trial: Dictionary = _case("beveled_"+ground,ground,"drive",900)
		trial.overrides = {"nose_bevel":4.0}
		result.append(trial)
	for material: String in Terrain.MATERIALS:
		if material == "rock": continue
		var trial: Dictionary = _case("traction_"+material,"flat","drive",900)
		trial.material = material
		result.append(trial)
	for damage: String in ["lost_wheel","damaged_suspension","thrown_track","reduced_traction"]:
		var trial: Dictionary = _case(damage,"bumps","drive",900)
		trial.damage = damage
		trial.damage_tick = 300
		result.append(trial)
	for tuning: Dictionary in [{"id":"soft_spring","spring_rate":66.0},{"id":"stiff_spring","spring_rate":176.0},{"id":"low_damping","damping":8.0},{"id":"high_damping","damping":28.8},{"id":"short_travel","travel":5.0,"rest_length":3.5},{"id":"long_travel","travel":15.0}]:
		var trial: Dictionary = _case(str(tuning.id),"bumps","drive",900)
		trial.overrides = tuning.duplicate()
		trial.overrides.erase("id")
		result.append(trial)
	return result

static func command(profile: String, tick: int) -> Dictionary:
	var drive: float = 0.8
	var brake: float = 0.0
	match profile:
		"crawl": drive = 0.04
		"micro":
			# Two 0.2-second pulses separated by a held stop. Cell units stay explicit.
			drive = 0.02 if tick >= 120 and tick < 132 else (-0.02 if tick >= 300 and tick < 312 else 0.0)
			brake = 1.0 if drive == 0.0 else 0.0
		"reverse":
			drive = 0.8 if tick < 360 else (-0.8 if tick >= 540 and tick < 900 else 0.0)
			brake = 1.0 if (tick >= 360 and tick < 540) or tick >= 900 else 0.0
		"rapid": drive = [1.0,-1.0,0.15,0.0][(tick / 90) % 4]
		"hold":
			drive = 0.2 if tick < 180 else (-0.2 if tick >= 540 else 0.0)
			brake = 1.0 if tick >= 180 and tick < 540 else 0.0
		"sleep": drive = 0.0 if tick < 1200 else 0.8
		"disturb": drive = 0.35
	return {"left":drive,"right":drive,"brake":brake}

static func schedule(profile: String, ticks: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var previous: Dictionary = {}
	for tick: int in range(ticks):
		var current: Dictionary = command(profile,tick)
		if current != previous:
			result.append({"tick":tick,"command":current})
			previous = current
	return result

## Non-control inputs share one source between the campaign and graphical scene.
## Positive Y is downward in the side-profile fixture.
static func event(profile: String, tick: int) -> Dictionary:
	if profile == "disturb" and tick == 300:
		return {"impulse":Vector2(0,180),"spin":300.0}
	return {}

static func events(profile: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if profile == "disturb":
		var disturbance: Dictionary = event(profile,300)
		disturbance["at_tick"] = 300
		result.append(disturbance)
	return result

static func _case(id: String, course: String, profile: String, ticks: int) -> Dictionary:
	return {"id":id,"course":course,"profile":profile,"ticks":ticks,"settle_ticks":180,"material":"rock","overrides":{},"damage":"","damage_tick":-1}
