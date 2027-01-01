extends RefCounted

## One user action across the owners of a map. PAINT keeps the chronology and writes Play last,
## since that is the one write that is not finished when it returns. Just before it does, the
## parts here go in, each through its own owner: rear layers, then structures, then lamps.
## If any of them or the Play write refuses, all of them go back to exactly what they were,
## histories included, before anything is shown as done.
##
## An ordinary lamp or structure edit is the same record without cells, which is how it takes its
## turn in Undo beside painting.
const Structures = preload("res://scripts/workbench_structures_document.gd")

var wb: Control
var token := ""
var label := ""
var rear := {}                    # plane -> {cells, expected}
var structures := {}              # {before, after}: whole documents
var lights := {}                  # {before, after}: whole lists
var surfaces := {}
var identities := {}              # the piece's own name for a part -> its name in this map
var fence := {}
var check: Callable               # asked for the fence once, at the first commit
var applied := false
var refused := ""
var refusal := ""                # known before the first commit: answered there, like any other
var _undo: Array[Callable] = []
var _forward := true


static func _fresh_id(id: String) -> String:
	return id.get_slice("~",0).left(36)+"~"+Crypto.new().generate_random_bytes(10).hex_encode()


## Names are given here and only here, so a preview or a refusal never uses one up.
static func from_plan(bench: Control, plan: Dictionary, fence_now: Callable) -> RefCounted:
	var out: RefCounted = load("res://scripts/worldsmith/transaction.gd").new()
	out.wb = bench
	out.token = Crypto.new().generate_random_bytes(12).hex_encode()
	out.label = plan.title
	out.rear = plan.rear
	out.fence = plan.fence
	out.check = fence_now
	if not plan.structures.is_empty():
		var before: Dictionary = bench.applied.get("structures",Structures.fresh()).duplicate(true)
		var after := before.duplicate(true)
		for table: String in ["regions","joins","foreground"]:
			for row: Dictionary in plan.structures[table]:
				out.identities[row.id] = _fresh_id(row.id)
		for table: String in ["regions","joins","foreground"]:
			for row: Dictionary in plan.structures[table]:
				var copy := row.duplicate(true)
				copy.id = out.identities[row.id]
				if copy.has("joins"): copy.joins = copy.joins.map(func(id: String) -> String: return out.identities[id])
				after[table].append(copy)
		for rule: Dictionary in plan.structures.materials:
			if not after.materials.any(func(own: Dictionary) -> bool: return int(own.material) == int(rule.material)): after.materials.append(rule.duplicate(true))
		out.structures = {"before":before,"after":after}
	if not plan.lights.is_empty():
		var before: Array = bench.strata.placed_lights().duplicate(true)
		out.lights = {"before":before,"after":CyberLightFixtures.canonical(before+plan.lights)}
	if not plan.surfaces.is_empty():
		var before: Dictionary = bench.strata.surfaces().duplicate(true)
		out.surfaces = {"before":before,"after":before.merged(plan.surfaces,true)}
	return out


## Takes a part of this map from one place to another. Its ties, hung pieces, whole support zones
## and lamps stay the same ones, under the same names and in the same order, somewhere else. A
## zone that reaches past the piece stays, and the part that came along gets a name of its own.
static func relocating(bench: Control, plan: Dictionary, lifted: Dictionary, gone: Dictionary, fence_now: Callable) -> RefCounted:
	var bare := plan.duplicate(false)
	bare.structures = {}
	bare.lights = []
	bare.surfaces = {}
	var out: RefCounted = from_plan(bench,bare,fence_now)
	out.label = "Move "+str(plan.title)
	if not plan.structures.is_empty():
		var before: Dictionary = bench.applied.structures.duplicate(true)
		var after := before.duplicate(true)
		for table: String in ["regions","joins","foreground"]:
			for row: Dictionary in plan.structures[table]:
				if not gone.has(row.id):
					var part := row.duplicate(true)
					part.id = _fresh_id(row.id)
					out.identities[row.id] = part.id
					after[table].append(part)
					continue
				out.identities[row.id] = row.id
				for own: Dictionary in after[table]:
					if own.id != row.id: continue
					for key: String in ["a","b","ma","mb","box","material","com_x","com_y"]: if row.has(key): own[key] = row[key].duplicate() if row[key] is Array else row[key]
		# Worth as much as where it stood, whatever zone it has come into.
		for i: int in after.joins.size():
			var own: Dictionary = after.joins[i]
			if not gone.has(own.id): continue
			var was := Structures.effective(before,Structures.point(before.joins[i].b),int(before.joins[i].mb),before.joins[i])
			var now := Structures.effective(after,Structures.point(own.b),int(own.mb),own)
			for key: String in Structures.LOCAL_FIELDS.joins: if was[key] != now[key]: own[key] = was[key]
		out.structures = {"before":before,"after":after}
	if not plan.lights.is_empty():
		var before: Array = bench.strata.placed_lights().duplicate(true)
		var after := before.duplicate(true)
		var used := {}
		for n: int in plan.lights.size():
			var there: Dictionary = lifted.asset.lights[n].duplicate(true)
			there.at = [there.at[0]+lifted.area.position.x,there.at[1]+lifted.area.position.y]
			for i: int in before.size():
				if used.has(i) or CyberLightFixtures.canonical([before[i]]) != CyberLightFixtures.canonical([there]): continue
				used[i] = true
				after[i] = plan.lights[n]
				break
		if used.size() != plan.lights.size(): out.refusal = "A lamp of the piece is no longer where it was. Take it in hand again."
		out.lights = {"before":before,"after":CyberLightFixtures.canonical(after)}
	return out


