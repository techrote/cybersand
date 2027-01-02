extends RefCounted

## Where a piece would go, worked out in full before anything is touched. `survey` is what a
## pointer move can afford; `prepare` adds the exact cells and documents each owner will be given.
## Both are pure: no identity is taken and no owner is asked to change.
const Assembly = preload("res://scripts/worldsmith/assembly.gd")
const Crew = preload("res://scripts/worldsmith/crew.gd")
const Structures = preload("res://scripts/workbench_structures_document.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Document = preload("res://scripts/depth/workbench_layer_document.gd")
const Planes = preload("res://scripts/worldsmith/authored_planes.gd")
const Patch = preload("res://scripts/workbench_gen_patch.gd")
const Groups = preload("res://scripts/worldsmith/groups.gd")
const Gear = preload("res://scripts/worldsmith/gear.gd")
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
var _rows := {}               # layer -> [[y, x, w, value, byte run], …]
var _lines := {}              # the same by row
var _blank := {}
# What is being moved: {asset, area}, as it stands. Empty for a copy. The map is then judged as it
# will be once the piece has left its place, and stays as it is until both are done together.
var _stands: Variant = null         # what standing this way does to it, asked once
var _lift := {}
var _under := {}
var _home := false            # in hand just as it stands, so putting it back where it was does nothing


func _init(bench: Control, authored: Planes) -> void:
	wb = bench
	planes = authored


## The part of this map that `use` is about to put somewhere else. {} for none.
func lift(asset: Dictionary, area: Rect2i, pieces: Array = [], crew_ := []) -> void:
	_lift = {"asset":asset,"area":area,"pieces":pieces,"crew":crew_} if not asset.is_empty() else {}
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
	_stands = null
	_home = not _lift.is_empty() and ["size","play","rear","lights","structures"].all(func(key: String) -> bool: return asset[key] == _lift.asset[key])
	_grids.clear()
	_rows.clear()
	_lines.clear()


func asset() -> Dictionary: return _asset


func layers() -> Array[String]:
	var out: Array[String] = []
	for id: String in Assembly.REAR: if _asset.rear.has(id): out.append(id)
	if "play" in Assembly.owners(_asset): out.append("play")
	return out


## The whole rectangle, a value a cell. For small pieces and pictures; planning goes by runs.
func grid(id: String) -> PackedInt32Array:
	if not _grids.has(id): _grids[id] = Assembly.raster(_asset.play if id == "play" else _asset.rear[id],Assembly.size_of(_asset))
	return _grids[id]


# Runs of one value a row, each with the three-byte pattern it would have in an authored plane.
func _runs(id: String) -> Array:
	if _rows.has(id): return _rows[id]
	var made := Assembly.spans(_asset.play if id == "play" else _asset.rear[id])
	var lines := {}
	for run: Array in made:
		run.append(_pattern(run[3],run[2]))
		if not lines.has(run[0]): lines[run[0]] = []
		lines[run[0]].append(run)
	_rows[id] = made
	_lines[id] = lines
	return made


## What the piece says about one of its cells.
func value_at(id: String, local: Vector2i) -> int:
	_runs(id)
	for run: Array in _lines[id].get(local.y,[]): if local.x >= run[1] and local.x < run[1]+run[2]: return run[3]
	return Assembly.ABSENT


## Whether it writes anything in a part of itself.
func _touches(id: String, cut: Rect2i, drawn := false) -> bool:
	_runs(id)
	for y: int in range(cut.position.y,cut.end.y):
		for run: Array in _lines[id].get(y,[]): if run[1] < cut.end.x and run[1]+run[2] > cut.position.x and (not drawn or run[3] > 0): return true
	return false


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
		"structures":wb.applied.get("structures",{}).hash(),"pieces":wb.applied.get(Groups.KEY,[]).hash(),"layers":strata.layer_owner.generation() if layered else -1,
		"revisions":strata._document.planes.map(func(row: Dictionary) -> int: return int(row.revision)) if layered else [],
		"shown":strata._document.planes.map(func(row: Dictionary) -> Array: return [row.visible,row.locked]) if layered else [],
		"gear":wb.applied.get("equipment",{}).hash(),"lights":strata.placed_lights().hash() if layered else 0,"surfaces":strata.surfaces().hash() if layered else 0}


