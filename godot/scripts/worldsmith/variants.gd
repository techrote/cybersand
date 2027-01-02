extends RefCounted

## Two versions of the same start, kept beside the map while it is being worked on. Each can be
## tried in the ordinary disposable Test Play; what came of it is written beside the version.
## Taking a version over takes what its author drew. Nothing a test did is ever part of that.
const Assembly = preload("res://scripts/worldsmith/assembly.gd")
const Planes = preload("res://scripts/worldsmith/authored_planes.gd")
const Transaction = preload("res://scripts/worldsmith/transaction.gd")
const Structures = preload("res://scripts/workbench_structures_document.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Document = preload("res://scripts/depth/workbench_layer_document.gd")
const Witness = preload("res://scripts/worldsmith/witness.gd")
const Groups = preload("res://scripts/worldsmith/groups.gd")
const OWNERS := ["play","background","scripted","effects","lights","structures","crew","gear"]

var smith: Control
var slots := {"A":{},"B":{}}
var wanted := {}                 # owners to take over
var _ui := {}
var plan := Witness.fresh()       # what a measured try does by itself, and looks at
var drawing := ""                 # "open" or "watch" while an area for it is being drawn
var over := ""                    # the version whose changes are shown over the map
var _over_key := 0
var _over_pic: ImageTexture
var _queue: Array = []
var _trying := ""
var _tried := ""                # the document the version being tried belongs to
var _ran := {}                  # the plan it was sent with
var _serial := -1
var _shown: Window


func _init(owner: Control) -> void:
	smith = owner
	for id: String in OWNERS: wanted[id] = true


func build(box: VBoxContainer) -> void:
	for slot: String in slots:
		smith.studio._title(box,"Version "+slot)
		_ui[slot+"text"] = smith._text(box,5)
		var line: HBoxContainer = smith._row(box)
		smith._button(line,"Keep",pin.bind(slot),"Keep the start as it is drawn now")
		_ui[slot+"try"] = smith._button(line,"Try",attempt.bind(slot),"Play this version in a disposable copy. What is drawn stands until something beside it goes, so cut or blast something there, then come back. Your map stays as it is.")
		_ui[slot+"measure"] = smith._button(line,"By plan",measure.bind([slot]),"Play it, do what is listed below, watch, and come back by itself")
		_ui[slot+"take"] = smith._button(line,"Take",adopt.bind(slot),"Make the ticked parts of this version the map's. One step in Undo.")
	smith.studio._title(box,"What a measured try does")
	_ui.plan = VBoxContainer.new()
	box.add_child(_ui.plan)
	var acts: HBoxContainer = smith._row(box)
	_ui.cut = smith._choice(acts,["Cut…"],func(i: int) -> void:
		if i < 1: return
		add_act({"kind":"cut","id":_ui.cut.get_item_metadata(i)}),"It is cut a moment after play begins, the same in each version")
	_ui.work = smith._choice(acts,["Work…"],func(i: int) -> void:
		if i < 1: return
		add_act(_ui.work.get_item_metadata(i).duplicate(true)),"Open or shut a valve, work the drain or the spout, or let go of a whole piece")
	_ui.open = smith._button(acts,"Open…",func() -> void: _draw_next("open"),"Drag over something to cut open, such as a plug",true)
	_ui.watch = smith._button(acts,"Watch…",func() -> void: _draw_next("watch"),"Drag over a place to count liquid and solid in",true)
	acts = smith._row(box)
	smith._value(acts).text = "For steps"
	_ui.after = SpinBox.new()
	_ui.after.min_value = 60
	_ui.after.max_value = 3600
	_ui.after.step = 30
	_ui.after.value = plan.after
	_ui.after.custom_minimum_size.x = 84
	_ui.after.value_changed.connect(func(v: float) -> void: plan.after = int(v))
	acts.add_child(_ui.after)
	_ui.kept = MenuButton.new()
	_ui.kept.text = "Plans ▾"
	_ui.kept.flat = false
	_ui.kept.focus_mode = Control.FOCUS_NONE
	_ui.kept.tooltip_text = "Keep this plan by name, or take one up again"
	acts.add_child(_ui.kept)
	_ui.kept.about_to_popup.connect(func() -> void:
		var menu: PopupMenu = _ui.kept.get_popup()
		menu.clear()
		menu.add_item("Keep this plan…")
		menu.add_item("Start afresh")
		for name_: String in smith.library.experiments(): menu.add_item(name_))
	_ui.kept.get_popup().index_pressed.connect(func(i: int) -> void:
		if i == 0: smith._name_dialog("",keep_experiment)
		elif i == 1:
			plan = Witness.fresh()
			sync()
		else: use_experiment(_ui.kept.get_popup().get_item_text(i)))
	_ui.both = smith._button(acts,"Both",measure.bind(["A","B"]),"One after the other, under the same plan")
	smith.studio._title(box,"Differences")
	_ui.chart = preload("res://scripts/worldsmith/try_chart.gd").new()
	_ui.chart.variants = self
	box.add_child(_ui.chart)
	var show_: HBoxContainer = smith._row(box)
	smith._value(show_).text = "Changed, on the map"
	for slot: String in ["A","B"]: _ui["over"+slot] = smith._button(show_,slot,func() -> void:
		over = "" if over == slot else slot
		sync(),"Where it was open and is solid or wet now, and where it was solid or wet and is open, when the try ended",true)
	_ui.parts = VBoxContainer.new()
	box.add_child(_ui.parts)
	_ui.seen = smith._text(box,4)
	smith._button(box,"Side by side…",show_both,"Both versions of the part that differs")


## The authored start, detached. Baselines are never edited in place, so that one is shared.
func snapshot() -> Dictionary:
	var wb: Control = smith.wb
	return {"origin":wb.document_id,"setup":wb.authored_start().duplicate(true),"generated":wb._generated_active.duplicate(true),"baseline":wb._material_baseline.duplicate(false),
		"document":wb.strata.layer_owner.document() if is_instance_valid(wb.strata) and wb.strata.has_document() else {},"map":str(wb._name.text),"seen":{},"time":Time.get_time_string_from_system().left(5)}


## Kept from the map that is open now. Size and name say nothing about that.
func ours(slot: String) -> bool: return not slots[slot].is_empty() and slots[slot].get("origin","") == smith.wb.document_id and not smith.wb.document_id.is_empty()


func _foreign(slot: String) -> String:
	return "" if slots[slot].is_empty() or ours(slot) else "Version %s was kept from “%s” before another map was opened. It cannot stand for this one. Keep a new version to compare." % [slot,slots[slot].map]


func pin(slot: String) -> void:
	var stop: String = smith.wb._save_block_reason()
	if not stop.is_empty(): smith.say(stop,true); return
	# A first version of this map starts a comparison of its own.
	for other: String in slots: if not ours(other): slots[other] = {}
	slots[slot] = snapshot()
	sync()
	smith.say("Version %s kept. Change the map and keep the other one." % slot)


static func plane(record: Dictionary, id: String) -> Image:
	var extent := Setup.extent_of(record.setup)
	if id != "play": return Planes.compose(extent,PackedByteArray(),Document.plane(record.document,id).get("rectangles",[]))
	var base := PackedByteArray()
	if not record.baseline.is_empty(): base = record.baseline.cells
	elif not record.generated.is_empty():
		base.resize(extent.x*extent.y*3)
		for i: int in record.generated.cells.size(): base[i*3] = record.generated.cells[i]
	return Planes.compose(extent,base,record.setup.edits)


## Cells that differ, as the edit that would turn `a` into `b`.
static func cells(a: Image, b: Image) -> Dictionary:
	var from := a.get_data()
	var to := b.get_data()
	var out := {"cells":PackedInt32Array(),"expected":PackedInt32Array(),"area":Rect2i()}
	if from == to: return out
	var width := a.get_width()
	var low := Vector2i(1 << 20,1 << 20)
	var high := Vector2i(-1,-1)
	for y: int in a.get_height():
		var at := y*width*3
		if from.slice(at,at+width*3) == to.slice(at,at+width*3): continue
		for x: int in width:
			var i := at+x*3
			if from[i] == to[i] and from[i+1] == to[i+1] and from[i+2] == to[i+2]: continue
			out.cells.append_array([x,y,to[i] | to[i+1] << 8 | to[i+2] << 16])
			out.expected.append(from[i] | from[i+1] << 8 | from[i+2] << 16)
			low = low.min(Vector2i(x,y))
			high = high.max(Vector2i(x,y))
	out.area = Rect2i(low,high-low+Vector2i.ONE)
	return out


static func _gear(record: Dictionary) -> Dictionary: return record.setup.get("equipment",{})
static func _lamps(record: Dictionary) -> Array: return record.document.get("presentation",{}).get("lights",[])
static func _ties(record: Dictionary) -> Dictionary: return record.setup.get("structures",Structures.fresh())


static func _rows(a: Array, b: Array, name: Callable) -> String:
	var more := b.filter(func(row: Variant) -> bool: return row not in a).map(name)
	var less := a.filter(func(row: Variant) -> bool: return row not in b).map(name)
	var both := more.filter(func(n: String) -> bool: return n in less)
	var told := PackedStringArray()
	for part: Array in [["+",more.filter(func(n: String) -> bool: return n not in both)],["−",less.filter(func(n: String) -> bool: return n not in both)],["changed",both]]:
		if not part[1].is_empty(): told.append("%s %s%s" % [part[0],", ".join(part[1].slice(0,3)),"…" if part[1].size() > 3 else ""])
	return " · ".join(told)


## owner -> a line in words, for what differs.
static func differences(a: Dictionary, b: Dictionary) -> Dictionary:
	if a.get("origin","") != b.get("origin",""): return {"error":"These are versions of different maps."}
	if Setup.extent_of(a.setup) != Setup.extent_of(b.setup): return {"error":"These are different maps."}
	var out := {"area":Rect2i()}
	for id: String in ["play"]+(Assembly.REAR if not a.document.is_empty() and not b.document.is_empty() else []):
		var change := cells(plane(a,id),plane(b,id))
		if change.expected.is_empty(): continue
		out[id] = "%d cells" % change.expected.size()
		out.area = change.area if not out.area.has_area() else out.area.merge(change.area)
	var lamps := _rows(_lamps(a),_lamps(b),func(l: Dictionary) -> String: return l.name)
	if not lamps.is_empty(): out.lights = lamps
	var told := PackedStringArray()
	for table: Array in [["joins","ties"],["foreground","hung"],["regions","zones"],["materials","rules"]]:
		var line := _rows(_ties(a)[table[0]],_ties(b)[table[0]],func(r: Dictionary) -> String: return str(r.get("name",str(r.get("id",r.get("material",""))).get_slice("~",0))))
		if not line.is_empty(): told.append(table[1]+" "+line)
	for front: Dictionary in _ties(a).foreground+_ties(b).foreground:
		var box := Structures.rect(front)
		if (front in _ties(a).foreground) != (front in _ties(b).foreground): out.area = box if not out.area.has_area() else out.area.merge(box)
	if not told.is_empty(): out.structures = "; ".join(told)
	var crew := _rows(a.setup.get("actors",[]),b.setup.get("actors",[]),func(r: Dictionary) -> String: return "%s #%d" % [Assembly.Crew.title_of(r.model),int(r.id)])
	if not crew.is_empty(): out["crew"] = crew
	var circuits := [_gear(a),_gear(b)]
	if circuits[0] != circuits[1]:
		var line := _rows(Assembly.Gear.rows(circuits[0]),Assembly.Gear.rows(circuits[1]),func(r: Dictionary) -> String: return Assembly.Gear.TITLES[r.kind]+(" %d" % (r.index+1) if r.kind == "valve" else ""))
		out["gear"] = line if not line.is_empty() else "set otherwise"
	return out


func _line(slot: String) -> String:
	var record: Dictionary = slots[slot]
	if record.is_empty(): return "Nothing kept yet."
	if not ours(slot): return "From “%s”, which is no longer open. Keep a new one to compare this map." % record.map
	return "%s · %s\n%s" % [record.map,record.time,told(record)]


static func told(record: Dictionary) -> String:
	var seen: Dictionary = record.get("seen",{})
	if seen.is_empty(): return "Not tried yet."
	if not seen.get("ok",false): return "The last try gave no result."
	if seen.has("told"): return receipt(record)
	var ran := "%d steps" % int(seen.tick)
	if not seen.breaks: return ran+", nothing could break."
	return "%s · %d of %d ties hold · %d of %d hang · %d loose" % [ran,int(seen.held),int(seen.ties),int(seen.hanging),int(seen.hung),int(seen.loose)]


## What to call each tie and hung piece. Its own name if no other has it, then the piece it is in,
## then where it stands. Only for reading: two are the same one when their ids are.
static func called(records: Array) -> Dictionary:
	var rows := {}
	for record: Dictionary in records:
		for table: String in ["foreground","joins"]:
			for row: Dictionary in _ties(record).get(table,[]):
				if rows.has(row.id): continue
				var at := Structures.rect(row).get_center() if table == "foreground" else Structures.point(row.b)
				var whose := Groups.of(record.setup).filter(func(p: Dictionary) -> bool: return p.parent.is_empty() and row.id in (p.hung if table == "foreground" else p.ties))
				rows[row.id] = [str(row.get("name",str(row.id).get_slice("~",0))),str(whose[0].title) if not whose.is_empty() else "","at %d, %d" % [at.x,at.y]]
	for record: Dictionary in records: for row: Dictionary in Groups.of(record.setup): if not rows.has(row.id): rows[row.id] = [str(row.title),"","at %d, %d" % [row.area[0],row.area[1]]]
	for record: Dictionary in records:
		for actor: Dictionary in record.setup.get("actors",[]): rows["crew:%d" % int(actor.id)] = ["%s #%d" % [Assembly.Crew.title_of(actor.model),int(actor.id)],"",""]
	var out := {}
	for depth: int in 3:
		var count := {}
		for id: String in rows: if not out.has(id):
			var name_ := _called(rows[id],depth)
			count[name_] = int(count.get(name_,0))+1
		for id: String in rows: if not out.has(id) and (depth == 2 or count[_called(rows[id],depth)] == 1): out[id] = _called(rows[id],depth)
	return out


static func _called(row: Array, depth: int) -> String:
	return row[0]+(" in "+row[1] if depth > 0 and not row[1].is_empty() else "")+(" "+row[2] if depth > 1 else "")


static func _asked(act: Dictionary, names: Dictionary) -> String:
	match act.kind:
		"valve": return ("open " if act.open else "shut ")+(str(names.get(act.id,"a valve")) if act.has("id") else "the valve at %d, %d" % [act.box[0],act.box[1]])
		"drain": return "open the drain" if act.open else "shut the drain"
		"nozzle": return "start the spout" if act.open else "stop the spout"
		"piece": return "let go of "+str(names.get(act.id,"a piece"))
	return "cut "+str(names.get(act.id,str(act.id).get_slice("~",0))) if act.kind == "cut" else "open %d × %d at %d, %d" % [act.box[2],act.box[3],act.box[0],act.box[1]]


const BECAME := {"refused":"the World would not do it","missing":"there is no such thing here","gone":"it had let go by itself","waiting":"its turn never came"}

## What the World did, in the order it was first seen. Nothing here is worked out from the drawing.
static func receipt(record: Dictionary) -> String:
	var seen: Dictionary = record.seen
	var told_: Dictionary = seen.told
	var names := called([record])
	var out := PackedStringArray()
	var places: Array = seen.plan.watch.map(func(w: Dictionary) -> String: return w.label)
	for event: Array in told_.events:
		var which: String = _asked(seen.plan.acts[int(event[2])],names) if event[1] == "asked" else places[int(event[2])] if event[1] in ["wet","dry","broke","clear","blocked"] else str(names.get(event[2],event[2]))
		out.append("%d  %s" % [event[0],{"asked":"asked to %s","tie":"%s let go","fell":"%s came down","rest":"%s lies still","wet":"liquid reached %s","dry":"%s ran dry","broke":"%s broke up","clear":"%s is clear","blocked":"something came into %s"}[event[1]] % which])
	if int(told_.lost) > 0: out.append("%d more that the list has no room for." % told_.lost)
	for i: int in told_.watch.size():
		var row: Dictionary = told_.watch[i]
		if int(row.water[0]) >= 0: out.append("%s: %d cells of water → %d, counted by the World" % [places[i],row.water[0],row.water[1]])
		out.append("%s: liquid %d → %d, solid %d → %d of %d looked at" % [places[i],row.wet[0],row.wet[1],row.solid[0],row.solid[1],row.of])
	if int(told_.flow.drained) > 0: out.append("The drain took %d cells of water." % told_.flow.drained)
	if int(told_.flow.fed) > 0: out.append("The spout fed %d cells of water." % told_.flow.fed)
	if int(told_.flow.trimmed) > 0: out.append("Shutting valves removed %d cells of water that had nowhere to go." % told_.flow.trimmed)
	for body: Dictionary in told_.bodies:
		if not body.fell: continue
		out.append("%s: %s" % [names.get(body.id,body.id),"can no longer be followed" if not body.seen else "%d down%s%s" % [body.down,", %d across" % body.across if absi(int(body.across)) > 1 else "","" if body.still else ", still moving"]])
	for i: int in told_.acts.size():
		var act: Dictionary = told_.acts[i]
		if act.what == "partly": out.append("In part: %s, %d cells were left standing." % [_asked(seen.plan.acts[i],names),act.left])
		elif act.what != "done": out.append("Not done: %s, %s." % [_asked(seen.plan.acts[i],names),BECAME[act.what]])
	if out.is_empty(): out.append("Nothing let go and nothing fell.")
	if not told_.ended: out.append("It was stopped at step %d of %d." % [told_.turns,seen.plan.after])
	return "\n".join(out)


## What came out otherwise in one version than in the other. It says they are alike only when both
## ran the same plan to its end, did the same things, and every single thing looked at is there
## in both. Anything short of that is said, and never taken for likeness.
static func contrast(a: Dictionary, b: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var gaps := PackedStringArray()
	var both := {"A":a,"B":b}
	for slot: String in both: if both[slot].get("seen",{}).is_empty(): return out
	for slot: String in both:
		if not both[slot].seen.get("ok",false): return PackedStringArray(["Not compared: version %s gave no result." % slot])
		if not both[slot].seen.has("told"): return PackedStringArray(["Not compared: version %s was played by hand. Press Both to try the two by one plan." % slot])
	if a.seen.told.plan != b.seen.told.plan: return PackedStringArray(["Not compared: A and B were tried by different plans. Press Both to try the two by one plan."])
	var names := called([a,b])
	var plan_: Dictionary = a.seen.plan
	var near := false
	for slot: String in both:
		var mine: Dictionary = both[slot].seen
		if not mine.told.ended: gaps.append("%s was stopped at step %d of %d." % [slot,mine.told.turns,plan_.after])
		if int(mine.told.lost) > 0: gaps.append("More happened in %s than its list holds." % slot)
		if mine.told.bodies.size() < int(mine.told.hung): gaps.append("Only %d of %d hung pieces in %s were looked at." % [mine.told.bodies.size(),mine.told.hung,slot])
		if int(mine.ties)-int(mine.held) > mine.cut.size(): gaps.append("Only %d of %d ties that let go in %s are named." % [mine.cut.size(),int(mine.ties)-int(mine.held),slot])
	for i: int in plan_.acts.size():
		var x: Dictionary = a.seen.told.acts[i]
		var y: Dictionary = b.seen.told.acts[i]
		var what := _asked(plan_.acts[i],names)
		if x.what != y.what: gaps.append("To %s: %s in A, %s in B." % [what,"done" if x.what == "done" else "done in part" if x.what == "partly" else BECAME[x.what],"done" if y.what == "done" else "done in part" if y.what == "partly" else BECAME[y.what]])
		elif x.what not in ["done","partly"]: gaps.append("To %s was done in neither: %s." % [what,BECAME[x.what]])
		elif x.left != y.left: gaps.append("To %s left %d cells in A, %d in B." % [what,x.left,y.left])
	var by_id := func(rows: Array) -> Dictionary:
		var got := {}
		for row: Dictionary in rows: got[row.id] = row
		return got
	var when := func(told_: Dictionary, what: String, id: String) -> int:
		for event: Array in told_.events: if event[1] == what and event[2] == id: return int(event[0])
		return -1
	var left: Dictionary = by_id.call(a.seen.told.bodies)
	var right: Dictionary = by_id.call(b.seen.told.bodies)
	for id: String in left.merged(right):
		var name_: String = names.get(id,id)
		if not left.has(id) or not right.has(id):
			var there := "A" if left.has(id) else "B"
			var other := "B" if left.has(id) else "A"
			var drawn_: bool = _ties(both[other]).foreground.any(func(f: Dictionary) -> bool: return f.id == id) or both[other].setup.get("actors",[]).any(func(a: Dictionary) -> bool: return "crew:%d" % int(a.id) == id)
			gaps.append("%s was looked at only in %s." % [name_,there] if drawn_ else "%s is only in %s%s." % [name_,there,", and came down" if left.merged(right)[id].fell else ""])
			continue
		var x: Dictionary = left[id]
		var y: Dictionary = right[id]
		if x.fell != y.fell:
			var fell: Dictionary = x if x.fell else y
			out.append(("%s came down%s in %s and stayed up in %s" if id.begins_with("crew:") else "%s came down%s in %s and hung in %s") % [name_," %d" % fell.down if fell.seen else "","A" if x.fell else "B","B" if x.fell else "A"])
			continue
		if not x.fell: continue
		if not x.seen or not y.seen:
			gaps.append("%s came down in both and can no longer be followed in %s." % [name_,"either" if not x.seen and not y.seen else "A" if not x.seen else "B"])
			continue
		if absi(int(x.down)-int(y.down)) > 2: out.append("%s: %d down in A, %d in B" % [name_,x.down,y.down])
		if absi(int(x.across)-int(y.across)) > 2: out.append("%s: %d across in A, %d in B" % [name_,x.across,y.across])
		if x.still != y.still: out.append("%s lies still in %s and is still moving in %s" % [name_,"A" if x.still else "B","B" if x.still else "A"])
		var t: int = when.call(a.seen.told,"fell",id)
		var u: int = when.call(b.seen.told,"fell",id)
		if t >= 0 and u >= 0 and absi(t-u) > 10: out.append("%s came down at step %d in A, %d in B" % [name_,t,u])
		near = near or x.down != y.down or x.across != y.across or t != u
	var have := func(record: Dictionary) -> Array: return _ties(record).joins.map(func(j: Dictionary) -> String: return j.id)
	for id: String in have.call(a):
		if id not in have.call(b) or (id in a.seen.cut) == (id in b.seen.cut): continue
		out.append("%s let go in %s and held in %s" % [names.get(id,id),"A" if id in a.seen.cut else "B","B" if id in a.seen.cut else "A"])
	if int(a.seen.ties) != int(b.seen.ties): gaps.append("%d ties in A, %d in B." % [a.seen.ties,b.seen.ties])
	for i: int in plan_.watch.size():
		var x: Dictionary = a.seen.told.watch[i] if i < a.seen.told.watch.size() else {}
		var y: Dictionary = b.seen.told.watch[i] if i < b.seen.told.watch.size() else {}
		if x.is_empty() or y.is_empty():
			gaps.append("%s was not counted in both." % plan_.watch[i].label)
			continue
		if int(x.water[1]) >= 0 and int(y.water[1]) >= 0:
			if absi(int(x.water[1])-int(y.water[1])) > maxi(6,maxi(int(x.water[1]),int(y.water[1]))/50): out.append("%s: %d cells of water in A, %d in B" % [plan_.watch[i].label,x.water[1],y.water[1]])
			near = near or x.water[1] != y.water[1]
		for reached: Array in [["wet","Liquid reached %s"],["dry","%s ran dry"]]:
			var t: int = when.call(a.seen.told,reached[0],str(i))
			var u: int = when.call(b.seen.told,reached[0],str(i))
			if (t >= 0) != (u >= 0): out.append((reached[1] % plan_.watch[i].label)+" in %s at step %d, and not in %s" % ["A" if t >= 0 else "B",maxi(t,u),"B" if t >= 0 else "A"])
			elif t >= 0 and absi(t-u) > 20: out.append((reached[1] % plan_.watch[i].label)+" at step %d in A, %d in B" % [t,u])
		for kind: Array in [["wet","liquid"],["solid","solid"]]:
			var m: int = x[kind[0]][1]
			var n: int = y[kind[0]][1]
			if absi(m-n) > maxi(3,int(x.of)/20): out.append("%s: %s %d left in A, %d in B" % [plan_.watch[i].label,kind[1],m,n])
			near = near or m != n
	for kind: Array in [["drained","The drain took"],["fed","The spout fed"]]:
		var m: int = a.seen.told.flow[kind[0]]
		var n: int = b.seen.told.flow[kind[0]]
		if absi(m-n) > maxi(6,maxi(m,n)/50): out.append("%s %d cells in A, %d in B" % [kind[1],m,n])
		near = near or m != n
	if left.is_empty() and right.is_empty() and plan_.watch.is_empty() and int(a.seen.ties)+int(b.seen.ties) == 0: gaps.append("There was nothing to look at. Watch a place, and try again.")
	if out.is_empty():
		if gaps.is_empty(): return PackedStringArray(["Both came out alike%s, under the same plan." % (" within a few cells" if near else "")])
		out.append("Nothing looked at in both came out otherwise. That does not make them alike:")
	elif not gaps.is_empty(): out.append("And not all of it can be compared:")
	out.append_array(gaps)
	return out


# ---- named experiments -----------------------------------------------------------------------

func keep_experiment(name_: String) -> void:
	if name_.is_empty(): return
	smith.library.keep_experiment(name_,{"map":str(smith.wb._name.text),"plan":plan.duplicate(true)})
	smith.say("Kept as “%s”." % name_)


## A kept plan on this map. Ties it names that are not here are left out, and said.
func use_experiment(name_: String) -> bool:
	var row: Dictionary = smith.library.experiments().get(name_,{})
	if row.is_empty() or not Witness.plan_ok(row.plan,Setup.extent_of(smith.wb.applied)): return smith.say("“%s” was made for a map of another size." % name_,true)
	plan = row.plan.duplicate(true)
	for key: String in ["after"]: plan[key] = int(plan[key])
	var here := {}
	for join: Dictionary in smith.wb.applied.get("structures",Structures.fresh()).joins: here[join.id] = true
	for row_: Dictionary in Groups.of(smith.wb.applied): here[row_.id] = true
	for d: Dictionary in Assembly.Gear.rows(smith.wb.applied.get("equipment",{})): here[Assembly.Gear.key_of(d)] = true
	var is_here := func(a: Dictionary) -> bool:
		if a.has("id"): return here.has(a.id)
		if a.kind == "valve": return here.has(Assembly.Gear.key_of({"kind":"valve","box":a.box.map(func(n: Variant) -> int: return int(n))}))
		return a.kind == "open" or not smith.wb.applied.get("equipment",{}).get(a.kind,[]).is_empty()
	var gone: int = plan.acts.filter(func(a: Dictionary) -> bool: return not is_here.call(a)).size()
	plan.acts = plan.acts.filter(is_here)
	_ui.after.set_value_no_signal(plan.after)
	sync()
	return smith.say("“%s”.%s" % [name_," %d of its steps name something that is not on this map, and were left out." % gone if gone > 0 else " Press Both, or By plan for one."],gone > 0)


func _draw_next(what: String) -> void:
	drawing = "" if drawing == what else what
	sync()
	if not drawing.is_empty(): smith.say("Drag over what it should cut open." if drawing == "open" else "Drag over the place to watch.")


func drawn(box: Rect2i) -> void:
	var what := drawing
	drawing = ""
	box = box.intersection(Rect2i(Vector2i.ZERO,Setup.extent_of(smith.wb.applied)))
	if box.has_area():
		var row := [box.position.x,box.position.y,box.size.x,box.size.y]
		if what == "open": add_act({"kind":"open","box":row})
		elif plan.watch.size() < Witness.MOST_WATCH:
			var here := Groups.at(Groups.of(smith.wb.applied),box.get_center())
			var label: String = str(Groups.top(Groups.of(smith.wb.applied),here).title) if not here.is_empty() else "area"
			plan.watch.append({"label":("%d %s" % [plan.watch.size()+1,label]).left(32),"box":row})
	sync()


## Where a step of the plan is on this map. A valve that is named by its piece is where that is now.
func box_of(act: Dictionary) -> Array:
	if act.has("box"): return act.box
	for d: Dictionary in Groups.find(Groups.of(smith.wb.applied),act.get("id","")).get("gear",[]): if d.kind == "valve": return d.box
	return [0,0,0,0]


func add_act(act: Dictionary) -> bool:
	if plan.acts.size() >= Witness.MOST_ACTS: return smith.say("A try does up to %d things by itself." % Witness.MOST_ACTS,true)
	if act.kind == "open" and int(act.box[2])*int(act.box[3]) > 4096: return smith.say("Open up to 4096 cells at once.",true)
	plan.acts.append(act)
	sync()
	return true


func _tie_name(id: String) -> String:
	for row: Dictionary in Groups.of(smith.wb.applied):
		if row.parent.is_empty() and id in row.ties: return "%s · %s" % [id.get_slice("~",0),row.title]
	return id.get_slice("~",0)


func _sync_plan() -> void:
	for child: Node in _ui.plan.get_children():
		_ui.plan.remove_child(child)
		child.queue_free()
	for list: Array in [plan.acts,plan.watch]:
		for i: int in list.size():
			var row: Dictionary = list[i]
			var line: HBoxContainer = smith._row(_ui.plan)
			var label: Label = smith.studio._label(line)
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			label.clip_text = true
			label.size_flags_stretch_ratio = 6.0
			label.text = "Watch "+row.label if row.has("label") else "Cut "+_tie_name(row.id) if row.kind == "cut" else _asked(row,{row.get("id",""):Groups.find(Groups.of(smith.wb.applied),row.get("id","")).get("title","a piece")}).capitalize()
			label.tooltip_text = label.text
			if not row.has("label"):
				# Each stage begins so many steps after the one before it was done.
				var wait := SpinBox.new()
				wait.min_value = 0
				wait.max_value = Witness.MOST_WAIT
				wait.step = 10
				wait.value = int(row.get("wait",0))
				wait.custom_minimum_size.x = 70
				wait.tooltip_text = "Steps to wait before this, once the one above is done"
				wait.value_changed.connect(func(v: float) -> void:
					if v > 0: row["wait"] = int(v)
					else: row.erase("wait"))
				line.add_child(wait)
			smith._button(line,"✕",func() -> void:
				list.remove_at(i)
				sync(),"Leave it out")
	_ui.cut.clear()
	_ui.cut.add_item("Cut…")
	for join: Dictionary in smith.wb.applied.get("structures",Structures.fresh()).joins:
		_ui.cut.add_item(_tie_name(join.id))
		_ui.cut.set_item_metadata(_ui.cut.item_count-1,join.id)
	_ui.cut.select(0)
	_ui.work.clear()
	_ui.work.add_item("Work…")
	var offer := func(text: String, act: Dictionary) -> void:
		_ui.work.add_item(text)
		_ui.work.set_item_metadata(_ui.work.item_count-1,act)
	for d: Dictionary in Assembly.Gear.rows(smith.wb.applied.get("equipment",{})):
		if d.kind == "valve":
			var whose := ""
			var act := {"kind":"valve","box":d.box.duplicate()}
			var least := 1 << 40
			for g: Dictionary in Groups.of(smith.wb.applied):
				if g.get("gear",[]).filter(func(own: Dictionary) -> bool: return own.kind == "valve").size() != 1 or Groups.rect(g).get_area() >= least: continue
				for own: Dictionary in g.gear:
					if own.box != d.box: continue
					least = Groups.rect(g).get_area()
					whose = own.name
					act = {"kind":"valve","id":g.id}
			for on: bool in [true,false]: offer.call("%s valve %d%s" % ["Open" if on else "Shut",d.index+1," · "+whose if not whose.is_empty() else ""],act.merged({"open":on}))
		else: for on: bool in [true,false]: offer.call(_asked({"kind":d.kind,"open":on},{}).capitalize(),{"kind":d.kind,"open":on})
	for g: Dictionary in Groups.of(smith.wb.applied): if g.parent.is_empty() and not g.ties.is_empty(): offer.call("Let go of "+g.title,{"kind":"piece","id":g.id})
	_ui.work.select(0)
	_ui.open.set_pressed_no_signal(drawing == "open")
	_ui.watch.set_pressed_no_signal(drawing == "watch")


## Each version under the same plan, one after the other.
func measure(which: Array) -> bool:
	for slot: String in which: if not ours(slot): return smith.say(_foreign(slot) if not slots[slot].is_empty() else "Keep version %s first." % slot,true)
	if plan.acts.is_empty() and plan.watch.is_empty(): return smith.say("Say what to cut or watch first.",true)
	# A tie only one version has is still asked for in the other, and is then reported as not done.
	_queue = which.duplicate()
	return _next()


func _next() -> bool:
	if _queue.is_empty(): return true
	var slot: String = _queue.pop_front()
	var wanted_ := plan.duplicate(true)
	wanted_.back = true
	var view := Rect2i(Vector2i(smith.wb.host.presentation_camera_origin().floor()),smith.wb.host.current_view_size).intersection(Rect2i(Vector2i.ZERO,Setup.extent_of(smith.wb.applied)))
	if view.has_area(): wanted_.view = [view.position.x,view.position.y,view.size.x,view.size.y]
	return attempt(slot,wanted_)


## Where a try left the map otherwise than it began, as a picture over it. {} for none.
func changed() -> Dictionary:
	if over.is_empty() or not ours(over): return {}
	var m: Dictionary = slots[over].get("seen",{}).get("told",{}).get("map",{})
	if m.is_empty(): return {}
	var key := hash([over,m.was,m.now])
	if key != _over_key:
		_over_key = key
		var was := Witness.sheet(m,"was")
		var now := Witness.sheet(m,"now")
		var pic := Image.create_empty(int(m.w),int(m.h),false,Image.FORMAT_RGBA8)
		for i: int in was.size():
			if was[i] == now[i]: continue
			pic.set_pixel(i%int(m.w),i/int(m.w),Color(0.35,0.68,1.0,0.62) if now[i] == 1 else Color(1.0,0.72,0.35,0.62) if now[i] == 2 else Color(1.0,0.42,0.32,0.55))
		_over_pic = ImageTexture.create_from_image(pic)
	return {"pic":_over_pic,"area":Rect2i(0,0,int(m.w)*int(m.pace),int(m.h)*int(m.pace))}


func sync() -> void:
	_sync_plan()
	for slot: String in ["A","B"]:
		_ui["over"+slot].set_pressed_no_signal(over == slot)
		_ui["over"+slot].disabled = not ours(slot) or slots[slot].get("seen",{}).get("told",{}).get("map",{}).is_empty()
	_ui.chart.refresh()
	_ui.both.disabled = not ours("A") or not ours("B")
	for slot: String in slots:
		_ui[slot+"text"].text = _line(slot)
		for act: String in ["try","measure","take"]:
			_ui[slot+act].disabled = not ours(slot)
	for child: Node in _ui.parts.get_children():
		_ui.parts.remove_child(child)
		child.queue_free()
	var found := {}
	if ours("A") and ours("B"): found = differences(slots.A,slots.B)
	for id: String in OWNERS:
		if not found.has(id): continue
		var line := CheckBox.new()
		line.focus_mode = Control.FOCUS_NONE
		line.clip_text = true
		line.text = "%s · %s" % [Assembly.OWNER_NAMES[id],found[id]]
		line.tooltip_text = line.text
		line.button_pressed = wanted[id]
		line.toggled.connect(func(on: bool) -> void: wanted[id] = on)
		_ui.parts.add_child(line)
	_ui.seen.text = str(found.error) if found.has("error") else "Keep two versions to see what differs." if found.is_empty() else "No drawn difference." if found.size() == 1 else "From A to B. Ticked parts are taken over."
	var apart := contrast(slots.A,slots.B) if ours("A") and ours("B") else PackedStringArray()
	if not apart.is_empty(): _ui.seen.text = "\n".join(apart)+"\n"+_ui.seen.text


func attempt(slot: String, plan_ := {}) -> bool:
	var record: Dictionary = slots[slot]
	if record.is_empty(): return false
	if not ours(slot): return smith.say(_foreign(slot),true)
	var test: Node = smith.wb.test_play
	if not test.try_version(record,smith.wb.breakable.wanted or not _ties(record).joins.is_empty() or not plan_.is_empty(),plan_):
		_queue = []
		return smith.say(str(smith.wb.message),true)
	_trying = slot
	_ran = plan_.duplicate(true)
	_tried = record.origin
	_serial = test.result_serial
	return smith.say("Trying version %s. Close the copy to come back." % slot if plan_.is_empty() else "Measuring version %s. It comes back by itself." % slot)


func refresh() -> void:
	if _trying.is_empty() or smith.wb.test_play.result_serial == _serial: return
	var result: Dictionary = smith.wb.test_play.last_result
	var seen: Dictionary = result.get("seen",{}).duplicate()
	var slot := _trying
	_trying = ""
	if not ours(slot) or slots[slot].origin != _tried: return
	seen.ok = bool(result.get("ok",false)) and not result.get("seen",{}).is_empty()
	# A receipt stands for the plan it was written under, and for no other.
	if seen.has("told"):
		seen.ok = seen.ok and not _ran.is_empty() and seen.told.plan == Witness.plan_id(_ran) and seen.told.acts.size() == _ran.acts.size()
		seen.plan = _ran
	slots[slot].seen = seen
	smith.say("Version %s: %s" % [slot,told(slots[slot]).get_slice("\n",0)])
	sync()
	if not seen.ok: _queue = []
	if not _queue.is_empty(): _next()


## The plan that makes the ticked parts of a version the map's own.
func adoption(slot: String) -> Dictionary:
	var now := snapshot()
	var record: Dictionary = slots[slot]
	if not ours(slot): return {"error":_foreign(slot)}
	if Setup.extent_of(now.setup) != Setup.extent_of(record.setup): return {"error":"That version belongs to another map."}
	var stop: String = smith.placement.obstacle()
	if not stop.is_empty(): return {"error":stop}
	var out := {"play":{"cells":PackedInt32Array(),"expected":PackedInt32Array()},"rear":{},"lights":{},"structures":{},"pieces":{}}
	for id: String in ["play"]+Assembly.REAR:
		if not wanted[id] or (id != "play" and (now.document.is_empty() or record.document.is_empty())): continue
		var change := cells(plane(now,id),plane(record,id))
		if change.expected.is_empty(): continue
		if change.expected.size() > Assembly.CELLS: return {"error":"%s differs in %d cells. Up to %d can be taken over at once." % [Assembly.OWNER_NAMES[id],change.expected.size(),Assembly.CELLS]}
		if id == "play": out.play = change
		else: out.rear[id] = change
	if wanted.lights and not now.document.is_empty() and _lamps(now) != _lamps(record): out.lights = {"before":_lamps(now),"after":_lamps(record).duplicate(true)}
	if wanted.crew and now.setup.get("actors",[]) != record.setup.get("actors",[]):
		var cast := {"actors":record.setup.actors.duplicate(true),"next_id":maxi(int(now.setup.next_id),int(record.setup.next_id)),"selected":int(record.setup.selected)}
		var gone: Array = now.setup.actors.filter(func(a: Dictionary) -> bool: return not cast.actors.any(func(b: Dictionary) -> bool: return int(b.id) == int(a.id)))
		for actor: Dictionary in gone:
			var why: String = Assembly.Crew.bound(now.setup,int(actor.id))
			if not why.is_empty(): return {"error":"%s #%d stays: %s" % [Assembly.Crew.title_of(actor.model),actor.id,why]}
		out["crew"] = {"cast":cast,"anew":cast.actors.filter(func(a: Dictionary) -> bool: return a not in now.setup.actors).map(func(a: Dictionary) -> int: return int(a.id))}
	if wanted.structures and _ties(now) != _ties(record): out.structures = {"before":_ties(now),"after":_ties(record).duplicate(true)}
	if wanted.gear and _gear(now) != _gear(record): out["gear"] = {"before":_gear(now),"after":_gear(record).duplicate(true)}
	# What the map remembers of its pieces follows the drawing they are made of.
	var held: Array = now.setup.get("assemblies",[])
	if wanted.play and held != record.setup.get("assemblies",[]): out.pieces = {"before":held,"after":record.setup.get("assemblies",[]).duplicate(true)}
	return out


func adopt(slot: String) -> void:
	if slots[slot].is_empty(): return
	var plan := adoption(slot)
	if plan.has("error"): smith.say(plan.error,true); return
	if plan.play.expected.is_empty() and plan.rear.is_empty() and plan.lights.is_empty() and plan.structures.is_empty() and plan.pieces.is_empty() and not plan.has("crew") and not plan.has("gear"): smith.say("The map already has this."); return
	var parts := Transaction.new()
	parts.wb = smith.wb
	parts.token = Crypto.new().generate_random_bytes(12).hex_encode()
	parts.label = "Version "+slot
	parts.rear = plan.rear
	parts.lights = plan.lights
	parts.structures = plan.structures
	parts.pieces = plan.pieces
	parts.gear = plan.get("gear",{}).duplicate(true)
	parts.fence = smith.placement.fence()
	parts.check = smith.placement.fence
	if smith.placement.crew().commit(parts,plan.play.cells,plan.play.expected,parts.label,plan.crew,0) if plan.has("crew") else smith.wb.paint_editor.commit_assembly(parts,plan.play.cells,plan.play.expected,parts.label): smith.say("Taking over version %s…" % slot)
	else: smith.say(str(smith.wb.paint_editor._message),true)


func show_both() -> void:
	if not ours("A") or not ours("B"): smith.say("Keep two versions of this map first.",true); return
	var found := differences(slots.A,slots.B)
	if found.has("error"): smith.say(found.error,true); return
	if not is_instance_valid(_shown):
		_shown = AcceptDialog.new()
		_shown.title = "Two versions"
		smith.add_child(_shown)
	for child: Node in _shown.get_children(): if child is HBoxContainer: child.free()
	var line := HBoxContainer.new()
	_shown.add_child(line)
	var extent := Setup.extent_of(slots.A.setup)
	var area: Rect2i = found.area.grow(24).intersection(Rect2i(Vector2i.ZERO,extent)) if found.area.has_area() else Rect2i(Vector2i.ZERO,extent)
	for slot: String in slots:
		var column := VBoxContainer.new()
		line.add_child(column)
		var view := TextureRect.new()
		view.texture = ImageTexture.create_from_image(picture(slots[slot],area))
		view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		view.custom_minimum_size = Vector2(440,300)
		column.add_child(view)
		var label := Label.new()
		label.text = "%s · %s" % [slot,told(slots[slot])]
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = 440
		column.add_child(label)
	_shown.popup_centered(Vector2i(910,390))


## The drawn colours of an area, layers behind Play and ties on top. Not the lit picture.
static func picture(record: Dictionary, area: Rect2i) -> Image:
	var out := Image.create_empty(area.size.x,area.size.y,false,Image.FORMAT_RGBA8)
	out.fill(Color("0b141c"))
	var inks := {}
	for id: String in (Assembly.REAR if not record.document.is_empty() else [])+["play"]:
		var raw := plane(record,id).get_region(area).get_data()
		var shade: float = {"background":0.62,"scripted":0.34,"effects":0.15,"play":0.0}[id]
		for i: int in area.get_area():
			var value := raw[i*3] | raw[i*3+1] << 8 | raw[i*3+2] << 16
			if value == 0: continue
			if not inks.has(value): inks[value] = Assembly.ink(value)
			out.set_pixel(i%area.size.x,i/area.size.x,inks[value].darkened(shade))
	for front: Dictionary in _ties(record).foreground: out.fill_rect(Rect2i(Structures.rect(front).position-area.position,Structures.rect(front).size),Assembly.ink(int(front.material)).lightened(0.1))
	for join: Dictionary in _ties(record).joins:
		var a := Vector2(Structures.point(join.a)-area.position)
		var b := Vector2(Structures.point(join.b)-area.position)
		for i: int in int(a.distance_to(b))+1:
			var p := Vector2i(a.move_toward(b,i).round())
			if Rect2i(Vector2i.ZERO,area.size).has_point(p): out.set_pixelv(p,Color("ffbe54"))
	return out
