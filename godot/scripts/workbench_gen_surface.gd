extends RefCounted

## Paint only eligible cells. Geometry is the union of all passes, independent
## of occupancy. A protected detail never deflects bands or moves a window.
const Mask = preload("res://scripts/workbench_gen_mask.gd")
const History = preload("res://scripts/workbench_paint_editor_history.gd")
const Procedural = preload("res://scripts/workbench_paint_procedural.gd")
const Finish = preload("res://scripts/material_finish.gd")
const REPAIR := "Bond"
const PIPE := "Pipe"
const GLASS := "Glass"
const BANK := "Bank"
const LINER := "Liner"
const BRICK := 57 | (8 << 16) # Industrial brick / soot
const MORTAR := 58 | (2 << 16) # Reinforced concrete / worn
const GLAZED_LINING := 210
const NEIGHBOURS := [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN,
	Vector2i(-1,-1),Vector2i(-1,1),Vector2i(1,-1),Vector2i(1,1)]


static func _outside(index: Dictionary, p: Vector2i, depth: int) -> bool:
	for direction: Vector2i in NEIGHBOURS:
		if not index.has(p+direction*depth): return true
	return false


static func _paint(spec: Dictionary, p: Vector2i, index: Dictionary, covered: bool) -> int:
	var seed := int(spec.seed)
	match spec.recipe:
		REPAIR:
			var x := p.x+((p.y/6)%2)*6
			if x%12 == 0 or p.y%6 == 0: return MORTAR
			return BRICK if Procedural._noise(x/12,p.y/6,seed) < 710 else 57
		PIPE:
			var spacing := 18+posmod(seed,13)
			var inset := maxi(1,int(spec.radius)/3)
			var phase := posmod(p.x+p.y+seed,spacing)
			if phase <= 3: return 114 if phase == 1 else 54
			if not index.has(p+Vector2i.RIGHT) or not index.has(p+Vector2i.DOWN): return 52
			if not index.has(p+Vector2i.UP*inset) or not index.has(p+Vector2i.LEFT*inset): return 119
			return 69
		GLASS:
			# Float panes in an aluminium frame. Anchor mullions to the world
			# grid so a later addition meets the same course and tint.
			var x := p.x+posmod(seed,24)
			var y := p.y+posmod(seed/3,18)
			if _outside(index,p,1) or x%24 == 0 or y%18 == 0: return Finish.value(114,32)
			if x%24 == 1 or y%18 == 1: return Finish.value(62,33)
			var tint := Procedural._noise(x/24,y/18,seed)
			return Finish.value(72,35 if tint < 350 else 34)
		BANK:
			# Moss follows the top edge. Below that, ochre seams and crumb
			# give way to granite. Existing soil and roots remain in place.
			var vein := Procedural._noise(p.x/7,p.y/5,seed)
			if not index.has(p+Vector2i.UP):
				return Finish.value(109,36) if covered else Finish.value(97,22 if vein < 450 else 38)
			if not index.has(p+Vector2i(0,-2)): return 97 if vein < 330 else 56
			if not index.has(p+Vector2i(0,-6)) or vein < 270: return Finish.value(109,36)
			if posmod(p.y+p.x/10+seed,13) < 2: return 39
			return Finish.value(40,16 if vein < 750 else 17)
		LINER:
			# Leave the core empty for a channel. A protected obstruction or
			# a narrow stroke can interrupt the shell. This is no leak test.
			if _outside(index,p,1): return Finish.value(62,33 if posmod(p.x+p.y+seed,14)>2 else 40)
			if _outside(index,p,2) or _outside(index,p,3): return GLAZED_LINING
	return 0


