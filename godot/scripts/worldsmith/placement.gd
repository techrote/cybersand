extends RefCounted

## Where a piece would go, worked out in full before anything is touched. `survey` is what a
## pointer move can afford; `prepare` adds the exact cells and documents each owner will be given.
## Both are pure: no identity is taken and no owner is asked to change.
const Assembly = preload("res://scripts/worldsmith/assembly.gd")
const Structures = preload("res://scripts/workbench_structures_document.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Document = preload("res://scripts/depth/workbench_layer_document.gd")
const Planes = preload("res://scripts/worldsmith/authored_planes.gd")
const Patch = preload("res://scripts/workbench_gen_patch.gd")
const OVERLAPS := ["refuse","keep","replace"]
const OVERLAP_NAMES := {"refuse":"Only into open space","keep":"Keep what is there","replace":"Replace what is there"}
# overlap: what a present cell does to a different one already there.
# openings: whether the piece's own carve mask clears the destination.
# any_support: an outside tie may hold on to a different solid than it was made for.
const POLICY := {"overlap":"refuse","rear":"replace","openings":true,"any_support":false,"surfaces":"keep"}
const SHOWN := 64

var wb: Control
var planes: Planes
var _asset := {}
var _grids := {}              # layer -> PackedInt32Array
var _rows := {}               # layer -> [[y, x, w, byte run], …]
var _blank := {}
# What is being moved: {asset, area}, as it stands. Empty for a copy. The map is then judged as it
# will be once the piece has left its place, and stays as it is until both are done together.
var _lift := {}
var _under := {}
var _home := false            # in hand just as it stands, so putting it back where it was does nothing


func _init(bench: Control, authored: Planes) -> void:
	wb = bench
	planes = authored


## The part of this map that `use` is about to put somewhere else. {} for none.
func lift(asset: Dictionary, area: Rect2i) -> void:
	_lift = {"asset":asset,"area":area} if not asset.is_empty() else {}
	_under.clear()


func moving() -> bool: return not _lift.is_empty()


func _image(id: String) -> Image:
	var whole := planes.image(id)
	if _lift.is_empty(): return whole
	var key := planes._edition(id)
	if _under.has(id) and _under[id][0] == key: return _under[id][1]
	var open: Image = whole.duplicate()
	for row: Array in (_lift.asset.play if id == "play" else _lift.asset.rear.get(id,{"cells":[]})).cells:
		open.fill_rect(Rect2i(_lift.area.position+Vector2i(row[0],row[1]),Vector2i(row[2],row[3])),Color(0,0,0))
	_under[id] = [key,open]
	return open


func _there(id: String, area: Rect2i) -> PackedByteArray: return Planes.region(_image(id),area)


## The structures that stay where they are. A support zone goes along only when all of it does.
func _standing() -> Dictionary:
	var held: Dictionary = wb.applied.get("structures",Structures.fresh())
	if _lift.is_empty(): return held
	var gone := going()
	var out := held.duplicate(false)
	for table: String in Assembly.TABLES: out[table] = held[table].filter(func(row: Dictionary) -> bool: return not gone.has(row.id))
	return out


func going() -> Dictionary:
	var out := {}
	if _lift.is_empty(): return out
	var s: Dictionary = _lift.asset.structures
	for row: Dictionary in s.joins+s.foreground: out[row.id] = true
	for zone: Dictionary in wb.applied.get("structures",Structures.fresh()).regions:
		# Stock that stays behind in a zone keeps the zone.
		if not _lift.area.encloses(Structures.rect(zone)): continue
		var left := _there("play",Structures.rect(zone))
		if left.count(0) == left.size() and s.regions.any(func(r: Dictionary) -> bool: return r.id == zone.id): out[zone.id] = true
	return out


func use(asset: Dictionary) -> void:
	_asset = asset
	_home = not _lift.is_empty() and ["size","play","rear","lights","structures"].all(func(key: String) -> bool: return asset[key] == _lift.asset[key])
	_grids.clear()
	_rows.clear()


func asset() -> Dictionary: return _asset


func layers() -> Array[String]:
	var out: Array[String] = []
	for id: String in Assembly.REAR: if _asset.rear.has(id): out.append(id)
	if "play" in Assembly.owners(_asset): out.append("play")
	return out


func grid(id: String) -> PackedInt32Array:
	if not _grids.has(id): _grids[id] = Assembly.raster(_asset.play if id == "play" else _asset.rear[id],Assembly.size_of(_asset))
	return _grids[id]


# Runs of one value a row, each with the three-byte pattern it would have in an authored plane.
func _runs(id: String) -> Array:
	if _rows.has(id): return _rows[id]
	var made := []
	var cells := grid(id)
	var size := Assembly.size_of(_asset)
	for y: int in size.y:
		var x := 0
		while x < size.x:
			var value := cells[y*size.x+x]
			var start := x
			x += 1
			while x < size.x and cells[y*size.x+x] == value: x += 1
			if value == Assembly.ABSENT: continue
			made.append([y,start,x-start,value,_pattern(value,x-start)])
	_rows[id] = made
	return made


func _pattern(value: int, width: int) -> PackedByteArray:
	var key := value << 12 | width
	if not _blank.has(key):
		var run := PackedByteArray()
		run.resize(width*3)
		if value:
			for i: int in width:
				run[i*3] = value & 255
				run[i*3+1] = value >> 8 & 255
				run[i*3+2] = value >> 16 & 255
		_blank[key] = run
	return _blank[key]


## Everything a prepared plan depends on. If any of it has moved by the time the hand lets go,
## the plan is stale and is refused whole.
func fence() -> Dictionary:
	var editor: Control = wb.paint_editor
	var strata: Node = wb.strata if is_instance_valid(wb.strata) else null
	var layered: bool = strata != null and strata.has_document()
	return {"world":editor._source(editor._current()),"edits":wb.applied.edits.size(),"actions":editor.completed_actions,
		"structures":wb.applied.get("structures",{}).hash(),"layers":strata.layer_owner.generation() if layered else -1,
		"revisions":strata._document.planes.map(func(row: Dictionary) -> int: return int(row.revision)) if layered else [],
		"shown":strata._document.planes.map(func(row: Dictionary) -> Array: return [row.visible,row.locked]) if layered else [],
		"lights":strata.placed_lights().hash() if layered else 0,"surfaces":strata.surfaces().hash() if layered else 0}


## What stands in the way of any placement just now, whatever the piece.
func obstacle() -> String:
	if wb.applied.is_empty(): return "Open a map first."
	if wb.host.has_method(&"workbench_mechanical_active") and (wb.host.workbench_mechanical_active() or wb._mechanical_owner_retired()):
		return "This World is running with Breakable or Structures. Switch it off to edit the start."
	if not wb.host.paused: return "Pause to build."
	if wb.busy(): return "Wait for the current edit."
	if wb.paint_editor.recovery_required(): return "Undo the partial paint edit first."
	var lab: Window = wb.host.workbench_mechanics._panel if is_instance_valid(wb.host.workbench_mechanics) else null
	if is_instance_valid(lab) and not lab.applied.is_empty() and lab.draft != lab.applied and lab._generation == wb.host.last_uploaded_world_generation:
		return "Apply or revert the staged Structures edit first."
	return wb.authored_world_change_block_reason()


func _locks(plane: String) -> Array[Rect2i]:
	var boxes: Array = []
	var review: Control = wb.paint_editor.review
	if is_instance_valid(review): boxes.append_array(review._locks)
	if plane == "play":
		boxes.append_array(Patch.protections(wb.applied,"play"))
		if wb.applied.get("source",[]).size() == 3: boxes.append([int(wb.applied.source[0]),int(wb.applied.source[1]),4,24])
	elif is_instance_valid(wb.strata) and wb.strata.has_document():
		boxes.append_array(Patch.protections({"extent":wb.applied.extent,"gen_regions":Document.plane(wb.strata._document,plane).get("gen_regions",[])},plane))
	var out: Array[Rect2i] = []
	for box: Array in boxes: out.append(Assembly.rect(box))
	return out


## Counts, conflicts and the cells worth marking, for the piece with its top left at `corner`.
func survey(corner: Vector2i, policy: Dictionary) -> Dictionary:
	var size := Assembly.size_of(_asset)
	var area := Rect2i(corner,size)
	var out := {"corner":corner,"area":area,"conflicts":[],"notes":[],"counts":{},"marks":{"replaced":[],"blocked":[],"cleared":[],"kept":[]}}
	var refuse := func(owner: String, why: String, box := Rect2i()) -> void:
		if out.conflicts.size() < SHOWN: out.conflicts.append({"owner":owner,"why":why,"box":box})
	if not Rect2i(Vector2i.ZERO,Setup.extent_of(wb.applied)).encloses(area):
		refuse.call("","Part of the piece would lie outside the map.",area)
		return out
	if _home and corner == _lift.area.position:
		refuse.call("","It already stands here.")
		return out
	var strata: Node = wb.strata if is_instance_valid(wb.strata) else null
	var layered: bool = strata != null and strata.enabled()
	for id: String in layers():
		if id != "play":
			if not layered: refuse.call(id,"This map has no layers yet. Turn them on, or leave the rear parts out."); break
			var stop: String = strata.layer_owner.edit_error(id)
			if not stop.is_empty(): refuse.call(id,"%s: %s" % [Assembly.OWNER_NAMES[id],stop]); continue
			if strata._publication_errors.has(id): refuse.call(id,"%s needs the map saved and reopened first." % Assembly.OWNER_NAMES[id]); continue
			if absf(float(Document.plane(strata._document,id).depth)-float(_asset.rear[id].depth)) > 0.01:
				out.notes.append("%s stands at depth %.2f here, %.2f where it was made." % [Assembly.OWNER_NAMES[id],float(Document.plane(strata._document,id).depth),float(_asset.rear[id].depth)])
		_count(out,id,corner,policy,refuse)
		if _lift.is_empty(): continue
		var rows: Array = (_lift.asset.play if id == "play" else _lift.asset.rear[id]).cells
		for guard: Rect2i in _locks(id):
			if guard.intersects(_lift.area) and rows.any(func(row: Array) -> bool: return guard.intersects(Rect2i(_lift.area.position+Vector2i(row[0],row[1]),Vector2i(row[2],row[3])))):
				refuse.call(id,"Is protected where it stands.",guard)
				break
	if "play" in layers():
		for box: Array in _asset.clearance:
			var clear := Assembly.rect(box)
			clear.position += corner
			var raw := _there("play",clear)
			if raw.count(0) != raw.size(): refuse.call("play","Has to stay open for the piece to work.",clear)
	if not _asset.lights.is_empty():
		if strata == null or not strata.has_document(): refuse.call("lights","This map has no layers yet. Turn them on, or leave the lamps out.")
		elif _lift.is_empty() and strata.placed_lights().size()+_asset.lights.size() > Assembly.Lights.MOST:
			refuse.call("lights","This map has %d lamps and can hold %d. The piece brings %d." % [strata.placed_lights().size(),Assembly.Lights.MOST,_asset.lights.size()])
	_ties(out,corner,policy,refuse)
	_spare(corner,policy,refuse)
	if _asset.has("surfaces") and policy.surfaces == "keep": out.notes.append("Surface tuning is map-wide. This map keeps its own.")
	if _asset.has("cast"): refuse.call("cast","Machines rebuild the whole session, so they cannot share one Undo with drawing. Leave them out here and place them from Kits.")
	if _asset.structures.joins.size() > 0 and "play" not in layers(): refuse.call("structures","Ties need the Play parts they hold.")
	return out


func _count(out: Dictionary, id: String, corner: Vector2i, policy: Dictionary, refuse: Callable) -> void:
	var size := Assembly.size_of(_asset)
	var raw := _there(id,Rect2i(corner,size))
	var counts := {"added":0,"replaced":0,"cleared":0,"kept":0,"same":0}
	var overlap: String = policy.overlap if id == "play" else policy.rear
	var marks: Dictionary = out.marks
	var clash := 0
	var first := Rect2i()
	for run: Array in _runs(id):
		var width: int = run[2]
		var from: int = (int(run[0])*size.x+int(run[1]))*3
		var there := raw.slice(from,from+width*3)
		if run[3] == 0 and not policy.openings: continue
		if there == run[4]: counts.same += width; continue
		if there == _pattern(0,width): counts.added += width; continue
		# Mixed or different. Find the cells themselves.
		var x := 0
		while x < width:
			var at := from+x*3
			var was := raw[at] | raw[at+1] << 8 | raw[at+2] << 16
			var start := x
			x += 1
			while x < width and (raw[from+x*3] | raw[from+x*3+1] << 8 | raw[from+x*3+2] << 16) == was: x += 1
			var n := x-start
			if was == run[3]: counts.same += n; continue
			if was == 0: counts.added += n; continue
			var box := Rect2i(corner+Vector2i(int(run[1])+start,run[0]),Vector2i(n,1))
			if run[3] == 0:
				counts.cleared += n
				if id == "play": marks.cleared.append(box)
			elif overlap == "keep":
				counts.kept += n
				if id == "play": marks.kept.append(box)
			else:
				counts.replaced += n
				if id == "play": (marks.blocked if overlap == "refuse" else marks.replaced).append(box)
			if overlap == "refuse" and run[3] != 0:
				clash += n
				if not first.has_area(): first = box
	out.counts[id] = counts
	if not _lift.is_empty() and counts.kept > 0: refuse.call(id,"%d cells of what you are moving would be lost under what is there." % counts.kept)
	if clash > 0: refuse.call(id,"%d cells are already taken. Move it, or choose what gives way." % clash,first)
	# What an author protected is never written, whatever the policy.
	var guards := _locks(id)
	if guards.is_empty(): return
	var cells := grid(id)
	var shielded := _shield(size)
	for guard: Rect2i in guards:
		var cut := guard.intersection(Rect2i(corner,size))
		for y: int in range(cut.position.y,cut.end.y):
			for x: int in range(cut.position.x,cut.end.x):
				var at := (y-corner.y)*size.x+x-corner.x
				if cells[at] == Assembly.ABSENT or (id == "play" and not shielded.is_empty() and shielded[at]): continue
				refuse.call(id,"Would draw over a protected area.",cut)
				cut = Rect2i()
				break
			if not cut.has_area(): break


# The piece's own protected cells: whatever the destination has there stays.
func _shield(size: Vector2i) -> PackedByteArray:
	var out := PackedByteArray()
	# What is moved brings all of itself. Skipping cells is for copies.
	if _asset.protect.is_empty() or not _lift.is_empty(): return out
	out.resize(size.x*size.y)
	for box: Array in _asset.protect:
		for y: int in range(box[1],box[1]+box[3]):
			for x: int in range(y*size.x+box[0],y*size.x+box[0]+box[2]): out[x] = 1
	return out


## The Play value a cell would have once the piece is in.
func _after(cell: Vector2i, corner: Vector2i, policy: Dictionary) -> int:
	var was := Planes.value(_image("play"),cell)
	var local := cell-corner
	var size := Assembly.size_of(_asset)
	if "play" not in layers() or not Rect2i(Vector2i.ZERO,size).has_point(local): return was
	if _lift.is_empty(): for box: Array in _asset.protect: if Assembly.rect(box).has_point(local): return was
	var value := grid("play")[local.y*size.x+local.x]
	if value == Assembly.ABSENT or (value == 0 and not policy.openings) or (value != 0 and was != 0 and policy.overlap == "keep"): return was
	return value


func _ties(out: Dictionary, corner: Vector2i, policy: Dictionary, refuse: Callable) -> void:
	var s: Dictionary = _asset.structures
	if s.values().all(func(rows: Array) -> bool: return rows.is_empty()): return
	var held := _standing()
	var canvas := Rect2i(Vector2i.ZERO,Setup.extent_of(wb.applied))
	var local := {"version":1,"defaults":held.defaults,"materials":held.materials,"regions":held.regions+_moved(s.regions,corner)}
	for join: Dictionary in s.joins:
		var a := corner+Structures.point(join.a)
		var b := corner+Structures.point(join.b)
		var name := str(join.get("name",join.id))
		if not canvas.has_point(a): refuse.call("structures","Tie %s would hang from outside the map." % name,Rect2i(b,Vector2i.ONE)); continue
		var has := CyberMaterialFinish.material_of(_after(a,corner,policy))
		if has != int(join.ma) and not (policy.any_support and has != 0 and Structures.point(join.a) != Structures.point(join.b) and _outside(join)):
			refuse.call("structures","Tie %s needs %s at its support. There is %s." % [name,_stock(int(join.ma)),_stock(has)],Rect2i(a-Vector2i.ONE,Vector2i(3,3)))
			continue
		if CyberMaterialFinish.material_of(_after(b,corner,policy)) != int(join.mb): refuse.call("structures","Tie %s would hold nothing." % name,Rect2i(b-Vector2i.ONE,Vector2i(3,3))); continue
		if not Structures.effective(local,a,has).fixed: refuse.call("structures","Tie %s needs a support fixed to the hull. Mark one in Structures." % name,Rect2i(a-Vector2i.ONE,Vector2i(3,3)))
	for front: Dictionary in s.foreground:
		var box := Structures.rect(front)
		box.position += corner
		for other: Dictionary in held.foreground:
			if Structures.rect(other).intersects(box): refuse.call("structures","%s would hang where %s hangs." % [front.id,other.id],box)
		# A piece that can come loose needs its own room. What only looks hung may lie over Play.
		if not front.physical or not canvas.encloses(box): continue
		var raw := _there("play",box)
		if raw.count(0) != raw.size(): refuse.call("structures","%s would hang inside solid material." % front.id,box)
	for table: String in ["regions","joins","foreground"]:
		if held[table].size()+s[table].size() > Structures.TABLES[table]: refuse.call("structures","The map has no room for more %s." % table)
	for rule: Dictionary in s.materials:
		for own: Dictionary in held.materials:
			if int(own.material) == int(rule.material) and own != rule: out.notes.append("This map has its own rule for %s, and keeps it." % _stock(int(rule.material)))


## What is not part of the piece keeps what it hangs by. Drawing over a tie's steel, taking it
## away, or taking the zone that fixes it would cut that tie without a word.
func _spare(corner: Vector2i, policy: Dictionary, refuse: Callable) -> void:
	var held: Dictionary = wb.applied.get("structures",{})
	if held.is_empty(): return
	var size := Assembly.size_of(_asset)
	var to := Rect2i(corner,size)
	var gone := going()
	var left := _standing()
	for join: Dictionary in held.joins:
		if gone.has(join.id): continue
		var a := Structures.point(join.a)
		for end: Array in [[a,int(join.ma)],[Structures.point(join.b),int(join.mb)]]:
			if not to.has_point(end[0]) and (_lift.is_empty() or not _lift.area.has_point(end[0])): continue
			if CyberMaterialFinish.material_of(planes.at("play",end[0])) != end[1] or CyberMaterialFinish.material_of(_after(end[0],corner,policy)) == end[1]: continue
			refuse.call("structures","Would cut tie %s, which is not part of the piece." % str(join.get("name",join.id)),Rect2i(end[0]-Vector2i.ONE,Vector2i(3,3)))
			break
		if not _lift.is_empty() and Structures.effective(held,a,int(join.ma)).fixed and not Structures.effective(left,a,int(join.ma)).fixed:
			refuse.call("structures","Takes away the support of tie %s, which stays." % str(join.get("name",join.id)),Rect2i(a-Vector2i.ONE,Vector2i(3,3)))
	if "play" not in layers(): return
	var cells := grid("play")
	for front: Dictionary in held.foreground:
		var cut := Structures.rect(front).intersection(to)
		if not front.physical or gone.has(front.id) or not cut.has_area(): continue
		for y: int in range(cut.position.y,cut.end.y):
			var at := (y-corner.y)*size.x-corner.x
			if range(cut.position.x,cut.end.x).any(func(x: int) -> bool: return cells[at+x] > 0):
				refuse.call("structures","Would fill the room %s hangs in." % str(front.get("name",front.id)),cut)
				break


func _outside(join: Dictionary) -> bool: return not Rect2i(Vector2i.ZERO,Assembly.size_of(_asset)).has_point(Structures.point(join.a))
func _stock(id: int) -> String: return "open space" if id == 0 else str(wb.host.material_name(id)).capitalize()


static func _moved(rows: Array, by: Vector2i) -> Array:
	return rows.map(func(row: Dictionary) -> Dictionary:
		var copy := row.duplicate(true)
		for key: String in ["a","b","box"]:
			if copy.has(key):
				copy[key][0] += by.x
				copy[key][1] += by.y
		return copy)


## The full plan, or the reasons there is none. Identities are still the piece's own here.
func prepare(corner: Vector2i, policy: Dictionary) -> Dictionary:
	var plan := survey(corner,policy)
	var stop := obstacle()
	if not stop.is_empty(): plan.conflicts.push_front({"owner":"","why":stop,"box":Rect2i()})
	plan.fence = fence()
	plan.title = _asset.title
	plan.ok = plan.conflicts.is_empty()
	if not plan.ok: return plan
	var size := Assembly.size_of(_asset)
	plan.play = {"cells":PackedInt32Array(),"expected":PackedInt32Array()}
	plan.rear = {}
	for id: String in layers():
		var made := _cells(id,corner,size,policy)
		if not _lift.is_empty(): made = _joined(id,made)
		if made.expected.size() > Assembly.CELLS:
			plan.conflicts.append({"owner":id,"why":"Moving this touches %d cells. One step takes %d." % [made.expected.size(),Assembly.CELLS],"box":Rect2i()})
			plan.ok = false
			return plan
		if id == "play": plan.play = made
		elif not made.cells.is_empty(): plan.rear[id] = made
	plan.structures = {}
	var s: Dictionary = _asset.structures
	if s.values().any(func(rows: Array) -> bool: return not rows.is_empty()):
		plan.structures = {"materials":s.materials,"regions":_moved(s.regions,corner),"joins":_moved(s.joins,corner),"foreground":_moved(s.foreground,corner)}
		for join: Dictionary in plan.structures.joins: join.ma = CyberMaterialFinish.material_of(_after(Structures.point(join.a),corner,policy))
	plan.lights = _asset.lights.map(func(light: Dictionary) -> Dictionary:
		var copy := light.duplicate(true)
		copy.at = [copy.at[0]+corner.x,copy.at[1]+corner.y]
		return copy)
	plan.surfaces = {}
	if _asset.has("surfaces") and policy.surfaces != "keep":
		for key: String in _asset.surfaces: if policy.surfaces == "replace" or not wb.strata.surfaces().has(key): plan.surfaces[key] = _asset.surfaces[key].duplicate(true)
	return plan


## Leaving and arriving as one edit: what is vacated is opened, what is arrived on is written, and
## a cell that is both only gets its new value. `expected` is the map as it really stands now.
func _joined(id: String, arriving: Dictionary) -> Dictionary:
	var area: Rect2i = _lift.area
	var source := Assembly.raster(_lift.asset.play if id == "play" else _lift.asset.rear[id],area.size)
	var width := Setup.extent_of(wb.applied).x
	var final := {}
	for i: int in source.size(): if source[i] > 0: final[(area.position.y+i/area.size.x)*width+area.position.x+i%area.size.x] = 0
	for i: int in range(0,arriving.cells.size(),3): final[arriving.cells[i+1]*width+arriving.cells[i]] = arriving.cells[i+2]
	var order := PackedInt32Array(final.keys())
	order.sort()
	var real := planes.image(id).get_data()
	var out := {"cells":PackedInt32Array(),"expected":PackedInt32Array()}
	out.cells.resize(order.size()*3)
	out.expected.resize(order.size())
	var n := 0
	for at: int in order:
		var was := real[at*3] | real[at*3+1] << 8 | real[at*3+2] << 16
		if was == final[at]: continue
		out.cells[n*3] = at%width
		out.cells[n*3+1] = at/width
		out.cells[n*3+2] = final[at]
		out.expected[n] = was
		n += 1
	out.cells.resize(n*3)
	out.expected.resize(n)
	return out


func _cells(id: String, corner: Vector2i, size: Vector2i, policy: Dictionary) -> Dictionary:
	var source := grid(id)
	var raw := _there(id,Rect2i(corner,size))
	var shield := _shield(size) if id == "play" else PackedByteArray()
	var keep: bool = (policy.overlap if id == "play" else policy.rear) == "keep"
	var open: bool = policy.openings
	var cells := PackedInt32Array()
	var expected := PackedInt32Array()
	cells.resize(source.size()*3)
	expected.resize(source.size())
	var n := 0
	for i: int in source.size():
		var value := source[i]
		if value < 0 or (value == 0 and not open) or (not shield.is_empty() and shield[i]): continue
		var was := raw[i*3] | raw[i*3+1] << 8 | raw[i*3+2] << 16
		if keep and was != 0 and value != 0 and was != value: continue
		cells[n*3] = corner.x+i%size.x
		cells[n*3+1] = corner.y+i/size.x
		cells[n*3+2] = value
		expected[n] = was
		n += 1
	cells.resize(n*3)
	expected.resize(n)
	return {"cells":cells,"expected":expected}


## The plan that takes a captured part of this map out of it: cells opened, its lamps, ties and
## hung pieces gone. `relations` of the capture decide; nothing outside the selection is touched.
func removal(taken: Dictionary, area: Rect2i) -> Dictionary:
	use(taken)
	var plan := {"title":"Clear "+str(taken.title),"conflicts":[],"notes":[],"surfaces":{},"rear":{},"play":{"cells":PackedInt32Array(),"expected":PackedInt32Array()},"structures":{},"lights":[]}
	var stop := obstacle()
	if not stop.is_empty(): plan.conflicts.append({"owner":"","why":stop,"box":Rect2i()})
	var size := Assembly.size_of(taken)
	for id: String in layers():
		if id != "play":
			var why: String = wb.strata.layer_owner.edit_error(id)
			if not why.is_empty(): plan.conflicts.append({"owner":id,"why":why,"box":Rect2i()}); continue
		for guard: Rect2i in _locks(id): if guard.intersects(area): plan.conflicts.append({"owner":id,"why":"Would clear a protected area.","box":guard}); break
		var made := _cells(id,area.position,size,POLICY.merged({"overlap":"replace","rear":"replace"},true))
		made.expected = PackedInt32Array()
		for i: int in range(0,made.cells.size(),3):
			made.expected.append(made.cells[i+2])
			made.cells[i+2] = 0
		if id == "play": plan.play = made
		elif not made.cells.is_empty(): plan.rear[id] = made
	plan.fence = fence()
	plan.ok = plan.conflicts.is_empty()
	return plan


## How far down the piece can go before something solid on Play stops it. -1: nothing does.
func fall(corner: Vector2i) -> int:
	var size := Assembly.size_of(_asset)
	var extent := Setup.extent_of(wb.applied)
	var low := PackedInt32Array()
	low.resize(size.x)
	low.fill(-1)
	for run: Array in _runs("play") if "play" in layers() else []:
		if run[3] == 0: continue
		for x: int in range(run[1],run[1]+run[2]): low[x] = maxi(low[x],run[0])
	var depth := extent.y-corner.y
	if depth <= 0 or corner.x < 0 or corner.x+size.x > extent.x or corner.y < 0: return -1
	var raw := planes.bytes("play",Rect2i(corner,Vector2i(size.x,depth)))
	var best := depth-size.y
	var met := false
	for x: int in size.x:
		if low[x] < 0: continue
		for y: int in range(low[x]+1,mini(depth,low[x]+best+2)):
			var at := (y*size.x+x)*3
			if raw[at] == 0 and raw[at+1] == 0: continue
			best = mini(best,y-low[x]-1)
			met = true
			break
	return best if met and best >= 0 else -1


## The nearest place where one of the piece's sockets meets one that faces it. {} when none does.
func meet(corner: Vector2i, others: Array, reach := 14) -> Dictionary:
	var best := {}
	var nearest := reach*reach+1
	for socket: Dictionary in _asset.sockets:
		if socket.has("join"): continue
		for other: Dictionary in others:
			if other.kind != socket.kind or Assembly.FACINGS.find(other.facing) != (Assembly.FACINGS.find(socket.facing)+2)%4: continue
			var step: Vector2i = [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP][Assembly.FACINGS.find(other.facing)]
			var to: Vector2i = other.cell+step-Structures.point(socket.at)
			var far: int = (to-corner).length_squared()
			if far < nearest:
				nearest = far
				best = {"corner":to,"socket":socket.id,"other":other.id,"cell":other.cell}
	return best
