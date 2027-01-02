extends RefCounted

## The pieces this map remembers, as a list to pick from: choose, go in and out of one, group,
## take apart, rename, put another in its place, and set what can be set without redrawing.
## Every change is one step in the map's own Undo.
const Assembly = preload("res://scripts/worldsmith/assembly.gd")
const Groups = preload("res://scripts/worldsmith/groups.gd")
const Gear = preload("res://scripts/worldsmith/gear.gd")
const Kits = preload("res://scripts/worldsmith/kits.gd")
const Hands = preload("res://scripts/worldsmith/hands.gd")
const Marks = preload("res://scripts/worldsmith/marks.gd")
const Revisions = preload("res://scripts/worldsmith/revisions.gd")
const Copies = preload("res://scripts/worldsmith/copies.gd")
const Transaction = preload("res://scripts/worldsmith/transaction.gd")
const Structures = preload("res://scripts/workbench_structures_document.gd")

const ARRANGE := {"left":"Left edges in line","centre":"Middles in line, upright","right":"Right edges in line","top":"Tops in line","middle":"Middles in line, level","bottom":"Feet in line","across":"Evenly apart, across","down":"Evenly apart, down"}

var smith: Control
var chosen: Array = []              # ids, in the order they were picked
var taken := 0                      # what those looked like when they were taken up
var _ui := {}
var _shown := -1
var _filling := false
var _take: Array = []               # which parts the copies were last weighed for
var _knob_note := {}


func _init(owner: Control) -> void: smith = owner


var _copies: RefCounted
func copies() -> RefCounted:
	if _copies == null: _copies = Copies.new(smith)
	return _copies


func rows() -> Array: return Groups.of(smith.wb.applied)
func held() -> Array: return chosen.map(func(id: String) -> Dictionary: return Groups.find(rows(),id)).filter(func(r: Dictionary) -> bool: return not r.is_empty())


func build(box: VBoxContainer) -> void:
	smith.studio._title(box,"Pieces on this map")
	_ui.tree = Tree.new()
	_ui.tree.hide_root = true
	_ui.tree.columns = 2
	_ui.tree.set_column_expand_ratio(0,5)
	_ui.tree.set_column_expand_ratio(1,2)
	_ui.tree.set_column_clip_content(0,true)
	_ui.tree.set_column_clip_content(1,true)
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
	_ui.kit = smith._button(line,"As a kit",as_kit,"Give this group a few numbers of its own, such as girth or span, that its parts follow")
	_ui.arrange = smith._choice(box,["Arrange…"]+ARRANGE.values(),func(i: int) -> void:
		if i > 0: arrange(ARRANGE.keys()[i-1])
		_ui.arrange.select(0),"Line up or space out the chosen pieces in one step. You see it first.")
	_ui.link_row = smith._row(box)
	_ui.update = smith._button(_ui.link_row,"Update…",update,"Take the shelf's present form, in its place. You see it first. What you set on this copy stays set.")
	_ui.unlink = smith._button(_ui.link_row,"Unlink",unlink,"Make this copy its own. Nothing drawn changes.")
	_ui.pin = smith._button(_ui.link_row,"Pin",func() -> void: pin(chosen,_ui.pin.button_pressed),"Keep this copy at the form it has. It is left out when others are updated.",true)
	_ui.older_row = smith._row(box)
	_ui.older = smith._button(_ui.older_row,"Next older",next_older,"Go to the next copy here that the shelf has moved on from")
	_ui.copies = smith._button(_ui.older_row,"Copies…",func() -> void: copies().open(),"All linked copies on this map, by the piece they came from. Update as many as you tick, and only the parts you want.")
	_ui.link = smith._text(box,2)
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
	_ui.kit.visible = smith.expert and picked.size() == 1 and not marks and picked[0].get("recipe",{}).get("kind","") not in ["net","region","kit"] and rows().any(func(r: Dictionary) -> bool: return r.parent == picked[0].id)
	_ui.rework.visible = picked.size() == 1 and maker_of(picked[0]).get("recipe",{}).get("kind","") in ["run","brush","mechanism","net","region","kit"]
	var link: Dictionary = picked[0].get("link",{}) if picked.size() == 1 else {}
	var old := older()
	_ui.link_row.visible = not link.is_empty()
	_ui.older_row.visible = rows().any(func(r: Dictionary) -> bool: return r.has("link"))
	_ui.update.disabled = link.is_empty() or not (picked[0].id in old)
	_ui.pin.set_pressed_no_signal(link.get("pinned",false))
	_ui.link.visible = not link.is_empty()
	_ui.link.text = standing(picked[0]).says if not link.is_empty() else ""
	_ui.older.disabled = old.is_empty()
	_ui.older.text = "%d older" % old.size()
	_settings()


