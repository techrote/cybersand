extends RefCounted

## The page networks are drawn on. A leg is dragged from wherever it should start; a place is pulled
## and what hangs on it follows; a valve is clicked on to a leg. All of it is one drawing, looked at
## and read for what is open to what before it is placed, and one step in Undo when it is. A placed
## network is taken up again the same way, with what was drawn into it by hand since.
const Net = preload("res://scripts/worldsmith/net.gd")
const Flow = preload("res://scripts/worldsmith/flow.gd")
const Hands = preload("res://scripts/worldsmith/hands.gd")
const Assembly = preload("res://scripts/worldsmith/assembly.gd")
const Groups = preload("res://scripts/worldsmith/groups.gd")
const TOOLS := ["draw","tank","valve","glass","hatch","plug","flange"]
const TOOL_NAMES := ["Draw and pull","Put a tank","Put a valve","Put a sight glass","Put a hatch","Put a striped plug","Put a flange"]
const REACH := 12.0                 # cells within which a click means what is there

var smith: Control
var recipe := Net.fresh()
var made := {}
var editing := ""
var flow := {}                      # what the drawing is open to
var picked := {}                    # {"node"} | {"leg"} | {"fit"}
var tool := "draw"
var through := true                 # whether it goes through what stands in its way
var dragging := false
var _from := ""                     # the place a leg is being drawn from
var _pull := ""                     # the place in hand
var _base := {}                     # the network before this drag
var _said := ""
var _hand := {}                     # cells somebody changed since it was laid
var _steps: Array = []              # networks before each change, to step back through
var _cost := 0.0
var _ui := {}
var _filling := false


func _init(owner: Control) -> void: smith = owner


func build(box: VBoxContainer) -> void:
	_ui.tool = smith._choice(box,TOOL_NAMES,func(i: int) -> void:
		tool = TOOLS[i]
		sync(),"Draw: drag on open ground for a new leg, from a place or a leg to go on or branch, and pull a place to move it")
	_ui.look = smith._choice(box,Net.LOOKS.keys(),func(i: int) -> void: change(func(r: Dictionary) -> void: r.look = Net.LOOKS.keys()[i]),"What the whole network is made of")
	_ui.behind = smith._choice(box,["Real, on Play","Behind, rear architecture","Far behind, background"],func(i: int) -> void: change(func(r: Dictionary) -> void: r.behind = ["","scripted","background"][i]),"Only what is on Play carries water. Behind Play it is a picture, for depth.")
	_ui.numbers = VBoxContainer.new()
	box.add_child(_ui.numbers)
	for row: Array in [["bore","Bore",4,48,2],["wall","Wall",2,8,1],["hold","Strap every",0,256,8]]: _slide(_ui.numbers,row[0],row[1],row[2],row[3],row[4],func(v: float) -> void: change(func(r: Dictionary) -> void: r[row[0]] = int(v)))
	_ui.through = smith._button(box,"Through walls",func() -> void:
		through = _ui.through.button_pressed
		redraw(),"It makes its own way through what stands there. Off, it is refused where something is.",true)
	_ui.picked = VBoxContainer.new()
	box.add_child(_ui.picked)
	_ui.flow = smith._text(box,7)
	var line: HBoxContainer = smith._row(box)
	_ui.go = smith._button(line,"Place",smith.place_now,"Enter")
	_ui.go.modulate = smith.Overlay.MINT
	_ui.back = smith._button(line,"Back",back,"The network before the last change, while it is still in hand")
	smith._button(line,"Drop it",clear,"Esc")
	_ui.again = smith._button(box,"Take up again",take_up,"Change the selected network where it stands. What you drew into it stays.")
	_ui.trouble = smith._text(box,3)


