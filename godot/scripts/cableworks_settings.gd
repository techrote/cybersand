extends RefCounted

# The rig, the action validator and the Workbench controls share these bounds.
# Reel in cells/s, pump in cells/s². Cast is the miss recovery time, rehook
# the release-to-catch delay, both in seconds. Jet and boost are changes in
# speed in cells/s, reserve in shots, recharge in shots/s. Gyro and grab
# multiply the tripod's bounded motors.
const QUICK := ["cw_pure", "cw_sidejet", "cw_hauler"]
const IDS := ["cw_pure", "cw_sidejet", "cw_hauler", "cw_winchbug", "cw_trihex"]
const BOUNDS := {
	"reach": Vector2(48,160), "stiffness": Vector2(5,32), "damping": Vector2(0.2,1.8),
	"response": Vector2(8,60), "buffer": Vector2(0,0.18), "unwrap": Vector2(0,0.1),
	"assist": Vector2(0,12), "winch": Vector2(300,2200), "brake": Vector2(100,1800),
	"traction": Vector2(0,1), "leap": Vector2(45,100), "seek": Vector2(0.05,0.5),
	"aggression": Vector2(0,2.5), "burn": Vector2(0.05,0.2), "twist": Vector2(0,2.5),
	"lead": Vector2(0,1.5), "reel": Vector2(8, 110), "pump": Vector2(0, 480),
	"cast": Vector2(0, 0.5), "rehook": Vector2(0, 0.5),
	"jet": Vector2(5, 95), "reserve": Vector2(1, 8), "recharge": Vector2(0, 4),
	"boost": Vector2(5, 95), "gyro": Vector2(0, 3), "grab": Vector2(0.1, 3)
}


# This list also reserves names in the v1 library. Keep it stable so a later
# built-in cannot invalidate an existing library with a matching user name.
static func presets(profile: String) -> Array[String]:
	var names: Array[String] = ["Free", "Physical", "Catch assist"]
	if profile == "cw_sidejet": names.append_array(["Blended", "Jet only", "Overdrive"])
	return names


static func lab_presets(profile: String) -> Array[String]:
	var names := presets(profile)
	match profile:
		"cw_pure": names.append("Tight turns")
		"cw_hauler","cw_winchbug": names.append("Steady lift")
		"cw_trihex": names.append("Roll")
	return names


static func settings(profile: String) -> Dictionary:
	return preset(profile,"Free")


static func preset(profile: String, label: String) -> Dictionary:
	# Physical is the 9d5e43b tuning reference. The current geometry and
	# input validation apply to every preset, including this one.
	var heavy := profile == "cw_winchbug"
	var hauler := profile == "cw_hauler"
	var result := {
		"reach":96.0,"stiffness":13.0,"damping":1.0,"response":28.0,"assist":0.0,
		"buffer":0.085,"unwrap":0.0,"lead":0.0,"cast":0.05,"rehook":0.033,
		"winch":1120.0 if heavy or hauler else 860.0,"brake":850.0 if heavy else 420.0,
		"traction":0.0,"leap":86.0,"seek":0.18,"aggression":1.0,"twist":1.0,"burn":0.095,
		"reel":48.0,"pump":225.0,"jet":32.0,"reserve":3.0,"recharge":0.85,
		"boost":36.0,"gyro":1.0,"grab":1.0}
	match profile:
		"cw_sidejet": result.pump = 0.0
		"cw_hauler": result.merge({"reel":65.0,"pump":100.0},true)
		"cw_winchbug": result.merge({"reel":38.0,"pump":48.0},true)
		"cw_trihex": result.merge({"reel":42.0,"pump":75.0},true)
	if label == "Physical": return result
	result.merge({"reach":112.0,"stiffness":21.0,"response":40.0,"damping":0.91,
		"cast":0.033,"rehook":0.016,"buffer":0.10,"unwrap":0.018,"lead":1.0,
		"reel":69.0,"pump":315.0,"winch":1150.0},true)
	match profile:
		"cw_sidejet":
			result.merge({"pump":0.0,"jet":41.0,"recharge":1.10},true)
			match label:
				"Blended": result.pump = 165.0
				"Jet only": result.jet = 32.0
				"Overdrive": result.merge({"jet":75.0,"recharge":1.65},true)
		"cw_hauler":
			result.merge({"reel":91.0,"pump":118.0,"brake":620.0,"traction":0.35,"winch":1450.0},true)
		"cw_winchbug":
			result.merge({"reel":54.0,"pump":60.0,"brake":1380.0,"traction":0.94,"winch":1920.0},true)
		"cw_trihex":
			result.merge({"reel":58.0,"pump":120.0,"leap":90.0,"boost":40.0,
				"aggression":1.4,"seek":0.24,"twist":1.18,"burn":0.105,"gyro":0.9},true)
	if label == "Catch assist":
		result.merge({"assist":6.0,"buffer":0.13},true)
	elif label == "Tight turns" and profile == "cw_pure":
		# Short, quick transfers underneath a lip. Moderate pump gives more
		# time to reverse, and a clear line sheds its last corner immediately.
		result.merge({"reach":76.0,"reel":87.0,"pump":235.0,"cast":0.016,
			"rehook":0.0,"unwrap":0.0,"buffer":0.125,"lead":0.55},true)
	elif label == "Steady lift" and (hauler or heavy):
		# Trade take-up speed for finer control as a load clears the deck.
		# The heavy chassis keeps its own traction and downward gearing.
		result.merge({"reel":32.0 if hauler else 26.0,"stiffness":16.0,
			"response":24.0,"damping":1.25,"pump":45.0 if hauler else 20.0,
			"brake":760.0 if hauler else 1500.0},true)
	elif label == "Roll" and profile == "cw_trihex":
		# Less vertical commitment, more room for angular momentum to carry
		# the chassis around a planted claw. Purchase still requires contact.
		result.merge({"leap":64.0,"boost":28.0,"burn":0.075,"gyro":0.35,
			"twist":1.75,"seek":0.32,"grab":1.25,"aggression":1.05},true)
	return result


static func valid(overrides: Variant) -> bool:
	if not overrides is Dictionary or overrides.size() > BOUNDS.size():
		return false
	for key: Variant in overrides:
		if not key is String or not BOUNDS.has(key):
			return false
		var value: Variant = overrides[key]
		if typeof(value) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(value) \
				or value < BOUNDS[key].x or value > BOUNDS[key].y:
			return false
	return true


static func resolve(profile: String, action: Dictionary) -> Dictionary:
	var result := settings(profile)
	if action.has("cw_tuning") and valid(action.cw_tuning):
		result.merge(action.cw_tuning, true)
	return result
