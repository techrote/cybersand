extends RefCounted

## The pieces this map remembers, as a list to pick from: choose, go in and out of one, group,
## take apart, rename, put another in its place, and set what can be set without redrawing.
## Every change is one step in the map's own Undo.
const Assembly = preload("res://scripts/worldsmith/assembly.gd")
const Groups = preload("res://scripts/worldsmith/groups.gd")
const Marks = preload("res://scripts/worldsmith/marks.gd")
const Transaction = preload("res://scripts/worldsmith/transaction.gd")
const Structures = preload("res://scripts/workbench_structures_document.gd")

const ARRANGE := {"left":"Left edges in line","centre":"Middles in line, upright","right":"Right edges in line","top":"Tops in line","middle":"Middles in line, level","bottom":"Feet in line","across":"Evenly apart, across","down":"Evenly apart, down"}

var smith: Control
var chosen: Array = []              # ids, in the order they were picked
var taken := 0                      # what those looked like when they were taken up
var _ui := {}
var _shown := -1
var _filling := false
var _knob_note := {}


func _init(owner: Control) -> void: smith = owner


func rows() -> Array: return Groups.of(smith.wb.applied)
func held() -> Array: return chosen.map(func(id: String) -> Dictionary: return Groups.find(rows(),id)).filter(func(r: Dictionary) -> bool: return not r.is_empty())


func build(box: VBoxContainer) -> void:
	smith.studio._title(box,"Pieces on this map")
	_ui.tree = Tree.new()
	_ui.tree.hide_root = true
	_ui.tree.select_mode = Tree.SELECT_MULTI
	_ui.tree.custom_minimum_size.y = 120
	_ui.tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_ui.tree.focus_mode = Control.FOCUS_NONE
	box.add_child(_ui.tree)
	_ui.tree.multi_selected.connect(func(_i: TreeItem, _c: int, _on: bool) -> void: if not _filling: _picked.call_deferred())
	_ui.tree.item_activated.connect(func() -> void: if not held().is_empty(): smith.look_at(Groups.rect(held()[0])))
	var line: HBoxContainer = smith._row(box)
	_ui.group = smith._button(line,"Group",group,"Make the selection one piece. What it is made of stays as its parts. Ctrl+G")
	_ui.apart = smith._button(line,"Ungroup",ungroup,"Take it apart into its parts. Nothing drawn changes. Ctrl+Shift+G")
	_ui.name = smith._button(line,"Rename…",func() -> void:
		if held().size() == 1: smith._name_dialog(held()[0].title,rename),"Another name for it")
	line = smith._row(box)
	_ui.rework = smith._button(line,"Rework",rework,"Take it up again as it was made: a run by its corners, a stroke by its numbers, a mechanism by its size. It stays the same piece.")
	_ui.restyle = smith._button(line,"Restyle",restyle,"Take it in hand where it stands, to repaint it or put it in a palette. It stays the same piece.")
	_ui.off = smith._button(line,"Take off",take_off,"Give back what was under it. Cells that were changed since stay as they are.")
	_ui.arrange = smith._choice(box,["Arrange…"]+ARRANGE.values(),func(i: int) -> void:
		if i > 0: arrange(ARRANGE.keys()[i-1])
		_ui.arrange.select(0),"Line up or space out the chosen pieces in one step. You see it first.")
	_ui.link_row = smith._row(box)
	_ui.update = smith._button(_ui.link_row,"Update…",update,"Take the shelf's present form, in its place. You see it first. What you set on this copy stays set.")
	_ui.unlink = smith._button(_ui.link_row,"Unlink",unlink,"Make this copy its own. Nothing drawn changes.")
	_ui.older = smith._button(_ui.link_row,"Next older",next_older,"Go to the next copy here that the shelf has moved on from")
	_ui.knobs = VBoxContainer.new()
	box.add_child(_ui.knobs)