func _slide(box: Control, key: String, label_: String, least: float, most: float, step: float, fn: Callable) -> HSlider:
	var line: HBoxContainer = smith._row(box)
	var label: Label = smith.studio._label(line)
	label.text = label_
	label.custom_minimum_size.x = 84
	var slide := HSlider.new()
	slide.min_value = least
	slide.max_value = most
	slide.step = step
	slide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slide.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slide.focus_mode = Control.FOCUS_NONE
	line.add_child(slide)
	var exact := SpinBox.new()
	exact.custom_minimum_size.x = 70
	line.add_child(exact)
	slide.share(exact)
	slide.value_changed.connect(func(v: float) -> void: if not _filling: fn.call(v))
	_ui["s_"+key] = slide
	return slide


func sync() -> void:
	_filling = true
	_ui.tool.select(TOOLS.find(tool))
	_ui.look.select(Net.LOOKS.keys().find(recipe.look))
	_ui.behind.select(["","scripted","background"].find(recipe.behind))
	for key: String in ["bore","wall","hold"]: _ui["s_"+key].value = recipe[key]
	_ui.numbers.visible = true
	_ui.through.set_pressed_no_signal(through)
	_filling = false
	_fill_picked()
	_ui.go.text = "Place" if editing.is_empty() else "Change it"
	_ui.go.disabled = not smith.pinned or smith.found.is_empty() or not smith.found.conflicts.is_empty() or smith.wb.busy() or dragging
	_ui.back.disabled = _steps.is_empty()
	_ui.again.disabled = _row_held().is_empty() or not editing.is_empty()
	_ui.flow.text = "\n".join(Flow.lines(_world(),flow).slice(0,8)) if not flow.is_empty() else ""
	var told := PackedStringArray()
	if not _said.is_empty(): told.append("✕ "+_said)
	if made.has("error"): told.append("✕ "+str(made.error))
	for clash: Dictionary in smith.found.get("conflicts",[]).slice(0,3): told.append("✕ "+clash.why)
	for line: String in made.get("notes",[]): told.append("! "+line)
	_ui.trouble.text = "\n".join(told)
	if recipe.legs.is_empty() and recipe.nodes.is_empty(): smith.say("Drag a leg. Start at an open pipe to go on from it." if tool == "draw" else "Click where it goes.")
	elif told.is_empty() and smith.pinned: smith.say("Pull a place, branch off a leg, or place it with Enter." if editing.is_empty() else "%s Enter changes it." % ("%d cells you changed since stay." % _hand.size() if not _hand.is_empty() else "As it stands."))


