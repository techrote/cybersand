extends RefCounted

## The page areas are filled on. An outline comes from the selection, or is painted here. Rules are
## put under each other and each can be changed, turned off or moved; the things they made can be
## taken away, swapped or pulled elsewhere one by one. Nothing is on the map until it is placed, and
## then it is one step in Undo and can be taken up again, with what a hand has changed since.
const Regions = preload("res://scripts/worldsmith/regions.gd")
const Tiles = preload("res://scripts/worldsmith/tiles.gd")
const Brush = preload("res://scripts/worldsmith/brush.gd")
const Hands = preload("res://scripts/worldsmith/hands.gd")
const Assembly = preload("res://scripts/worldsmith/assembly.gd")
const Groups = preload("res://scripts/worldsmith/groups.gd")
const PRESETS := "res://data/assemblies/regions.json"
const TOOLS := ["pick","add","less","open","way","focus","stir","hold"]
const TOOL_NAMES := ["Pick and pull things","Outline: add","Outline: take away","Keep this open","Draw a way through","More here (focus)","Stir: others here","Hold as it is"]
const PARTS := ["all","rim","core"]

var smith: Control
var recipe := {}
var at := Vector2i.ZERO             # the outline's corner on the map
var made := {}
var editing := ""
var tool := "pick"
var wide := 24
var chosen := ""                    # the rule being looked at
var thing := ""                     # the thing picked
var dragging := false
var _hand := {}                     # cells somebody changed since it was laid
var _held := {}                     # cells painted to stay just as they are
var _steps: Array = []
var _paint := PackedByteArray()     # the outline while it is painted
var _paint_of := ""
var _line: Array = []
var _from := Vector2i.ZERO
var _by := Vector2i.ZERO
var _later := 0.0
var _ui := {}
var _filling := false
var _shown := 0
var _pieces := {}
var _rim_key := 0
var _rim := PackedVector2Array()
var _pics := {}


func _init(owner: Control) -> void: smith = owner


func build(box: VBoxContainer) -> void:
	var line: HBoxContainer = smith._row(box)
	_ui.start = smith._button(line,"From selection",from_selection,"Fills what is selected on the Select page")
	_ui.kept = MenuButton.new()
	_ui.kept.text = "Recipes ▾"
	_ui.kept.flat = false
	_ui.kept.focus_mode = Control.FOCUS_NONE
	line.add_child(_ui.kept)
	_ui.kept.about_to_popup.connect(_fill_kept)
	_ui.kept.get_popup().index_pressed.connect(_use_kept)
	_ui.tool = smith._choice(box,TOOL_NAMES,func(i: int) -> void:
		tool = TOOLS[i]
		sync(),"What the pointer does on the map")
	_ui.wide = HSlider.new()
	_ui.wide.min_value = 4
	_ui.wide.max_value = 90
	_ui.wide.value = wide
	_ui.wide.focus_mode = Control.FOCUS_NONE
	_ui.wide.tooltip_text = "How wide the pointer paints"
	_ui.wide.value_changed.connect(func(v: float) -> void: wide = int(v))
	box.add_child(_ui.wide)
	_ui.rules = ItemList.new()
	_ui.rules.custom_minimum_size.y = 128
	_ui.rules.focus_mode = Control.FOCUS_NONE
	_ui.rules.item_selected.connect(func(i: int) -> void:
		chosen = recipe.rules[i].id
		thing = ""
		sync())
	_ui.rules.item_activated.connect(func(i: int) -> void: change(func(r: Dictionary) -> void: r.rules[i].on = not r.rules[i].on))
	box.add_child(_ui.rules)
	line = smith._row(box)
	_ui.add = MenuButton.new()
	_ui.add.text = "Add ▾"
	_ui.add.flat = false
	_ui.add.focus_mode = Control.FOCUS_NONE
	line.add_child(_ui.add)
	for what: String in Regions.RULES: _ui.add.get_popup().add_item(Regions.RULES[what][0])
	_ui.add.get_popup().index_pressed.connect(func(i: int) -> void: add(Regions.RULES.keys()[i]))
	_ui.up = smith._button(line,"▲",func() -> void: shift(-1),"Earlier. Later rules see what earlier ones drew, and lie over them.")
	_ui.down = smith._button(line,"▼",func() -> void: shift(1),"Later")
	_ui.off = smith._button(line,"On",func() -> void: _rule_change(func(q: Dictionary) -> void: q.on = not q.on),"Off, a rule is kept but does nothing. Double-click a rule does the same.",true)
	_ui.less = smith._button(line,"✕",func() -> void: change(func(r: Dictionary) -> void: r.rules = r.rules.filter(func(q: Dictionary) -> bool: return q.id != chosen)),"Without this rule")
	_ui.params = VBoxContainer.new()
	box.add_child(_ui.params)
	line = smith._row(box)
	smith._button(line,"◂",func() -> void: change(func(r: Dictionary) -> void: r.seed = maxi(1,int(r.seed)-1)),"The seed before")
	_ui.seed = smith._value(line)
	smith._button(line,"▸",func() -> void: change(func(r: Dictionary) -> void: r.seed = int(r.seed)+1),"Another seed for all of it. One rule has its own.")
	_ui.back = smith._button(line,"Back",back,"The area before the last change, while it is still in hand")
	line = smith._row(box)
	_ui.go = smith._button(line,"Place",smith.place_now,"Enter")
	_ui.go.modulate = smith.Overlay.MINT
	smith._button(line,"Drop it",clear,"Esc")
	_ui.shelve = smith._button(line,"Shelve…",func() -> void: smith.shelve(),"Keep this area on the shelf as a piece that can be taken up anywhere")
	_ui.again = smith._button(box,"Take up again",take_up,"Change the selected area. What you drew into it stays.")
	_ui.trouble = smith._text(box,4)