## How full the start's lists are, and how much of what is left this piece would take at most.
func budget(piece := {}) -> Dictionary:
	var out := {"play":[wb.applied.edits.size(),Setup.MAX_STAMPS,0]}
	if is_instance_valid(wb.strata) and wb.strata.has_document(): for id: String in Assembly.REAR: out[id] = [Document.plane(wb.strata._document,id).rectangles.size(),Document.MAX_RECTANGLES,0]
	if not piece.is_empty():
		out.play[2] = piece.play.cells.size()+piece.play.carve.size()
		for id: String in piece.rear: if out.has(id): out[id][2] = piece.rear[id].cells.size()+piece.rear[id].carve.size()
	return out


static func budget_line(all: Dictionary, always := false) -> String:
	var out := PackedStringArray()
	for id: String in all:
		var row: Array = all[id]
		if row[0]+row[2] > row[1]: out.append("%s is too full: %d of %d, and this may take %d." % [Assembly.OWNER_NAMES[id],row[0],row[1],row[2]])
		elif always or (row[2] > 0 and row[0]+row[2] > row[1]*0.7): out.append("%s %d%% full%s" % [Assembly.OWNER_NAMES[id],row[0]*100/row[1],", %d%% with this" % ((row[0]+row[2])*100/row[1]) if row[2] > 0 else ""])
	return " · ".join(out)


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
		var rows: Array = (_lift.asset.play if id == "play" else _lift.asset.rear.get(id,{"cells":[]})).cells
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
		else:
			var stay: int = strata.placed_lights().size()-(_lift.asset.lights.size() if not _lift.is_empty() else 0)
			if stay+_asset.lights.size() > Assembly.Lights.MOST: refuse.call("lights","This map has %d lamps and can hold %d. The piece brings %d." % [stay,Assembly.Lights.MOST,_asset.lights.size()])
	_ties(out,corner,policy,refuse)
	_spare(corner,policy,refuse)
	_joints(out,corner,policy,refuse)
	if _stands == null: _stands = [Assembly.unhung(_asset),Assembly.outlets(_asset)]
	for name_: String in _stands[0]: out.notes.append("“%s” is not under its support this way round. It swings or falls as soon as play begins." % name_)
	if not _stands[1].is_empty():
		var around := Rect2i(corner-Vector2i.ONE,size+Vector2i(2,2)).intersection(Rect2i(Vector2i.ZERO,Setup.extent_of(wb.applied)))
		var there := _there("play",around)
		var open := 0
		for c: Vector2i in _stands[1]:
			var i := ((corner.y+c.y-around.position.y)*around.size.x+corner.x+c.x-around.position.x)*3
			if around.has_point(corner+c) and there[i] == 0 and there[i+1] == 0: open += 1
		if open > 0: out.notes.append("Its liquid has %d cells open below or beside it here. It runs out as soon as play begins." % open)
	if _asset.has("surfaces") and policy.surfaces == "keep": out.notes.append("Surface tuning is map-wide. This map keeps its own.")
	if _asset.has("cast"): refuse.call("cast","This piece was kept before machines could be part of one. Leave them out here and place them from Kits.")
	if _asset.has("crew"): _machines(out,corner,policy,refuse)
	_devices(out,corner,policy,refuse)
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
	for guard: Rect2i in _locks(id):
		var cut := guard.intersection(Rect2i(corner,size))
		if not cut.has_area(): continue
		cut.position -= corner
		if id == "play" and _lift.is_empty() and _asset.protect.any(func(box: Array) -> bool: return Assembly.rect(box).encloses(cut)): continue
		if _touches(id,cut): refuse.call(id,"Would draw over a protected area.",Rect2i(cut.position+corner,cut.size))