# What can be set on the place, leg or fitting last clicked.
var _shown := ""
func _fill_picked() -> void:
	var key := JSON.stringify([picked,recipe.nodes.get(picked.get("node",""),{}).get("as",""),editing])
	if key == _shown: return
	_shown = key
	for child: Node in _ui.picked.get_children():
		_ui.picked.remove_child(child)
		child.queue_free()
	var box: VBoxContainer = _ui.picked
	if picked.has("node") and recipe.nodes.has(picked.node):
		var id: String = picked.node
		var n: Dictionary = recipe.nodes[id]
		smith.studio._title(box,Net.ENDS[n.as]+" "+id.trim_prefix("n"))
		if n.as in ["cap","open","spout","sump"]:
			var kinds := ["cap","open","spout","sump"]
			var pick: OptionButton = smith._choice(box,kinds.map(func(k: String) -> String: return Net.ENDS[k]),func(i: int) -> void: change(func(r: Dictionary) -> void:
				r.nodes[id].as = kinds[i]
				r.nodes[id].erase("held")),"How this end is made. A map has one spout and one drain.")
			pick.select(kinds.find(n.as))
		var numbers := []
		match n.as:
			"tank": numbers = [["w","Width",24,512,2,n.get("w",120)],["h","Depth",16,384,2,n.get("h",80)],["fill","Filled",0,1,0.05,n.get("fill",0.8)]]
			"spout": numbers = [["rate","Cells a tick",1,8,1,n.get("rate",2)],["speed","Speed",0.5,6,0.5,n.get("speed",3.0)],["supply","Supply",0,20000,100,n.get("supply",2000)]]
			"sump": numbers = [["rate","Cells a tick",1,32,1,n.get("rate",12)]]
		for row: Array in numbers:
			_filling = true
			var slide := _slide(box,"n_"+row[0],row[1],row[2],row[3],row[4],func(v: float) -> void: change(func(r: Dictionary) -> void: r.nodes[id][row[0]] = v if row[0] in ["fill","speed"] else int(v)))
			slide.value = row[5]
			_filling = false
		if n.as == "tank": _tick(box,"Closed on top",n.lid,func(on: bool) -> void: change(func(r: Dictionary) -> void: r.nodes[id].lid = on))
		if n.as == "spout": _tick(box,"Fed by the drain as well",n.get("pump",true),func(on: bool) -> void: change(func(r: Dictionary) -> void: r.nodes[id].pump = on))
	elif picked.has("leg"):
		smith.studio._title(box,"Leg "+str(picked.leg).trim_prefix("l"))
		var leg: Dictionary = _leg(picked.leg)
		if leg.is_empty(): return
		_filling = true
		_slide(box,"leg_bore","Bore here",4,48,2,func(v: float) -> void: change(func(r: Dictionary) -> void: for l: Dictionary in r.legs: if l.id == leg.id: l["bore"] = int(v))).value = Net.bore_of(recipe,leg)
		_filling = false
		var count := [3]
		var line: HBoxContainer = smith._row(box)
		var n := SpinBox.new()
		n.min_value = 1
		n.max_value = 12
		n.value = 3
		n.value_changed.connect(func(v: float) -> void: count[0] = int(v))
		line.add_child(n)
		var level := Net.place_of(recipe,leg.a).y == Net.place_of(recipe,leg.b).y
		for side: Array in [["up","▲"],["down","▼"]] if level else [["left","◀"],["right","▶"]]:
			smith._button(line,"Branches "+side[1],func() -> void: _try(Net.manifold(recipe,leg.id,side[0],count[0],56)),"So many branches out of this leg, evenly apart")
	elif picked.has("fit"):
		for leg: Dictionary in recipe.legs: for f: Dictionary in leg.fit:
			if f.id != picked.fit: continue
			smith.studio._title(box,Net.FITS[f.as]+" "+str(f.id).trim_prefix("f"))
			_filling = true
			_slide(box,"fit_t","Along the leg",0,1,0.02,func(v: float) -> void: change(func(r: Dictionary) -> void: for l: Dictionary in r.legs: for g: Dictionary in l.fit: if g.id == f.id: g.t = v)).value = f.t
			_filling = false


func _tick(box: Control, text: String, on: bool, fn: Callable) -> void:
	var tick := CheckBox.new()
	tick.text = text
	tick.focus_mode = Control.FOCUS_NONE
	tick.button_pressed = on
	tick.toggled.connect(fn)
	box.add_child(tick)


func _leg(id: String) -> Dictionary:
	for leg: Dictionary in recipe.legs: if leg.id == id: return leg
	return {}


func clear() -> void:
	recipe = Net.fresh().merged({"look":recipe.look,"bore":recipe.bore,"wall":recipe.wall,"hold":recipe.hold,"behind":recipe.behind},true)
	made = {}
	flow = {}
	picked = {}
	editing = ""
	dragging = false
	_hand = {}
	_steps = []
	_said = ""
	_from = ""
	_pull = ""
	if smith.page == "net":
		smith._let_go()
		sync()


func process(_delta: float) -> void: pass
func policy() -> Dictionary: return {"overlap":"replace" if through or not editing.is_empty() else "refuse","rear":"replace","openings":true,"any_support":true,"surfaces":"keep"}
func marking() -> bool: return false
func hint() -> String: return "Drag a leg · pull a place · right-click takes away · Enter places · Esc" if not recipe.nodes.is_empty() else "Drag a leg"


# ---- changing --------------------------------------------------------------------------------

func _step() -> void:
	_steps.append(recipe.duplicate(true))
	if _steps.size() > 40: _steps.pop_front()


