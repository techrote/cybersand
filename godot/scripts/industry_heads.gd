extends RefCounted

# Sparse, value-only overrides. The base catalogue still defines the identity,
# operation, physical mount, sensor type and any recipe dependencies.
const Catalog = preload("res://scripts/usable_catalog.gd")
const Stock = preload("res://scripts/industry_stock.gd")
const Palette = preload("res://scripts/material_appearance_lut.gd")
const NAME_LIMIT := 40
const SHAPE := {0:"Original",1:"Cross",2:"Block",3:"Patch gaps"}
const COLLECTION := {0:"Sink",1:"Collect"}
const RULES := {
	"cost":["Charge",0,100,0.1,0,"One payment per successful use."],
	"cooldown":["Cooldown",0.04,4.0,0.01,0.2,"Seconds between uses."],
	"range":["Reach",2,90,1,20,"Cells at full power. Physical muzzle clearance always applies."],
	"material":["Material",2,238,1,2,"Native material delivered."],
	"limit":["Cells / use",1,128,1,128,"Maximum successful changes per pulse."],
	"shape":["Stamp",0,3,1,0,"Patch fills supported gaps beside solid material."],
	"width":["Half width",0,5,1,2,"Number of cells either side of the centre."],
	"rays":["Jets",1,9,1,3,"Number of rays per fan."],
	"steps":["Samples",1,14,1,6,"Candidate positions per ray."],
	"spread":["Spread",0,1.3,0.01,0.35,"Half angle in radians."],
	"stride":["Interval",1,8,1,1,"Deposit every Nth sample."],
	"radius":["Radius",1,6,1,2,"Radius of the native edit disc."],
	"collect":["Removed cells",0,1,1,1,"Sink erases. Collect refuses an unsupported material or full bin."],
	"filter":["Select",0,238,1,0,"Retain this material only, or use the family filter."],
	"replacement":["Replace with",0,238,1,0,"Replace matched cells with real material, consuming stock in finite mode."],
	"speed":["Launch speed",12,320,1,90,"Cells per second at full power."],
	"gravity":["Fall",0,260,1,0,"Vertical acceleration in cells per second squared."],
	"ttl":["Flight limit",0.2,10,0.05,2.0,"Seconds before expiration."],
	"fuse":["Fuse",0.05,5,0.05,0.5,"Simulation seconds, including after the pilot lets go."],
	"children":["Fragments",1,10,1,5,"Chip shots, within the live projectile budget."],
	"penetrations":["Layers",1,8,1,3,"Maximum editable cells before stopping."],
	"bounces":["Bounces",0,8,1,2,"Damped reflections before retirement."],
	"sensor_radius":["Detection",1,6,1,3,"Cells around the installed detector."],
	"stock":["Cycles",1,512,1,16,"Successful batches before depletion, if device limits are on."],
	"lifetime":["Service life",1,600,1,45,"Seconds installed, including idle time. Recovery preserves age."],
	"period":["Cycle time",0.05,10,0.05,0.35,"Simulation seconds after successful output."],
	"recoil":["Recoil",0,3,0.05,1,"Scale the accepted physical impulse."],
	"aim_speed":["Aim speed",0.3,2,0.05,1,"Multiplier on the real joint motor."],
	"damage":["Impact damage",0,100,1,12,"Impact strength when payload knockback is enabled in Handling."],
	"flash":["Flash",0,2,0.05,1,"Strength of the use cue."],
	"volume":["Volume",0,1,0.05,0.55,"Volume of the use cue."],
	"pitch":["Pitch",0.5,2,0.05,1,"Pitch multiplier of the use cue."],
}


static func defaults() -> Dictionary:
	return {"version":1,"mode":"creative","heads":{},"stock":Stock.defaults()}