# ---- the shelf a piece came from -------------------------------------------------------------

## What a linked copy remembers: which piece, as it was then, and how it was turned and set.
static func link_of(shelf: Dictionary, source: Dictionary, piece: Dictionary, how: Dictionary) -> Dictionary:
	return Groups.plain({"title":shelf.title,"digest":shelf.digest,"knobs":source.get("knobs",[]).map(func(k: Dictionary) -> Array: return [k.label,k.value]),"cells":drawn(piece)}.merged(how))


static func drawn(asset: Dictionary) -> int:
	var size := Assembly.size_of(asset)
	var all := [size]
	for layer: Dictionary in [asset.play]+["background","scripted","effects"].filter(func(id: String) -> bool: return asset.rear.has(id)).map(func(id: String) -> Dictionary: return asset.rear[id]): all.append(hash(Assembly.raster({"cells":layer.cells,"carve":[]},size)))
	return hash(all)


## What is known of a linked copy: {"entry","state","says"}. state: now, older, pinned, gone.
func standing(row: Dictionary) -> Dictionary:
	if not row.has("link"): return {"state":"","says":"","entry":{}}
	var link: Dictionary = row.link
	var library: RefCounted = smith.library
	var entry: Dictionary = library.source_of(link)
	var id: String = library.id_of(entry) if not entry.is_empty() else str(link.get("source",""))
	var mine: String = library.form_name(id,link.digest)
	if entry.is_empty(): return {"state":"gone","entry":{},"says":"From “%s”, which is not on the shelf any more.%s" % [link.title," Its form is kept here." if not library.form(link.digest).is_empty() else ""]}
	var now: bool = library.digest_of(entry) == link.digest
	var out := {"entry":entry,"state":"now" if now else "pinned" if link.get("pinned",false) else "older","says":"From “%s”, %s." % [entry.title,"as the shelf has it" if now else mine+", and there is a newer"]}
	if link.get("pinned",false): out.says += " Pinned."
	var own := PackedStringArray()
	for knob: Dictionary in row.get("knobs",[]):
		for pair: Array in link.get("knobs",[]):
			var v: Variant = reads(knob,row)
			if pair[0] == knob.label and v != null and not is_equal_approx(float(v),float(pair[1])): own.append(knob.label)
	if not link.get("swaps",{}).is_empty(): own.append("its colours")
	for part: String in link.get("left_out",[]): own.append("without "+str(Assembly.OWNER_NAMES.get(part,part)).to_lower())
	for part: String in link.get("kept",{}): own.append("%s of %s" % [Revisions.PARTS[part].to_lower(),library.form_name(id,link.kept[part])])
	if not own.is_empty(): out.says += " Its own: "+", ".join(own)+"."
	return out


## Linked copies the shelf has another form of now. Files are read again only when they changed.
## A pinned one stays at its form until it is unpinned, and is not asked about.
func older() -> Array:
	var out := []
	if not rows().any(func(r: Dictionary) -> bool: return r.has("link")): return out
	smith.library.refresh()
	for row: Dictionary in rows():
		if not row.has("link") or row.link.get("pinned",false): continue
		var entry: Dictionary = smith.library.source_of(row.link)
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
	var linked := held().filter(func(r: Dictionary) -> bool: return r.has("link"))
	if linked.is_empty(): return false
	var after := rows().duplicate(true)
	for row: Dictionary in linked: Groups.find(after,row.id).erase("link")
	return _commit("Unlink "+(linked[0].title if linked.size() == 1 else "%d" % linked.size()),after,"Its own piece now. The shelf no longer matters to it." if linked.size() == 1 else "%d pieces of their own now." % linked.size())


