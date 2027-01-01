extends RefCounted
## Whole Wave laws by name, as data. Nothing here touches a World or a control. Every
## law is complete and in the Workbench's own option names, as native writes it.
const Presets = preload("res://scripts/workbench_water_spray_panel.gd")
const NATIVE := &"CyberNativeCellWorld"
const RUNNING := "running"

# id, label, what it is for. The first five are this page's; the others are the presets
# and profiles that were always there, unchanged. "stage" rows are other Water laws.
const PROFILES := [
	["exact","Exact reference","The shipped gameplay Water, value for value."],
	["quiet","Quiet pools","The shipped Water, and ripples too small to see may end, so old pools stop costing time."],
	["rush","High throughput","Brinks and drains carry more. A starting point, not a measured default."],
	["splash","Splashier","More Water is thrown, faster and further apart. A starting point, not a measured default."],
	["long","Long waves","Waves travel further before they calm. A starting point, not a measured default."],
	["fast_lip","Wave Fast Lip","Claude #922's fast drain over an edge."],
	["balanced_lip","Wave balanced lip","Between Gameplay and Fast Lip."],
	["raw","Raw Wave · spill off","The historical v2 reference."],
	["hybrid","Wave Hybrid","#1015 native discharge, no thrown Water."],
	["hybrid_smooth","Wave Hybrid · smooth drains","Hybrid with a drain slot of 8."],
	["hybrid_anti_spike","Wave Hybrid · anti-spike trial","Smooth drains with the deep inflow cap."],
	["preset:0","Tuning: v2 defaults","Wave tuning only; spill stays as it runs."],
	["preset:1","Tuning: Lively","Wave tuning only; spill stays as it runs."],
	["preset:2","Tuning: Strong response","Wave tuning only; spill stays as it runs."],
	["preset:3","Tuning: Heavy","Wave tuning only; spill stays as it runs."],
	["preset:4","Tuning: Sloshy","Wave tuning only; spill stays as it runs."],
	["preset:6","Tuning: Harbour calm","Wave tuning only; spill stays as it runs."],
	["stage:0","FreeMass · original","Another Water law."],
	["stage:1","PF standard","Another Water law."],
	["stage:2","PF bulk","Another Water law."],
	["stage:3","PF bulk + pour","Another Water law."],
	["stage:4","PF bulk + inertia","Another Water law."],
	["stage:7","PF heavy flow","Another Water law."],
	["stage:8","PF industrial drainage","Another Water law."],
	["stage:9","PF high-inertia waterfalls","Another Water law."],
]
# Values a law leaves unsaid. They are the native defaults.
const UNSAID := {
	"workbench_wave_rest_ripple":0,"workbench_wave_rest_ripple_ticks":120,"workbench_wave_lod":0,
	"workbench_wave_lod_near":768,"workbench_wave_lod_far":2048,"workbench_wave_lod_band":256,"workbench_wave_lod_hold":120,
	"workbench_wave_lod_lively":512,"workbench_wave_lod_far_period":2,"workbench_wave_lod_crumb":0,"workbench_wave_lod_crumb_limit":1000,
	"workbench_wave_spill_launch_min":16,"workbench_wave_spill_stream":128,"workbench_wave_spill_share_shift":1,
	"workbench_wave_hybrid_slot":0,"workbench_wave_hybrid_compress_deep":65535,
}

static func available() -> bool:
	return ClassDB.class_exists(NATIVE) and ClassDB.class_has_method(NATIVE,&"shape_wave_options")

# The same law written in full. {} when native cannot read it.
static func whole(options: Dictionary) -> Dictionary: return shaped(options,{})

static func shaped(options: Dictionary, character: Dictionary) -> Dictionary:
	return ClassDB.class_call_static(NATIVE,&"shape_wave_options",options,character)

static func blended(from: Dictionary, to: Dictionary, thousandths: int) -> Dictionary:
	return ClassDB.class_call_static(NATIVE,&"blend_wave_options",from,to,thousandths)

static func changed(base: Dictionary, values: Dictionary) -> Dictionary:
	var next := base.duplicate()
	next.merge(values,true)
	return whole(next)

static func gameplay() -> Dictionary:
	return whole(ClassDB.class_call_static(NATIVE,&"gameplay_water_options"))

