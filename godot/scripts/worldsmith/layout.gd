extends RefCounted

## Laying the piece in hand out: a run along a drag, a row, or a mirrored pair. While the hand
## moves only the plan moves. When it lets go the result is one piece in hand, pinned where it was
## drawn, and goes in like any other: looked at, placed on purpose, undone in one step.
const Assembly = preload("res://scripts/worldsmith/assembly.gd")
const Runs = preload("res://scripts/worldsmith/runs.gd")
const Library = preload("res://scripts/worldsmith/library.gd")
const Structures = preload("res://scripts/workbench_structures_document.gd")
const Groups = preload("res://scripts/worldsmith/groups.gd")
const MODES := {"one":"One","run":"Run","row":"Row","pair":"Pair"}
const TIPS := {"one":"Place it once","run":"Drag a route. Lengths, corners and ends of its family are laid along it. Drag on from the end for another leg. Shift+click beside it for a branch.",
	"row":"Drag from the first to the last. They stand evenly apart.","pair":"The piece and its mirror image"}
const REACH := 18
const STICK := 7

var smith: Control
var mode := "one"
var base := {}                      # the one piece it is made from
var points: Array = []
var tees: Array = []
var from := {}                      # the socket on the map it starts at
var to := {}                        # and the one it should end at
var seed_ := 1
var every := 3
var head := true                    # whether the run is closed where it begins, and where it ends
var tail := true
var ends: bool:
	get: return head and tail
	set(v):
		head = v
		tail = v
var parts := {}                     # pieces chosen by hand, by place along the route
var picked := -1                    # the laid part that was clicked
var editing := ""                   # the kept run that is being changed
var bend := false
var flip := false
var gap := 8
var laid := {}                      # what is being shown
var dragging := false
var _grip := -1                     # the corner or end in the hand
var _was: Array = []                # the route when the hand took hold
var _press := Vector2i.ZERO
var _family := ""
var _paint := {}
var _frame := {}                    # how a kept run has been turned since it was laid
var _title := ""
var _modules := {}                  # the form of each part a kept run was laid with
var behind: Array = []              # parts of it the shelf has moved on from
var _kits := {}                     # family -> Runs, as the shelf was when last asked
var _digests := {}                  # the parts at hand, by title: which form each is
var _gone: Array = []               # parts whose form is not kept here
var others: Array = []              # the ways between two ends that close
var _other := 0
var _ui := {}


func _init(owner: Control) -> void: smith = owner


func build(box: VBoxContainer) -> void:
	var bar: HBoxContainer = smith._row(box)
	for id: String in MODES: _ui[id] = smith._button(bar,MODES[id],choose.bind(id),TIPS[id],true)
	_ui.run_box = VBoxContainer.new()
	box.add_child(_ui.run_box)
	_ui.told = smith._text(_ui.run_box,2)
	var line: HBoxContainer = smith._row(_ui.run_box)
	_ui.less = smith._button(line,"−",step.bind(-1),"")
	_ui.count = smith._value(line)
	_ui.more = smith._button(line,"+",step.bind(1),"")
	_ui.dice = smith._button(line,"Mix",func() -> void:
		seed_ += 1
		again(),"Another seed. The same seed always gives the same pieces.")
	line = smith._row(_ui.run_box)
	_ui.head = smith._button(line,"Start",func() -> void:
		head = _ui.head.button_pressed
		again(),"Close the start with the family's end piece. Off leaves it open to join.",true)
	_ui.tail = smith._button(line,"End",func() -> void:
		tail = _ui.tail.button_pressed
		again(),"Close the far end. Off leaves it open to join.",true)
	_ui.bend = smith._button(line,"Flip",func() -> void:
		bend = _ui.bend.button_pressed
		again(),"Turn the corner first or last",true)
	_ui.flip = smith._button(line,"Alternate",func() -> void:
		flip = _ui.flip.button_pressed
		again(),"Mirror every other one",true)
	_ui.back = smith._button(line,"Leg off",drop_leg,"Backspace")
	_ui.other = smith._button(bar,"Other way",other_way,"Another way between the two ends that closes to the cell")
	_ui.drawn = smith._button(box,"As one pipe",as_drawn,"The same route drawn as one network, which fits any distance and can be pulled about")
	line = smith._row(_ui.run_box)
	_ui.swap = smith._button(line,"Swap part",swap_part,"Put another piece that fits where the clicked part is. Click again for the next.")
	_ui.renew = smith._button(line,"Newer parts",renew,"Lay it with the parts as the shelf has them now. You see it first.")
	_ui.split = smith._button(line,"Split here",split,"Two runs from one, at the clicked part. Nothing drawn changes.")