func back() -> void:
	if _steps.is_empty(): return
	recipe = _steps.pop_back()
	_said = ""
	_shown = ""
	redraw()


## One change of the recipe, that can be stepped back from.
func change(how: Callable) -> bool:
	var next := recipe.duplicate(true)
	how.call(next)
	return _try({"recipe":next})


func _try(got: Dictionary) -> bool:
	if got.has("error"):
		_said = got.error
		sync()
		return false
	var why := Net.problem(got.recipe)
	if not why.is_empty():
		_said = why
		sync()
		return false
	if got.recipe != recipe: _step()
	_said = ""
	recipe = got.recipe
	redraw()
	return true


func redraw() -> void:
	if recipe.legs.is_empty() and not recipe.nodes.values().any(func(n: Dictionary) -> bool: return n.as == "tank"):
		made = {}
		flow = {}
		smith.pinned = false
		smith.piece = {}
		smith.found = {}
		sync()
		return
	var started := Time.get_ticks_usec()
	made = Net.make(recipe)
	if made.has("asset"):
		made.asset = smith.Palettes.dressed(made.asset,recipe.get("paint",{}))
		if recipe.has("paint"): Hands.lay(made.asset)
		var notes: PackedStringArray = made.notes
		made = Hands.kept(made,_hand)
		made["notes"] = notes
	_cost = (Time.get_ticks_usec()-started)/1000.0
	if made.has("error"):
		flow = {}
		smith.pinned = false
		smith.piece = {}
		smith.found = {}
		sync()
		return
	smith.policy = policy()
	smith.hold_one(made.asset)
	smith.pin_at(made.at)
	if recipe.behind == "" and not dragging: read()
	sync()


## A network along a route that is known: from one open end to another, or between two points.
func along(route: Array, ends: Array, bore: int) -> bool:
	clear()
	var next := Net.fresh().merged({"look":recipe.look,"wall":recipe.wall,"hold":recipe.hold,"bore":bore},true)
	next.nodes["n1"] = {"at":[route[0].x,route[0].y],"as":"open"}
	if not ends[0].is_empty(): next.nodes.n1["held"] = true
	var to: Vector2i = route[-1]
	var last := ""
	if not ends[1].is_empty():
		to = Vector2i(int(ends[1].at[0]),int(ends[1].at[1]))+Assembly.step(ends[1].facing)
		last = ends[1].facing
	var got := Net.extended(next,"n1",to,"",last)
	if got.has("error"): return smith.say(got.error,true)
	if not ends[1].is_empty(): got.recipe.nodes[got.end]["held"] = true
	return _try(got)


## What is open to what, with the network in its place.
func read() -> void:
	var area := Rect2i(made.at,Assembly.size_of(made.asset))
	flow = Flow.of_piece(_world(),made.asset,made.at,smith.placement.after(made.at,smith.policy,area),smith.placement.sockets_here())


func _world() -> Dictionary: return recipe


func _row_held() -> Dictionary:
	var held: Array = smith.parts_list.held()
	if held.size() != 1: return {}
	var row: Dictionary = held[0]
	while row.get("recipe",{}).get("kind","") != "net" and not row.parent.is_empty(): row = Groups.find(smith.parts_list.rows(),row.parent)
	return row if row.get("recipe",{}).get("kind","") == "net" else {}