func sync() -> void:
	var now: int = hash([rows().map(func(r: Dictionary) -> Array: return [r.id,r.title,r.parent]),chosen])
	if now != _shown:
		_shown = now
		_fill()
	var picked := held()
	_ui.group.disabled = not smith.selection.area.has_area() or (picked.size() == 1 and smith.pieces.whole == picked[0].id)
	_ui.apart.disabled = picked.is_empty()
	_ui.name.disabled = picked.size() != 1
	_ui.arrange.visible = tops().size() > 1
	var marks: bool = not picked.is_empty() and picked.all(Marks.is_mark)
	_ui.off.visible = marks
	_ui.restyle.visible = not marks
	_ui.restyle.disabled = picked.size() != 1
	_ui.rework.visible = picked.size() == 1 and picked[0].get("recipe",{}).get("kind","") in ["run","brush","mechanism"]
	var link: Dictionary = picked[0].get("link",{}) if picked.size() == 1 else {}
	var old := older()
	_ui.link_row.visible = not link.is_empty() or not old.is_empty()
	_ui.update.disabled = link.is_empty() or not (picked[0].id in old)
	_ui.unlink.disabled = link.is_empty()
	_ui.older.disabled = old.is_empty()
	_ui.older.text = "%d older" % old.size()
	_settings()


# ---- the shelf a piece came from -------------------------------------------------------------

## What a linked copy remembers: which piece, as it was then, and how it was turned and set.
static func link_of(shelf: Dictionary, source: Dictionary, piece: Dictionary, how: Dictionary) -> Dictionary:
	return {"title":shelf.title,"digest":shelf.digest,"knobs":source.get("knobs",[]).map(func(k: Dictionary) -> Array: return [k.label,k.value]),"cells":drawn(piece)}.merged(how)


static func drawn(asset: Dictionary) -> int:
	var size := Assembly.size_of(asset)
	var all := [size]
	for layer: Dictionary in [asset.play]+["background","scripted","effects"].filter(func(id: String) -> bool: return asset.rear.has(id)).map(func(id: String) -> Dictionary: return asset.rear[id]): all.append(hash(Assembly.raster({"cells":layer.cells,"carve":[]},size)))
	return hash(all)


func _on_shelf(title: String) -> Dictionary:
	for entry: Dictionary in smith.library.entries if not smith.library.entries.is_empty() else smith.library.refresh(): if entry.kind == "piece" and entry.title == title and entry.error.is_empty(): return entry
	return {}


## Linked copies the shelf has another form of now. Files are read again only when they changed.
func older() -> Array:
	var out := []
	if not rows().any(func(r: Dictionary) -> bool: return r.has("link")): return out
	smith.library.refresh()
	for row: Dictionary in rows():
		if not row.has("link"): continue
		var entry := _on_shelf(row.link.title)
		if not entry.is_empty() and smith.library.digest_of(entry) != row.link.digest: out.append(row.id)
	return out


func next_older() -> void:
	var old := older()
	if old.is_empty(): return
	var at: int = old.find(chosen[0]) if chosen.size() == 1 else -1
	choose([old[(at+1)%old.size()]])
	smith.look_at(Groups.rect(held()[0]))
	smith._sync()


func unlink() -> bool:
	if held().size() != 1: return false
	var after := rows().duplicate(true)
	Groups.find(after,chosen[0]).erase("link")
	return _commit("Unlink "+held()[0].title,after,"Its own piece now. The shelf no longer matters to it.")


## The shelf's present form in hand where the old one stands. What was set on this copy stays;
## what was left as it came takes the new default.
func update() -> bool:
	if held().size() != 1 or not held()[0].has("link"): return false
	var row: Dictionary = held()[0]
	var link: Dictionary = row.link
	var entry := _on_shelf(link.title)
	if entry.is_empty(): return smith.say("“%s” is not on the shelf any more. This copy stays as it is." % link.title,true)
	var got := smith.Library.read(entry.path) as Dictionary
	if got.has("error"): return smith.say(got.error,true)
	var fresh: Dictionary = got.asset
	var values := {}
	for i: int in fresh.get("knobs",[]).size():
		for k: int in row.get("knobs",[]).size():
			if row.knobs[k].label != fresh.knobs[i].label: continue
			var came: Variant = null
			for pair: Array in link.get("knobs",[]): if pair[0] == row.knobs[k].label: came = pair[1]
			var now: Variant = reads(row.knobs[k],row)
			if now != null and (came == null or not is_equal_approx(float(now),float(came))): values[i] = now
	var made := Assembly.modules(Assembly.without(Assembly.repainted(Assembly.tuned(fresh,values),link.get("swaps",{})),link.get("left_out",[])),int(link.get("modules",1)))
	if made.has("asset"): made = Assembly.turned(made.asset,int(link.turns),bool(link.mirror))
	if made.has("error"): return smith.say("The new form cannot stand like this one: "+made.error,true)
	if not smith.pick_up(): return false
	var mine: bool = drawn(smith.draft) != int(link.get("cells",0))
	if not smith.put_instead(made.asset): return false
	smith.lifted.same = true
	smith.lifted.link = link_of({"title":link.title,"digest":Assembly.digest(fresh)},fresh,made.asset,{"turns":link.turns,"mirror":link.mirror,"modules":link.modules,"swaps":link.swaps,"left_out":link.left_out})
	smith._sync()
	smith.say("The shelf's “%s” as it is now.%s%s Enter takes it." % [link.title," Your %d %s stay." % [values.size(),"setting" if values.size() == 1 else "settings"] if not values.is_empty() else ""," You have drawn in this copy, and that would go." if mine else ""],mine)
	return true