func pin(ids: Array, on: bool) -> bool:
	var after := rows().duplicate(true)
	var n := 0
	for id: String in ids:
		var row := Groups.find(after,id)
		if row.is_empty() or not row.has("link") or row.link.get("pinned",false) == on: continue
		if on: row.link["pinned"] = true
		else: row.link.erase("pinned")
		n += 1
	if n == 0: return false
	return _commit("Pin" if on else "Unpin",after,"%d stay at the form they have, until you unpin them." % n if on else "They are asked about again when the shelf moves on.")


# The form a copy stands at, with the parts it kept from before. {} when it is not kept here.
func _based(link: Dictionary) -> Dictionary:
	var out: Dictionary = smith.library.form(link.digest)
	for part: String in link.get("kept",{}):
		var was: Dictionary = smith.library.form(link.kept[part])
		if out.is_empty() or was.is_empty(): return {}
		var made := Revisions.mixed(out,was,[part])
		if made.has("error"): return {}
		out = made.asset
	return out


## A copy in another form of its piece, as it would stand: what was set on this copy stays, what
## was left as it came takes the new default. `to`: which form, the present one when empty.
## `take`: which parts of it. {"asset","link","values","found"} or {"error"}. Nothing is touched.
func renewed(row: Dictionary, to := "", take: Array = Revisions.PARTS.keys()) -> Dictionary:
	var link: Dictionary = row.link
	var entry: Dictionary = smith.library.source_of(link)
	var fresh := {}
	if not to.is_empty(): fresh = smith.library.form(to)
	elif entry.is_empty(): return {"error":"“%s” is not on the shelf any more. This copy stays as it is." % link.title}
	else:
		var got := smith.Library.read(entry.path) as Dictionary
		if got.has("error"): return got
		fresh = got.asset
	if fresh.is_empty(): return {"error":"That form is not kept on this computer."}
	var digest := Assembly.digest(fresh)
	var base := _based(link)
	var kept := {}
	var found := {} if base.is_empty() else Revisions.differences(base,fresh)
	if take.size() < Revisions.PARTS.size():
		if base.is_empty(): return {"error":"The form this copy has is not kept on this computer, so only the whole can be taken."}
		var made_ := Revisions.mixed(base,fresh,take)
		if made_.has("error"): return made_
		for part: String in found: if part not in take: kept[part] = link.get("kept",{}).get(part,link.digest)
		fresh = made_.asset
	var own := {}
	if fresh.get("recipe",{}).get("kind","") == "kit" and row.get("recipe",{}).get("kind","") == "kit":
		# A kit that moved on is made again with the numbers this copy has of its own.
		for c: Dictionary in fresh.recipe.controls: if row.recipe.values.has(c.id): own[c.id] = row.recipe.values[c.id]
		if own != fresh.recipe.values:
			var r: Dictionary = fresh.recipe.duplicate(true)
			r.values = own
			var made__ := Kits.make(r,fresh.title,smith.fills._piece_of)
			if made__.has("error"): return {"error":"The new form cannot be made with this copy's own numbers: "+made__.error}
			fresh = made__.asset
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
	if made.has("error"): return {"error":"The new form cannot stand like this one: "+made.error}
	var next := link_of({"title":fresh.title,"digest":digest},fresh,made.asset,{"turns":link.turns,"mirror":link.mirror,"modules":link.modules,"swaps":link.swaps,"left_out":link.left_out})
	if link.has("source"): next["source"] = link.source
	elif not entry.is_empty(): next["source"] = smith.library.id_of(entry)
	if not kept.is_empty(): next["kept"] = kept
	return {"asset":made.asset,"link":next,"values":values,"found":found}