# A way to place things, kept by name: how it is turned, laid out and what gives way.
func build_ways(box: VBoxContainer) -> void:
	_ui.ways = MenuButton.new()
	_ui.ways.text = "Ways to place ▾"
	_ui.ways.flat = false
	_ui.ways.focus_mode = Control.FOCUS_NONE
	_ui.ways.tooltip_text = "Keep how this is turned, laid out and allowed to overlap, and use it with another piece"
	box.add_child(_ui.ways)
	_ui.ways.about_to_popup.connect(func() -> void:
		var menu: PopupMenu = _ui.ways.get_popup()
		menu.clear()
		menu.add_item("Keep this way…")
		for name_: String in smith.library.ways(): menu.add_item(name_)
		if menu.item_count > 1: menu.add_item("Forget all"))
	_ui.ways.get_popup().index_pressed.connect(func(i: int) -> void:
		var menu: PopupMenu = _ui.ways.get_popup()
		if i == 0: smith._name_dialog("",func(name_: String) -> void: if not name_.is_empty(): smith.library.keep_way(name_,way()))
		elif i == menu.item_count-1: smith.library.keep_way("",{})
		else: use_way(smith.library.ways()[menu.get_item_text(i)]))


func way() -> Dictionary:
	return {"turns":smith.turns,"mirror":smith.mirror,"modules":smith.modules,"snap":smith.snap,"policy":smith.policy.duplicate(),"mode":mode,"gap":gap,"flip":flip,"every":every,"ends":ends,"seed":seed_}


func use_way(kept: Dictionary) -> bool:
	var was := way()
	gap = kept.gap
	flip = kept.flip
	every = kept.every
	ends = kept.ends
	seed_ = kept.seed
	smith.policy = kept.policy.duplicate()
	smith.snap = kept.snap
	if smith.lifted.is_empty():
		mode = kept.mode if kept.mode != "run" or not family().is_empty() else "one"
		clear()
		smith.hold_one(base)
	if mode in ["one","pair"]:
		smith.turns = kept.turns
		smith.mirror = kept.mirror
		smith.modules = kept.modules if smith.source.has("fit") else 1
		if not smith._make():
			smith.turns = was.turns
			smith.mirror = was.mirror
			smith.modules = was.modules
			smith._make()
			return false
	if mode == "pair": again()
	smith._sync()
	return true