## The chosen network in hand again, where it stands and as it was last left.
func take_up() -> bool:
	var row := _row_held()
	if row.is_empty(): return smith.say("Select a placed network first.",true)
	var why := Net.problem(row.recipe)
	if not why.is_empty(): return smith.say(why,true)
	if row.id not in smith.parts_list.chosen: smith._hold_rows([row])
	if not smith.take_down(): return false
	var was: Dictionary = row.recipe.duplicate(true)
	var at := Vector2i(int(row.area[0]),int(row.area[1]))+Hands.off_of(was)
	_hand = Hands.since(was,at,smith.planes)
	recipe = Net.fresh()
	for key: String in recipe: if was.has(key): recipe[key] = was[key]
	if was.has("paint"): recipe["paint"] = was.paint
	for id: String in recipe.nodes: recipe.nodes[id].at = [int(was.nodes[id].at[0])+at.x,int(was.nodes[id].at[1])+at.y]
	# What was set on the devices since is how they are now.
	var gear: Dictionary = smith.wb.applied.get("equipment",{})
	for id: String in recipe.nodes:
		var n: Dictionary = recipe.nodes[id]
		if n.as == "spout" and not gear.get("nozzle",[]).is_empty() and smith.draft.get("gear",{}).get("nozzle",[]) != []: n.merge({"rate":int(gear.nozzle[4]),"speed":float(gear.nozzle[3]),"supply":int(gear.supply),"pump":bool(gear.pump)},true)
		if n.as == "sump" and not gear.get("drain",[]).is_empty() and smith.draft.get("gear",{}).get("drain",[]) != []: n["rate"] = int(gear.drain[4])
	editing = row.id
	_steps = []
	picked = {}
	_said = ""
	smith.placement.lift(smith.lifted.asset,smith.lifted.area,smith.lifted.pieces)
	redraw()
	return true


# ---- by hand ---------------------------------------------------------------------------------

func _reach() -> float: return maxf(REACH,int(recipe.bore)*0.5+3.0) if smith.wb == null else maxf(5.0,minf(REACH,14.0/maxf(0.2,(smith.overlay.to_screen(Vector2.RIGHT)-smith.overlay.to_screen(Vector2.ZERO)).x)))


## What is at a cell: {"node"}, {"fit"}, {"leg","p"}, {"wall": tank, "side", "t"} or {}.
func at_cell(cell: Vector2i) -> Dictionary:
	var near := _reach()
	var best := {}
	var least := near
	for id: String in recipe.nodes:
		if recipe.nodes[id].as == "tank": continue
		var far := Vector2(Net.place_of(recipe,id)-cell).length()
		if far < least:
			least = far
			best = {"node":id}
	if not best.is_empty(): return best
	for leg: Dictionary in recipe.legs:
		var a := Vector2(Net.place_of(recipe,leg.a))
		var b := Vector2(Net.place_of(recipe,leg.b))
		for f: Dictionary in leg.fit: if (a.lerp(b,f.t)-Vector2(cell)).length() < near+4: return {"fit":f.id,"leg":leg.id}
	for leg: Dictionary in recipe.legs:
		var a := Vector2(Net.place_of(recipe,leg.a))
		var b := Vector2(Net.place_of(recipe,leg.b))
		var on := Geometry2D.get_closest_point_to_segment(Vector2(cell),a,b)
		if on.distance_to(Vector2(cell)) <= Net.bore_of(recipe,leg)*0.5+int(recipe.wall)+2: return {"leg":leg.id,"p":Vector2i(on.round())}
	for id: String in recipe.nodes:
		if recipe.nodes[id].as != "tank": continue
		var box := Net.tank_box(recipe.nodes[id])
		var wall := int(recipe.wall)
		if not box.grow(wall+3).has_point(cell): continue
		if box.grow(-4).has_point(cell): return {"node":id}
		var side := "left" if cell.x < box.position.x+4 else "right" if cell.x >= box.end.x-4 else "up" if cell.y < box.position.y+4 else "down"
		var t := float(cell.y-box.position.y)/box.size.y if side in ["left","right"] else float(cell.x-box.position.x)/box.size.x
		return {"wall":id,"side":side,"t":clampf(t,0.0,1.0)}
	return {}


# The mouth of an open pipe of something else near a cell: [cell to end at, facing, span] or [].
func _mouth(cell: Vector2i) -> Array:
	if not smith.joining: return []
	var best := []
	var least := 16.0
	for socket: Dictionary in smith.placement.sockets_here():
		if socket.kind != "pipe" or socket.has("join"): continue
		var p := Vector2i(int(socket.at[0]),int(socket.at[1]))+Assembly.step(socket.facing)
		var far := Vector2(p-cell).length()
		if far >= least: continue
		least = far
		best = [p,socket.facing,int(socket.get("span",recipe.bore))]
	return best


