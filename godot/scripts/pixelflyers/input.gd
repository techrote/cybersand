extends RefCounted
const KEYS := [KEY_W,KEY_UP,KEY_S,KEY_DOWN,KEY_A,KEY_LEFT,KEY_D,KEY_RIGHT,KEY_CTRL,KEY_SPACE,KEY_SHIFT,KEY_F,KEY_Q,KEY_E,KEY_R,KEY_T,KEY_V,KEY_C]
static func held(key: Key) -> bool:
	return Input.is_physical_key_pressed(key)
static func sample() -> Dictionary:
	return {"thrust":float(held(KEY_W) or held(KEY_UP))-float(held(KEY_S) or held(KEY_DOWN)),
		"torque":float(held(KEY_D) or held(KEY_RIGHT))-float(held(KEY_A) or held(KEY_LEFT)),
		"trim":float(held(KEY_E))-float(held(KEY_Q)),"pump":held(KEY_CTRL),"unweight":held(KEY_SPACE),
		"brace":held(KEY_SHIFT),"boost":held(KEY_F),"airbrake":held(KEY_R),"flaps":held(KEY_T),
		"dispense":held(KEY_V),"collect":held(KEY_C)}
static func active() -> bool:
	for key: Key in KEYS:
		if held(key): return true
	return false