func sync() -> void:
	for id: String in MODES: _ui[id].set_pressed_no_signal(id == mode)
	_ui.run.disabled = family().is_empty()
	_ui.run.tooltip_text = TIPS.run if not family().is_empty() else "This piece has no socket of a family, so nothing continues it."
	for id: String in ["one","run","row","pair"]: if not smith.lifted.is_empty(): _ui[id].disabled = true
	_ui.run_box.visible = mode != "one"
	_ui.dice.visible = mode == "run"
	for id: String in ["head","tail","swap"]: _ui[id].visible = mode == "run"
	_ui.split.visible = mode == "run" and not editing.is_empty()
	_ui.bend.visible = mode == "run"
	_ui.back.visible = mode == "run"
	_ui.other.visible = mode == "run" and not to.is_empty()
	_ui.other.disabled = others.size() < 2
	_ui.drawn.visible = can_draw()
	_ui.flip.visible = mode == "row"
	_ui.head.set_pressed_no_signal(head)
	_ui.tail.set_pressed_no_signal(tail)
	_ui.head.disabled = not from.is_empty()
	_ui.tail.disabled = not to.is_empty()
	_ui.swap.disabled = picked < 0 or not laid.has("parts") or picked >= laid.parts.size()
	_ui.split.disabled = picked < 1 or not laid.has("parts") or picked >= laid.parts.size()
	_ui.bend.set_pressed_no_signal(bend)
	_ui.flip.set_pressed_no_signal(flip)
	_ui.count.text = "mark 1 in %d" % every if mode == "run" and every > 0 else "no marks" if mode == "run" else "%d apart" % gap
	if mode == "one": return
	var told := ""
	if laid.has("error"): told = laid.error
	elif laid.has("parts"):
		var sums := {}
		for role: String in laid.roles: sums[role] = sums.get(role,0)+1
		told = ", ".join(sums.keys().map(func(k: String) -> String: return "%d %s" % [sums[k],k]))
		if not laid.notes.is_empty(): told += "\n"+laid.notes[0]
		if not editing.is_empty():
			told += "\n"+changes_line()
			if not behind.is_empty(): told += "\n%s: laid as it was. The shelf has a newer form." % ", ".join(behind)
			if not _gone.is_empty(): told += "\n%s: the form it was laid with is not kept here." % ", ".join(_gone)
		elif picked >= 0 and picked < laid.parts.size(): told += "\n%s is picked." % laid.parts[picked].asset.title
	else: told = kit().line() if mode == "run" else TIPS[mode]
	_ui.told.text = told
	_ui.renew.visible = mode == "run" and not editing.is_empty() and (not behind.is_empty() or not _gone.is_empty())
	_ui.told.add_theme_color_override("font_color",smith.Overlay.CORAL if laid.has("error") else Color("b8cddb"))


## Another piece in hand.
func hold(asset: Dictionary) -> void:
	base = asset
	_kits.clear()
	if mode == "run" and (family().is_empty() or asset.get("recipe",{}).get("kind","") in ["kit","net","region"]): mode = "one"
	clear()


func clear() -> void:
	points = []
	parts = {}
	picked = -1
	editing = ""
	_family = ""
	_title = ""
	_paint = {}
	_frame = {}
	if not _modules.is_empty(): _kits.clear()
	_modules = {}
	_gone = []
	behind = []
	_grip = -1
	tees = []
	from = {}
	to = {}
	laid = {}
	others = []
	_other = 0
	dragging = false
	smith.pinned = false


func family() -> String:
	if not _family.is_empty(): return _family
	for socket: Dictionary in base.get("sockets",[]): if not socket.has("join") and socket.kind in ["edge","pipe","decor"] and not str(socket.get("family","")).is_empty(): return socket.family
	return ""


func kit() -> Runs:
	var name := family()
	if not _kits.has(name):
		var found := []
		smith.library.refresh()
		for entry: Dictionary in smith.library.entries:
			if entry.kind != "piece" or not entry.error.is_empty() or name not in entry.get("families",[]): continue
			var got := Library.read(entry.path)
			if got.has("asset") and "by hand" not in got.asset.tags: found.append(got.asset)
		if not base.is_empty() and _family.is_empty() and not found.any(func(a: Dictionary) -> bool: return a.title == base.title): found.append(base)
		# A kept run is laid again with the very parts it was laid with. Newer ones are only offered.
		behind = []
		_digests = {}
		for asset: Dictionary in found: _digests[asset.title] = Assembly.digest(asset)
		for title: String in _modules:
			if _digests.get(title,"") == _modules[title]: continue
			var was: Dictionary = smith.library.form(_modules[title])
			if was.is_empty(): _gone.append(title); continue
			found = found.filter(func(a: Dictionary) -> bool: return a.title != title)+[was]
			_digests[title] = _modules[title]
			behind.append(title)
		_kits[name] = Runs.new(name,found)
	return _kits[name]


func choose(id: String) -> void:
	mode = id
	clear()
	smith.hold_one(base)
	if mode == "pair": again()
	smith._sync()
	if mode != "one" and laid.is_empty(): smith.say(TIPS[mode])


func step(by: int) -> void:
	if mode == "run": every = clampi(every+by,0,12)
	else: gap = clampi(gap+by*4,-64,512)
	again()


## Another of the ways that close between the two ends.
func other_way() -> void:
	if others.size() < 2: smith.say("There is no other way with these lengths.",true); return
	_other += 1
	again()
	smith.say("Way %d of %d: %d corners, %d cells." % [_other+1,others.size(),others[_other].turns,others[_other].long])


