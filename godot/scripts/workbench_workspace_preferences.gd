extends RefCounted

# Explicitly saved interface preferences. Never part of authored World data.
# Unknown schemas, oversized/corrupt files and invalid values are rejected as a
# whole; the recoverable session defaults remain available without rewriting it.
const Transaction = preload("res://scripts/workbench_file_transaction.gd")
const VERSION := 1
const PATH := "user://workbench-interface-v1.json"
const MAX_BYTES := 8192
const PRESETS := ["Classic", "Creative", "Engineering", "Architecture", "Play", "Diagnostics", "Studio"]
const MODES := ["off", "micro", "compact", "expanded", "laboratory"]
const SPACING := [8, 16, 32, 64, 128]
const SCALES := [100, 115, 130, 150]
const SURFACES := ["camera","labs","performance","boats","navigation","instruments"]



static func defaults() -> Dictionary:
	return {"version": VERSION, "preset": "Classic", "density": "classic", "text_scale": 100,
		"collapsed": false, "tab": 0, "blueprint": false, "grid_spacing": 32,
		"grid_coordinates": false, "grid_boundaries": true, "netgraph_mode": "off",
		"navigation": {"pan_sensitivity": 1.0, "fine_zoom": false, "zoom_step": 1.25}}


static func validate(value: Variant) -> String:
	if not value is Dictionary: return "Interface preferences are not a settings object."
	var expected: Dictionary = defaults()
	# Legacy v1 files omit hidden groups. Only an explicitly changed layout
	# carries this optional list. Mandatory recovery controls cannot be hidden.
	if value.has("hidden"):
		if not value.hidden is Array or value.hidden.size()>SURFACES.size(): return "Invalid hidden tools."
		for group: Variant in value.hidden:
			if not group is String or group not in SURFACES or value.hidden.count(group)!=1: return "Unknown or repeated tool group."
	if value.size() != expected.size()+int(value.has("hidden")): return "Interface preferences contain missing or unsupported fields."
	for key: String in expected:
		if not value.has(key): return "Interface preferences are missing " + key + "."
	if not value.version is float and not value.version is int: return "Invalid interface settings version."
	if value.version != VERSION: return "Unsupported interface settings version. Defaults remain available."
	for key: String in ["text_scale", "grid_spacing"]:
		if (not value[key] is int and not value[key] is float) or not is_finite(float(value[key])) \
				or value[key] != floorf(float(value[key])): return "Invalid integral preference: " + key + "."
	if value.preset not in PRESETS or value.density not in ["classic", "compact"] \
			or int(value.text_scale) not in SCALES or int(value.grid_spacing) not in SPACING \
			or value.netgraph_mode not in MODES: return "Unsupported interface preference."
	for key: String in ["collapsed", "blueprint", "grid_coordinates", "grid_boundaries"]:
		if not value[key] is bool: return "Invalid boolean preference: " + key + "."
	if (not value.tab is int and not value.tab is float) or value.tab != floorf(value.tab) \
			or value.tab < 0 or value.tab > 2: return "Invalid control group."
	if not value.navigation is Dictionary or value.navigation.size() != 3 \
			or not value.navigation.has_all(["pan_sensitivity", "fine_zoom", "zoom_step"]):
		return "Invalid navigation preferences."
	var navigation: Dictionary = value.navigation
	if not navigation.fine_zoom is bool: return "Invalid zoom preference."
	for key: String in ["pan_sensitivity", "zoom_step"]:
		if not navigation[key] is float and not navigation[key] is int: return "Invalid navigation number."
		if not is_finite(float(navigation[key])): return "Nonfinite navigation number."
	if navigation.pan_sensitivity < 0.25 or navigation.pan_sensitivity > 3.0 \
			or navigation.zoom_step < 1.1 or navigation.zoom_step > 2.0: return "Navigation preference outside its supported range."
	return ""


static func read(path: String = PATH) -> Dictionary:
	if not FileAccess.file_exists(path): return {"ok": true, "found": false, "value": defaults(), "message": "No saved interface preferences."}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null: return {"ok": false, "message": "Saved interface preferences cannot be opened. Session defaults retained."}
	if file.get_length() <= 0 or file.get_length() > MAX_BYTES:
		file.close()
		return {"ok": false, "message": "Saved interface preferences have an invalid size. Session defaults retained."}
	var text := file.get_as_text()
	file.close()
	var decoded: Variant = JSON.parse_string(text)
	var error := validate(decoded)
	if not error.is_empty(): return {"ok": false, "message": error}
	# JSON parses all numeric values as floats. Normalize after strict validation
	# so closed-file equality retains the documented integer setting identities.
	for key: String in ["version", "text_scale", "grid_spacing", "tab"]: decoded[key] = int(decoded[key])
	decoded.navigation.pan_sensitivity = float(decoded.navigation.pan_sensitivity)
	decoded.navigation.zoom_step = float(decoded.navigation.zoom_step)
	return {"ok": true, "found": true, "value": decoded, "message": "Saved interface preferences loaded."}


static func save(value: Dictionary, path: String = PATH, io: Transaction.FileOperations = null) -> Dictionary:
	var error := validate(value)
	if not error.is_empty(): return {"ok": false, "message": error}
	var text := JSON.stringify(value, "  ") + "\n"
	if text.to_utf8_buffer().size() > MAX_BYTES: return {"ok": false, "message": "Interface preferences exceed the bounded size."}
	# Use the accepted closed-byte staging and single native replacement boundary.
	# No displacement of the previous target, no unsafe rename fallback.
	var saved := Transaction.write_text(path, text, MAX_BYTES, io)
	if not saved.ok: return {"ok": false, "message": str(saved.error)}
	var installed := read(path)
	if not installed.ok or installed.value != value:
		return {"ok": false, "message": "Interface bytes were installed, but readback failed. Inspect the saved file or use session defaults."}
	return {"ok": true, "message": "Interface preferences saved for future Workbench sessions."}
