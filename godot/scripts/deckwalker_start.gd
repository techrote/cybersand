extends RefCounted

# Optional Setup v2 extension. Its actor is a stable instance, not the
# currently selected inspector row or the transient human controller.
const Industry = preload("res://scripts/industry_start.gd")
const Handling = preload("res://scripts/deckwalker_handling.gd")
const Kit = preload("res://scripts/deckwalker_kit.gd")
const LIMITS := {"health":[0,12], "impact":[40,240], "recovery":[0,60], "seconds":[0,3600]}


static func fresh(id: int) -> Dictionary:
	return {"version":1,"actor":id,"handling":Handling.stock(),"kit":Kit.defaults(),
		"health":3,"impact":170,"recovery":12,"seconds":0,"hud":true,"fade":true}


static func problem(value: Variant, actors: Array, extent := Vector2i(8192,8192)) -> String:
	if not value is Dictionary or value.size()!=10+int(value.has("industry"))+int(value.has("pressure")) or not value.has_all(fresh(0).keys()) \
			or not Handling._integer(value.version,1,1) or not Handling._integer(value.actor,1,2147483646) \
			or not value.hud is bool or not value.fade is bool:
		return "Invalid Deckwalker start."
	for key: String in LIMITS:
		if not Handling._integer(value[key],LIMITS[key][0],LIMITS[key][1]):
			return "Check Deckwalker " + key + "."
	if not Handling.valid(value.handling): return "Invalid handling or conflicting keys."
	if not Kit.valid(value.kit): return "Check the loadout and its power."
	if value.has("industry"):
		var why := Industry.problem(value.industry,extent)
		if not why.is_empty(): return why
	for actor: Dictionary in actors:
		if actor.id != value.actor: continue
		if actor.model != "acrobat": break
		if actor.get("control",{}).get("usable_index",-1) != Kit.first_index(value.kit):
			return "Choose starting equipment in Deckwalker → Loadout."
		return ""
	return "Choose an Afterimage runner in Deckwalker or disable it before removing that actor."


static func canonical(value: Dictionary) -> void:
	for key: String in ["version","actor","health","impact","recovery","seconds"]:
		value[key] = int(value[key])
	for key: String in ["arcade","physical","bindings"]:
		for field: String in value.handling[key]:
			value.handling[key][field] = int(value.handling[key][field])
	if value.has("pressure"): preload("res://scripts/pressure_campaign.gd").canonical(value.pressure)
	if value.has("industry"): Industry.canonical(value.industry)
	value.kit.power = float(value.kit.power)