func _fill() -> void:
	_filling = true
	# What was open stays open, and the list stays where it was scrolled to.
	var open := {}
	var todo_: Array = [_ui.tree.get_root()] if _ui.tree.get_root() != null else []
	while not todo_.is_empty():
		var item: TreeItem = todo_.pop_back()
		if item.get_metadata(0) != null and not item.collapsed: open[item.get_metadata(0)] = true
		todo_.append_array(item.get_children())
	var at: float = _ui.tree.get_scroll().y
	_ui.tree.clear()
	var made := {"":_ui.tree.create_item()}
	var todo := rows().duplicate()
	while not todo.is_empty():
		var left := todo.filter(func(r: Dictionary) -> bool: return not made.has(r.parent))
		for row: Dictionary in todo:
			if not made.has(row.parent): continue
			var item: TreeItem = _ui.tree.create_item(made[row.parent])
			item.set_text(0,row.title if not row.title.is_empty() else "Piece")
			item.set_tooltip_text(0,"%s · %d × %d" % [row.title,row.area[2],row.area[3]])
			item.set_metadata(0,row.id)
			item.collapsed = not open.has(row.id)
			made[row.id] = item
			if row.id in chosen:
				item.select(0)
				var up: TreeItem = item.get_parent()
				while up != null:
					up.collapsed = false
					up = up.get_parent()
		if left.size() == todo.size(): break
		todo = left
	_filling = false
	for bar: Node in _ui.tree.get_children(true): if bar is VScrollBar: bar.set_deferred("value",at)


func _picked() -> void:
	var ids := []
	var item: TreeItem = _ui.tree.get_next_selected(null)
	while item != null:
		ids.append(item.get_metadata(0))
		item = _ui.tree.get_next_selected(item)
	choose(ids)


func choose(ids: Array) -> void:
	chosen = ids
	if held().is_empty(): return
	smith.select_pieces(held())


## Under the pointer: the whole piece first, and with every further click the part inside it.
func at(cell: Vector2i, how: int) -> bool:
	var inner := Groups.at(rows(),cell)
	if inner.is_empty():
		var laid := Marks.at(rows(),cell)
		if laid.is_empty(): return false
		choose([laid[-1].id])
		return true
	var line := [inner]
	while not line[-1].parent.is_empty(): line.append(Groups.find(rows(),line[-1].parent))
	line.reverse()
	# A further click, past the smallest part, finds what was laid on it.
	line.append_array(Marks.at(rows(),cell))
	if how != 0:
		var id: String = line[0].id
		if how < 0: chosen.erase(id)
		elif id not in chosen: chosen.append(id)
		if chosen.is_empty(): smith.selection.clear(); smith._sync()
		else: choose(chosen)
		return true
	var now := -1
	for i: int in line.size(): if chosen == [line[i].id]: now = i
	# Past what was laid on it, the whole piece again.
	choose([line[0 if now == line.size()-1 and Marks.is_mark(line[now]) else mini(now+1,line.size()-1)].id])
	return true


func tops() -> Array: return held().filter(func(r: Dictionary) -> bool: return r.parent.is_empty() and not Marks.is_mark(r))