# Only narrows an already generated proposal. It never creates new pane edges
# or lining seams. Omitted cells stay outside this recipe on regeneration but
# remain available to other tools. Locks, in contrast, are shared exclusions.
static func plan(job: Dictionary, protected: Array = [], only: Array = [], replace := false) -> Dictionary:
	if job.next != job.parts.size(): return Mask.refuse("Capture incomplete. Preview again.")
	var spec: Dictionary = job.spec.duplicate(true)
	if spec.recipe not in Mask.Setup.GEN_SURFACES: return Mask.refuse("Unknown surface preset.")
	var area: Rect2i = job.area
	var points: Array = job.points
	var index: Dictionary = job.index
	var source: PackedInt32Array = job.source
	var target := 0
	if replace:
		if not spec.owned.is_empty(): return Mask.refuse("Start a new patch to sample a different surface.")
		var at := Vector2i(spec.path[0][0],spec.path[0][1])
		target = source[index[at]]
		if not target: return {"ok":false,"conflict":at,"error":"Start Replace on the material you want to change."}
	# Membership and protection are independent. In particular a selection
	# cannot reinstate an omitted pixel or punch through a protected doorway.
	var flags := PackedByteArray()
	flags.resize(points.size())
	var work := 0
	var bit := 1
	for boxes: Array in [spec.locks + protected,spec.get("omit",[]),only]:
		for row: Array in boxes:
			var box := area.intersection(Rect2i(row[0],row[1],row[2],row[3]))
			work += box.get_area()
			if work > Procedural.MAX_WORK: return Mask.refuse("Overlapping guards exceed the brush work budget.")
			for y: int in range(box.position.y,box.end.y):
				for x: int in range(box.position.x,box.end.x):
					var slot: int = index.get(Vector2i(x,y),-1)
					if slot >= 0: flags[slot] |= bit
		bit <<= 1
	var previous := PackedInt32Array()
	previous.resize(points.size())
	for row: Array in spec.owned:
		for y: int in range(row[1],row[1]+row[3]):
			for x: int in range(row[0],row[0]+row[2]):
				var slot: int = index.get(Vector2i(x,y),-1)
				if slot < 0 or previous[slot] != 0: return Mask.refuse("Saved ownership conflicts with this footprint.")
				previous[slot] = row[4]
	var cells := PackedInt32Array()
	var before := PackedInt32Array()
	var owned := PackedInt32Array()
	var edits := PackedInt32Array()
	var omitted := PackedInt32Array()
	var occupied := 0
	var masked := 0
	for i: int in points.size():
		var p: Vector2i = points[i]
		if (flags[i] & 2) or (not only.is_empty() and not (flags[i] & 4)) or (replace and source[i] != target):
			omitted.append_array([p.x,p.y,1])
			continue
		if flags[i] & 1:
			masked += 1
			continue
		if previous[i] != 0 and (previous[i] != source[i] or Finish.material_of(source[i]) >= 254):
			# Include erasures. The temporary value only groups adjacent
			# overrides into rectangles and is never submitted as paint.
			edits.append_array([p.x,p.y,1])
			continue
		if previous[i] == 0 and source[i] != 0 and not replace:
			occupied += 1
			omitted.append_array([p.x,p.y,1])
			continue
		var value := _paint(spec,p,index,not job.above.is_empty() and job.above[i] != 0)
		# Matching paint is not a change and does not transfer ownership.
		# In particular a hollow preset cannot erase a sampled wall.
		if replace and (not value or value == source[i]):
			omitted.append_array([p.x,p.y,1])
			continue
		if value: owned.append_array([p.x,p.y,value])
		if source[i] == value: continue
		cells.append_array([p.x,p.y,value])
		before.append(source[i])
	if cells.is_empty():
		if masked == points.size():
			return {"ok":false,"conflict":points[0],"error":"Protected doorway or lock. Move the stroke outside it."}
		if not only.is_empty(): return Mask.refuse("No changes picked. Brush Only over the proposal, or Back.")
		return Mask.refuse("No change. %d occupied, %d protected. Add a stroke or switch preset." % [occupied,masked])
	if not omitted.is_empty():
		var excluded := History.stamps(omitted,job.extent)
		if not excluded.accepted: return Mask.refuse(excluded.error)
		spec.omit = []
		for item: Array in excluded.stamps: spec.omit.append(item.slice(0,4))
	if not edits.is_empty():
		var guards := History.stamps(edits,job.extent)
		if not guards.accepted: return Mask.refuse(guards.error)
		for box: Array in guards.stamps: spec.locks.append(box.slice(0,4))
	var encoded := History.stamps(owned,job.extent)
	if not encoded.accepted: return Mask.refuse(encoded.error)
	spec.owned = encoded.stamps
	var clip := {"at":area.position,"size":area.size}
	if job.parts.size() == 1:
		var preview := PackedInt32Array()
		preview.resize(area.get_area())
		preview.fill(-1)
		for i: int in range(0,cells.size(),3):
			preview[(cells[i+1]-area.position.y)*area.size.x+cells[i]-area.position.x] = cells[i+2]
		clip.materials = preview
	else:
		clip.cells = cells
	return {"ok":true,"area":area,"spec":spec,"cells":cells,"before":before,"pins":[],
		"overrides":edits.size()/3,"masked":masked,"occupied":occupied,"clip":clip,
		"omitted":omitted.size()/3,"target":target}