## Play over a part of the map as it would be with the piece in.
func after(corner: Vector2i, policy: Dictionary, area: Rect2i) -> Image:
	var canvas := Rect2i(Vector2i.ZERO,Setup.extent_of(wb.applied))
	var out := Image.create_empty(area.size.x,area.size.y,false,Image.FORMAT_RGB8)
	var cut := area.intersection(canvas)
	if not cut.has_area(): return out
	out.blit_rect(_image("play"),cut,cut.position-area.position)
	if _asset.is_empty() or policy.get("overlap","") == "keep": return out
	for box: Array in _asset.play.carve if policy.get("openings",true) else []: out.fill_rect(Rect2i(corner-area.position+Vector2i(box[0],box[1]),Vector2i(box[2],box[3])),Color8(0,0,0))
	for box: Array in _asset.play.cells: out.fill_rect(Rect2i(corner-area.position+Vector2i(box[0],box[1]),Vector2i(box[2],box[3])),Color8(int(box[4]) & 255,int(box[4]) >> 8 & 255,int(box[4]) >> 16 & 255))
	return out


# The piece's own protected cells: whatever the destination has there stays.
func _shield() -> Array:
	# What is moved brings all of itself. Skipping cells is for copies.
	return [] if not _lift.is_empty() else _asset.protect.map(func(box: Array) -> Rect2i: return Assembly.rect(box))


## The Play value a cell would have once the piece is in.
func _after(cell: Vector2i, corner: Vector2i, policy: Dictionary) -> int:
	var was := Planes.value(_image("play"),cell)
	var local := cell-corner
	var size := Assembly.size_of(_asset)
	if "play" not in layers() or not Rect2i(Vector2i.ZERO,size).has_point(local): return was
	if _lift.is_empty(): for box: Array in _asset.protect: if Assembly.rect(box).has_point(local): return was
	var value := value_at("play",local)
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
	for front: Dictionary in held.foreground:
		var cut := Structures.rect(front).intersection(to)
		if not front.physical or gone.has(front.id) or not cut.has_area(): continue
		if _touches("play",Rect2i(cut.position-corner,cut.size),true): refuse.call("structures","Would fill the room %s hangs in." % str(front.get("name",front.id)),cut)


## What the piece's sockets really come to here. `joints` holds every pair that meets, with the
## cells they share. A mount must have something to sit on. Nothing is joined by saying so.
func _joints(out: Dictionary, corner: Vector2i, policy: Dictionary, refuse: Callable) -> void:
	out.joints = []
	if _asset.sockets.is_empty(): return
	var after := func(cell: Vector2i) -> int: return _after(cell,corner,policy) if Rect2i(Vector2i.ZERO,Setup.extent_of(wb.applied)).has_point(cell) else 0
	var here := sockets_here()
	for socket: Dictionary in _asset.sockets:
		if socket.has("join"): continue
		var own := socket.duplicate()
		own.at = [socket.at[0]+corner.x,socket.at[1]+corner.y]
		if socket.kind == "mount":
			if "play" not in layers() and not _asset.rear.has("scripted"): continue
			var held := 0
			var face := Assembly.face(own)
			var step := Assembly.step(socket.facing)
			for y: int in range(face.position.y,face.end.y): for x: int in range(face.position.x,face.end.x): if after.call(Vector2i(x,y)+step) != 0: held += 1
			out.joints.append({"kind":"mount","with":"","touch":held,"of":face.get_area()})
			if held == 0 and not policy.any_support: refuse.call("play","%s needs something solid to sit on, %s of it." % [str(_asset.title),{"up":"above","down":"below","left":"left","right":"right"}[socket.facing]],Rect2i(face.position+step,face.size))
			continue
		for other: Dictionary in here:
			if not Assembly.mates(own,other): continue
			var met := contact(own,other,after)
			met.with = other.get("piece",other.id)
			out.joints.append(met)
			out.notes.append(joint_line(met))


static func joint_line(met: Dictionary) -> String:
	if met.kind == "mount": return "Sits on %d of %d cells." % [met.touch,met.of]
	if met.kind == "decor": return "Looks joined to %s. Nothing holds." % met.with
	if met.touch == 0: return "Meets %s, but no cell %s. Not joined." % [met.with,"touches" if met.kind == "edge" else "is open to the other"]
	return "%s %s over %d of %d cells." % ["Solid with" if met.kind == "edge" else "Opens into",met.with,met.touch,met.of]