## Where each chosen piece would stand. {id: how far it moves}.
func arranged(how: String) -> Dictionary:
	var all := tops().map(func(r: Dictionary) -> Array: return [r.id,Groups.rect(r)]) as Array
	var out := {}
	if all.size() < 2: return out
	var whole: Rect2i = all[0][1]
	for row: Array in all: whole = whole.merge(row[1])
	if how in ["across","down"]:
		var k := 0 if how == "across" else 1
		all.sort_custom(func(a: Array, b: Array) -> bool: return a[1].position[k] < b[1].position[k])
		var used: int = all.reduce(func(n: int, r: Array) -> int: return n+r[1].size[k],0)
		# The first and the last stay. What lies between them is shared out.
		var free: int = all[-1][1].end[k]-all[0][1].position[k]-used
		var at: int = all[0][1].position[k]
		for i: int in all.size():
			var by := Vector2i.ZERO
			by[k] = at+roundi(float(free)*i/(all.size()-1))-all[i][1].position[k]
			out[all[i][0]] = by
			at += all[i][1].size[k]
		return out
	# In line with the first one that was chosen.
	var lead: Rect2i = Groups.rect(tops()[0])
	for row: Array in all:
		var box: Rect2i = row[1]
		out[row[0]] = {"left":Vector2i(lead.position.x-box.position.x,0),"right":Vector2i(lead.end.x-box.end.x,0),"centre":Vector2i(lead.get_center().x-box.get_center().x,0),
			"top":Vector2i(0,lead.position.y-box.position.y),"bottom":Vector2i(0,lead.end.y-box.end.y),"middle":Vector2i(0,lead.get_center().y-box.get_center().y)}[how]
	return out


## The chosen pieces in hand in their new order: each keeps its names and what hangs on it.
func arrange(how: String) -> bool:
	var by := arranged(how)
	if by.is_empty(): return smith.say("Choose two pieces or more. Shift adds.",true)
	if by.values().all(func(v: Vector2i) -> bool: return v == Vector2i.ZERO): return smith.say("They stand like that already.")
	smith.select_pieces(tops())
	if not smith.pick_up(): return false
	var why: String = smith._tethered()
	if not why.is_empty(): return smith.say(why,true)
	var made := spread(smith.draft,smith.selection.area.position,tops(),by)
	if made.has("error"): return smith.say(made.error,true)
	smith.move_selected()
	if smith.lifted.is_empty(): return false
	smith.source = made.asset
	smith.layout.base = made.asset
	if not smith._make(): return false
	smith.pin_at(made.at)
	smith._look()
	smith._sync()
	return true


## A captured set of pieces with each of them moved by its own way. {"asset","at"} or {"error"}.
func spread(asset: Dictionary, from: Vector2i, pieces_: Array, by: Dictionary) -> Dictionary:
	var area := Rect2i(Groups.rect(pieces_[0]).position+by[pieces_[0].id],Groups.rect(pieces_[0]).size)
	for row: Dictionary in pieces_: area = area.merge(Rect2i(Groups.rect(row).position+by[row.id],Groups.rect(row).size))
	var out := Assembly.fresh("%d pieces" % pieces_.size(),area.size)
	out.structures.materials = asset.structures.materials.duplicate(true)
	var taken := {}
	for row: Dictionary in pieces_:
		var box := Groups.rect(row)
		var to: Vector2i = box.position+by[row.id]-area.position
		for layer: String in row.masks:
			var got: Array = smith.Capture._cells(smith.planes.bytes(layer,box),Groups.mask(row,layer),box.size,{0:true})
			if got.is_empty(): continue
			if layer != "play" and not out.rear.has(layer): out.rear[layer] = {"cells":[],"carve":[],"depth":asset.rear[layer].depth if asset.rear.has(layer) else 0.0,"opacity":1.0}
			for cell: Array in got:
				var there := Rect2i(cell[0]+to.x,cell[1]+to.y,cell[2],cell[3])
				if layer == "play":
					for y: int in range(there.position.y,there.end.y):
						for other: Array in taken.get(y,[]): if there.position.x < other[1] and other[0] < there.end.x and other[2] != row.id: return {"error":"“%s” would stand in another of them." % row.title}
						if not taken.has(y): taken[y] = []
						taken[y].append([there.position.x,there.end.x,row.id])
				(out.play if layer == "play" else out.rear[layer]).cells.append([there.position.x,there.position.y,there.size.x,there.size.y,cell[4]])
	# Parts go with the piece that names them, and keep the order they were taken in.
	var owner_of := func(key: String, id: String) -> Vector2i:
		for row: Dictionary in pieces_: if id in row[key]: return by[row.id]
		return Vector2i.ZERO
	for table: Array in [["joins","ties"],["foreground","hung"],["regions","zones"]]:
		for part: Dictionary in asset.structures[table[0]]:
			var copy := part.duplicate(true)
			var go: Vector2i = from+owner_of.call(table[1],part.id)-area.position
			for key: String in ["a","b","box"]:
				if copy.has(key):
					copy[key][0] += go.x
					copy[key][1] += go.y
			out.structures[table[0]].append(copy)
	for lamp: Dictionary in asset.lights:
		var copy := lamp.duplicate(true)
		var go := from-area.position
		for row: Dictionary in pieces_: if [int(lamp.at[0])+from.x,int(lamp.at[1])+from.y] in row.lamps: go += by[row.id]; break
		copy.at = [copy.at[0]+go.x,copy.at[1]+go.y]
		out.lights.append(copy)
	out.groups = []
	var all := rows()
	for group: Dictionary in asset.get("groups",[]):
		var top := Groups.top(all,Groups.find(all,group.id))
		var copy := Groups.moved(group,from+by.get(top.id,Vector2i.ZERO)-area.position)
		out.groups.append(copy)
	if out.groups.is_empty(): out.erase("groups")
	var why := Assembly.problem(out)
	return {"error":why} if not why.is_empty() else {"asset":Assembly.canonical(out),"at":area.position}