func input(event: InputEventMouse, cell: Vector2i) -> bool:
	if event is InputEventMouseMotion:
		if not dragging or cell.x < 0: return true
		var got := {}
		if not _pull.is_empty(): got = Net.dragged(_base,_pull,cell+_grip)
		elif not _from.is_empty():
			var onto := ""
			var there := _place_at(cell)
			if not there.is_empty() and there != _from: onto = there
			var mouth := _mouth(cell) if onto.is_empty() else []
			got = Net.extended(_base,_from,mouth[0] if not mouth.is_empty() else cell,onto,mouth[1] if not mouth.is_empty() else "")
			if got.has("recipe") and not mouth.is_empty(): got.recipe.nodes[got.end].held = true
		if got.has("error"): _said = got.error
		elif not got.is_empty() and Net.problem(got.recipe).is_empty():
			_said = ""
			recipe = got.recipe
			if got.has("end"): picked = {"node":got.end}
			if _cost < 60.0: redraw()
		sync()
		return true
	if event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed: _away(cell)
		return true
	if event.pressed:
		if cell.x < 0: return true
		var hit := at_cell(cell)
		picked = {}
		for key: String in ["fit","node","leg"]: if hit.has(key) and picked.is_empty(): picked = {key:hit[key]}
		if tool == "tank":
			if not editing.is_empty() or not recipe.nodes.is_empty() or hit.is_empty(): _try(tank(cell))
			tool = "draw"
			sync()
			return true
		if tool != "draw":
			if hit.has("leg"): fit(hit.leg,cell,tool)
			else: smith.say("Click on a leg.",true)
			return true
		_base = recipe.duplicate(true)
		_pull = ""
		_from = ""
		if hit.has("node") and not event.shift_pressed:
			_pull = hit.node
			_grip = Net.place_of(recipe,hit.node)-cell
		elif hit.has("node"): _from = hit.node
		elif hit.has("wall"):
			_base.nodes[Net.name_for(_base,"n")] = {"at":[0,0],"as":"port","of":hit.wall,"side":hit.side,"t":hit.t}
			_from = _base.nodes.keys()[-1]
		elif hit.has("fit"): pass
		elif hit.has("leg"):
			var cut := Net.split(recipe,hit.leg,hit.p)
			if cut.has("error"): _said = cut.error
			else:
				_base = cut.recipe
				_from = cut.node
		else:
			var mouth := _mouth(cell)
			var id := Net.name_for(_base,"n")
			var p: Vector2i = mouth[0] if not mouth.is_empty() else cell
			if not mouth.is_empty() and _base.nodes.is_empty(): _base.bore = mouth[2]
			_base.nodes[id] = {"at":[p.x,p.y],"as":"open"}
			if not mouth.is_empty(): _base.nodes[id]["held"] = true
			_from = id
		_was = recipe.duplicate(true)
		dragging = not _pull.is_empty() or not _from.is_empty()
		sync()
		return true
	if not dragging: return true
	dragging = false
	if recipe != _was:
		var joined := Net.crossed(recipe) if not _from.is_empty() else {"recipe":recipe,"met":0}
		recipe = joined.recipe
		_steps.append(_was)
		redraw()
		if joined.met > 0: smith.say("It crosses %s, and opens into it there." % ("another leg" if joined.met == 1 else "%d legs" % joined.met))
	_from = ""
	_pull = ""
	sync()
	return true


var _grip := Vector2i.ZERO
var _was := {}


func _place_at(cell: Vector2i) -> String:
	for id: String in _base.nodes: if _base.nodes[id].as != "tank" and Vector2(Net.place_of(_base,id)-cell).length() < _reach(): return id
	return ""


