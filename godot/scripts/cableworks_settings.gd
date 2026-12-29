extends RefCounted

# The rig, the action validator and the Workbench controls share these bounds.
# Reel in cells/s, pump in cells/s². Cast is the miss recovery time, rehook
# the release-to-catch delay, both in seconds. Jet and boost are changes in
# speed in cells/s, reserve in shots, recharge in shots/s. Gyro and grab
# multiply the tripod's bounded motors.
const QUICK := ["cw_pure", "cw_sidejet", "cw_hauler"]
const IDS := ["cw_pure", "cw_sidejet", "cw_hauler", "cw_winchbug", "cw_trihex"]
const BOUNDS := {
	"reel": Vector2(8, 110), "pump": Vector2(0, 480),
	"cast": Vector2(0, 0.5), "rehook": Vector2(0, 0.5),
	"jet": Vector2(5, 95), "reserve": Vector2(1, 8), "recharge": Vector2(0, 4),
	"boost": Vector2(5, 95), "gyro": Vector2(0, 3), "grab": Vector2(0.1, 3)
}


static func settings(profile: String) -> Dictionary:
	var result := {"reel": 48.0, "pump": 225.0, "cast": 0.05, "rehook": 0.033,
		"jet": 32.0, "reserve": 3.0, "recharge": 0.85,
		"boost": 36.0, "gyro": 1.0, "grab": 1.0}
	match profile:
		"cw_sidejet":
			result.pump = 0.0
		"cw_hauler":
			result.reel = 65.0
			result.pump = 100.0
		"cw_winchbug":
			result.reel = 38.0
			result.pump = 48.0
		"cw_trihex":
			result.reel = 42.0
			result.pump = 75.0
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