func _commit(name: String, after: Array, said: String) -> bool:
	smith._waiting = {"what":"names","said":said}
	smith._serial += 1
	var parts := Transaction.remembering(smith.wb,name,after)
	if smith.wb.paint_editor.commit_assembly(parts,PackedInt32Array(),PackedInt32Array(),name,smith._serial): return true
	smith._waiting = {}
	return smith.say(str(smith.wb.paint_editor._message),true)


func group() -> bool:
	if not smith.pick_up(): return false
	if not smith.blocked.is_empty(): return smith.say("%s %s" % [smith.blocked[0].id,smith.blocked[0].why],true)
	var after := rows().duplicate(true)
	if after.size() >= Groups.MOST: return smith.say("A map remembers %d pieces." % Groups.MOST,true)
	var made := Groups.moved(Assembly.as_group(smith.draft,Groups.fresh_id()),smith.selection.area.position)
	made.title = smith.draft.title if smith.draft.title != "Untitled piece" else "Group %d" % (after.filter(func(r: Dictionary) -> bool: return str(r.title).begins_with("Group ")).size()+1)
	made.erase("recipe")
	made.erase("knobs")
	# What was in hand whole goes inside, and its open sockets become the group's own.
	var inside: Array = after.filter(func(r: Dictionary) -> bool: return r.id in smith.pieces.ids and (r.parent.is_empty() or r.parent not in smith.pieces.ids))
	if inside.size() > 0 and inside.all(func(r: Dictionary) -> bool: return r.parent == inside[0].parent): made.parent = inside[0].parent
	var open := []
	for row: Dictionary in inside:
		row.parent = made.id
		open.append_array(row.sockets)
	made.sockets = open.filter(func(a: Dictionary) -> bool: return not open.any(func(b: Dictionary) -> bool: return Assembly.mates(a,b))).slice(0,Assembly.MOST_SOCKETS).duplicate(true)
	after.append(made)
	chosen = [made.id]
	return _commit("Group "+made.title,after,"“%s” is one piece of %d parts." % [made.title,inside.size()])


