extends RefCounted
## Session-only digital movement latch. Does not synthesize or capture OS input.
var horizontal: Key = KEY_NONE
var vertical: Key = KEY_NONE

static func direction(key: Key) -> Key:
	match key:
		KEY_A, KEY_LEFT: return KEY_A
		KEY_D, KEY_RIGHT: return KEY_D
		KEY_W, KEY_UP: return KEY_W
		KEY_S, KEY_DOWN: return KEY_S
		_: return KEY_NONE

func clear() -> void:
	horizontal = KEY_NONE
	vertical = KEY_NONE

func tap(key: Key) -> void:
	var dir := direction(key)
	if dir == KEY_A or dir == KEY_D:
		horizontal = KEY_NONE if horizontal == dir else dir
	elif dir == KEY_W or dir == KEY_S:
		vertical = KEY_NONE if vertical == dir else dir

func held(key: Key) -> bool:
	var dir := direction(key)
	return dir != KEY_NONE and (dir == horizontal or dir == vertical)

func caption() -> String:
	var result := ""
	if horizontal != KEY_NONE: result = OS.get_keycode_string(horizontal)
	if vertical != KEY_NONE:
		if not result.is_empty(): result += " + "
		result += OS.get_keycode_string(vertical)
	return result
