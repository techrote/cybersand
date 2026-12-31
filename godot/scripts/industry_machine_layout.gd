extends RefCounted

# Versioned construction data. Relative port coordinates belong to a module,
# so a packed unit keeps the exact same recipe when moved.
const Catalog = preload("res://scripts/usable_catalog.gd")
const KINDS := ["stone_grinder","glass_reclaimer","brine_splitter","glass_kiln","steam_condenser",
	"cement_finisher","sludge_scrubber","metal_reclaimer","seed_incubator","firewarden",
	"hopper","conveyor","switch","sensor","transfer"]
const PROCESSORS := 10
const MAX_UNITS := 32
const MAX_ID := 999999
const FRAME := 28
const WATER := 3
const LAMP := 231
const MODES := ["finite","extended","persistent"]
const WATCH := ["material","near","lamp"]
const WHEN := ["all","any","none"]
const FLOW := ["both","in","out"]
const DRIVES := ["","valve:0","valve:1","valve:2","valve:3","valve:4","valve:5","valve:6","valve:7","drain","nozzle"]
const Bins = preload("res://scripts/industry_stock.gd")
const MATERIALS := Bins.MATERIALS
const TRANSIENT := {4:"Smoke",6:"Fire",34:"Spark"}


static func choices() -> Dictionary:
	# The stock catalogue owns every possible hopper material. Native
	# transients are also valid products, catalysts and sensing targets.
	var options := MATERIALS.duplicate()
	options.merge(TRANSIENT)
	return options


static func uses_port(row: Dictionary, output: bool) -> bool:
	match row.kind:
		"switch": return false
		"sensor": return not output
		"firewarden": return output
		"hopper": return row.flow != ("in" if output else "out")
	return true


static func storage(row: Dictionary) -> bool:
	return row.kind=="hopper" or (row.kind=="firewarden" and row.mode=="persistent")


static func fresh() -> Dictionary:
	return {"version":1,"next_id":1,"units":[]}


static func kinds() -> Array:
	return KINDS.duplicate()


static func name_for(kind: String) -> String:
	return Catalog.name_for(kind) if Catalog.has_usable(StringName(kind)) else kind.capitalize()


static func point(pair: Array) -> Vector2i:
	return Vector2i(int(pair[0]),int(pair[1]))


static func _expanded(recipe: Array) -> Array:
	var items := []
	for item: Array in recipe:
		for i: int in int(item[1]): items.append(item[0])
	return items


static func unit(id: int, kind: String, cell: Vector2i, options: Dictionary = {}) -> Dictionary:
	var recipe: Dictionary = Catalog.entry(kind)
	var belt := kind == "conveyor"
	var row := {"id":id,"kind":kind,"cell":[cell.x,cell.y],"enabled":true,"existing":false,
		"inlet":[-4,-2] if belt else [-3,1],"outlet":[5,-2] if belt else [3,1],
		"mode":"persistent" if recipe.is_empty() else "finite",
		"inputs":_expanded(recipe.get("inputs",[])),"outputs":_expanded(recipe.get("outputs",[])),
		"material":WATER if kind == "firewarden" else 2,"capacity":64,"stored":0,
		"period":roundi(float(recipe.cooldown)*60.0) if not recipe.is_empty() else (3 if belt else 10),
		"catalyst":-1,"sensor":"material","flow":"both","links":[],"when":"all","drive":""}
	row.merge(options.duplicate(true),true)
	return row


static func stamp(row: Dictionary) -> Array:
	var p := point(row.cell)
	var half := 4 if row.kind == "conveyor" else 2
	return [p.x-half,p.y-1,half*2+1,3,FRAME]


static func box(row: Dictionary) -> Rect2i:
	var area := stamp(row)
	return Rect2i(area[0],area[1],area[2],area[3])


static func _whole(n: Variant, lo: int, hi: int) -> bool:
	return (n is int or n is float) and n >= lo and n <= hi and floor(n) == n


static func _pair(values: Variant, lo: int, hi: int) -> bool:
	return values is Array and values.size() == 2 and _whole(values[0],lo,hi) and _whole(values[1],lo,hi)


static func canonical(config: Dictionary) -> Dictionary:
	var result := fresh()
	result.next_id = int(config.next_id)
	for entry: Dictionary in config.units:
		var row := entry.duplicate(true)
		for field: String in ["id","period","stored","capacity","material","catalyst"]: row[field] = int(row[field])
		for field: String in ["cell","inlet","outlet","inputs","outputs","links"]:
			for i: int in row[field].size(): row[field][i] = int(row[field][i])
		result.units.append(row)
	return result


