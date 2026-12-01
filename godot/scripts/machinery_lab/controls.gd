extends RefCounted

# One selected actuator and two context actions. Edges are consumed once per
# semantic step; held input is discarded on pause, focus loss and replacement.
var selected_axis: int = 0
var _held: Dictionary = {}
var _edges: Dictionary = {}
const KEYS: Array[int] = [KEY_A, KEY_D, KEY_W, KEY_S, KEY_TAB, KEY_SHIFT,
	KEY_B, KEY_E, KEY_Q, KEY_J, KEY_K, KEY_X, KEY_C]

func key(code: int, pressed: bool, echo: bool = false) -> void:
	if echo or code not in KEYS: return
	if pressed and not bool(_held.get(code, false)):
		_edges[code] = true
	_held[code] = pressed

func clear() -> void:
	_held.clear()
	_edges.clear()

func _axis(negative: int, positive: int) -> float:
	return float(bool(_held.get(positive, false))) - float(bool(_held.get(negative, false)))

func command(kind: String) -> Dictionary:
	var axis_count: int = 3 if kind in ["excavator", "crane"] else 1
	selected_axis = mini(selected_axis,axis_count-1)
	if bool(_edges.get(KEY_TAB, false)): selected_axis = (selected_axis + 1) % axis_count
	var vector := Vector3.ZERO
	vector[selected_axis] = _axis(KEY_W, KEY_S)
	var result: Dictionary = {"drive": _axis(KEY_A, KEY_D),
		"equipment_axis": vector, "brake": bool(_held.get(KEY_SHIFT, false)),
		"outriggers": bool(_edges.get(KEY_B, false)), "reel": _axis(KEY_K, KEY_J)}
	match kind:
		"excavator":
			result["tool"] = bool(_held.get(KEY_E, false))
			result["dump"] = bool(_held.get(KEY_Q, false))
		"bulldozer", "engineering":
			result["tool"] = bool(_held.get(KEY_E, false))
		"crane":
			result["tool"] = bool(_edges.get(KEY_E, false))
			result["dump"] = bool(_edges.get(KEY_Q, false))
		"recovery":
			result["winch"] = bool(_edges.get(KEY_E, false))
			result["release"] = bool(_edges.get(KEY_Q, false))
		_:
			result["actuator"] = _axis(KEY_W, KEY_S)
			result["trim"] = result.actuator
			result["pump"] = bool(_held.get(KEY_E, false))
			result["unweight"] = bool(_edges.get(KEY_Q, false))
			result["kick"] = bool(_edges.get(KEY_X, false))
			result["drop_weight"] = bool(_edges.get(KEY_C, false))
	_edges.clear()
	return result

static func help(kind: String) -> String:
	var common: String = "A/D drive · W/S selected joint · Tab next joint · Shift brake · B supports"
	match kind:
		"excavator": return common + "\nE collect · Q dump"
		"bulldozer", "engineering": return common + "\nE push native matter · choose a grade above"
		"crane": return common + "\nE hook · Q release"
		"recovery": return "A/D drive · Shift brake\nE deploy winch · Q release · J/K reel in/out · click aim"
		_: return "W/S stroke / trim · E finite actuator boost\nQ unload stroke · X reciprocal kick · C drop weight (ballast only)"