static func _keys(item: Dictionary) -> Array:
	var keys := ["cost","cooldown"]
	if item.category != Catalog.CATEGORY_OBJECT: keys.append("recoil")
	if item.category == Catalog.CATEGORY_TOOL:
		keys.append_array(["range","limit"])
		match item.operation:
			&"fan_deposit": keys.append_array(["material","rays","steps","spread","stride"])
			&"line_deposit": keys.append("material")
			&"bead": keys.append_array(["material","width"])
			&"stamp": keys.append_array(["material","shape"])
			&"bore", &"powder_sink", &"liquid_sink": keys.append_array(["radius","filter","collect"])
			&"line_cut", &"glass_cut": keys.append_array(["filter","replacement"])
	elif item.category == Catalog.CATEGORY_PROJECTILE:
		keys.append_array(["speed","gravity","ttl","damage"])
		match item.operation:
			&"material_payload": keys.append_array(["material","radius"])
			&"impact_chip": keys.append("radius")
			&"sticky_delayed", &"staged_igniter": keys.append_array(["fuse","radius"])
			&"airburst": keys.append_array(["fuse","children"])
			&"water_sensor": keys.append("sensor_radius")
			&"ricochet": keys.append("bounces")
			&"penetrate": keys.append("penetrations")
	else:
		keys.append_array(["stock","lifetime","period"])
		if item.has("catalyst_any") or item.has("sensor_material"): keys.append("sensor_radius")
	keys.append_array(["aim_speed","flash","volume","pitch"])
	return keys


static func _choices(item: Dictionary, key: String) -> Dictionary:
	if key == "shape": return SHAPE
	if key == "collect": return COLLECTION
	if key == "material": return Stock.MATERIALS
	if key == "replacement":
		return {0:"Cut",7:"Wood",9:"Ice",28:"Metal",30:"Cement",31:"Concrete",35:"Glass",57:"Industrial Brick",238:"Lime Mortar"}
	if key != "filter": return {}
	var choices := {0:"Family"}
	var ids: Array = Stock.MATERIALS.keys()
	match item.operation:
		&"powder_sink": ids = [2,14,23,26,27,233]
		&"liquid_sink": ids = [3,8,12,16,20,21,24,32,33,36]
		&"glass_cut": ids = [35,55,71,72]
	for id: int in ids: choices[id] = Stock.MATERIALS[id]
	return choices


static func fields(base: String) -> Array[Dictionary]:
	var item := Catalog.entry(base)
	var result: Array[Dictionary] = []
	if item.is_empty(): return result
	for key: String in _keys(item):
		var rule: Array = RULES[key]
		result.append({"key":key,"label":rule[0],"min":rule[1],"max":rule[2],"step":rule[3],
			"tip":rule[5],"choices":_choices(item,key).duplicate()})
	return result


static func _base(item: Dictionary, key: String) -> float:
	if key == "period": return float(item.cooldown)
	if key == "sensor_radius" and item.operation == &"water_sensor": return 4.0
	return float(item.get(key, RULES[key][4]))


static func value(config: Dictionary, base: String, field: String) -> float:
	if not RULES.has(field): return 0.0
	if field == "collect" and config.get("mode") != "finite" and not config.get("heads",{}).get(base,{}).has("collect"): return 0.0
	return float(config.get("heads",{}).get(base,{}).get(field, _base(Catalog.entry(base),field)))


static func entry(config: Dictionary, index: int) -> Dictionary:
	var item := Catalog.entry(index)
	if item.is_empty() or config.is_empty(): return item
	var change: Dictionary = config.heads.get(str(item.id),{})
	var base_material := int(item.get("material",0))
	for key: String in _keys(item):
		var selected: float = change.get(key,_base(item,key))
		if RULES[key][3] == 1: item[key] = int(selected)
		else: item[key] = selected
	if change.has("name"): item.name = change.name
	# Match the preview, projectile markers and accepted-use cue to a changed
	# output or selected intake. The unedited catalogue keeps its original ink.
	var tint := int(item.get("replacement",0))
	if tint == 0: tint = int(item.get("filter",0))
	if tint == 0: tint = int(item.get("material",0))
	if tint != base_material and Stock.MATERIALS.has(tint):
		item.color = Color.hex(Palette.BASE_RGBA8[tint])
	if item.has("collect") and config.mode != "finite" and not change.has("collect"): item.collect = 0
	return item


static func ammo(item: Dictionary) -> int:
	if item.is_empty() or item.category == Catalog.CATEGORY_OBJECT: return 0
	if item.category == Catalog.CATEGORY_PROJECTILE and item.operation not in [&"material_payload",&"staged_igniter"]:
		return Stock.METAL
	return int(item.get("material",item.get("replacement",0)))