## The chosen tones and openings off again, the last laid first. What was under each comes back
## wherever the map still shows it.
func take_off() -> bool:
	var gone := held().filter(Marks.is_mark)
	if gone.is_empty(): return false
	var after := rows().duplicate(true)
	var view := Marks.View.new(smith.planes)
	var area: Rect2i = Groups.rect(gone[0])
	var kept := 0
	gone.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return rows().find(a) > rows().find(b))
	for was: Dictionary in gone:
		var row := Groups.find(after,was.id)
		area = area.merge(Groups.rect(row))
		var got := Marks.lifted(row,view)
		kept += got.kept
		for id: String in got.back: view.put(id,Groups.rect(row),got.back[id])
		Marks.hand_on(after,row,func(_id: String, _c: Vector2i, under: int) -> int: return under)
		after.erase(row)
	var name_: String = "Take off "+(gone[0].title if gone.size() == 1 else "%d" % gone.size())
	var said := "Off again. Ctrl+Z lays it back."+(" %d cells that were changed since stay as they are." % kept if kept > 0 else "")
	var made := Marks.as_asset(name_,area,Marks.difference(view,smith.planes,area))
	chosen = []
	if made.is_empty(): return _commit(name_,after,said)
	smith._let_go()
	smith.placement.use(made.asset)
	var plan: Dictionary = smith.placement.prepare(made.at,{"overlap":"replace","rear":"replace","openings":true,"any_support":true,"surfaces":"keep","group":false})
	if not plan.ok: return smith.say(plan.conflicts[0].why,true)
	plan.title = name_
	var parts := Transaction.from_plan(smith.wb,plan,smith.placement.fence)
	parts.pieces = {"before":rows().duplicate(true),"after":after}
	smith._waiting = {"what":"names","said":said}
	smith._serial += 1
	if smith.wb.paint_editor.commit_assembly(parts,plan.play.cells,plan.play.expected,name_,smith._serial): return true
	smith._waiting = {}
	return smith.say(str(smith.wb.paint_editor._message),true)


func ungroup() -> bool:
	var gone := {}
	for row: Dictionary in held(): gone[row.id] = row.parent
	if gone.is_empty(): return false
	var after := rows().filter(func(r: Dictionary) -> bool: return not gone.has(r.id)).duplicate(true)
	var parts := []
	for row: Dictionary in after:
		if not gone.has(row.parent): continue
		parts.append(row.id)
		while gone.has(row.parent): row.parent = gone[row.parent]
	chosen = parts
	return _commit("Ungroup",after,"Apart. What is drawn is as it was.")


func rename(title: String) -> bool:
	if held().size() != 1 or title.is_empty(): return false
	var after := rows().duplicate(true)
	Groups.find(after,chosen[0]).title = title.left(64)
	return _commit("Rename "+title,after,"Called “%s”." % title)


func rework() -> bool:
	if held().size() != 1: return false
	var row: Dictionary = held()[0]
	match row.get("recipe",{}).get("kind",""):
		"run": return smith.layout.rework(row)
		"mechanism": return reshape()
		"brush":
			smith.show_page("brush")
			chosen = [row.id]
			return smith.brushes.take_up()
	return smith.say("This was drawn or taken, not made from a recipe.",true)


## The chosen piece in hand just as it is drawn, to be repainted in its place.
func restyle() -> bool:
	if held().size() != 1 or not smith.pick_up(): return false
	var as_drawn: Dictionary = smith.draft.duplicate(true)
	if not smith.put_instead(as_drawn,smith.selection.area.position): return false
	smith.lifted.same = not str(smith.lifted.whole).is_empty()
	smith._sync()
	return smith.say("Pick a palette, or a stock to repaint. Enter changes it.")