## Takes a captured part of this map away. `names` are the map's own structure names inside it.
static func clearing(bench: Control, plan: Dictionary, area: Rect2i, taken: Dictionary, fence_now: Callable) -> RefCounted:
	var out: RefCounted = from_plan(bench,plan,fence_now)
	var held: Dictionary = bench.applied.get("structures",{})
	var gone := {}
	for table: String in ["joins","foreground"]: for row: Dictionary in taken.structures[table]: gone[row.id] = true
	if not held.is_empty():
		var after := held.duplicate(true)
		for table: String in ["joins","foreground"]: after[table] = after[table].filter(func(row: Dictionary) -> bool: return not gone.has(row.id))
		# A support zone goes only when all of it was in hand. Part of a larger one still holds the rest.
		after.regions = after.regions.filter(func(row: Dictionary) -> bool: return not taken.structures.regions.any(func(r: Dictionary) -> bool: return r.id == row.id) or not area.encloses(Structures.rect(row)))
		if after != held: out.structures = {"before":held.duplicate(true),"after":after}
	if not taken.lights.is_empty():
		var before: Array = bench.strata.placed_lights().duplicate(true)
		var left := before.duplicate(true)
		for light: Dictionary in taken.lights:
			var there := light.duplicate(true)
			there.at = [light.at[0]+area.position.x,light.at[1]+area.position.y]
			for i: int in left.size():
				if CyberLightFixtures.canonical([left[i]]) == CyberLightFixtures.canonical([there]): left.remove_at(i); break
		if left.size() != before.size(): out.lights = {"before":before,"after":left}
	return out


## An edit another panel has already made and its owner has accepted.
static func done(bench: Control, name: String, what: String, before: Variant, after: Variant) -> RefCounted:
	var out: RefCounted = load("res://scripts/worldsmith/transaction.gd").new()
	out.wb = bench
	out.token = Crypto.new().generate_random_bytes(12).hex_encode()
	out.label = name
	out.set(what,{"before":before.duplicate(true),"after":after.duplicate(true)})
	out.applied = true
	return out


## The authored record as PAINT has to weigh it: with this structure document in place.
func dress(setup: Dictionary, forward: bool) -> void:
	if structures.is_empty(): return
	var doc: Dictionary = structures.after if forward else structures.before
	if doc == Structures.fresh(): setup.erase("structures")
	else: setup.structures = doc.duplicate(true)


# What the saved scene has left for its layers once Play has its share.
func _room() -> int:
	var setup: Dictionary = wb.PaintContext.snapshot(wb)
	var source: Dictionary = wb.StrataDocument._source(setup,wb._generated_active,wb._material_baseline,false)
	return 0 if source.has("error") else wb.StrataDocument.MANIFEST_LIMIT-wb.StrataDocument.manifest_bytes(wb.strata._document.version,setup,source.metadata,{}).size()+2


func _stands(forward: bool) -> String:
	var side := "before" if forward else "after"
	if not structures.is_empty() and wb.applied.get("structures",Structures.fresh()) != structures[side]: return "Ties changed since. Undo that first."
	if not lights.is_empty() and wb.strata.placed_lights() != lights[side]: return "Lamps changed since. Undo that first."
	if not surfaces.is_empty() and wb.strata.surfaces() != surfaces[side]: return "Surface tuning changed since. Undo that first."
	return ""


## Everything but Play. "" when all of it stands; otherwise why, with nothing changed.
func apply(forward: bool) -> String:
	refused = ""
	_undo.clear()
	if not refusal.is_empty(): return _back(refusal)
	if check.is_valid():
		if check.call() != fence: return _back("The map changed after the preview. Look again and place it.")
		check = Callable()       # from here on the chronology vouches for it
	elif applied == forward: return _back("This edit is already %s." % ("in place" if forward else "undone"))
	_forward = forward
	var why := _stands(forward)
	if not why.is_empty(): return _back(why)
	if not rear.is_empty():
		var owner: RefCounted = wb.strata.layer_owner
		var receipt: Dictionary = owner.assembly_apply(rear,token,forward,_room())
		if not receipt.ok: return _back(receipt.error)
		_undo.append(func() -> bool: return owner.assembly_restore(receipt.held))
	if not structures.is_empty():
		why = wb.adopt_structures(structures.after if forward else structures.before)
		if not why.is_empty(): return _back(why)
		_undo.append(func() -> bool: return wb.adopt_structures(structures.before if forward else structures.after).is_empty())
	var patch := {}
	var old := {}
	for what: String in ["lights","surfaces"]:
		var part: Dictionary = get(what)
		if part.is_empty(): continue
		patch[what] = part.after if forward else part.before
		old[what] = part.before if forward else part.after
	if not patch.is_empty():
		if not wb.strata.set_scenery(patch): return _back(str(wb.strata.layer_owner.last_error))
		_undo.append(func() -> bool: return wb.strata.set_scenery(old))
	applied = forward
	return ""


func _back(why: String) -> String:
	refused = why
	if not revert(): refused += " Restore the start before saving."
	return refused


## Takes back what the last `apply` did. False when an owner could not be restored.
func revert() -> bool:
	var whole := true
	if not _undo.is_empty() and applied == _forward: applied = not _forward
	while not _undo.is_empty(): whole = _undo.pop_back().call() and whole
	return whole


## Play has answered for all of its cells: this is now the map.
func settle() -> void:
	_undo.clear()
	if not rear.is_empty(): wb.strata.publish_assembly(rear.keys())