static func problem(config: Variant) -> String:
	if not config is Dictionary or config.size() != 4 or not config.has_all(defaults().keys()) \
			or not Stock.number(config.version,1,1) or not config.mode is String or config.mode not in Stock.MODES:
		return "Unsupported tool settings."
	var error := Stock.problem(config.stock)
	if not error.is_empty(): return error
	if not config.heads is Dictionary or config.heads.size() > Catalog.count(): return "Invalid head collection."
	for id: Variant in config.heads:
		if (not id is String and not id is StringName) or str(id).length() > 48 or not Catalog.has_usable(StringName(id)): return "Unknown head."
		var item := Catalog.entry(id)
		var row: Variant = config.heads[id]
		if not row is Dictionary or row.size() > RULES.size() + 1: return "Invalid head settings."
		var keys := _keys(item)
		for key: Variant in row:
			if (not key is String and not key is StringName) or str(key).length() > 24: return "Invalid field."
			if key == "name":
				if not row.name is String or row.name.length() > NAME_LIMIT or row.name.strip_edges().is_empty() \
						or row.name != row.name.strip_escapes(): return "Use a short, single-line head name."
				continue
			if key not in keys: return "Unsupported %s field: %s" % [id,key]
			var rule: Array = RULES[key]
			var choices := _choices(item,key)
			if not Stock.number(row[key],rule[1],rule[2],rule[3] == 1) or (not choices.is_empty() and not choices.has(int(row[key]))):
				return "Check %s: %s" % [id,rule[0]]
		if item.operation == &"fan_deposit" and value(config,id,"stride") > value(config,id,"steps"):
			return "Fan interval must fit the sample count."
		if item.operation == &"airburst" and value(config,id,"fuse") > value(config,id,"ttl"):
			return "Airburst fuse must fit flight time."
		if row.get("replacement",0) != 0 and row.get("filter",0) == 0:
			return "Select the exact material to replace."
		if row.get("replacement",0) != 0 and row.replacement == row.filter:
			return "Select a different replacement material."
	return ""


static func canonical(config: Dictionary) -> Dictionary:
	var result := config.duplicate(true)
	result.version = 1
	result.stock = Stock.canonical(config.stock)
	for row: Dictionary in result.heads.values():
		for key: String in row:
			if key == "name": continue
			if RULES[key][3] == 1: row[key] = int(row[key])
			else: row[key] = float(row[key])
	return result