## Against the surface a mount faces, if one is near. `corner` unchanged when none is.
func seat(corner: Vector2i, reach := 24) -> Vector2i:
	var canvas := Rect2i(Vector2i.ZERO,Setup.extent_of(wb.applied))
	for socket: Dictionary in _asset.sockets:
		if socket.kind != "mount": continue
		var step := Assembly.step(socket.facing)
		var from := corner+Structures.point(socket.at)
		for far: int in range(0,reach+1):
			for way: int in [1,-1]:
				var at := from+step*far*way
				if not canvas.has_point(at) or not canvas.has_point(at+step): continue
				if Planes.value(_image("play"),at) == 0 and Planes.value(_image("play"),at+step) != 0: return corner+step*far*way
	return corner


func _outside(join: Dictionary) -> bool: return not Rect2i(Vector2i.ZERO,Assembly.size_of(_asset)).has_point(Structures.point(join.a))
func _stock(id: int) -> String: return "open space" if id == 0 else str(wb.host.material_name(id)).capitalize()


## A tie that hangs from outside, made to hold on to the first solid thing in its line here.
## {"asset","line"} or {"error"}. Only the author asks for this; nothing is reconnected unasked.
func reach_support(corner: Vector2i) -> Dictionary:
	var out := _asset.duplicate(true)
	var canvas := Rect2i(Vector2i.ZERO,Setup.extent_of(wb.applied))
	var held := _standing()
	var told := PackedStringArray()
	for join: Dictionary in out.structures.joins:
		if not _outside(join): continue
		var from := corner+Structures.point(join.b)
		var way := Vector2(Structures.point(join.a)-Structures.point(join.b)).normalized()
		var got := Vector2i(-1,-1)
		for far: int in range(4,Assembly.MARGIN):
			var c := Vector2i((Vector2(from)+way*far).round())
			if not canvas.has_point(c): break
			if Rect2i(corner,Assembly.size_of(_asset)).has_point(c) or Planes.value(_image("play"),c) == 0: continue
			got = c
			break
		var name := str(join.get("name",join.id)).get_slice("~",0)
		if got.x < 0: return {"error":"Nothing solid lies in the line of tie %s." % name}
		var stock := CyberMaterialFinish.material_of(Planes.value(_image("play"),got))
		if not Structures.effective(held,got,stock).fixed: return {"error":"%s above tie %s is not fixed to the hull. Mark it in Structures first." % [_stock(stock),name]}
		join.a = [got.x-corner.x,got.y-corner.y]
		join.ma = stock
		for socket: Dictionary in out.sockets:
			if socket.get("join","") == join.id:
				socket.at = join.a.duplicate()
				socket.material = stock
		told.append("%s holds on to %s, %d cells up" % [name,_stock(stock),roundi(Vector2(got-from).length())])
	if told.is_empty(): return {"error":"Every tie of this piece has its support with it."}
	var why := Assembly.problem(out)
	return {"error":why} if not why.is_empty() else {"asset":out,"line":". ".join(told)+"."}


static func _moved(rows: Array, by: Vector2i) -> Array:
	return rows.map(func(row: Dictionary) -> Dictionary:
		var copy := row.duplicate(true)
		for key: String in ["a","b","box"]:
			if copy.has(key):
				copy[key][0] += by.x
				copy[key][1] += by.y
		return copy)


