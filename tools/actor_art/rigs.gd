extends SceneTree
# Prints the authored parts, joints and rollers of every machine for paint.py. Reads definitions only.
func plain(v: Variant) -> Variant:
	if v is Vector2: return [snappedf(v.x,0.001),snappedf(v.y,0.001)]
	if v is Color: return "#"+v.to_html(false)
	if v is Rect2: return [snappedf(v.position.x,0.001),snappedf(v.position.y,0.001),v.size.x,v.size.y]
	if v is StringName: return str(v)
	if v is float: return snappedf(v,0.001)
	if v is Array or v is PackedVector2Array: return Array(v).map(plain)
	return v
func _initialize() -> void:
	var C = load("res://scripts/workbench_actor_catalog.gd")
	var all := {}
	for id: String in C.ids(true):
		var d: Dictionary = C.definition(id)
		var row := {"name":d.get("name",id),"set":str(d.get("set","")),"parts":[],"joints":[],"mounts":[]}
		for p: Dictionary in d.get("parts",[]):
			var q := {}
			for k: String in ["id","role","offset","size","angle","shape","color","wheel_radius","rollers"]:
				if p.has(k): q[k] = plain(p[k])
			if p.has("collision_rects"): q["rects"] = p.collision_rects.map(func(r: Dictionary) -> Array: return [plain(r.center),plain(r.size)])
			row.parts.append(q)
		for j: Dictionary in d.get("joints",[]): row.joints.append({"id":str(j.get("id","")),"type":str(j.type),"a":j.a,"b":j.b,"anchor":plain(j.anchor),"role":str(j.get("role",""))})
		for m: Dictionary in d.get("mounts",[]): row.mounts.append({"part":m.part,"offset":plain(m.offset),"usable":str(m.usable),"held":m.get("held_part",-1)})
		if d.has("material_runs"): row["runs"] = d.material_runs.map(func(r: Dictionary) -> Dictionary: return {"center":plain(r.center),"size":plain(r.size),"material":r.get("material",0),"color":plain(r.get("color",Color.WHITE))})
		for k: String in ["tracks","sections","wheel_radius","rollers"]: if d.has(k): row[k] = plain(d[k]) if not d[k] is Dictionary else d[k].keys()
		row["bounds"] = plain(C.bounds(id))
		all[id] = row
	print("RIGS ",JSON.stringify(all))
	quit()