# ---- the page ---------------------------------------------------------------------------------

func rule() -> Dictionary:
	for q: Dictionary in recipe.get("rules",[]): if q.id == chosen: return q
	return {}


func sync() -> void:
	_ui.tool.select(TOOLS.find(tool))
	_ui.wide.visible = tool not in ["pick"]
	_ui.rules.clear()
	for q: Dictionary in recipe.get("rules",[]):
		var i: int = _ui.rules.add_item(("● " if q.on else "○ ")+name_of(q))
		if not q.on: _ui.rules.set_item_custom_fg_color(i,Color("7f95a3"))
		if q.id == chosen: _ui.rules.select(i)
	var q := rule()
	for key: String in ["up","down","off","less"]: _ui[key].disabled = q.is_empty()
	_ui.off.set_pressed_no_signal(q.get("on",false))
	_ui.add.disabled = recipe.is_empty()
	_ui.kept.disabled = recipe.is_empty()
	_ui.seed.text = "seed %d" % int(recipe.get("seed",1))
	_ui.back.disabled = _steps.is_empty()
	_fill_params()
	_ui.go.text = "Place" if editing.is_empty() else "Change it"
	_ui.go.disabled = not smith.pinned or smith.found.is_empty() or not smith.found.conflicts.is_empty() or smith.wb.busy() or dragging
	_ui.shelve.disabled = not smith.pinned
	_ui.again.disabled = _row_held().is_empty() or not editing.is_empty()
	var told := PackedStringArray()
	if made.has("error"): told.append("✕ "+str(made.error))
	for clash: Dictionary in smith.found.get("conflicts",[]).slice(0,3): told.append("✕ "+clash.why)
	for note: String in made.get("notes",[]): told.append("! "+note)
	if smith.pinned and smith.found.has("counts"):
		var full: String = smith.Placement.budget_line(smith.placement.budget(smith.piece),smith.expert)
		if not full.is_empty(): told.append("· "+full)
	_ui.trouble.text = "\n".join(told)
	if recipe.is_empty(): smith.say("Select an area, or paint its outline here. Then pick a recipe or add rules.")
	elif recipe.rules.is_empty(): smith.say("Pick a recipe, or add a rule.")
	elif told.is_empty() and smith.pinned:
		smith.say(("%d cells you changed since stay. " % _hand.size() if not _hand.is_empty() else "")+("Enter places it." if editing.is_empty() else "Enter changes it."))


static func name_of(q: Dictionary) -> String:
	match q.do:
		"tiles": return Tiles.title_of(q.family)+("" if str(q.plane).is_empty() else ", behind")
		"strokes": return "%s, %s" % [Brush.KINDS.get(q.brush,["?"])[0],{"along":"along","out":"outward","across":"across"}[q.mode]]
		"pieces": return "Things: "+(", ".join(q.set.slice(0,2).map(func(p: Dictionary) -> String: return str(p.piece).trim_prefix("bundled:").replace("-"," "))) if not q.set.is_empty() else "pick some")
	return Regions.RULES[q.do][0]


func _slide(box: Control, label_: String, least: float, most: float, step: float, now: float, fn: Callable) -> void:
	var line: HBoxContainer = smith._row(box)
	var label: Label = smith.studio._label(line)
	label.text = label_
	label.custom_minimum_size.x = 74
	var slide := HSlider.new()
	slide.min_value = least
	slide.max_value = most
	slide.step = step
	slide.value = now
	slide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slide.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slide.focus_mode = Control.FOCUS_NONE
	line.add_child(slide)
	var exact := SpinBox.new()
	exact.custom_minimum_size.x = 70
	line.add_child(exact)
	slide.share(exact)
	slide.value_changed.connect(func(v: float) -> void: if not _filling: fn.call(v))


