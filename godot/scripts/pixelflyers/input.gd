extends RefCounted
const KEYS := [KEY_W,KEY_UP,KEY_S,KEY_DOWN,KEY_A,KEY_LEFT,KEY_D,KEY_RIGHT,KEY_CTRL,KEY_SPACE,KEY_SHIFT,KEY_F,KEY_Q,KEY_E,KEY_R,KEY_T,KEY_V,KEY_C]
static func held(key: Key) -> bool:
	return Input.is_physical_key_pressed(key)
static func sample(key_reader: Callable = Callable()) -> Dictionary:
	var direction: Callable = key_reader if key_reader.is_valid() else held
	return {"thrust":float(direction.call(KEY_W) or direction.call(KEY_UP))-float(direction.call(KEY_S) or direction.call(KEY_DOWN)),
		"torque":float(direction.call(KEY_D) or direction.call(KEY_RIGHT))-float(direction.call(KEY_A) or direction.call(KEY_LEFT)),
		"trim":float(held(KEY_E))-float(held(KEY_Q)),"pump":held(KEY_CTRL),"unweight":held(KEY_SPACE),
		"brace":held(KEY_SHIFT),"boost":held(KEY_F),"airbrake":held(KEY_R),"flaps":held(KEY_T),
		"dispense":held(KEY_V),"collect":held(KEY_C)}
static func active() -> bool:
	for key: Key in KEYS:
		if held(key): return true
	return false