## The shelf's present form in hand where the old one stands, or another form it has had.
func update(to := "", take: Array = Revisions.PARTS.keys()) -> bool:
	if held().size() != 1 or not held()[0].has("link"): return false
	var row: Dictionary = held()[0]
	var made := renewed(row,to,take)
	if made.has("error"): return smith.say(made.error,true)
	if not smith.pick_up(): return false
	var mine: bool = drawn(smith.draft) != int(row.link.get("cells",0))
	var area: Rect2i = smith.selection.area
	var parts := parted(row.id,made.asset,Groups.instead(smith.draft,made.asset,area.position))
	if not smith.put_instead(made.asset): return false
	smith.lifted.same = true
	smith.lifted.link = made.link
	smith._sync()
	var values: Dictionary = made.values
	smith.say("“%s”, %s.%s%s%s Enter takes it." % [row.link.title,"as the shelf has it now" if to.is_empty() else smith.library.form_name(str(made.link.get("source","")),to)," Your %d %s stay." % [values.size(),"setting" if values.size() == 1 else "settings"] if not values.is_empty() else ""," You have drawn in this copy, and that would go." if mine else ""," It would part from %s." % ", ".join(parts) if not parts.is_empty() else ""],mine or not parts.is_empty())
	return true


## Who a piece is joined to now and would not be in another form: their titles.
func parted(id: String, asset: Dictionary, corner: Vector2i) -> Array:
	var out := []
	var mine: Array = Groups.find(rows(),id).get("sockets",[])
	var next: Array = Groups.moved(Assembly.as_group(asset,"next"),corner).sockets
	for other: Dictionary in rows():
		if other.id == id or not other.parent.is_empty(): continue
		for b: Dictionary in other.sockets:
			if mine.any(func(a: Dictionary) -> bool: return Assembly.mates(a,b)) and not next.any(func(a: Dictionary) -> bool: return Assembly.mates(a,b)) and other.title not in out: out.append(other.title)
	return out


## Many copies at once, looked at first. Each is weighed on its own, as `update` would:
## {"ready":[{"id","title","says","warn","parts","plan"}],"refused":[{"id","title","why"}]}.
func weigh(ids: Array, take: Array = Revisions.PARTS.keys()) -> Dictionary:
	var out := {"ready":[],"refused":[]}
	_take = take
	# Machines are one cast. Each copy is weighed on the cast as the ones before it leave it.
	var cast := {}
	var taken := {}
	smith._let_go()
	for id: String in ids:
		var row := Groups.find(rows(),id)
		if row.is_empty() or not row.has("link"): continue
		var no := func(why: String) -> void: out.refused.append({"id":id,"title":row.title,"why":why})
		var made := renewed(row,"",take)
		if made.has("error"): no.call(made.error); continue
		if made.link == row.link or (made.found.is_empty() and made.link.digest == row.link.digest): no.call("It has this form already."); continue
		var held_: RefCounted = smith.Selection.new()
		var got := Groups.together([row])
		held_.whole(got.area,got.masks,got.named)
		var cut: Dictionary = smith.Capture.take(smith.wb,smith.planes,held_.area,held_.mask,[],row.title,held_.rear,{},held_.layers,held_.named)
		if cut.has("error"): no.call(cut.error); continue
		var why: String = smith.tether(cut.relations,cut.blocked)
		if not why.is_empty(): no.call(why); continue
		var lifted := {"asset":cut.asset,"area":held_.area,"pieces":cut.pieces.ids,"whole":cut.pieces.whole}
		if str(lifted.whole) != id: no.call("It no longer stands by itself as one piece."); continue
		var corner := Groups.instead(cut.asset,made.asset,held_.area.position)
		var marks: Array = rows().filter(func(r: Dictionary) -> bool: return r.id in lifted.pieces and Marks.is_mark(r))
		var crew_: Array = cut.pieces.get("crew",[])
		smith.placement.lift(cut.asset,held_.area,lifted.pieces,crew_)
		smith.placement.use(Marks.laid_on(made.asset,corner,marks) if not marks.is_empty() else made.asset)
		var plan: Dictionary = smith.placement.prepare(corner,smith.Placement.POLICY.merged({"overlap":"keep","link":made.link,"keep":smith.placement.crew().same(crew_,made.asset.get("crew",[]))},true))
		if not plan.ok: no.call(plan.conflicts[0].why); continue
		var clash := ""
		for i: int in plan.play.expected.size():
			var c := Vector2i(plan.play.cells[i*3],plan.play.cells[i*3+1])
			if taken.has(c): clash = taken[c]; break
		if not clash.is_empty(): no.call("It would stand in “%s”, which changes too." % clash); continue
		if plan.has("crew"):
			var next: Dictionary = smith.placement.crew().planned(crew_,made.asset.get("crew",[]),corner,smith.placement.crew().same(crew_,made.asset.get("crew",[])),cast)
			if next.has("error"): no.call(next.error); continue
			plan.crew = next
			cast = next.cast
		for i: int in plan.play.expected.size(): taken[Vector2i(plan.play.cells[i*3],plan.play.cells[i*3+1])] = row.title
		var parts := Transaction.replacing(smith.wb,plan,lifted,smith.placement.going(),smith.placement.fence,true)
		var warn := PackedStringArray()
		if drawn(cut.asset) != int(row.link.get("cells",0)): warn.append("you have drawn in it, and that goes")
		var left := parted(id,made.asset,corner)
		if not left.is_empty(): warn.append("parts from "+", ".join(left))
		out.ready.append({"id":id,"title":row.title,"at":Rect2i(corner,Assembly.size_of(made.asset)),"says":", ".join(made.found.keys().map(func(k: String) -> String: return Revisions.PARTS[k].to_lower()))+("; %d settings stay" % made.values.size() if not made.values.is_empty() else ""),"warn":", ".join(warn),"parts":parts,"plan":plan})
	smith._let_go()
	return out