## One kept run as two, cut before its part `n`. Every part keeps its name and its place, and each
## half can be laid again just as it is.
func split_run(id: String, laid: Dictionary, n: int) -> bool:
	var after := rows().duplicate(true)
	var row := Groups.find(after,id)
	var kids: Array = after.filter(func(r: Dictionary) -> bool: return r.parent == id)
	if row.is_empty() or n < 1 or n >= laid.parts.size() or kids.size() != laid.parts.size(): return smith.say("This run no longer has all its parts, so it cannot be split by them.",true)
	var two := row.duplicate(true)
	two.id = Groups.fresh_id()
	two.title = (str(row.title).left(60)+" 2")
	var from: Vector2i = laid.asked[0]
	var cut: Array = laid.spots[n].key.split(",")
	# Places along a run are counted the way it was laid. On the map it may have been turned since.
	var frame := Assembly.frame_of(row.recipe)
	var at := from+Assembly.swing(Vector2i(int(cut[0]),int(cut[1])),frame.turns,frame.mirror)
	# The legs on either side of the cut.
	var legs: int = laid.roles.slice(0,n).count("corner")+1
	var halves := [laid.asked.slice(0,legs)+[at],[at]+laid.asked.slice(legs)]
	for half: int in 2:
		var one: Dictionary = [row,two][half]
		var own: Array = kids.slice(0,n) if half == 0 else kids.slice(n)
		var got := Groups.together(own)
		for kid: Dictionary in own: kid.parent = one.id
		one.area = [got.area.position.x,got.area.position.y,got.area.size.x,got.area.size.y]
		one.masks = {}
		for layer: String in got.masks: if got.masks[layer].count(1) > 0: one.masks[layer] = Groups.pack(got.masks[layer])
		for key: String in ["ties","hung","zones","lamps"]:
			one[key] = []
			for kid: Dictionary in own: one[key].append_array(kid[key].duplicate(true))
		var open := []
		for kid: Dictionary in own: open.append_array(kid.sockets)
		one.sockets = open.filter(func(a: Dictionary) -> bool: return not open.any(func(b: Dictionary) -> bool: return Assembly.mates(a,b))).duplicate(true)
		var local := func(p: Vector2i) -> Array: return [p.x-got.area.position.x,p.y-got.area.position.y]
		one.recipe.route = halves[half].map(local)
		one.recipe.tees = row.recipe.tees.filter(func(t: Array) -> bool: return true) if half == 0 else []
		one.recipe["tail" if half == 0 else "head"] = false
		if half == 1: one.recipe.erase("start")
		one.recipe.parts = {}
		var span := range(0,n) if half == 0 else range(n,laid.parts.size())
		for i: int in span:
			var key: Array = laid.spots[i].key.split(",")
			var p := Vector2i(int(key[0]),int(key[1]))-(Vector2i.ZERO if half == 0 else Vector2i(int(cut[0]),int(cut[1])))
			one.recipe.parts["%d,%d" % [p.x,p.y]] = laid.parts[i].asset.title
		one.erase("knobs")
	two.recipe.tees = []
	var world: Array = laid.tees if laid.has("tees") else []
	for half: int in 2: [row,two][half].recipe.tees = world.filter(func(t: Array) -> bool: return (t[0] < n) == (half == 0)).map(func(t: Array) -> Array: return [t[1].x-[row,two][half].area[0],t[1].y-[row,two][half].area[1]])
	after.insert(after.find(row)+1,two)
	chosen = [two.id]
	return _commit("Split "+row.title,after,"Two runs. What is drawn is as it was.")


## The chosen mechanism in hand, to be drawn in another size where it stands.
func reshape() -> bool:
	var row: Dictionary = held()[0]
	var made: Dictionary = smith.Mechanisms.make(row.recipe)
	if made.has("error"): return smith.say(made.error,true)
	var now := {}
	for i: int in row.get("knobs",[]).size():
		var v: Variant = reads(row.knobs[i],row)
		now[i] = v if v != null else row.knobs[i].value
	var frame := Assembly.frame_of(row.recipe)
	made = Assembly.turned(smith.Palettes.dressed(Assembly.tuned(made.asset,now),row.recipe.get("paint",{})),frame.turns,frame.mirror)
	if made.has("error"): return smith.say(made.error,true)
	if not smith.pick_up(): return false
	var mine: bool = Assembly.raster(smith.draft.play,Assembly.size_of(smith.draft)) != Assembly.raster({"cells":made.asset.play.cells,"carve":[]},Assembly.size_of(made.asset))
	if not smith.put_instead(made.asset,Groups.rect(row).position): return false
	smith.lifted.same = true
	smith._sync()
	if mine: smith.say("You have drawn in this one. Putting another in its place replaces that too.",true)
	return true


# ---- settings --------------------------------------------------------------------------------

## Whose settings to show: the chosen piece's, else those of the parts inside it, else those of
## the piece it is part of.
func _with_knobs() -> Array:
	if held().size() != 1: return []
	var row: Dictionary = held()[0]
	if row.has("knobs"): return [row]
	var inside: Array = Groups.below(rows(),row.id).filter(func(r: Dictionary) -> bool: return r.has("knobs"))
	if not inside.is_empty(): return inside.slice(0,6)
	while not row.has("knobs") and not row.parent.is_empty(): row = Groups.find(rows(),row.parent)
	return [row] if row.has("knobs") else []


func _settings() -> void:
	for child: Node in _ui.knobs.get_children():
		_ui.knobs.remove_child(child)
		child.queue_free()
	for row: Dictionary in _with_knobs(): _settings_of(row)