# What the picked rule can be told. Built again only when it is another, or of another kind.
func _fill_params() -> void:
	var q := rule()
	var key := hash([q.get("id",""),q.get("do",""),q.get("family",""),q.get("brush",""),q.get("where",{}).get("part",""),q.get("where",{}).get("axis",""),q.get("set",[]).size(),thing,smith.expert,editing])
	if key == _shown: return
	_shown = key
	for child: Node in _ui.params.get_children():
		_ui.params.remove_child(child)
		child.queue_free()
	var box: VBoxContainer = _ui.params
	if not thing.is_empty():
		smith.studio._title(box,str(_thing().get("title","One thing")))
		var line: HBoxContainer = smith._row(box)
		smith._button(line,"Take away",func() -> void: _over({"off":true}),"Only this one. The others stay as they are.")
		smith._button(line,"Another",func() -> void: _over({"seed":int(recipe.over.get(thing,{}).get("seed",0))+1}),"Something else in this place")
		smith._button(line,"As it was",func() -> void: change(func(r: Dictionary) -> void: r.over.erase(thing)),"Back to what the rule says")
	if q.is_empty(): return
	_filling = true
	match q.do:
		"tiles":
			var ids := Tiles.all().keys().filter(func(id: String) -> bool: return not Tiles.family(id).is_empty())
			var pick: OptionButton = smith._choice(box,ids.map(Tiles.title_of),func(i: int) -> void: _rule_change(func(p: Dictionary) -> void: p.family = ids[i]),"Which family of tiles")
			pick.select(ids.find(q.family))
			var view := TextureRect.new()
			view.texture = _pic(q)
			view.custom_minimum_size = Vector2(0,72)
			view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			view.tooltip_text = "Repeated, so that a seam would show. "+str(Tiles.family(q.family).get("note",""))
			box.add_child(view)
			var planes := ["","play","scripted","background","effects"]
			var layer: OptionButton = smith._choice(box,["Where the family belongs","On Play","Behind, rear architecture","Far behind, background","In between, middle distance"],func(i: int) -> void: _rule_change(func(p: Dictionary) -> void: p.plane = planes[i]),"Only what is on Play is real stock")
			layer.select(planes.find(q.plane))
			var onto: OptionButton = smith._choice(box,["Over everything","Only where it is open","Only on what is solid"],func(i: int) -> void: _rule_change(func(p: Dictionary) -> void: p.onto = Regions.ONTO[i]),"What it may cover, as the rules before have left it")
			onto.select(Regions.ONTO.find(q.onto))
		"strokes":
			var kinds := Brush.KINDS.keys().filter(func(id: String) -> bool: return Brush.KINDS[id][2] in ["bear","dress"])
			var pick: OptionButton = smith._choice(box,kinds.map(func(id: String) -> String: return Brush.KINDS[id][0]),func(i: int) -> void: _rule_change(func(p: Dictionary) -> void:
				p.brush = kinds[i]
				p.params = {}),"Which brush")
			pick.select(kinds.find(q.brush))
			var mode: OptionButton = smith._choice(box,["Along the surface","Out of the surface","Across to the next one"],func(i: int) -> void: _rule_change(func(p: Dictionary) -> void: p.mode = Regions.MODES[i]),"Which way each stroke goes")
			mode.select(Regions.MODES.find(q.mode))
			_sides(box,q)
			if smith.expert: for row: Array in Brush.params(q.brush): _slide(box,row[1],row[2],row[3],row[5],float(q.params.get(row[0],row[4])),func(v: float) -> void: _rule_change(func(p: Dictionary) -> void: p.params[row[0]] = v))
		"pieces": _things(box,q)
	var numbers: Dictionary = Regions.RULES[q.do][2]
	for name_: String in numbers:
		var n: Array = numbers[name_]
		if name_ == "rim":
			var tick := CheckBox.new()
			tick.text = "With its edge"
			tick.button_pressed = int(q.rim) > 0
			tick.focus_mode = Control.FOCUS_NONE
			tick.toggled.connect(func(on: bool) -> void: _rule_change(func(p: Dictionary) -> void: p.rim = 1.0 if on else 0.0))
			box.add_child(tick)
		elif smith.expert or name_ not in ["patch","gap","dip","flat","rough","vary","lean"]: _slide(box,n[0],n[1],n[2],n[3],float(q[name_]),func(v: float) -> void: _rule_change(func(p: Dictionary) -> void: p[name_] = v))
	var w: Dictionary = q.where
	var part: OptionButton = smith._choice(box,["In all of it","Near its outline","Deep inside"],func(i: int) -> void: _rule_change(func(p: Dictionary) -> void:
		p.where.part = PARTS[i]
		if i == 1 and int(p.where.to) == 0: p.where.to = 40
		if i == 2 and int(p.where.from) == 0: p.where.from = 24),"Where in the area it works")
	part.select(PARTS.find(w.part))
	if w.part == "rim": _slide(box,"Up to",4,240,2,float(w.to),func(v: float) -> void: _rule_change(func(p: Dictionary) -> void: p.where.to = int(v)))
	if w.part == "core": _slide(box,"From",0,240,2,float(w.from),func(v: float) -> void: _rule_change(func(p: Dictionary) -> void: p.where.from = int(v)))
	var shapes := Brush.SHAPES.keys()
	var line: HBoxContainer = smith._row(box)
	var axis: OptionButton = smith._choice(line,["Even","From top to bottom","From left to right"],func(i: int) -> void: _rule_change(func(p: Dictionary) -> void:
		p.where.axis = ["","down","across"][i]
		if i > 0 and p.where.curve.is_empty(): p.where.curve = Brush.SHAPES["Builds up"].duplicate(true)),"How it thins out across the area, along patches and not in a straight line")
	axis.select(["","down","across"].find(w.axis))
	if not str(w.axis).is_empty():
		var shape: OptionButton = smith._choice(line,shapes,func(i: int) -> void: _rule_change(func(p: Dictionary) -> void: p.where.curve = Brush.SHAPES[shapes[i]].duplicate(true)),"How much of it there is on the way")
		shape.select(maxi(0,Brush.SHAPES.values().find(w.curve)))
	if not recipe.focus.is_empty():
		var near := CheckBox.new()
		near.text = "Only near the focus"
		near.focus_mode = Control.FOCUS_NONE
		near.button_pressed = w.get("near",false)
		near.toggled.connect(func(on: bool) -> void: _rule_change(func(p: Dictionary) -> void: p.where["near"] = on))
		box.add_child(near)
	_slide(box,"Its seed",0,99,1,float(q.seed),func(v: float) -> void: _rule_change(func(p: Dictionary) -> void: p.seed = int(v)))
	_filling = false