## Those that were weighed and ticked, in one step. All of them go in, or none does.
func renew(ready: Array) -> bool:
	if ready.is_empty(): return smith.say("Tick the copies that should change.",true)
	var crew := {}
	if ready.any(func(r: Dictionary) -> bool: return r.plan.has("crew")):
		# Some were left out, and the cast is counted anew without them.
		var again := weigh(ready.map(func(r: Dictionary) -> String: return r.id),_take)
		if again.ready.size() != ready.size(): return smith.say("%s: %s" % [again.refused[0].title,again.refused[0].why] if not again.refused.is_empty() else "The map has changed. Look again.",true)
		ready = again.ready
		for row: Dictionary in ready: if row.plan.has("crew"): crew = row.plan.crew
		crew = {"cast":crew.cast,"anew":smith.placement.Crew._news(smith.wb.applied,crew.cast)}
	var cells := PackedInt32Array()
	var expected := PackedInt32Array()
	for row: Dictionary in ready:
		cells.append_array(row.plan.play.cells)
		expected.append_array(row.plan.play.expected)
	if expected.size() > Assembly.CELLS: return smith.say("Together they change %d cells. One step takes %d. Tick fewer." % [expected.size(),Assembly.CELLS],true)
	var name_: String = "Update %d copies" % ready.size() if ready.size() > 1 else "Update "+ready[0].title
	var parts := Transaction.merged(smith.wb,name_,ready.map(func(r: Dictionary) -> RefCounted: return r.parts))
	chosen = ready.map(func(r: Dictionary) -> String: return r.id)
	smith._waiting = {"what":"names","said":"%d %s in the new form. Ctrl+Z puts the old one back." % [ready.size(),"copy" if ready.size() == 1 else "copies"]}
	smith._serial += 1
	var all := Transaction.ordered(cells,expected)
	if smith.placement.crew().commit(parts,all.cells,all.expected,name_,crew,smith._serial) if not crew.is_empty() else smith.wb.paint_editor.commit_assembly(parts,all.cells,all.expected,name_,smith._serial): return true
	smith._waiting = {}
	return smith.say(str(smith.wb.paint_editor._message),true)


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
	var old := {}
	for id: String in older(): old[id] = true
	var todo := rows().duplicate()
	while not todo.is_empty():
		var left := todo.filter(func(r: Dictionary) -> bool: return not made.has(r.parent))
		for row: Dictionary in todo:
			if not made.has(row.parent): continue
			var item: TreeItem = _ui.tree.create_item(made[row.parent])
			item.set_text(0,row.title if not row.title.is_empty() else "Piece")
			var tip := "%s · %d × %d\n%s" % [row.title,row.area[2],row.area[3],owns(row)]
			item.set_tooltip_text(0,tip)
			item.set_tooltip_text(1,tip)
			item.set_text(1,signs(row))
			item.set_custom_color(1,smith.Overlay.GOLD if old.has(row.id) else Color("7fa3b5"))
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