static func presets() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for row: Array in [
		["sand_scatter","scree","Scree curtain","Pour a dense short Sand screen.",{"rays":9,"steps":10,"spread":0.72,"range":18}],
		["seed_duster","replant","Ridge orchard","Scatter spaced Seed over an open bank.",{"range":64,"steps":12,"stride":4,"spread":0.42}],
		["water_lance","mist","Cooling trickle","Meter three Water cells per press.",{"limit":3,"cooldown":0.15,"recoil":0.2}],
		["water_lance","slip","Oil wick","Feed Oil into nearby channels.",{"material":16,"limit":6,"range":12,"cooldown":0.26}],
		["cement_extruder","brace","Lintel press","Set a nine-cell Concrete beam.",{"width":4,"material":31,"cooldown":0.42,"cost":4.0}],
		["brick_stamper","patch","Masonry patch","Fill supported gaps in existing Brick.",{"shape":3,"cooldown":0.16}],
		["brick_stamper","block","Stone foot","Lay compact Stone blocks.",{"material":13,"shape":2,"range":14}],
		["line_cutter","rust","Rust repair","Replace Rust with Metal along a short line.",{"filter":29,"replacement":28,"range":12,"limit":4}],
		["line_cutter","freeze","Freeze pass","Set Water into Ice with collected Ice.",{"filter":3,"replacement":9,"limit":3}],
		["line_cutter","weed","Pruner","Trim Plant without cutting the structure.",{"filter":11,"range":26}],
		["rotary_borer","core","Stone core","Extract Stone without mining its neighbours.",{"filter":13,"collect":1,"radius":2,"range":34}],
		["rotary_borer","ore","Metal salvage","Recover Metal for machinery construction.",{"filter":28,"collect":1,"radius":4}],
		["rotary_borer","scrap","Debris sink","Discard a broad bite of unwanted material.",{"collect":0,"radius":5,"range":15,"cooldown":0.4}],
		["powder_vacuum","fuel","Coal sifter","Separate Coal for battery refills.",{"filter":27,"collect":1,"radius":5}],
		["powder_vacuum","dust","Dust cleaner","Erase Dust while preserving fill Sand.",{"filter":14,"collect":0,"radius":6}],
		["liquid_drain","sump","Sump intake","Collect only Water for a reservoir.",{"filter":3,"collect":1,"radius":5}],
		["liquid_drain","cleanup","Sludge cleanup","Remove Toxic Sludge from a mixed basin.",{"filter":32,"collect":0,"radius":5}],
		["glass_scorer","glaze","Window restorer","Replace Chemical Glass with clear Glass.",{"filter":71,"replacement":35,"range":26}],
		["foam_sprayer","foam","Foam baffle","Deliver a broad short-lived plume.",{"spread":0.85,"range":20,"steps":8}],
		["cement_extruder","bed","Loam bed","Aim down to lay fertile soil across a ledge.",{"material":214,"width":3,"range":14,"cost":2.5}],
		["seed_duster","bud","Trellis pin","Set one bud on Loam. Fresh Water at its side lets the stem climb.",{"material":236,"range":12,"rays":1,"stride":1,"steps":1,"spread":0.0,"limit":1}],
		["seed_duster","moss","Bank moss","Seed a wet bank with Thirst Moss. Growth follows the surface.",{"material":216,"range":16,"rays":3,"stride":1,"steps":1,"spread":0.16}],
		["sand_scatter","plug","Leak stopper","Pour Swell Clay over a leak. Resting wet grains expand into gaps.",{"material":233,"range":15,"rays":3,"spread":0.17,"steps":4,"limit":9}],
		["powder_vacuum","reclaim","Clay recovery","Recover dry Swell Clay. Wet plugs stay intact.",{"filter":233,"collect":1,"radius":5}],
		["cement_extruder","sense","Liquid trigger","Place one Moist Cell beside a wire. Liquid contact starts a pulse.",{"material":224,"width":0,"range":12}],
		["cement_extruder","lamp","Pulse witness","Fit a Signal Lamp at the end of a Synaptech wire.",{"material":231,"width":0,"range":12}],
		["water_lance","wire","Signal trace","Lay a short run of Synaptech between a sensor and a lamp.",{"material":146,"range":10,"cooldown":0.3}],
		["line_cutter","mortar","Mortar graft","Replace Rust with Lime Mortar. Wet the joint and let it dry to set.",{"filter":29,"replacement":238,"range":14,"limit":4}],
		["water_capsule","seed","Seed mortar","Plant at range over a barrier.",{"gravity":130,"material":19,"radius":4,"speed":148}],
		["cement_blob","bridge","Brick pod","Build a Brick patch at contact.",{"material":57,"radius":2,"speed":150}],
		["sticky_delay_charge","snap","Snap charge","A short-fused pocket excavation.",{"radius":2,"fuse":0.15,"damage":8}],
		["timer_airburst","chips","Chip star","A short arc splitting into eight fragments.",{"children":8,"fuse":0.28,"gravity":90}],
		["ricochet_pellet","skip","Skip pellet","Five damped rebounds.",{"speed":230,"bounces":5,"damage":6}],
		["stone_grinder","mill","Fast mill","Shorter service life for quick processing.",{"stock":8,"lifetime":18,"period":0.12}],
		["glass_kiln","kiln","Deep kiln","A wider heat sensor and slow, long-lived batches.",{"sensor_radius":6,"stock":40,"period":0.8,"lifetime":150}],
		["firewarden","sentry","Water sentry","Watch a wider area for fire.",{"sensor_radius":6,"period":0.15,"stock":36}],
	]:
		var values: Dictionary = row[4].duplicate()
		values["name"] = row[2]
		result.append({"id":row[1],"base":row[0],"name":row[2],"description":row[3],"values":values})
	return result