func drop_leg() -> void:
	if points.size() <= 2: clear(); smith.hold_one(base); smith._sync(); return
	points = Runs.squared(points,bend)
	points.pop_back()
	to = {}
	again()


func options() -> Dictionary:
	var out := {"seed":seed_,"every":every,"head":head,"tail":tail,"bend":bend,"tees":tees.duplicate(),"parts":parts.duplicate()}
	if not from.is_empty(): out.from = from
	if not to.is_empty(): out.close = false
	if not others.is_empty() and not to.is_empty(): out.exact = true
	if not _frame.is_empty(): out.frame = _frame
	return out


func _plan(route: Array) -> Dictionary:
	match mode:
		"run":
			if not from.is_empty() and not to.is_empty() and _frame.is_empty() and not dragging:
				# From one end to another: a way that closes, if the family has one.
				others = kit().between(from,to,options())
				if not others.is_empty():
					_other = posmod(_other,others.size())
					return others[_other].laid
			var out := kit().lay(route,options())
			if out.has("parts") and not to.is_empty():
				var want: Vector2i = Structures.point(to.at)+Assembly.step(to.facing)
				var open: Array = out.open.filter(func(o: Dictionary) -> bool: return o.at == want and o.facing == Runs.back(to.facing))
				if open.is_empty():
					var last: Dictionary = out.open[-1] if not out.open.is_empty() else {"at":want}
					var off: Vector2i = want-last.at
					out.notes.push_front("Ends %d cells from %s, so they do not join. Use shorter lengths or move one end." % [maxi(absi(off.x),absi(off.y)),to.get("piece",to.id)])
			return out
		"row": return Runs.row(base,route[0],route[-1],gap,flip)
		"pair": return Runs.pair(base,Vector2i.ZERO,gap)
	return {}


## The same hand with other settings.
func again() -> void:
	if mode == "pair":
		laid = _plan([])
		if laid.has("parts"):
			var made := Runs.joined(base.title+" pair",laid)
			if made.has("error"): laid = made
			else: smith.hold_one(made.asset)
		smith._sync()
		return
	if points.size() < 2: smith._sync(); return
	laid = _plan(points)
	_settle()


func _settle() -> void:
	if laid.has("parts"):
		var made := Runs.joined(_title if not _title.is_empty() else "%s %s" % [(family() if mode == "run" else str(base.title)).capitalize(),mode],laid)
		if made.has("error"): laid = made
		else:
			if mode == "run":
				made.asset.recipe = Runs.recipe(family(),laid,options(),made.at)
				made.asset.recipe.modules = {}
				for part: Dictionary in laid.parts: made.asset.recipe.modules[part.asset.title] = _digests.get(part.asset.title,"")
				made.asset = smith.Palettes.dressed(made.asset,_paint)
			smith.hold_one(made.asset)
			smith.pin_at(made.at)
	if laid.has("error"):
		smith.pinned = false
		smith.corner = smith.NOWHERE
	smith._sync()
	if laid.has("error"): smith.say(laid.error,true)


## The pointer, while something is being laid. True when it was for us.
func input(event: InputEventMouse, cell: Vector2i) -> bool:
	if mode not in ["run","row"]: return false
	if event is InputEventMouseMotion:
		if not dragging or cell.x < 0: return true
		if _grip == -2:
			if Vector2(cell-_press).length() < 5.0 or not editing.is_empty(): return true
			# Not a click after all: a route of its own.
			_grip = -1
			points = [_aim(_press,false)]
			tees = []
			parts = {}
			laid = {}
		if _grip >= 0: _pull(cell)
		else: _reach(_aim(cell,true))
		return true
	if event.button_index != MOUSE_BUTTON_LEFT: return false
	if event.pressed:
		if cell.x < 0: return true
		if event.shift_pressed and mode == "run" and points.size() > 1:
			tees.append(cell)
			again()
			return true
		dragging = true
		_press = cell
		_grip = -1
		if mode == "run" and points.size() > 1 and laid.has("parts"):
			_grip = grip_at(cell)
			_was = points.duplicate()
			if _grip >= 0: return true
			_grip = -2 if part_at(cell) >= 0 or not editing.is_empty() else -1
			if _grip == -2: return true
		points = [_aim(cell,false)]
		tees = []
		parts = {}
		laid = {}
		return true
	if not dragging: return true
	dragging = false
	if _grip == -2:
		picked = part_at(cell)
		_grip = -1
		smith._sync()
		return true
	_grip = -1
	if not from.is_empty() and not to.is_empty() and mode == "run" and _frame.is_empty():
		_other = 0
		var found := kit().between(from,to,options())
		if not found.is_empty():
			others = found
			laid = found[0].laid
	if laid.has("parts"):
		points = laid.asked if laid.has("asked") else [points[0],_last]
		_settle()
		if not others.is_empty(): smith.say("It closes. %d %s. Enter places it." % [others.size(),"way does" if others.size() == 1 else "ways do, by Other way"])
		elif not to.is_empty() and "do not join" in "".join(laid.notes): smith.say(laid.notes[0]+(" Or press As one pipe." if can_draw() else ""),true)
	else:
		var why: String = laid.get("error","Drag from where it begins to where it ends.")
		clear()
		smith._sync()
		smith.say(why,true)
	return true