const HOW := {"run":"run","brush":"stroke","mechanism":"mechanism","net":"pipes","region":"area","kit":"kit"}

## What a part is, in a few letters beside its name: how it is made, and what is in it that does
## something. The words are in `owns`.
func signs(row: Dictionary) -> String:
	var out := PackedStringArray()
	if row.has("recipe"): out.append("mark" if Marks.is_mark(row) else str(HOW.get(row.recipe.get("kind",""),"")))
	if row.has("link"): out.append("⚲" if row.link.get("pinned",false) else "∞")
	for part: Array in [["ties","⌇"],["lamps","☼"],["crew","⚙"],["gear","◍"]]: if not row.get(part[0],[]).is_empty(): out.append("%s%d" % [part[1],row[part[0]].size()])
	return " ".join(out)


## Which owners of the map hold what this part is made of, and whose it is.
func owns(row: Dictionary) -> String:
	var out := PackedStringArray()
	if not row.masks.is_empty(): out.append("Drawn on "+", ".join(row.masks.keys().map(func(id: String) -> String: return Assembly.OWNER_NAMES[id])))
	var held_ := PackedStringArray()
	for part: Array in [["ties","ties"],["hung","hung or climbed"],["zones","zones"]]: if not row[part[0]].is_empty(): held_.append("%d %s" % [row[part[0]].size(),part[1]])
	if not held_.is_empty(): out.append("In Structures: "+", ".join(held_))
	if not row.lamps.is_empty(): out.append("In the scene: %d lamps" % row.lamps.size())
	if row.has("gear"): out.append("In the liquid circuit: "+", ".join(row.gear.map(func(d: Dictionary) -> String: return d.name)))
	if row.has("crew"): out.append("In the cast: "+", ".join(row.crew.map(func(id: int) -> String: return "#%d" % id)))
	if row.has("recipe"): out.append("Made as: %s. Rework takes it up again." % ("a mark on what is there" if Marks.is_mark(row) else HOW.get(row.recipe.get("kind",""),"something this build does not know")))
	if row.has("link"): out.append("Linked to “%s”%s" % [row.link.title,", pinned" if row.link.get("pinned",false) else ""])
	var up := Groups.find(rows(),row.parent)
	if not up.is_empty(): out.append("Part of “%s”" % up.title)
	var inside := Groups.below(rows(),row.id).size()
	if inside > 0: out.append("%d parts in it" % inside)
	return "\n".join(out)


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


## Who remembers how a part was made: itself, or the network or area it is a part of.
func maker_of(row: Dictionary) -> Dictionary:
	var up := row
	while str(row.get("piece","")).get_slice("/",0) in ["net","region","kit"] and not up.parent.is_empty():
		up = Groups.find(rows(),up.parent)
		if up.is_empty(): break
		if up.get("recipe",{}).get("kind","") in ["net","region","kit"]: return up
	return row


func rework() -> bool:
	if held().size() != 1: return false
	var row := maker_of(held()[0])
	match row.get("recipe",{}).get("kind",""):
		"run": return smith.layout.rework(row)
		"mechanism": return reshape()
		"kit": return remeasure(row)
		"brush":
			smith.show_page("brush")
			chosen = [row.id]
			return smith.brushes.take_up()
		"net":
			var part := chosen.duplicate()
			smith.show_page("net")
			chosen = part
			return smith.nets.take_up()
		"region":
			var part := chosen.duplicate()
			smith.show_page("fill")
			chosen = part
			return smith.fills.take_up()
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