static func _ports(row: Dictionary, output: bool) -> Array[Vector2i]:
	var p := point(row.cell)+point(row.outlet if output else row.inlet)
	var ports: Array[Vector2i] = [p]
	if (row.outputs if output else row.inputs).size() > 1: ports.append(p+Vector2i.UP)
	return ports


static func problem(config: Variant, extent: Vector2i) -> String:
	if not config is Dictionary or config.size() != 3 or not _whole(config.get("version"),1,1) \
			or not _whole(config.get("next_id"),1,MAX_ID+1) or not config.get("units") is Array \
			or config.units.size() > MAX_UNITS:
		return "Machines need a version 1 plan with up to 32 units."
	var bounds := Rect2i(Vector2i.ZERO,extent)
	var materials := choices()
	var expected := unit(1,"hopper",Vector2i.ZERO)
	var frames: Array[Rect2i] = []
	var ids := {}
	var drives := {}
	for row: Variant in config.units:
		if not row is Dictionary or row.size()!=expected.size() or not row.has_all(expected.keys()) \
				or not row.kind is String or row.kind not in KINDS or not _whole(row.id,1,int(config.next_id)-1) \
				or ids.has(int(row.id)) or not row.enabled is bool or not row.existing is bool:
			return "Unknown machine or duplicate ID."
		ids[int(row.id)] = true
		if not _pair(row.cell,0,8191) or not _pair(row.inlet,-12,12) or not _pair(row.outlet,-12,12):
			return "Choose a center and relative ports within 12 cells."
		var area := box(row)
		if not bounds.encloses(area) or not bounds.has_point(point(row.cell)+Vector2i(0,2)):
			return "Keep the frame and support inside Play."
		for other: Rect2i in frames:
			if area.intersects(other): return "Machine frames cannot overlap."
		frames.append(area)
		if not _whole(row.period,1,600) or not _whole(row.capacity,1,256) or not _whole(row.stored,0,int(row.capacity)) \
				or not _whole(row.material,2,4095) or int(row.material) not in materials \
				or not _whole(row.catalyst,-1,4095) or (row.catalyst>0 and int(row.catalyst) not in materials) \
				or (storage(row) and int(row.material) not in MATERIALS) or (row.stored>0 and not storage(row)) \
				or (row.kind=="firewarden" and row.material!=WATER):
			return "Check machine material, catalyst, capacity, period and supply."
		if row.mode not in MODES or row.sensor not in WATCH or row.when not in WHEN or row.flow not in FLOW \
				or row.drive not in DRIVES or not row.links is Array or row.links.size()>2:
			return "Unknown operating mode, control or link."
		if row.kind in ["switch","sensor"] and row.mode!="persistent":
			return "Switches and sensors use continuous power."
		if row.drive != "":
			if row.drive in drives or row.kind not in ["sensor","switch"]:
				return "Only one switch or sensor may drive each liquid device."
			drives[row.drive] = true
		for list: Variant in [row.inputs,row.outputs]:
			if not list is Array or list.size() > 2: return "Use one or two recipe ports."
			for item: Variant in list:
				if not _whole(item,2,4095) or int(item) not in materials: return "Unknown recipe material."
		if row.kind == "firewarden":
			if not row.inputs.is_empty() or row.outputs.size()!=1 or int(row.outputs[0])!=WATER:
				return "Firewarden dispenses Water."
		elif KINDS.find(row.kind) < PROCESSORS:
			if row.outputs.is_empty() or row.inputs.size() < row.outputs.size():
				return "Each product needs an input. No free generation."
		elif not row.inputs.is_empty() or not row.outputs.is_empty():
			return "Recipes belong to processors."
		if row.kind == "conveyor" and not ((point(row.inlet)==Vector2i(-4,-2) and point(row.outlet)==Vector2i(5,-2)) \
				or (point(row.inlet)==Vector2i(4,-2) and point(row.outlet)==Vector2i(-5,-2))):
			return "Choose either belt direction."
		var occupied := {}
		var ports := []
		for output: bool in [false,true]:
			if uses_port(row,output): ports.append_array(_ports(row,output))
		for port: Vector2i in ports:
			if not bounds.has_point(port) or area.has_point(port) or occupied.has(port):
				return "Keep ports distinct, inside Play and outside their own frame."
			occupied[port] = true
	for row: Dictionary in config.units:
		var seen := {}
		for link: Variant in row.links:
			if not _whole(link,1,MAX_ID) or int(link)==int(row.id) or not ids.has(int(link)) or seen.has(int(link)):
				return "Choose distinct interlocks on existing units."
			seen[int(link)] = true
	return ""