func _settings_of(row: Dictionary) -> void:
	smith.studio._title(_ui.knobs,"Settings of "+row.title)
	for i: int in row.knobs.size():
		var knob: Dictionary = row.knobs[i]
		var now: Variant = reads(knob,row)
		var line: HBoxContainer = smith._row(_ui.knobs)
		var label: Label = smith.studio._label(line)
		label.custom_minimum_size.x = 96
		label.text = knob.label
		if now == null:
			smith.studio._label(line).text = "its part is gone"
			continue
		if knob.field == "linked":
			var on := CheckBox.new()
			on.focus_mode = Control.FOCUS_NONE
			on.button_pressed = now >= 0.5
			on.toggled.connect(func(v: bool) -> void: turn(row.id,i,1.0 if v else 0.0))
			line.add_child(on)
			continue
		var slide := HSlider.new()
		slide.min_value = knob.least
		slide.max_value = knob.most
		slide.step = (float(knob.most)-float(knob.least))/100.0
		slide.value = now
		slide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slide.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(slide)
		var told: Label = smith.studio._label(line)
		told.text = "%.2f" % now
		slide.value_changed.connect(func(v: float) -> void: told.text = "%.2f" % v)
		slide.drag_ended.connect(func(moved: bool) -> void: if moved: turn(row.id,i,slide.value))


## What a setting is in the map now. It is read from its owner, never from the piece. null: gone.
func reads(knob: Dictionary, row: Dictionary) -> Variant:
	for part: Dictionary in _rows_of(knob,row,smith.wb.applied.get("structures",Structures.fresh()),_lamps()):
		if knob.field == "linked": return 1.0 if knob.with in part.joins else 0.0
		if part.has(knob.field): return float(part[knob.field])
		return float(smith.wb.applied.structures.defaults.get(knob.field,Structures.BASE.get(knob.field,knob.value)))
	return null


func _lamps() -> Array: return smith.wb.strata.placed_lights() if is_instance_valid(smith.wb.strata) and smith.wb.strata.has_document() else []


static func _rows_of(knob: Dictionary, row: Dictionary, ties: Dictionary, lamps: Array) -> Array:
	if knob.part == "lights":
		var at: Array = knob.ids.filter(func(id: String) -> bool: return int(id) < row.lamps.size()).map(func(id: String) -> Array: return row.lamps[int(id)])
		return lamps.filter(func(l: Dictionary) -> bool: return [int(l.at[0]),int(l.at[1])] in at)
	return ties[knob.part].filter(func(r: Dictionary) -> bool: return r.id in knob.ids)


## The change one setting makes, for its owner. {} when nothing would change.
func turning(id: String, i: int, value: float) -> RefCounted:
	var row := Groups.find(rows(),id)
	if row.is_empty() or i >= row.get("knobs",[]).size(): return null
	var knob: Dictionary = row.knobs[i]
	value = clampf(value,knob.least,knob.most)
	var parts := Transaction.remembering(smith.wb,"%s: %s" % [row.title,knob.label],rows().duplicate(true))
	Groups.find(parts.pieces.after,id).knobs[i].value = value
	if knob.part == "lights":
		var before: Array = _lamps().duplicate(true)
		var after := before.duplicate(true)
		for lamp: Dictionary in _rows_of(knob,row,Structures.fresh(),after): Assembly.set_row(lamp,knob,value)
		parts.lights = {"before":before,"after":CyberLightFixtures.canonical(after)}
	else:
		var before: Dictionary = smith.wb.applied.structures.duplicate(true)
		var after := before.duplicate(true)
		for part: Dictionary in _rows_of(knob,row,after,[]): Assembly.set_row(part,knob,value)
		parts.structures = {"before":before,"after":after}
	parts.fence = smith.placement.fence()
	parts.check = smith.placement.fence
	return parts


func turn(id: String, i: int, value: float) -> bool:
	var stop: String = smith.placement.obstacle()
	if not stop.is_empty(): return smith.say(stop,true)
	var parts := turning(id,i,value)
	if parts == null: return false
	smith._waiting = {"what":"names","said":"%s. Ctrl+Z puts it back." % parts.label}
	smith._serial += 1
	if smith.wb.paint_editor.commit_assembly(parts,PackedInt32Array(),PackedInt32Array(),parts.label,smith._serial): return true
	smith._waiting = {}
	return smith.say(str(smith.wb.paint_editor._message),true)