## The full plan, or the reasons there is none. Identities are still the piece's own here.
# Room for each machine in what will be drawn there, among the others, and under their feet.
func _machines(out: Dictionary, corner: Vector2i, policy: Dictionary, refuse: Callable) -> void:
	var gone := gone_crew()
	var why: String = crew().obstacle()
	if why.is_empty(): why = crew().strayed(gone)
	if not why.is_empty(): refuse.call("crew",why); return
	var raw := _image("play")
	var size := Assembly.size_of(_asset)
	var canvas := Rect2i(Vector2i.ZERO,raw.get_size())
	var judge: GDScript = load("res://scripts/worldsmith/inspector.gd")     # which knows this file
	var solid := func(c: Vector2i) -> bool:
		var v := Assembly.ABSENT
		if Rect2i(corner,size).has_point(c): v = grid("play")[(c.y-corner.y)*size.x+c.x-corner.x]
		if v == Assembly.ABSENT or (v == 0 and not policy.openings): v = raw.get_pixelv(c).r8 | raw.get_pixelv(c).g8 << 8
		return judge.solid(v & 65535)
	for actor: Dictionary in _asset.crew:
		var name_ := Crew.title_of(actor.model)
		var box := Crew.bounds(actor,Vector2(corner))
		var mine := Crew.cells(actor,Vector2(corner))
		if not mine.all(func(c: Vector2i) -> bool: return canvas.has_point(c)): refuse.call("crew",name_+" would stand outside the map.",Rect2i(box)); continue
		var hit := mine.filter(func(c: Vector2i) -> bool: return solid.call(c))
		if not hit.is_empty(): refuse.call("crew","%s needs its own room. %d cells of it are taken." % [name_,hit.size()],Rect2i(box)); continue
		var masks := Crew.boxes(actor,Vector2(corner))
		for other: Dictionary in wb.applied.actors:
			if int(other.id) in gone: continue
			if Crew.ActorCopy._overlap(masks,Crew.boxes(other)): refuse.call("crew","%s would stand in %s #%d." % [name_,Crew.title_of(other.model),other.id],Rect2i(box)); break
		var low := Rect2i(Vector2i(box.position.x,ceili(box.end.y)-1),Vector2i(ceili(box.size.x),5)).intersection(canvas)
		var stands := false
		for y: int in range(low.position.y,low.end.y): for x: int in range(low.position.x,low.end.x): stands = stands or solid.call(Vector2i(x,y))
		if not stands: out.notes.append("%s has nothing under it here. It starts to fall as soon as play begins." % name_)


## The map's own devices that go with what is taken up.
func gone_gear() -> Array:
	var block: Dictionary = _lift.get("asset",{}).get("gear",{}) if not _lift.is_empty() else {}
	return [] if block.is_empty() else Gear.found(wb.applied.get("equipment",{}),Gear.rows(Gear.moved(block,_lift.area.position)))


func _circuit(corner: Vector2i) -> Dictionary:
	var arriving := Gear.moved(_asset.gear,corner) if _asset.has("gear") else {}
	return Gear.planned(wb.applied.get("equipment",{}),gone_gear(),arriving,Setup.extent_of(wb.applied)).merged({"gone":gone_gear(),"arriving":arriving})


# A map has one circuit. And what the map's own valves close stays closed.
func _devices(out: Dictionary, corner: Vector2i, policy: Dictionary, refuse: Callable) -> void:
	var size := Assembly.size_of(_asset)
	var gone := {}
	for row: Dictionary in gone_gear(): gone[Gear.key_of(row)] = true
	if _asset.has("gear") or not gone.is_empty():
		if not _lift.is_empty() and _lift.asset.has("gear") and gone.size() != Gear.rows(_lift.asset.gear).size(): refuse.call("gear","A device of the piece is no longer where it was. Take it in hand again.")
		var made := _circuit(corner)
		if made.has("error"): refuse.call("gear",made.error,Rect2i(corner,size))
	if "play" in layers():
		for row: Dictionary in Gear.rows(wb.applied.get("equipment",{})):
			var box := Gear.rect(row.box)
			if gone.has(Gear.key_of(row)) or not box.intersects(Rect2i(corner,size)): continue
			if row.kind == "valve":
				for y: int in range(box.position.y,box.end.y): for x: int in range(box.position.x,box.end.x):
					if _after(Vector2i(x,y),corner,policy) & 65535 == Gear.Equipment.GATE or Planes.value(_image("play"),Vector2i(x,y)) & 65535 != Gear.Equipment.GATE: continue
					refuse.call("gear","Would draw over the gate of valve %d." % (row.index+1),box)
					return
	if not _asset.has("gear"): return
	for row: Dictionary in Gear.rows(_asset.gear):
		var box := Gear.rect(row.box)
		box.position += corner
		if not Rect2i(Vector2i.ZERO,Setup.extent_of(wb.applied)).encloses(box): continue
		if row.kind == "nozzle" and _after(box.position,corner,policy) != 0: refuse.call("gear","The nozzle would be blocked.",box.grow(1))
		if row.kind != "valve": continue
		var open := 0
		for y: int in range(box.position.y,box.end.y): for x: int in range(box.position.x,box.end.x): if _after(Vector2i(x,y),corner,policy) & 65535 != Gear.Equipment.GATE: open += 1
		if open > 0: out.notes.append("%d cells of the gate of valve %d are not drawn as gate. It closes them as soon as play begins." % [open,row.index+1])


