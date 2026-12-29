extends RefCounted

# Only explicit favorites are saved. Query text, field labels, transient node IDs,
# recent dispatches and callbacks never go into a profile or an authored start.
const Transaction = preload("res://scripts/workbench_file_transaction.gd")
const PATH := "user://workbench-command-favorites-v1.json"
const MAX_BYTES := 2048
const LIMIT := 12
const GROUPS := {
	"nav":"Navigate", "camera":"Camera", "paint":"Paint", "play":"Playtest",
	"goal":"Course", "course":"Course", "runs":"Playtest", "study":"Save & load",
	"world":"Save & load", "save":"Save & load", "workspace":"Workspace",
	"yard":"Maps", "aviary":"Maps", "wideworld":"Maps", "tools":"Tools",
	"studio":"Studio", "simulation":"Simulation"
}
var favorites: Array[String] = []
var recent: Array[String] = []
var _loaded := false
var _protected := false
var _path: String


func _init(profile: String = PATH) -> void:
	_path = profile


func load_profile(entries: Dictionary) -> void:
	if _loaded: return
	_loaded = true
	if not FileAccess.file_exists(_path): return
	# A malformed or future profile remains untouched. Session stars still work.
	_protected = true
	var file := FileAccess.open(_path,FileAccess.READ)
	if file == null or file.get_length() > MAX_BYTES or file.get_length() == 0: return
	var doc: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not doc is Dictionary or doc.size() != 2 or doc.get("version") != 1: return
	if not doc.get("favorites") is Array or doc.favorites.size() > LIMIT: return
	var accepted: Array[String] = []
	for id: Variant in doc.favorites:
		if not id is String or id.length() > 96 or not id.replace(".","_").is_valid_identifier(): return
		if entries.has(id) and id not in accepted: accepted.append(id)
	favorites = accepted
	_protected = false


func toggle(id: String, entries: Dictionary) -> String:
	if not entries.has(id) or id.length() > 96 or not id.replace(".","_").is_valid_identifier():
		return "Select a command with a stable ID."
	if id in favorites: favorites.erase(id)
	elif favorites.size() >= LIMIT: return "12 favorites full. Remove one first."
	else: favorites.push_front(id)
	if _protected: return "Session only. Saved favorites could not be read."
	var saved := Transaction.write_text(_path,JSON.stringify({"version":1,"favorites":favorites}),MAX_BYTES)
	if not saved.ok: return "Session only. Could not save favorites."
	return "Favorites saved to this profile."


func remember(id: String) -> void:
	recent.erase(id)
	recent.push_front(id)
	if recent.size() > LIMIT: recent.pop_back()


func group(id: String) -> String:
	if id in ["nav.desk","nav.context","nav.layouts"]: return "Workspace"
	return GROUPS.get(id.get_slice(".",0),"Other")


func control_group(row: Dictionary, editors: Dictionary) -> String:
	if row.has("command"): return "Commands"
	var opener: String = row.get("opener","")
	if editors.has(opener): return editors[opener][0]
	if not str(row.get("mode","")).is_empty(): return str(row.mode).capitalize()
	return str(row.get("path","Workbench")).get_slice(" › ",0)


func matching(entries: Dictionary, terms: PackedStringArray, area: String, shelf: String) -> Array[String]:
	var source: Array = entries.keys()
	if shelf == "favorites": source = favorites
	elif shelf == "recent": source = recent
	var exact: Array[String] = []
	var direct: Array[String] = []
	var related: Array[String] = []
	var query := " ".join(terms)
	for id: String in source:
		if not entries.has(id) or (not area.is_empty() and group(id) != area): continue
		var entry: Dictionary = entries[id]
		var title := str(entry.label).to_lower()
		var haystack := " ".join([title,id.to_lower(),entry.description.to_lower(),entry.shortcut.to_lower(),group(id).to_lower()])
		var hit := true
		var label_only := true
		for term: String in terms:
			if not haystack.contains(term):
				hit = false
				break
			if not title.contains(term): label_only = false
		if not hit: continue
		# Preserve each shelf's order. Exact IDs always win when a control
		# preview returns a possibly destructive command for confirmation.
		if query == id or query == title: exact.append(id)
		elif not shelf.is_empty(): direct.append(id)
		elif (terms.is_empty() and group(id) == "Navigate") or (not terms.is_empty() and label_only): direct.append(id)
		else: related.append(id)
	exact.append_array(direct)
	exact.append_array(related)
	return exact