## The corner or end under the pointer, in cells that stay the same size on the screen. -1: none.
func grip_at(cell: Vector2i) -> int:
	var near := maxf(7.0,10.0/maxf(0.1,(smith.overlay.to_screen(Vector2.RIGHT)-smith.overlay.to_screen(Vector2.ZERO)).x))
	var best := -1
	for i: int in points.size():
		var far := Vector2(points[i]-cell).length()
		if far <= (near if i < points.size()-1 else maxf(near,REACH)):
			if best < 0 or far < Vector2(points[best]-cell).length(): best = i
	return best


func part_at(cell: Vector2i) -> int:
	for i: int in laid.get("parts",[]).size(): if Rect2i(laid.parts[i].at,Assembly.size_of(laid.parts[i].asset)).has_point(cell): return i
	return -1


# A corner takes its two legs along. The end goes on along its leg, or turns off into another.
func _pull(cell: Vector2i) -> void:
	if cell == _last and not laid.is_empty(): return
	_last = cell
	var route: Array
	if _grip == _was.size()-1:
		cell = _aim(cell,true)
		var level: bool = _was[-1].y == _was[-2].y
		var across: int = absi(cell.y-_was[-1].y) if level else absi(cell.x-_was[-1].x)
		var ahead: bool = (cell-_was[-2]).sign() == (_was[-1]-_was[-2]).sign() or across <= Runs.SLACK
		if across <= Runs.SLACK and ahead: route = _was.slice(0,-1)+[Vector2i(cell.x,_was[-1].y) if level else Vector2i(_was[-1].x,cell.y)]
		else: route = _was+[cell]
	else:
		if _grip == 0: from = {}
		# Pulled along one leg, it does not take the other off its line.
		if absi(cell.y-_was[_grip].y) <= STICK: cell.y = _was[_grip].y
		elif absi(cell.x-_was[_grip].x) <= STICK: cell.x = _was[_grip].x
		route = Runs.bent(_was,_grip,cell)
	laid = _plan(route)
	smith.corner = smith.NOWHERE
	sync()


## A kept run in hand again, as it was laid, to be changed where it stands.
func rework(row: Dictionary) -> bool:
	var why := Runs.recipe_problem(row.get("recipe"))
	if not why.is_empty(): return smith.say(why,true)
	if not smith.take_down(): return false
	var was := Runs.again(row.recipe,Vector2i(int(row.area[0]),int(row.area[1])))
	clear()
	mode = "run"
	editing = row.id
	_family = row.recipe.family
	_title = row.title
	_paint = row.recipe.get("paint",{})
	_frame = row.recipe.get("frame",{}).duplicate()
	_modules = row.recipe.get("modules",{}).duplicate()
	_kits.clear()
	points = was.points
	tees = was.options.tees
	parts = was.options.parts
	seed_ = was.options.seed
	every = was.options.every
	head = was.options.head
	tail = was.options.tail
	from = was.options.get("from",{})
	laid = _plan(points)
	smith.piece = {}
	smith.page = "place"
	_settle()
	return laid.has("parts")


