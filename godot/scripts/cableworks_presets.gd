extends RefCounted

# The named library holds tuning and key preferences. Scene replacement within
# the running Workbench carries the two live banks, never input edges or bodies.
const Settings = preload("res://scripts/cableworks_settings.gd")
const Transaction = preload("res://scripts/workbench_file_transaction.gd")
const PATH := "user://cableworks_lab_v1.json"
const SESSION := &"cableworks_pilot_preferences"
const LIMIT := 12
const NAME_LENGTH := 36
const MAX_BYTES := 128 * 1024

static func attach(strip: Control) -> void:
	var tree := strip.get_tree()
	if tree.has_meta(SESSION):
		var state: Dictionary = tree.get_meta(SESSION)
		strip.tuning = state.active.duplicate(true)
		strip.alternate = state.other.duplicate(true)
		strip.bank_b = state.bank_b
		apply_keys(strip,state.input)
	strip.tree_exiting.connect(remember_session.bind(strip))

static func remember_session(strip: Control) -> void:
	strip.get_tree().set_meta(SESSION,{"active":strip.tuning.duplicate(true),
		"other":strip.alternate.duplicate(true),"bank_b":strip.bank_b,"input":input_of(strip)})

static func input_of(strip: Control) -> Dictionary:
	var codes := {}
	for key: Key in strip.KEYS + strip.SLOTS:
		codes[str(key)] = strip.bindings.get(key,key)
	return {"codes":codes,"quick":strip.quick,"latch":strip.latch}

static func apply_keys(strip: Control, input: Dictionary) -> void:
	strip.bindings.clear()
	for key: Key in strip.KEYS + strip.SLOTS:
		var to := int(input.codes[str(key)])
		if to != key: strip.bindings[key] = to
	strip.quick = input.quick
	strip.latch = input.latch

static func _valid_input(strip: Control, input: Variant) -> bool:
	if not input is Dictionary or input.size() != 3 or not input.get("codes") is Dictionary \
			or not input.get("quick") is bool or not input.get("latch") is bool: return false
	var commands: Array = strip.KEYS + strip.SLOTS
	if input.codes.size() != commands.size(): return false
	var seen := {}
	for key: Key in commands:
		var code: Variant = input.codes.get(str(key))
		if typeof(code) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(code) or code < 1 or code > 0x1ffffff \
				or code != int(code) or seen.has(int(code)) or not strip.valid_binding(int(code)): return false
		if (key in strip.SLOTS) != (int(code) in strip.SLOTS): return false
		seen[int(code)] = true
	return true

static func valid_name(profile: String, label: String) -> bool:
	if label.is_empty() or label.length() > NAME_LENGTH or label != label.strip_edges(): return false
	for builtin in Settings.presets(profile) + ["Custom"]:
		if label.nocasecmp_to(builtin) == 0: return false
	for i in label.length():
		if label.unicode_at(i) < 32 or label.unicode_at(i) == 127: return false
	return true

static func _valid(strip: Control, value: Variant) -> bool:
	if not value is Dictionary or value.size() > Settings.IDS.size(): return false
	for profile: String in value:
		var bank: Variant = value[profile]
		if profile not in Settings.IDS or not bank is Dictionary or bank.size() > LIMIT: return false
		for label: String in bank:
			var row: Variant = bank[label]
			if not valid_name(profile,label) or not row is Dictionary or row.size() != 2 \
					or not Settings.valid(row.get("tune")) or row.tune.size() != Settings.BOUNDS.size() \
					or not _valid_input(strip,row.get("input")): return false
	return true

var path := PATH
var rides := {}
var error := ""
var _original := ""

func _read() -> String:
	if not FileAccess.file_exists(path): return ""
	var file := FileAccess.open(path,FileAccess.READ)
	if file != null and file.get_length() > 0 and file.get_length() <= MAX_BYTES:
		var bytes := file.get_buffer(file.get_length())
		if bytes.size() == file.get_length(): return bytes.get_string_from_utf8()
	error = "Cannot read the preset library. Check the file and its 128 KiB limit."
	return ""

func refresh(strip: Control) -> void:
	rides.clear()
	error = ""
	_original = _read()
	if _original.is_empty(): return
	var document: Variant = JSON.parse_string(_original)
	if not document is Dictionary or document.size() != 2 or document.get("version") != 1 \
			or not _valid(strip,document.get("rides")):
		error = "Invalid preset library. Built-ins still work. Existing file kept."
		return
	rides = document.rides

func write(strip: Control, profile: String, bank: Dictionary) -> String:
	if not error.is_empty(): return error
	if _read() != _original or not error.is_empty():
		error = "Preset library changed. Reopen Tune before editing it."
		return error
	var updated := rides.duplicate()
	updated[profile] = bank
	if bank.size() > LIMIT: return "Up to %d saved presets per ride. Delete one first." % LIMIT
	if not _valid(strip,updated): return "Invalid preset or input mapping. Existing file kept."
	var text := JSON.stringify({"version":1,"rides":updated},"",true,true)
	var result := Transaction.write_text(path,text,MAX_BYTES)
	if not result.ok: return result.error
	_original = text
	rides = updated
	return ""