func _sides(box: Control, q: Dictionary) -> void:
	var line: HBoxContainer = smith._row(box)
	for side: Array in [["up","Floors","What faces up"],["down","Roofs","What faces down"],["left","◧","Walls that face left"],["right","◨","Walls that face right"]]:
		var b: Button = smith._button(line,side[1],func() -> void: _rule_change(func(p: Dictionary) -> void:
			if side[0] in p.sides: p.sides.erase(side[0])
			else: p.sides.append(side[0])),side[2],true)
		b.button_pressed = side[0] in q.sides


# The pieces a rule chooses from, by how often each.
func _things(box: Control, q: Dictionary) -> void:
	for i: int in q.set.size():
		var p: Dictionary = q.set[i]
		var line: HBoxContainer = smith._row(box)
		smith._button(line,"✕",func() -> void: _rule_change(func(o: Dictionary) -> void: o.set.remove_at(i)),"Not this one")
		_slide(line,str(p.piece).trim_prefix("bundled:").replace("-"," "),0.0,8.0,0.5,float(p.weight),func(v: float) -> void: _rule_change(func(o: Dictionary) -> void: o.set[i].weight = v))
	var all_: Array = smith.library.refresh().filter(func(e: Dictionary) -> bool: return e.kind == "piece" and e.error.is_empty() and ("is mounted" in e.get("facts",{}).get("does",[]) or e.get("facts",{}).get("scale","") == "small"))
	var names: Array = all_.map(func(e: Dictionary) -> String: return e.title)
	var pick: OptionButton = smith._choice(box,["Add one from the shelf…"]+names,func(i: int) -> void: if i > 0: _rule_change(func(o: Dictionary) -> void: if o.set.size() < 24: o.set.append({"piece":smith.library.id_of(all_[i-1]),"weight":1.0})),"Small pieces, and those that are mounted on something")
	pick.select(0)


func _pic(q: Dictionary) -> Texture2D:
	var key := "%s:%.1f:%.1f" % [q.family,q.age,q.wet]
	if not _pics.has(key):
		if _pics.size() > 24: _pics.clear()
		var t: RefCounted = Regions.family(q.family)
		if t == null or t.fam.tiles.is_empty() or t.fam.mode == "finish": return null
		_pics[key] = ImageTexture.create_from_image(t.picture(Vector2i(maxi(2,220/int(t.fam.tile[0])),maxi(2,90/int(t.fam.tile[1]))),{"age":q.age,"wet":q.wet}))
	return _pics[key]


# ---- changing it ------------------------------------------------------------------------------

func change(how: Callable) -> bool:
	if recipe.is_empty(): return false
	var next := recipe.duplicate(true)
	how.call(next)
	if next == recipe: return false
	var why := Regions.problem(next)
	if not why.is_empty(): return smith.say(why,true)
	_steps.append([recipe,at])
	if _steps.size() > 40: _steps.pop_front()
	recipe = next
	_later = 0.12
	sync()
	return true


func _rule_change(how: Callable) -> void: change(func(r: Dictionary) -> void: for q: Dictionary in r.rules: if q.id == chosen: how.call(q))
func _over(what: Dictionary) -> void: change(func(r: Dictionary) -> void: r.over[thing] = r.over.get(thing,{}).merged(what,true))