## What would become of the kept run: {"kept","added","gone"} as rows.
func changes() -> Dictionary:
	if editing.is_empty() or smith.piece.is_empty() or smith.lifted.is_empty(): return {}
	var now: Array = [Assembly.as_group(smith.piece,"whole")]+smith.piece.get("groups",[])
	return Groups.matching(now.map(func(g: Dictionary) -> Dictionary: return Groups.moved(g,smith.corner)),Groups.of(smith.wb.applied),smith.lifted)


func changes_line() -> String:
	var got := changes()
	if got.is_empty(): return ""
	if got.added.is_empty() and got.gone.is_empty(): return "As it stands. Pull a corner or an end."
	return "%d parts stay, %d new, %d go." % [got.kept.size(),got.added.size(),got.gone.size()]


## The parts as the shelf has them now, in the run that is being changed.
func renew() -> void:
	_modules = {}
	_gone = []
	_kits.clear()
	again()
	smith.say("Laid with the parts as they are now. "+changes_line())


## Just before it goes in: the parts it was laid with stay at hand, whatever becomes of the shelf.
func keep_parts() -> void:
	if mode != "run" or not laid.has("parts"): return
	var all: Array = smith.library.entries.filter(func(e: Dictionary) -> bool: return e.kind == "piece" and e.error.is_empty())
	var seen := {}
	for part: Dictionary in laid.parts:
		var title: String = part.asset.title
		if seen.has(title): continue
		seen[title] = true
		for entry: Dictionary in all:
			if entry.title != title or smith.library.digest_of(entry) != _digests.get(title,""): continue
			smith.library.keep(Library.read(entry.path).asset,smith.library.id_of(entry),"",true)
			break


func swap_part() -> void:
	if picked < 0 or not laid.has("parts"): return
	var got := kit().others(laid,picked)
	if got.titles.size() < 2: smith.say("Nothing else in “%s” fits there." % family(),true); return
	var now: int = got.titles.find(laid.parts[picked].asset.title)
	parts[got.key] = got.titles[(now+1)%got.titles.size()]
	var keep := picked
	again()
	picked = keep
	smith._sync()
	smith.say("%s there instead." % parts[got.key])


func split() -> void:
	var got := changes()
	if got.is_empty() or not got.added.is_empty() or not got.gone.is_empty(): smith.say("Put the changed run down first, then split it.",true); return
	var id := editing
	var plan := laid
	var n := picked
	smith.show_page("select")
	clear()
	smith.parts_list.split_run(id,plan,n)


var _last := Vector2i.ZERO

func _reach(cell: Vector2i) -> void:
	if cell == _last and not laid.is_empty(): return
	_last = cell
	laid = _plan((points if points.size() == 1 else points)+[cell])
	smith.corner = smith.NOWHERE
	sync()


# Near an open socket of the same family, its own line.
func _aim(cell: Vector2i, far: bool) -> Vector2i:
	if smith.snap > 1: cell = Vector2i((Vector2(cell)/smith.snap).round())*smith.snap
	var best := {}
	var near := float(REACH)
	if mode == "run" and smith.joining:
		for socket: Dictionary in smith.placement.sockets_here():
			if socket.get("family","") != family(): continue
			var gone := Vector2(Structures.point(socket.at)-cell).length()
			if gone < near:
				near = gone
				best = socket
	if far: to = best
	else: from = best
	if best.is_empty(): return cell
	return Structures.point(best.at)+Assembly.step(best.facing)


## Whether what is being laid could be one drawn pipe as well, which fits any distance.
func can_draw() -> bool: return mode == "run" and points.size() > 1 and editing.is_empty() and (family() == "main" or family().begins_with("pipe "))


## The same route as a network of one leg after another, drawn to the cell.
func as_drawn() -> bool:
	if not can_draw(): return false
	var route: Array = Runs.squared(points,bend)
	var ends_ := [from,to]
	var bore := 12 if family() == "main" else int(family().get_slice(" ",1))
	smith.show_page("net")
	return smith.nets.along(route,ends_,bore)


func key(event: InputEventKey) -> bool:
	if mode == "one" or event.keycode != KEY_BACKSPACE: return false
	drop_leg()
	return true