## The chosen kit in hand where it stands, to be given other numbers.
func remeasure(row: Dictionary) -> bool:
	var why := Kits.problem(row.recipe)
	if not why.is_empty(): return smith.say(why,true)
	if row.id not in chosen or chosen.size() != 1: smith._hold_rows([row])
	var at := Vector2i(int(row.area[0]),int(row.area[1]))+Hands.off_of(row.recipe)
	var hand := Hands.since(row.recipe,at,smith.planes)
	var made := Kits.make(row.recipe,row.title,smith.fills._piece_of)
	if made.has("error"): return smith.say(made.error,true)
	var now := {}
	for i: int in made.asset.get("knobs",[]).size(): for knob: Dictionary in row.get("knobs",[]): if knob.label == made.asset.knobs[i].label: now[i] = reads(knob,row) if reads(knob,row) != null else knob.value
	if not smith.take_down(): return false
	smith.lifted.same = true
	smith.lifted["hand"] = hand
	smith.take_in_hand(smith.Palettes.dressed(Assembly.tuned(made.asset,now),row.recipe.get("paint",{})),true)
	smith.pin_at(at)
	smith._sync()
	return smith.say("Change its numbers. Enter changes it where it stands."+(" %d cells you drew in it stay." % hand.size() if not hand.is_empty() else ""))


## The chosen group as a kit: each part as it is made, and the rest as it is drawn. Its numbers are
## then an author's to give.
func as_kit() -> bool:
	if held().size() != 1: return smith.say("Choose one group first.",true)
	var row: Dictionary = held()[0]
	var kids: Array = rows().filter(func(r: Dictionary) -> bool: return r.parent == row.id and not Marks.is_mark(r))
	if kids.is_empty(): return smith.say("This has no parts. Group what belongs together first.",true)
	if kids.size() > Kits.MOST_PARTS: return smith.say("A kit has up to %d parts. This has %d." % [Kits.MOST_PARTS,kids.size()],true)
	var foot := Vector2i(Groups.rect(row).get_center().x,Groups.rect(row).end.y)
	var out := {"kind":"kit","version":1,"controls":[],"values":{},"parts":[]}
	for i: int in kids.size():
		var kid: Dictionary = kids[i]
		var at := Groups.rect(kid).position-foot
		var part := {"id":"p%d" % (i+1),"title":kid.title,"at":[at.x,at.y],"bind":{}}
		var r: Dictionary = kid.get("recipe",{}).duplicate(true)
		var plain: bool = Assembly.frame_of(r).turns == 0 and not Assembly.frame_of(r).mirror
		match r.get("kind","") if plain else "":
			"brush":
				var by := Vector2i(int(r.at[0]),int(r.at[1])) if r.has("at") else Groups.rect(kid).position
				part.at = [at.x+Hands.off_of(r).x,at.y+Hands.off_of(r).y]
				for q: Array in r.path:
					q[0] -= by.x
					q[1] -= by.y
				for key: String in ["laid","size","at","off","map","joint","paint"]: r.erase(key)
				part["make"] = r
			"net":
				part.at = [at.x+Hands.off_of(r).x,at.y+Hands.off_of(r).y]
				for key: String in ["laid","size","off","paint"]: r.erase(key)
				for n: String in r.nodes: r.nodes[n].erase("held")
				part["make"] = r
			"mechanism":
				r.erase("paint")
				part["make"] = r
			"region":
				var corner := at+Hands.off_of(r)+Vector2i(int(r["from"][0]),int(r["from"][1]))
				part.at = [corner.x+int(r.area[0])/2,corner.y+int(r.area[1])]
				for key: String in ["laid","size","off","paint"]: r.erase(key)
				part["make"] = r
		if not part.has("make"):
			var held_: RefCounted = smith.Selection.new()
			var got := Groups.together([kid]+Groups.below(rows(),kid.id))
			held_.whole(got.area,got.masks,got.named)
			var cut: Dictionary = smith.Capture.take(smith.wb,smith.planes,held_.area,held_.mask,["surfaces"],kid.title,held_.rear,{},held_.layers,held_.named)
			if cut.has("error"): return smith.say(cut.error,true)
			if not cut.blocked.is_empty(): return smith.say("%s: %s" % [kid.title,cut.blocked[0].why],true)
			part["asset"] = cut.asset
			part.asset.provenance = {}
		out.parts.append(part)
	var made := Kits.make(out,row.title,smith.fills._piece_of)
	if made.has("error"): return smith.say(made.error,true)
	smith.take_in_hand(made.asset)
	return smith.say("In hand as a kit of %d parts. Give it numbers, then keep it on the shelf." % out.parts.size())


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
	if knob.part == "gear": return Gear.read(smith.wb.applied.get("equipment",{}),knob.ids[0],knob.field) if _device(knob,row) else null
	for part: Dictionary in _rows_of(knob,row,smith.wb.applied.get("structures",Structures.fresh()),_lamps()):
		if knob.part == "crew": return float(part.options[knob.field])
		if knob.field == "linked": return 1.0 if knob.with in part.joins else 0.0
		if part.has(knob.field): return float(part[knob.field])
		return float(smith.wb.applied.structures.defaults.get(knob.field,Structures.BASE.get(knob.field,knob.value)))
	return null