static func exists(id: String) -> bool:
	for row: Array in PROFILES: if row[0] == id: return true
	return false

# {} for a profile that is not a Wave law. `running` is the law of the World now.
static func law(id: String, running: Dictionary) -> Dictionary:
	if id == RUNNING: return running.duplicate()
	if id.begins_with("stage:"): return {}
	if id.begins_with("preset:"):
		if running.is_empty(): return {}
		var preset: Dictionary = Presets.WAVE_PRESETS[int(id.trim_prefix("preset:"))]
		var values := {}
		if not preset.get("harbour",false):
			for spec: Array in Presets.WAVE_SPINS: values[spec[0]] = int(spec[5])
		values.merge(preset.values,true)
		return changed(running,values)
	var base := gameplay()
	match id:
		"exact": return base
		"quiet": return changed(base,{"workbench_wave_rest_ripple":96})
		"rush": return shaped(base,{"flow":70})
		"splash": return shaped(base,{"spray":60,"glug":20})
		"long": return shaped(base,{"life":70})
		"fast_lip": return changed(base,Presets.FAST_LIP_DRAIN)
		"balanced_lip": return changed(base,{"workbench_wave_coast":128,"workbench_wave_substeps":2,
			"workbench_wave_spill_launch_speed":384,"workbench_wave_spill_launch_budget":512})
		"raw":
			var v2 := {"workbench_wave_flow":true,"workbench_ballistic":false,"workbench_wave_spill":false}
			for spec: Array in Presets.WAVE_SPINS: v2[spec[0]] = int(spec[5])
			return whole(v2)
		"hybrid","hybrid_smooth","hybrid_anti_spike":
			var hybrid: Dictionary = Presets.WAVE_HYBRID.duplicate()
			if id != "hybrid": hybrid[Presets.HYBRID_SLOT_KEY] = Presets.HYBRID_SMOOTH_SLOT
			if id == "hybrid_anti_spike": hybrid[Presets.HYBRID_DEEP_CAP_KEY] = Presets.HYBRID_DEEP_CAP_ANTI_SPIKE
			return changed(base,hybrid)
	return {}

static func is_law(key: String) -> bool: return key.begins_with("workbench_wave_")

# The options on which two laws differ.
static func differences(a: Dictionary, b: Dictionary) -> Array[String]:
	var keys: Array[String] = []
	var all := a.duplicate()
	all.merge(b)
	for key: String in all:
		if is_law(key) and a.get(key,UNSAID.get(key)) != b.get(key,UNSAID.get(key)): keys.append(key)
	return keys

static func without_detail(options: Dictionary) -> Dictionary:
	var plain := options.duplicate()
	for key: String in options: if key.begins_with("workbench_wave_lod"): plain.erase(key)
	return plain

# Why this law cannot be reached while the World runs, or "".
static func rebuild_reason(wanted: Dictionary, running: Dictionary) -> String:
	if wanted.is_empty() or not wanted.get("workbench_wave_flow",false) or running.is_empty(): return "another Water law"
	if wanted.get("workbench_wave_hybrid",false) != running.get("workbench_wave_hybrid",false): return "Hybrid transport on or off"
	if wanted.has("workbench_ballistic") and wanted.workbench_ballistic != running.get("workbench_ballistic",wanted.workbench_ballistic): return "Ballistic Water on or off"
	return ""

static func short(key: String) -> String:
	for list: Array in [Presets.WAVE_SPINS,Presets.SPILL_SPINS,Presets.SPILL_SWITCHES]:
		for spec: Array in list: if spec[0] == key: return str(spec[1])
	return {"workbench_wave_rest_ripple":"Quiet limit","workbench_wave_rest_ripple_ticks":"Quiet after","workbench_wave_lod":"Distance detail",
		"workbench_wave_lod_near":"Near","workbench_wave_lod_far":"Far","workbench_wave_lod_crumb":"Loses drops to","workbench_wave_lod_crumb_limit":"Loss limit",
		"workbench_wave_spill_launch_min":"Smallest throw","workbench_wave_spill_stream":"Stream spread","workbench_wave_spill_share_shift":"Face share",
		"workbench_wave_hybrid_slot":"Drain slot","workbench_wave_hybrid_compress_deep":"Deep cap"}.get(key,key.trim_prefix("workbench_wave_").capitalize())