func back() -> void:
	if _steps.is_empty(): return
	var was: Array = _steps.pop_back()
	recipe = was[0]
	at = was[1]
	_shown = 0
	redraw()


func add(what: String) -> void:
	var n := 1
	while recipe.rules.any(func(q: Dictionary) -> bool: return q.id == what+str(n)): n += 1
	chosen = what+str(n)
	change(func(r: Dictionary) -> void: r.rules.append(Regions.rule(chosen,what)))


func shift(by: int) -> void:
	change(func(r: Dictionary) -> void:
		for i: int in r.rules.size():
			if r.rules[i].id != chosen: continue
			var to := clampi(i+by,0,r.rules.size()-1)
			var q: Dictionary = r.rules[i]
			r.rules.remove_at(i)
			r.rules.insert(to,q)
			return)


## The selection as an outline, with the rules there are. {} rules to begin with.
func from_selection() -> bool:
	var held: RefCounted = smith.selection
	if not held.area.has_area(): return smith.say("Select an area first: a box, a lasso or a mask.",true)
	var size: Vector2i = held.area.size
	if size.x*size.y > Regions.MOST_AREA or size.x < 4 or size.y < 4: return smith.say("An area holds up to %d cells. Select less." % Regions.MOST_AREA,true)
	var mask: PackedByteArray = held.mask.duplicate()
	if mask.size() != size.x*size.y:
		mask.resize(size.x*size.y)
		mask.fill(1)
	else: for i: int in mask.size(): mask[i] = 1 if mask[i] else 0
	var rules: Array = recipe.get("rules",[])
	clear()
	recipe = Regions.fresh(mask,size)
	recipe.rules = rules.duplicate(true)
	at = held.area.position
	if not rules.is_empty(): chosen = rules[0].id
	smith.selection.clear()
	redraw()
	return true


static func bundled() -> Dictionary:
	var got: Variant = JSON.parse_string(FileAccess.get_file_as_string(PRESETS)) if FileAccess.file_exists(PRESETS) else {}
	return got if got is Dictionary else {}


func _fill_kept() -> void:
	var menu: PopupMenu = _ui.kept.get_popup()
	menu.clear()
	menu.add_item("Keep these rules…")
	menu.set_item_disabled(0,recipe.get("rules",[]).is_empty())
	menu.add_item("Cut tiles from the selection…")
	for name_: String in smith.library.regions(): menu.add_item(name_)
	menu.add_separator("Came with the program")
	for name_: String in bundled(): menu.add_item(name_)


func _use_kept(i: int) -> void:
	var name_: String = _ui.kept.get_popup().get_item_text(i)
	if i == 0:
		smith._name_dialog("Keep these rules",func(text: String) -> void:
			smith.library.keep_region(text,recipe.rules)
			smith.say("Kept “%s”." % text))
		return
	if i == 1:
		smith._name_dialog("Name this family of tiles",cut_tiles)
		return
	use(smith.library.regions().get(name_,bundled().get(name_,[])))


func use(rules: Array) -> bool:
	var plain: Array = Groups.plain(rules.duplicate(true))
	chosen = str(plain[0].id) if not plain.is_empty() else ""
	return change(func(r: Dictionary) -> void:
		r.rules = plain
		r.over = {})


## The area's ground, as it is on the map, as tiles of 32 cells: three by three makes corners,
## edges and a middle.
func cut_tiles(title: String) -> bool:
	var size := Vector2i(int(recipe.area[0]),int(recipe.area[1]))
	var got: Dictionary = smith.Capture.take(smith.wb,smith.planes,Rect2i(at,size),Regions.outline(recipe),["lights","structures","surfaces","crew","gear"],title,Regions.outline(recipe))
	if got.has("error"): return smith.say(got.error,true)
	var tile := Vector2i(size.x/3,size.y/3) if size.x == size.y and size.x <= 384 and size.x%3 == 0 else Vector2i(32,32)
	var made_ := Tiles.cut(title,got.asset,tile)
	if made_.has("error"): return smith.say(made_.error,true)
	var done := Tiles.save(made_.family)
	if done.has("error"): return smith.say(done.error,true)
	_shown = 0
	sync()
	return smith.say("Kept “%s”, %d tiles of %d × %d. It is among the families now." % [title,made_.family.tiles.size(),tile.x,tile.y])


func clear() -> void:
	recipe = {}
	made = {}
	editing = ""
	thing = ""
	dragging = false
	_hand = {}
	_held = {}
	_steps = []
	_line = []
	_later = 0.0
	_paint_of = ""
	Regions.forget()
	if smith.page == "fill":
		smith._let_go()
		sync()


func process(delta: float) -> void:
	if _later <= 0.0 or dragging: return
	_later -= delta
	if _later <= 0.0: redraw()