var _crew: RefCounted
func crew() -> RefCounted:
	if _crew == null: _crew = wb.paint_editor.crew if wb.paint_editor.crew != null else Crew.new(wb)
	return _crew


## The machines that go with what is taken up: the map's own numbers.
func gone_crew() -> Array: return _lift.get("crew",[])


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
	var all := layers()
	# What only the old piece had goes too, when another takes its place.
	if not _lift.is_empty(): for id: String in Assembly.owners(_lift.asset): if (id == "play" or id in Assembly.REAR) and id not in all: all.append(id)
	for id: String in all:
		var made := _cells(id,corner,size,policy) if id in layers() else {"cells":PackedInt32Array(),"expected":PackedInt32Array()}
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
	plan.groups = []
	if policy.get("group",true):
		var whole := Assembly.as_group(_asset,"whole")
		plan.groups = ([whole]+_asset.get("groups",[]).map(func(g: Dictionary) -> Dictionary:
			var copy := g.duplicate(true)
			if copy.parent.is_empty(): copy.parent = "whole"
			return copy)).map(func(g: Dictionary) -> Dictionary: return Groups.moved(g,corner))
		if policy.has("link"): plan.groups[0].link = policy.link.duplicate(true)
	elif _asset.has("groups"): plan.groups = _asset.groups.map(func(g: Dictionary) -> Dictionary: return Groups.moved(g,corner))
	if _asset.has("crew") or not gone_crew().is_empty():
		var made: Dictionary = crew().planned(gone_crew(),_asset.get("crew",[]),corner,policy.get("keep",{}))
		if made.has("error"):
			plan.conflicts.append({"owner":"crew","why":made.error,"box":Rect2i()})
			plan.ok = false
			return plan
		plan["crew"] = made
	if _asset.has("gear") or not gone_gear().is_empty(): plan["gear"] = _circuit(corner)
	plan.surfaces = {}
	if _asset.has("surfaces") and policy.surfaces != "keep":
		for key: String in _asset.surfaces: if policy.surfaces == "replace" or not wb.strata.surfaces().has(key): plan.surfaces[key] = _asset.surfaces[key].duplicate(true)
	return plan


## Leaving and arriving as one edit: what is vacated is opened, what is arrived on is written, and
## a cell that is both only gets its new value. `expected` is the map as it really stands now.
func _joined(id: String, arriving: Dictionary) -> Dictionary:
	var area: Rect2i = _lift.area
	var width := Setup.extent_of(wb.applied).x
	var final := {}
	for run: Array in Assembly.spans(_lift.asset.play if id == "play" else _lift.asset.rear.get(id,{"cells":[],"carve":[]})):
		if run[3] > 0: for x: int in run[2]: final[(area.position.y+run[0])*width+area.position.x+run[1]+x] = 0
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
	var raw := _there(id,Rect2i(corner,size))
	var shield: Array = _shield() if id == "play" else []
	var keep: bool = (policy.overlap if id == "play" else policy.rear) == "keep"
	var cells := PackedInt32Array()
	var expected := PackedInt32Array()
	var total := 0
	for run: Array in _runs(id): total += run[2]
	cells.resize(total*3)
	expected.resize(total)
	var n := 0
	for run: Array in _runs(id):
		var value: int = run[3]
		if value == 0 and not policy.openings: continue
		var y: int = run[0]
		for x: int in range(run[1],run[1]+run[2]):
			if not shield.is_empty() and shield.any(func(box: Rect2i) -> bool: return box.has_point(Vector2i(x,y))): continue
			var i := (y*size.x+x)*3
			var was := raw[i] | raw[i+1] << 8 | raw[i+2] << 16
			if keep and was != 0 and value != 0 and was != value: continue
			cells[n*3] = corner.x+x
			cells[n*3+1] = corner.y+y
			cells[n*3+2] = value
			expected[n] = was
			n += 1
	cells.resize(n*3)
	expected.resize(n)
	return {"cells":cells,"expected":expected}


