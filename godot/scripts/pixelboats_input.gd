extends RefCounted

# Vessel controls share the ordinary Workbench input lease and cancellation.
# Momentary gravity modifiers are sampled states; equipment uses queued edges.
const HELD: Array[String] = ["pump","unweight","brace","recover"]
const EDGES: Array[String] = ["anchor","ballast","kick","drop","drogue","bilge","tow"]
const BUTTONS: Array[String] = ["pump","unweight","brace","anchor","ballast","kick","drop","drogue","bilge","recover","tow"]
const BINDINGS: Dictionary = {"pump":KEY_CTRL,"unweight":KEY_SPACE,"brace":KEY_SHIFT,
	"anchor":KEY_X,"ballast":KEY_B,"kick":KEY_F,"drop":KEY_G,"drogue":KEY_C,"bilge":KEY_V,"recover":KEY_H,"tow":KEY_T}
const KEYS: Array[int] = [KEY_W,KEY_A,KEY_S,KEY_D,KEY_UP,KEY_LEFT,KEY_DOWN,KEY_RIGHT,
	KEY_Q,KEY_E,KEY_CTRL,KEY_SPACE,KEY_SHIFT,KEY_X,KEY_B,KEY_F,KEY_G,KEY_C,KEY_V,KEY_H,KEY_T,KEY_Z,KEY_Y]

static func normalized(value: Variant) -> Dictionary:
	if not value is Dictionary: return {}
	var result: Dictionary = {}
	for key: String in BUTTONS: result[key] = false
	for key: Variant in value:
		if not (key is String or key is StringName) or str(key) not in BUTTONS or not value[key] is bool: return {}
		result[str(key)] = value[key]
	return result

static func from_state(keys: Dictionary, base: Dictionary = {}) -> Dictionary:
	var result: Dictionary = base.duplicate(true) if not base.is_empty() else CyberPlayerPlaygroundInput.from_state(keys)
	# Digital thrust and steering are independent boat actuators. Override only
	# axes claimed by keyboard input; preserve untouched analogue/base axes.
	var movement: Vector2=result.get("move",Vector2.ZERO)
	var left: bool=bool(keys.get(KEY_A,false)) or bool(keys.get(KEY_LEFT,false))
	var right: bool=bool(keys.get(KEY_D,false)) or bool(keys.get(KEY_RIGHT,false))
	var forward: bool=bool(keys.get(KEY_W,false)) or bool(keys.get(KEY_UP,false))
	var reverse: bool=bool(keys.get(KEY_S,false)) or bool(keys.get(KEY_DOWN,false))
	if left or right: movement.x=int(right)-int(left)
	if forward or reverse: movement.y=int(reverse)-int(forward)
	result.move=movement
	var boat := normalized({})
	for key: String in BINDINGS: boat[key] = bool(keys.get(BINDINGS[key],false))
	# Preserve the existing gamepad's face-button access to these capabilities.
	boat.unweight = boat.unweight or bool(result.get("primary",false))
	boat.brace = boat.brace or bool(result.get("secondary",false))
	boat.drogue = boat.drogue or bool(result.get("auxiliary",false))
	result.primary = false
	result.secondary = false
	result.auxiliary = false
	# X keeps its established anchor binding. Ctrl+Z / Ctrl+Y still belong to
	# Workbench history; sample() suppresses every vessel actuator for the chord.
	result.reel = float(bool(keys.get(KEY_Y,false)))-float(bool(keys.get(KEY_Z,false)))
	result.boat = boat
	return result

static func sample(base: Dictionary = {}, key_reader: Callable = Callable()) -> Dictionary:
	var keys: Dictionary = {}
	for key: int in KEYS: keys[key] = bool(key_reader.call(key)) if key_reader.is_valid() else (Input.is_physical_key_pressed(key) or Input.is_key_pressed(key))
	# Authoring shortcuts retain priority even while a vessel is piloted.
	if bool(keys.get(KEY_CTRL,false)) and (Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_Z)
			or Input.is_key_pressed(KEY_Y) or Input.is_key_pressed(KEY_O)):
		return from_state({},CyberPlayerPlaygroundInput.from_state({}))
	return from_state(keys,base)

static func active(action: Dictionary) -> bool:
	if CyberPlayerPlaygroundInput.active(action): return true
	for value: Variant in action.get("boat",{}).values():
		if bool(value): return true
	return false