func _lamps() -> Array: return smith.wb.strata.placed_lights() if is_instance_valid(smith.wb.strata) and smith.wb.strata.has_document() else []


func _rows_of(knob: Dictionary, row: Dictionary, ties: Dictionary, lamps: Array) -> Array:
	if knob.part == "lights":
		var at: Array = knob.ids.filter(func(id: String) -> bool: return int(id) < row.lamps.size()).map(func(id: String) -> Array: return row.lamps[int(id)])
		return lamps.filter(func(l: Dictionary) -> bool: return [int(l.at[0]),int(l.at[1])] in at)
	if knob.part == "crew": return smith.wb.applied.actors.filter(func(a: Dictionary) -> bool: return "crew:%d" % int(a.id) in knob.ids)
	return ties[knob.part].filter(func(r: Dictionary) -> bool: return r.id in knob.ids)


# A device setting is the circuit's own number, but only while the piece's own device stands there.
func _device(knob: Dictionary, row: Dictionary) -> bool: return not Gear.found(smith.wb.applied.get("equipment",{}),row.get("gear",[]).filter(func(d: Dictionary) -> bool: return d.kind == knob.ids[0])).is_empty()


## The change one setting makes, for its owner. {} when nothing would change.
func turning(id: String, i: int, value: float) -> RefCounted:
	var row := Groups.find(rows(),id)
	if row.is_empty() or i >= row.get("knobs",[]).size(): return null
	var knob: Dictionary = row.knobs[i]
	value = clampf(value,knob.least,knob.most)
	var parts := Transaction.remembering(smith.wb,"%s: %s" % [row.title,knob.label],rows().duplicate(true))
	Groups.find(parts.pieces.after,id).knobs[i].value = value
	if knob.part == "gear":
		if not _device(knob,row): return null
		parts.gear = {"before":smith.wb.applied.equipment.duplicate(true),"after":smith.wb.applied.equipment.duplicate(true)}
		for kind: String in knob.ids: Gear.write(parts.gear.after,kind,knob.field,value)
		parts.fence = smith.placement.fence()
		parts.check = smith.placement.fence
		return parts
	if knob.part == "crew":
		_cast = {"cast":{},"anew":[]}
		for key: String in smith.placement.Crew.CAST: _cast.cast[key] = smith.wb.applied[key].duplicate(true) if smith.wb.applied[key] is Array else smith.wb.applied[key]
		for actor: Dictionary in _cast.cast.actors: if "crew:%d" % int(actor.id) in knob.ids: Assembly.set_row(actor,knob,value)
		parts.fence = smith.placement.fence()
		parts.check = smith.placement.fence
		return parts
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


var _cast := {}                     # the machines as the last setting asked for them

func turn(id: String, i: int, value: float) -> bool:
	var stop: String = smith.placement.obstacle()
	if not stop.is_empty(): return smith.say(stop,true)
	_cast = {}
	var parts := turning(id,i,value)
	if parts == null: return false
	smith._waiting = {"what":"names","said":"%s. Ctrl+Z puts it back." % parts.label}
	smith._serial += 1
	if smith.placement.crew().commit(parts,PackedInt32Array(),PackedInt32Array(),parts.label,_cast,smith._serial) if not _cast.is_empty() else smith.wb.paint_editor.commit_assembly(parts,PackedInt32Array(),PackedInt32Array(),parts.label,smith._serial): return true
	smith._waiting = {}
	return smith.say(str(smith.wb.paint_editor._message),true)