## The plan that takes a captured part of this map out of it: cells opened, its lamps, ties and
## hung pieces gone. `relations` of the capture decide; nothing outside the selection is touched.
func removal(taken: Dictionary, area: Rect2i, crew_ := []) -> Dictionary:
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
	if not crew_.is_empty():
		var why: String = crew().obstacle()
		if why.is_empty(): why = crew().strayed(crew_)
		var made: Dictionary = crew().planned(crew_,[],Vector2i.ZERO) if why.is_empty() else {"error":why}
		if made.has("error"): plan.conflicts.append({"owner":"crew","why":made.error,"box":Rect2i()})
		else: plan["crew"] = made
	if taken.has("gear"):
		var named := Gear.rows(Gear.moved(taken.gear,area.position))
		var circuit: Dictionary = wb.applied.get("equipment",{})
		if Gear.found(circuit,named).size() != named.size(): plan.conflicts.append({"owner":"gear","why":"A device of the piece is no longer where it was.","box":area})
		var made := Gear.planned(circuit,Gear.found(circuit,named),{},Setup.extent_of(wb.applied))
		if made.has("error"): plan.conflicts.append({"owner":"gear","why":made.error,"box":area})
		else: plan["gear"] = made.merged({"gone":Gear.found(circuit,named),"arriving":{}})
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


## Places where a socket of the piece meets one that faces it, nearest first. Each says which two,
## and `why` they would not join, so that a near miss can be explained and not just ignored.
func meets(corner: Vector2i, others: Array, reach := 14) -> Array:
	var out := []
	for socket: Dictionary in _asset.sockets:
		if socket.has("join") or socket.kind == "mount": continue
		for other: Dictionary in others:
			if other.facing != Assembly.FACINGS[(Assembly.FACINGS.find(socket.facing)+2)%4]: continue
			var to: Vector2i = Structures.point(other.at)+Assembly.step(other.facing)-Structures.point(socket.at)
			var far: int = (to-corner).length_squared()
			if far <= reach*reach: out.append({"corner":to,"socket":socket,"other":other,"far":far,"why":Assembly.misfit(socket,other)})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.far < b.far if a.why.is_empty() == b.why.is_empty() else a.why.is_empty())
	return out


## What two sockets that meet really share: cells of solid against solid, or of open bore.
## Looks alone are never counted as a joint. `after`: cell -> Play value.
static func contact(a: Dictionary, b: Dictionary, after: Callable) -> Dictionary:
	var face := Assembly.face(a)
	var step := Assembly.step(a.facing)
	var other := Assembly.face(b)
	var out := {"kind":a.kind,"of":0,"touch":0}
	for y: int in range(face.position.y,face.end.y):
		for x: int in range(face.position.x,face.end.x):
			var p := Vector2i(x,y)
			if not other.has_point(p+step): continue
			out.of += 1
			var here := int(after.call(p)) != 0
			var there := int(after.call(p+step)) != 0
			if (a.kind == "edge" and here and there) or (a.kind == "pipe" and not here and not there): out.touch += 1
	return out


## Sockets already on the map: every remembered piece has its own, save what moves away.
func sockets_here() -> Array:
	var gone := leaving()
	var out := []
	for group: Dictionary in wb.applied.get(Groups.KEY,[]):
		if not group.parent.is_empty() or gone.has(group.id) or group.sockets.is_empty(): continue
		for socket: Dictionary in group.sockets: out.append(socket.merged({"piece":group.title,"group":group.id}))
	return out


## Remembered pieces that go along with what is being moved.
func leaving() -> Dictionary:
	var out := {}
	for id: String in _lift.get("pieces",[]): out[id] = true
	return out
