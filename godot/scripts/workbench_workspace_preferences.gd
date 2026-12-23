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
const LAYOUT_PATH := "user://workbench-layouts-v1.json"
const MAX_LAYOUTS := 24
const MAX_LAYOUT_NAME := 36
const MAX_LAYOUT_BYTES := 32768
const LAYOUT_MODES := ["paint","scene","kits","drive","course"]
const LAYOUT_FLAGS := ["studio_visible","palette_first","instruments","rulers","canvas_only","compact","context"]
static var _invalid_name := RegEx.create_from_string("[\\p{C}\\p{Zl}\\p{Zp}]|\\A\\p{Zs}|\\p{Zs}\\z")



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
	_normalize(decoded)
	return {"ok": true, "found": true, "value": decoded, "message": "Saved interface preferences loaded."}


static func _normalize(decoded: Dictionary) -> void:
	# JSON parses all numeric values as floats. Normalize after strict validation
	# so closed-file equality retains the documented integer setting identities.
	for key: String in ["version", "text_scale", "grid_spacing", "tab"]: decoded[key] = int(decoded[key])
	decoded.navigation.pan_sensitivity = float(decoded.navigation.pan_sensitivity)
	decoded.navigation.zoom_step = float(decoded.navigation.zoom_step)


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


# Named layouts are independent of the startup preference file. A name is
# only a key in this bounded collection and never becomes a path.
static func valid_layout_name(slot: Variant) -> bool:
	return slot is String and not slot.is_empty() and slot.length() <= MAX_LAYOUT_NAME \
		and _invalid_name.search(slot) == null


static func _layout_error(slots: Variant) -> String:
	if not slots is Dictionary or slots.size() > MAX_LAYOUTS:
		return "Save up to %d layouts." % MAX_LAYOUTS
	var names := {}
	for slot: Variant in slots:
		if not valid_layout_name(slot): return "Use 1–%d printable characters for the layout name." % MAX_LAYOUT_NAME
		var key: String = slot.to_lower()
		if names.has(key): return "Layout names must be distinct."
		names[key] = true
		var row: Variant = slots[slot]
		if not row is Dictionary or row.size() != LAYOUT_FLAGS.size()+2 \
				or not row.has_all(["preferences","mode"]) or row.mode not in LAYOUT_MODES:
			return "Unsupported workspace layout."
		for flag: String in LAYOUT_FLAGS:
			if not row.get(flag) is bool: return "Invalid layout option · "+flag
		var error := validate(row.preferences)
		if not error.is_empty(): return error
		if row.preferences.preset != "Studio" and (row.studio_visible or row.mode != "paint"):
			return "Studio tools require the Studio preset."
	return ""


static func read_layouts(path: String = LAYOUT_PATH) -> Dictionary:
	if not FileAccess.file_exists(path): return {"ok":true, "slots":{}, "message":""}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() <= 0 or file.get_length() > MAX_LAYOUT_BYTES:
		return {"ok":false, "message":"Cannot read saved layouts. The file was left unchanged."}
	var data: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not data is Dictionary or data.size() != 2 or not data.has_all(["version","slots"]) \
			or not (data.version is int or data.version is float) or data.version != 1:
		return {"ok":false, "message":"Unrecognized layout file. No settings were changed."}
	var error := _layout_error(data.slots)
	if not error.is_empty(): return {"ok":false, "message":error}
	for row: Dictionary in data.slots.values(): _normalize(row.preferences)
	return {"ok":true, "slots":data.slots, "message":""}


static func save_layouts(slots: Dictionary, path: String = LAYOUT_PATH, io: Transaction.FileOperations = null) -> Dictionary:
	var error := _layout_error(slots)
	if not error.is_empty(): return {"ok":false, "message":error}
	var text := JSON.stringify({"version":1,"slots":slots},"",true,true)
	var saved := Transaction.write_text(path,text,MAX_LAYOUT_BYTES,io)
	if not saved.ok: return {"ok":false, "message":saved.error}
	var installed := read_layouts(path)
	if not installed.ok or installed.slots != slots:
		return {"ok":false, "message":"Layouts were written but could not be verified."}
	return {"ok":true, "message":"Workspace layouts saved."}
