extends RefCounted

# Translate the existing course geometry once, as ordinary paint runs.
# The resulting setup has no runtime dependency on MachineryRuntime.
const Worlds = preload("res://scripts/pixeltanks/pixeltanks_worlds.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Tracked = preload("res://scripts/pixeltanks/workbench_tracked_profile.gd")
const COURSES := {"owner_workyard":"Workyard", "traction":"Step bank", "ascent":"Ascent",
	"granular":"Loose bed", "amphibious":"Inlet crossing"}

static func create(id: String, model: String, policy: PackedInt32Array, trial: bool) -> Dictionary:
	if not COURSES.has(id) or not Tracked.has_model(model): return {}
	var extent := Vector2i(1024,512)
	var route := Worlds.definition(id,extent)
	if route.is_empty(): return {}
	var doc := Setup.fresh(policy,extent)
	for row: Dictionary in route.rectangles:
		doc.edits.append([row.origin.x,row.origin.y,row.size.x,row.size.y,row.material])
	var actor := Setup.instance(model,1,route.spawn)
	if model.ends_with("_virtual"): actor.options.track_trial = trial
	doc.actors.append(actor)
	doc.selected = 1
	doc.next_id = 2
	return doc