func policy() -> Dictionary: return {"overlap":"replace","rear":"replace","openings":true,"any_support":true,"surfaces":"keep"}
func marking() -> bool: return false
func hint() -> String: return {"pick":"Click a thing · pull it elsewhere · Del takes it away","way":"Draw a way","focus":"Click where there should be more","stir":"Click where it should come out otherwise"}.get(tool,"Paint")+(" · Enter places · Esc" if not recipe.is_empty() else "")


func _piece_of(id: String) -> Dictionary:
	if not _pieces.has(id):
		var got := {"error":"It is not on the shelf of this computer."}
		for e: Dictionary in smith.library.entries if not smith.library.entries.is_empty() else smith.library.refresh():
			if e.kind == "piece" and smith.library.id_of(e) == id: got = smith.Library.read(e.path)
		_pieces[id] = got
	return _pieces[id]


func redraw() -> void:
	_later = 0.0
	if recipe.is_empty() or recipe.rules.is_empty():
		made = {}
		smith.pinned = false
		smith.piece = {}
		smith.found = {}
		sync()
		return
	var edition := "%s" % [hash([smith.placement.fence().revisions,smith.wb.applied.edits.size(),smith.wb.paint_editor.completed_actions,editing])]
	made = Regions.make(recipe,at,smith.placement._image,smith.placement._locks,_piece_of,"Filled area",edition)
	if made.has("error"):
		smith.pinned = false
		smith.piece = {}
		smith.found = {}
		sync()
		return
	var more := {"notes":made.notes,"items":made.items}
	var keep := _hand.duplicate()
	keep.merge(_held,true)
	made.asset = smith.Palettes.dressed(made.asset,recipe.get("paint",{}))
	if recipe.has("paint"): Hands.lay(made.asset)
	made = Hands.kept(made,keep).merged(more)
	smith.policy = policy()
	smith.hold_one(made.asset)
	smith.pin_at(made.at)
	sync()


func _row_held() -> Dictionary:
	var held: Array = smith.parts_list.held()
	if held.size() != 1: return {}
	var row: Dictionary = held[0]
	while row.get("recipe",{}).get("kind","") != "region" and not row.parent.is_empty(): row = Groups.find(smith.parts_list.rows(),row.parent)
	return row if row.get("recipe",{}).get("kind","") == "region" else {}


func take_up() -> bool:
	var picked: Dictionary = smith.parts_list.held()[0] if smith.parts_list.held().size() == 1 else {}
	var row := _row_held()
	if row.is_empty(): return smith.say("Select a filled area first.",true)
	var why := Regions.problem(row.recipe)
	if not why.is_empty(): return smith.say(why,true)
	if row.id not in smith.parts_list.chosen: smith._hold_rows([row])
	if not smith.take_down(): return false
	var was: Dictionary = row.recipe.duplicate(true)
	var corner := Vector2i(int(row.area[0]),int(row.area[1]))+Hands.off_of(was)
	_hand = Hands.since(was,corner,smith.planes)
	_held = {}
	at = corner+Vector2i(int(was["from"][0]),int(was["from"][1]))
	for key: String in ["laid","size","off"]: was.erase(key)
	recipe = was
	editing = row.id
	_steps = []
	# The part that was picked is what is looked at.
	var key: String = str(picked.get("piece","")).trim_prefix("region/")
	chosen = key.get_slice("/",0) if recipe.rules.any(func(q: Dictionary) -> bool: return q.id == key.get_slice("/",0)) else str(recipe.rules[0].id)
	thing = key if "/" in key and not key.ends_with("/edge") else ""
	_shown = 0
	smith.placement.lift(smith.lifted.asset,smith.lifted.area,smith.lifted.pieces)
	redraw()
	return true


# ---- by hand ----------------------------------------------------------------------------------

func _thing() -> Dictionary:
	for it: Dictionary in made.get("items",[]): if it.key == thing: return it
	return {}


func _dab(cell: Vector2i) -> void:
	var size := Vector2i(int(recipe.area[0]),int(recipe.area[1]))
	var c := cell-at
	var r := wide/2
	var on := 0 if tool == "less" else 1
	for y: int in range(maxi(0,c.y-r),mini(size.y,c.y+r+1)):
		for x: int in range(maxi(0,c.x-r),mini(size.x,c.x+r+1)): if (x-c.x)*(x-c.x)+(y-c.y)*(y-c.y) <= r*r: _paint[y*size.x+x] = on


