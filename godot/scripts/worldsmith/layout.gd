extends RefCounted

## Laying the piece in hand out: a run along a drag, a row, or a mirrored pair. While the hand
## moves only the plan moves. When it lets go the result is one piece in hand, pinned where it was
## drawn, and goes in like any other: looked at, placed on purpose, undone in one step.
const Assembly = preload("res://scripts/worldsmith/assembly.gd")
const Runs = preload("res://scripts/worldsmith/runs.gd")
const Library = preload("res://scripts/worldsmith/library.gd")
const Structures = preload("res://scripts/workbench_structures_document.gd")
const MODES := {"one":"One","run":"Run","row":"Row","pair":"Pair"}
const TIPS := {"one":"Place it once","run":"Drag a route. Lengths, corners and ends of its family are laid along it. Drag on from the end for another leg. Shift+click beside it for a branch.",
	"row":"Drag from the first to the last. They stand evenly apart.","pair":"The piece and its mirror image"}
const REACH := 18

var smith: Control
var mode := "one"
var base := {}                      # the one piece it is made from
var points: Array = []
var tees: Array = []
var from := {}                      # the socket on the map it starts at
var to := {}                        # and the one it should end at
var seed_ := 1
var every := 3
var ends := true
var bend := false
var flip := false
var gap := 8
var laid := {}                      # what is being shown
var dragging := false
var _kits := {}                     # family -> Runs, as the shelf was when last asked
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
	_ui.count = smith.studio._label(line)
	_ui.more = smith._button(line,"+",step.bind(1),"")
	_ui.dice = smith._button(line,"Other mix",func() -> void:
		seed_ += 1
		again(),"Another seed. The same seed always gives the same pieces.")
	line = smith._row(_ui.run_box)
	_ui.ends = smith._button(line,"Ends",func() -> void:
		ends = _ui.ends.button_pressed
		again(),"Close both ends with the family's end piece",true)
	_ui.bend = smith._button(line,"Other way round",func() -> void:
		bend = _ui.bend.button_pressed
		again(),"Turn the corner first or last",true)
	_ui.flip = smith._button(line,"Alternate",func() -> void:
		flip = _ui.flip.button_pressed
		again(),"Mirror every other one",true)
	_ui.back = smith._button(line,"Last leg off",drop_leg,"Backspace")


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
	for id: String in ["run","row","pair"]: if not smith.lifted.is_empty(): _ui[id].disabled = true
	_ui.run_box.visible = mode != "one"
	_ui.dice.visible = mode == "run"
	_ui.ends.visible = mode == "run"
	_ui.bend.visible = mode == "run"
	_ui.back.visible = mode == "run"
	_ui.flip.visible = mode == "row"
	_ui.ends.set_pressed_no_signal(ends)
	_ui.bend.set_pressed_no_signal(bend)
	_ui.flip.set_pressed_no_signal(flip)
	_ui.count.text = "accent 1 in %d" % every if mode == "run" and every > 0 else "no accents" if mode == "run" else "%d apart" % gap
	if mode == "one": return
	var told := ""
	if laid.has("error"): told = laid.error
	elif laid.has("parts"):
		var sums := {}
		for role: String in laid.roles: sums[role] = sums.get(role,0)+1
		told = ", ".join(sums.keys().map(func(k: String) -> String: return "%d %s" % [sums[k],k]))
		if not laid.notes.is_empty(): told += "\n"+laid.notes[0]
	else: told = kit().line() if mode == "run" else TIPS[mode]
	_ui.told.text = told
	_ui.told.add_theme_color_override("font_color",smith.Overlay.CORAL if laid.has("error") else Color("b8cddb"))


## Another piece in hand.
func hold(asset: Dictionary) -> void:
	base = asset
	_kits.clear()
	if mode == "run" and family().is_empty(): mode = "one"
	clear()


func clear() -> void:
	points = []
	tees = []
	from = {}
	to = {}
	laid = {}
	dragging = false
	smith.pinned = false


func family() -> String:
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
		if not found.any(func(a: Dictionary) -> bool: return a.title == base.title): found.append(base)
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


func drop_leg() -> void:
	if points.size() <= 2: clear(); smith.hold_one(base); smith._sync(); return
	points = Runs.squared(points,bend)
	points.pop_back()
	to = {}
	again()


func options() -> Dictionary:
	var out := {"seed":seed_,"every":every,"ends":ends,"bend":bend,"tees":tees.duplicate()}
	if not from.is_empty(): out.from = from
	if not to.is_empty(): out.close = false
	return out


func _plan(route: Array) -> Dictionary:
	match mode:
		"run":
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
		var made := Runs.joined("%s %s" % [(family() if mode == "run" else str(base.title)).capitalize(),mode],laid)
		if made.has("error"): laid = made
		else:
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
		_reach(_aim(cell,true))
		return true
	if event.button_index != MOUSE_BUTTON_LEFT: return false
	if event.pressed:
		if cell.x < 0: return true
		if event.shift_pressed and mode == "run" and points.size() > 1:
			tees.append(cell)
			again()
			return true
		dragging = true
		# On from where it ended, or afresh.
		if mode == "run" and points.size() > 1 and Vector2(points[-1]-cell).length() <= REACH: return true
		points = [_aim(cell,false)]
		tees = []
		laid = {}
		return true
	if not dragging: return true
	dragging = false
	if laid.has("parts"):
		points = laid.route if laid.has("route") else [points[0],_last]
		_settle()
	else:
		var why: String = laid.get("error","Drag from where it begins to where it ends.")
		clear()
		smith._sync()
		smith.say(why,true)
	return true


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


func key(event: InputEventKey) -> bool:
	if mode == "one" or event.keycode != KEY_BACKSPACE: return false
	drop_leg()
	return true