func tank(cell: Vector2i) -> Dictionary:
	var out := recipe.duplicate(true)
	var id := Net.name_for(out,"n")
	out.nodes[id] = {"at":[cell.x,cell.y],"as":"tank","w":140,"h":72,"fill":0.8,"lid":false}
	picked = {"node":id}
	return {"recipe":out}


func fit(leg_id: String, cell: Vector2i, what: String) -> bool:
	var out := recipe.duplicate(true)
	var id := Net.name_for(out,"f")
	for leg: Dictionary in out.legs:
		if leg.id != leg_id: continue
		var a := Vector2(Net.place_of(out,leg.a))
		var b := Vector2(Net.place_of(out,leg.b))
		leg.fit.append({"id":id,"as":what,"t":clampf((Vector2(cell)-a).dot((b-a).normalized())/(b-a).length(),0.0,1.0)})
	picked = {"fit":id}
	return _try({"recipe":out})


func _away(cell: Vector2i) -> void:
	var hit := at_cell(cell)
	picked = {}
	if hit.has("fit"): change(func(r: Dictionary) -> void: for leg: Dictionary in r.legs: leg.fit = leg.fit.filter(func(f: Dictionary) -> bool: return f.id != hit.fit))
	elif hit.has("node"): _try({"recipe":Net.without(recipe,hit.node)})
	elif hit.has("leg"): change(func(r: Dictionary) -> void:
		var gone := {}
		for leg: Dictionary in r.legs: if leg.id == hit.leg: gone = leg
		r.legs.erase(gone)
		for id: String in [gone.a,gone.b]: if r.nodes[id].as != "tank" and Net.legs_at(r,id).is_empty(): r.nodes.erase(id)
		for id: String in r.nodes: if r.nodes[id].as == "joint" and Net.legs_at(r,id).size() == 1: r.nodes[id].as = "open")
	elif recipe.nodes.is_empty(): clear()


## Over the map: the places, what the network is open to, and where it is not as it should be.
func draw(on: Control) -> void:
	for id: String in recipe.nodes:
		var n: Dictionary = recipe.nodes[id]
		var p: Vector2 = on.to_screen(Vector2(Net.place_of(recipe,id))+Vector2(0.5,0.5))
		var ink: Color = on.GOLD if picked.get("node","") == id else on.SKY if n.as in ["open","port","spout","sump"] else on.MINT
		if n.as == "tank": on._frame(on._box(Net.tank_box(n)),ink)
		on.draw_circle(p,6.0,on.SHADE)
		if n.get("held",false): on.draw_rect(Rect2(p-Vector2(4,4),Vector2(8,8)),ink)
		else: on.draw_circle(p,4.0,ink)
	for leg: Dictionary in recipe.legs:
		var a: Vector2 = on.to_screen(Vector2(Net.place_of(recipe,leg.a))+Vector2(0.5,0.5))
		var b: Vector2 = on.to_screen(Vector2(Net.place_of(recipe,leg.b))+Vector2(0.5,0.5))
		var ink := Color(on.MINT,0.35)
		if flow.has("of") and flow.of.has(leg.a) and flow.rooms[flow.of[leg.a]].wet > 0 and flow.of.get(leg.b,-1) == flow.of[leg.a]: ink = Color(on.SKY,0.7)
		if picked.get("leg","") == leg.id: ink = on.GOLD
		on.draw_dashed_line(a,b,ink,1.5)
		for f: Dictionary in leg.fit:
			var p := a.lerp(b,f.t)
			on.draw_rect(Rect2(p-Vector2(4,4),Vector2(8,8)),on.GOLD if picked.get("fit","") == f.id else on.MINT,false,1.5)
	for row: Dictionary in flow.get("blocked",[])+flow.get("narrow",[]): on.draw_arc(on.to_screen(Vector2(row.at)),9.0,0.0,TAU,24,on.CORAL,2.0)
	for c: Vector2i in flow.get("leaks",[]): on.draw_rect(on._box(Rect2i(c,Vector2i.ONE)).grow(1.0),on.CORAL)