# The outline may grow past the rectangle it has. Then everything in it is counted from a new corner.
func _room(cell: Vector2i) -> bool:
	var size := Vector2i(int(recipe.area[0]),int(recipe.area[1])) if not recipe.is_empty() else Vector2i.ZERO
	var now := Rect2i(at,size)
	var dab := Rect2i(cell-Vector2i.ONE*(wide/2+1),Vector2i.ONE*(wide+2)).intersection(Rect2i(Vector2i.ZERO,smith.planes.image("play").get_size()))
	if recipe.is_empty():
		recipe = Regions.fresh(_blank(dab.size),dab.size)
		recipe.rules = []
		at = dab.position
		_paint = _blank(dab.size)
		return true
	if now.encloses(dab): return true
	var next := now.merge(dab.grow(48)).intersection(Rect2i(Vector2i.ZERO,smith.planes.image("play").get_size()))
	if next.get_area() > Regions.MOST_AREA: return smith.say("An area holds up to %d cells." % Regions.MOST_AREA,true)
	var by := at-next.position
	var wider := func(raw: PackedByteArray) -> PackedByteArray:
		var sheet := Image.create_empty(next.size.x,next.size.y,false,Image.FORMAT_L8)
		sheet.blit_rect(Image.create_from_data(size.x,size.y,false,Image.FORMAT_L8,raw),Rect2i(Vector2i.ZERO,size),by)
		return sheet.get_data()
	_paint = wider.call(_paint)
	var r := recipe.duplicate(true)
	r.area = [next.size.x,next.size.y]
	for key: String in ["mask","open"]: if not str(r[key]).is_empty(): r[key] = Groups.pack(wider.call(Groups.unpack(r[key],size.x*size.y)))
	for w: Dictionary in r.ways: for p: Array in w.points: p[0] += by.x; p[1] += by.y
	for key: String in ["focus","stirs"]: for p: Array in r[key]: p[0] += by.x; p[1] += by.y
	recipe = r
	at = next.position
	return true


static func _blank(size: Vector2i) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(size.x*size.y)
	return out


func input(event: InputEventMouse, cell: Vector2i) -> bool:
	if event is InputEventMouseMotion:
		if not dragging or cell.x < 0: return true
		match tool:
			"add","less","open":
				if tool == "add" and not _room(cell): return true
				_dab(cell)
			"way": if Vector2(_line[-1]-cell).length() > 6.0: _line.append(cell)
			"hold": _hold(cell)
			"pick": _by = cell-_from
		return true
	if event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed: _away(cell)
		return true
	if event.pressed:
		if cell.x < 0: return true
		_from = cell
		_by = Vector2i.ZERO
		if tool in ["add","less","open"]:
			if recipe.is_empty() and tool != "add": return true
			if not recipe.is_empty():
				var n := int(recipe.area[0])*int(recipe.area[1])
				_paint = Groups.unpack(recipe.mask if tool != "open" else recipe.open,n) if tool != "open" or not str(recipe.open).is_empty() else _blank(Vector2i(int(recipe.area[0]),int(recipe.area[1])))
			_was = [recipe.duplicate(true),at]
			if tool == "add" and not _room(cell): return true
			_dab(cell)
			dragging = true
			return true
		if recipe.is_empty(): smith.say("Paint an outline first, or begin from the selection.",true); return true
		match tool:
			"way":
				_line = [cell]
				dragging = true
			"focus": change(func(r: Dictionary) -> void: r.focus.append([cell.x-at.x,cell.y-at.y,wide*4]))
			"stir": change(func(r: Dictionary) -> void: r.stirs.append([cell.x-at.x,cell.y-at.y,wide*2,r.stirs.size()+1]))
			"hold":
				dragging = true
				_hold(cell)
			"pick":
				thing = ""
				var least := 1 << 40
				for it: Dictionary in made.get("items",[]):
					if it.box.has_point(cell) and it.box.get_area() < least:
						least = it.box.get_area()
						thing = it.key
						chosen = it.rule
				dragging = not thing.is_empty()
				sync()
		return true
	if not dragging: return true
	dragging = false
	match tool:
		"add","less","open":
			var packed := Groups.pack(_paint)
			if not _was[0].is_empty(): _steps.append(_was)
			recipe["open" if tool == "open" else "mask"] = packed
			_later = 0.05
			sync()
		"way":
			if _line.size() > 1: change(func(r: Dictionary) -> void: r.ways.append({"points":_line.map(func(c: Vector2i) -> Array: return [c.x-at.x,c.y-at.y]),"width":float(wide)}))
			_line = []
		"hold": redraw()
		"pick":
			if _by.length() > 3.0:
				var had: Array = recipe.over.get(thing,{}).get("by",[0,0])
				var by := _by
				_over({"by":[int(had[0])+by.x,int(had[1])+by.y]})
			_by = Vector2i.ZERO
			sync()
	return true


var _was: Array = []


func _hold(cell: Vector2i) -> void:
	# As the map shows it: with the area in hand lifted, that is what stood there.
	var r := wide/2
	for id: String in Regions.PLANES:
		var box := Rect2i(cell-Vector2i.ONE*r,Vector2i.ONE*(r*2+1)).intersection(Rect2i(Vector2i.ZERO,smith.planes.image("play").get_size()))
		var raw: PackedByteArray = smith.planes.bytes(id,box)
		for i: int in box.get_area():
			var c := box.position+Vector2i(i%box.size.x,i/box.size.x)
			if Vector2(c-cell).length() <= r: _held[[id,c]] = raw[i*3] | raw[i*3+1] << 8 | raw[i*3+2] << 16


func _away(cell: Vector2i) -> void:
	if recipe.is_empty(): return
	var c := Vector2(cell-at)
	match tool:
		"way": change(func(r: Dictionary) -> void: r.ways = r.ways.filter(func(w: Dictionary) -> bool: return not w.points.any(func(p: Array) -> bool: return Vector2(p[0],p[1]).distance_to(c) < maxf(8.0,float(w.width)*0.5))))
		"focus": change(func(r: Dictionary) -> void: r.focus = r.focus.filter(func(f: Array) -> bool: return Vector2(f[0],f[1]).distance_to(c) > 14.0))
		"stir": change(func(r: Dictionary) -> void: r.stirs = r.stirs.filter(func(s: Array) -> bool: return Vector2(s[0],s[1]).distance_to(c) > float(s[2])))
		"open": change(func(r: Dictionary) -> void: r.open = "")
		"hold":
			_held = {}
			redraw()
		"pick":
			for it: Dictionary in made.get("items",[]): if it.box.has_point(cell): thing = it.key; chosen = it.rule
			if not thing.is_empty(): _over({"off":true})


func key(event: InputEventKey) -> bool:
	if event.keycode == KEY_DELETE and not thing.is_empty():
		_over({"off":true})
		return true
	return false


# ---- over the map -----------------------------------------------------------------------------

func draw(on: Control) -> void:
	if recipe.is_empty(): return
	var size := Vector2i(int(recipe.area[0]),int(recipe.area[1]))
	var painting: bool = dragging and tool in ["add","less","open"]
	var key := hash([recipe.mask,at]) if not painting else -Engine.get_process_frames()
	if key != _rim_key:
		_rim_key = key
		_rim = _outline_of(_paint if painting and tool != "open" else Regions.outline(recipe),size)
	var origin: Vector2 = on.to_screen(Vector2(at))
	var unit: Vector2 = on.to_screen(Vector2(at)+Vector2.ONE)-origin
	var shown := PackedVector2Array()
	shown.resize(_rim.size())
	for i: int in _rim.size(): shown[i] = origin+_rim[i]*unit
	if not shown.is_empty():
		on.draw_multiline(shown,on.SHADE,3.0)
		on.draw_multiline(shown,on.SKY,1.0)
	for w: Dictionary in recipe.ways:
		var line := PackedVector2Array()
		for p: Array in w.points: line.append(origin+Vector2(p[0],p[1])*unit)
		if line.size() > 1: on.draw_polyline(line,Color(on.SKY,0.35),float(w.width)*unit.x)
	if _line.size() > 1:
		var line := PackedVector2Array()
		for c: Vector2i in _line: line.append(on.to_screen(Vector2(c)))
		on.draw_polyline(line,on.MINT,2.0)
	for f: Array in recipe.focus: on.draw_arc(origin+Vector2(f[0],f[1])*unit,float(f[2])*unit.x,0.0,TAU,40,Color(on.GOLD,0.6),1.5)
	for s: Array in recipe.stirs: on.draw_arc(origin+Vector2(s[0],s[1])*unit,float(s[2])*unit.x,0.0,TAU,32,Color(on.MINT,0.6),1.5)
	if tool == "pick":
		for it: Dictionary in made.get("items",[]): if it.key == thing:
			on._frame(on._box(it.box),on.GOLD)
			if _by != Vector2i.ZERO: on._frame(on._box(Rect2i(it.box.position+_by,it.box.size)),on.MINT)
	for c: Array in _held: if c[0] == "play" and (c[1].x+c[1].y)%4 == 0: on.draw_rect(on._box(Rect2i(c[1],Vector2i.ONE)),Color(on.GOLD,0.35))


static func _outline_of(mask: PackedByteArray, size: Vector2i) -> PackedVector2Array:
	var out := PackedVector2Array()
	for y: int in size.y:
		var row := mask.find(1,y*size.x)
		var above := mask.find(1,maxi(0,(y-1)*size.x))
		if (row < 0 or row >= (y+1)*size.x) and (y == 0 or above < 0 or above >= y*size.x): continue
		for x: int in size.x:
			var v := mask[y*size.x+x]
			if v != (mask[y*size.x+x-1] if x > 0 else 0): out.append_array([Vector2(x,y),Vector2(x,y+1)])
			if v != (mask[(y-1)*size.x+x] if y > 0 else 0): out.append_array([Vector2(x,y),Vector2(x+1,y)])
			if v and x == size.x-1: out.append_array([Vector2(x+1,y),Vector2(x+1,y+1)])
			if v and y == size.y-1: out.append_array([Vector2(x,y+1),Vector2(x+1,y+1)])
	return out
