extends RefCounted

## The page the brushes are on. A stroke is drawn, looked at, changed by its numbers as often as
## wanted, and then placed on purpose. A placed stroke remembers how it was made, so it can be
## taken up again: what was changed by hand since stays, and what is pinned stays as it was.
const Brush = preload("res://scripts/worldsmith/brush.gd")
const Assembly = preload("res://scripts/worldsmith/assembly.gd")
const Groups = preload("res://scripts/worldsmith/groups.gd")
const PRESETS := "res://data/assemblies/brushes.json"
const QUICK := 45.0                 # ms: a stroke that took longer is redrawn when the hand rests

var smith: Control
var recipe := Brush.fresh("roots")
var made := {}                      # {"asset","at"} or {"error"}
var editing := ""                   # the piece being taken up again
var pinning := false
var pins := {}                      # cells that stay as they were drawn
var dragging := false
var _old := {}                      # the piece as it stood, with what the recipe laid
var _path: Array = []
var _cost := 0.0
var _waited := 0.0
var _stale := false
var _ui := {}
var _filling := false


func _init(owner: Control) -> void: smith = owner


func build(box: VBoxContainer) -> void:
	_ui.kind = smith._choice(box,[],func(i: int) -> void: choose(_ui.kind.get_item_metadata(i)),"Organic brushes look for the ground they grow on. Industrial ones keep a grid and even steps.")
	var ids := Brush.KINDS.keys()
	for family: String in ["Organic","Industrial"]:
		_ui.kind.add_separator(family)
		for id: String in ids:
			if Brush.KINDS[id][1] != family: continue
			_ui.kind.add_item(Brush.KINDS[id][0])
			_ui.kind.set_item_metadata(_ui.kind.item_count-1,id)
	_ui.plane = smith._choice(box,["Solid, on Play","Behind, rear architecture","Far behind, background"],func(i: int) -> void:
		recipe.plane = Brush.PLANES[i]
		redraw(),"Only what is on Play can be stood on, or break")
	_ui.about = smith._text(box,3)
	_ui.params = VBoxContainer.new()
	box.add_child(_ui.params)
	var line: HBoxContainer = smith._row(box)
	smith._button(line,"◂",func() -> void: reseed(-1),"The seed before. The same seed always grows the same.")
	_ui.seed = smith._value(line)
	smith._button(line,"▸",func() -> void: reseed(1),"The next seed")
	_ui.more = smith._button(line,"Show four",show_four,"Four other seeds side by side. Click one to take it.")
	_ui.four = GridContainer.new()
	_ui.four.columns = 2
	box.add_child(_ui.four)
	line = smith._row(box)
	_ui.pin = smith._button(line,"Pin parts",func() -> void:
		pinning = _ui.pin.button_pressed
		sync(),"Paint over what must stay as it is now. Everything else follows the seed and the numbers. Ctrl unpins.",true)
	_ui.again = smith._button(line,"Take up again",take_up,"Change the selected stroke. What you drew into it by hand stays.")
	line = smith._row(box)
	_ui.go = smith._button(line,"Place",smith.place_now,"Enter")
	_ui.go.modulate = smith.Overlay.MINT
	smith._button(line,"Drop it",clear,"Esc")
	_ui.kept = MenuButton.new()
	_ui.kept.text = "Recipes ▾"
	_ui.kept.flat = false
	_ui.kept.focus_mode = Control.FOCUS_NONE
	line.add_child(_ui.kept)
	_ui.kept.about_to_popup.connect(_fill_kept)
	_ui.kept.get_popup().index_pressed.connect(_use_kept)
	_ui.trouble = smith._text(box,3)
	choose(recipe.brush)


func choose(id: String) -> void:
	recipe = Brush.fresh(id)
	for i: int in _ui.kind.item_count: if _ui.kind.get_item_metadata(i) == id: _ui.kind.select(i)
	clear()
	_params()


func _params() -> void:
	_filling = true
	for child: Node in _ui.params.get_children():
		_ui.params.remove_child(child)
		child.queue_free()
	for row: Array in Brush.params(recipe.brush):
		var line: HBoxContainer = smith._row(_ui.params)
		var label: Label = smith.studio._label(line)
		label.text = row[1]
		label.custom_minimum_size.x = 74
		var slide := HSlider.new()
		slide.min_value = row[2]
		slide.max_value = row[3]
		slide.step = row[5]
		slide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slide.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slide.focus_mode = Control.FOCUS_NONE
		line.add_child(slide)
		var exact := SpinBox.new()
		exact.custom_minimum_size.x = 74
		line.add_child(exact)
		slide.share(exact)
		slide.value = recipe.params[row[0]]
		slide.value_changed.connect(func(v: float) -> void:
			if _filling: return
			recipe.params[row[0]] = v
			_later())
		_ui["p_"+row[0]] = slide
	_filling = false


func sync() -> void:
	var kind: Array = Brush.KINDS[recipe.brush]
	var plane := Brush.plane_of(recipe)
	_ui.plane.visible = kind[2] in ["bear","dress"]
	_ui.plane.select(Brush.PLANES.find(plane))
	_ui.about.text = {"tone":"Changes only the finish. ","open":"Opens what is there. "}.get(kind[2],"Solid. " if plane == "play" else "Behind Play, holds nothing. ")+kind[3]
	_ui.seed.text = "seed %d" % recipe.seed
	_ui.pin.set_pressed_no_signal(pinning)
	_ui.pin.disabled = made.is_empty() or made.has("error")
	_ui.more.disabled = recipe.path.is_empty()
	var row := _stroke_row()
	_ui.again.disabled = row.is_empty() or not editing.is_empty()
	_ui.go.text = "Place" if editing.is_empty() else "Change it"
	_ui.go.disabled = not smith.pinned or smith.found.is_empty() or not smith.found.conflicts.is_empty() or smith.wb.busy()
	var told := PackedStringArray()
	if made.has("error"): told.append(made.error)
	for clash: Dictionary in smith.found.get("conflicts",[]).slice(0,3): told.append("✕ "+clash.why)
	_ui.trouble.text = "\n".join(told)
	if made.is_empty(): smith.say("Draw a stroke. It is only looked at until you place it.")
	elif pinning: smith.say("Paint over what must stay. Ctrl unpins.")
	elif told.is_empty() and smith.pinned: smith.say("Change the numbers or the seed, or place it with Enter." if editing.is_empty() else "%d cells you changed by hand stay. Enter changes the rest." % _old.get("hand",0))


func reseed(by: int) -> void:
	recipe.seed = maxi(1,int(recipe.seed)+by)
	redraw()


func clear() -> void:
	made = {}
	recipe.path = []
	_path = []
	pins = {}
	pinning = false
	dragging = false
	_stale = false
	editing = ""
	_old = {}
	for child: Node in _ui.four.get_children(): child.queue_free()
	if smith.page == "brush":
		smith._let_go()
		sync()


func _later() -> void:
	_stale = true
	_waited = 0.0
	if _cost < QUICK: redraw()


func process(delta: float) -> void:
	_waited += delta
	if _stale and _waited > 0.12 and not dragging: redraw()


# ---- drawing ---------------------------------------------------------------------------------

func policy() -> Dictionary:
	var what: String = Brush.KINDS[recipe.brush][2]
	# A stroke that only tones or opens makes no thing of its own to carry away later.
	return {"overlap":"replace" if what in ["tone","open"] or not editing.is_empty() else "keep","rear":"replace","openings":true,"any_support":true,"surfaces":"keep","group":what in ["bear","dress"]}


func _sheets(id: String) -> Image: return smith.placement._image(id)
func _locks(id: String) -> Array: return smith.placement._locks(id)


func redraw() -> void:
	_stale = false
	if recipe.path.is_empty(): sync(); return
	var started := Time.get_ticks_usec()
	made = Brush.make(recipe,_sheets,_locks)
	if made.has("asset") and not _old.is_empty(): made = _with_hand(made)
	_cost = (Time.get_ticks_usec()-started)/1000.0
	if made.has("error"):
		smith.pinned = false
		smith.corner = smith.NOWHERE
		smith.piece = {}
		smith.found = {}
		sync()
		return
	_lay(made.asset)
	smith.policy = policy()
	smith.hold_one(made.asset)
	smith.pin_at(made.at)
	sync()


# What the recipe laid goes with it, so a later change can tell a hand's work from its own.
func _lay(asset: Dictionary) -> void:
	var laid := {}
	var size := Assembly.size_of(asset)
	for id: String in Brush.PLANES:
		var layer: Dictionary = asset.play if id == "play" else asset.rear.get(id,{})
		if layer.is_empty() or layer.cells.is_empty(): continue
		laid[id] = Marshalls.raw_to_base64(Assembly.raster({"cells":layer.cells,"carve":[]},size).to_byte_array().compress(FileAccess.COMPRESSION_DEFLATE))
	asset.recipe.laid = laid
	asset.recipe.size = [size.x,size.y]


static func laid_values(recipe_: Dictionary, id: String) -> PackedInt32Array:
	var size := Vector2i(int(recipe_.size[0]),int(recipe_.size[1]))
	if not recipe_.get("laid",{}).has(id) or size.x < 1 or size.y < 1 or size.x*size.y > Brush.MOST_AREA: return PackedInt32Array()
	return Marshalls.base64_to_raw(recipe_.laid[id]).decompress(size.x*size.y*4,FileAccess.COMPRESSION_DEFLATE).to_int32_array()


func _stroke_row() -> Dictionary:
	var held: Array = smith.parts_list.held()
	return held[0] if held.size() == 1 and held[0].get("recipe",{}).get("kind","") == "brush" else {}


## The chosen stroke in hand again, with its own numbers and path. The map is then seen as it is
## without it, so it grows on the ground and not on itself.
func take_up() -> bool:
	var row := _stroke_row()
	if row.is_empty(): return smith.say("Select a placed stroke first.",true)
	var why := Brush.problem(row.recipe)
	if not why.is_empty(): return smith.say(why,true)
	if not smith.pick_up(): return false
	why = smith._tethered()
	if not why.is_empty(): return smith.say(why,true)
	var was: Dictionary = row.recipe.duplicate(true)
	var at := Vector2i(int(row.area[0]),int(row.area[1]))
	var area: Rect2i = smith.selection.area
	# It may have been moved since it was drawn.
	var by := at-Vector2i(int(was.at[0]),int(was.at[1])) if was.has("at") else Vector2i.ZERO
	var now := {}
	var hand := 0
	for id: String in Brush.PLANES:
		var laid := laid_values(was,id)
		if laid.is_empty(): continue
		var size := Vector2i(int(was.size[0]),int(was.size[1]))
		var raw: PackedByteArray = smith.planes.bytes(id,Rect2i(at,size))
		for i: int in laid.size():
			if laid[i] < 0: continue
			var value := raw[i*3] | raw[i*3+1] << 8 | raw[i*3+2] << 16
			if value != laid[i]:
				now[[id,at+Vector2i(i%size.x,i/size.x)]] = value
				hand += 1
	_old = {"now":now,"hand":hand,"asset":smith.draft.duplicate(true),"at":area.position}
	editing = row.id
	pins = {}
	recipe = {"kind":"brush","brush":was.brush,"version":1,"seed":int(was.seed),"params":was.params,"path":was.path.map(func(p: Array) -> Array: return [p[0]+by.x,p[1]+by.y,p[2]])}
	if was.has("plane"): recipe.plane = was.plane
	smith.lifted = {"asset":smith.draft.duplicate(true),"area":area,"fence":smith.placement.fence(),"gone":false,"pieces":smith.pieces.ids.duplicate(),"whole":smith.pieces.whole,"instead":true}
	smith.placement.lift(smith.lifted.asset,area,smith.lifted.pieces)
	for i: int in _ui.kind.item_count: if _ui.kind.get_item_metadata(i) == recipe.brush: _ui.kind.select(i)
	_params()
	redraw()
	return true


# The new growth, with the hand's work over it and the pinned parts as they were.
func _with_hand(next: Dictionary) -> Dictionary:
	var keep := {}
	var size_ := Assembly.size_of(_old.asset)
	if not pins.is_empty():
		for id: String in Brush.PLANES:
			var cells := Assembly.raster(_old.asset.play if id == "play" else _old.asset.rear.get(id,{"cells":[],"carve":[]}),size_)
			for c: Vector2i in pins:
				var q: Vector2i = c-_old.at
				keep[[id,c]] = maxi(0,cells[q.y*size_.x+q.x]) if Rect2i(Vector2i.ZERO,size_).has_point(q) else 0
	keep.merge(_old.now,true)
	if keep.is_empty(): return next
	var area := Rect2i(next.at,Assembly.size_of(next.asset))
	for key: Array in keep: if keep[key] > 0: area = area.merge(Rect2i(key[1],Vector2i.ONE))
	var out := Assembly.fresh(next.asset.title,area.size)
	for key: String in ["category","tags","provenance","recipe"]: out[key] = next.asset[key]
	out.origin = [area.size.x/2,area.size.y/2]
	for id: String in Brush.PLANES:
		var was: Dictionary = next.asset.play if id == "play" else next.asset.rear.get(id,{"cells":[],"carve":[]})
		var cells := PackedInt32Array()
		cells.resize(area.get_area())
		var by: Vector2i = next.at-area.position
		for box: Array in was.cells: for y: int in range(box[1],box[1]+box[3]): for x: int in range(box[0],box[0]+box[2]): cells[(y+by.y)*area.size.x+x+by.x] = box[4]
		for key: Array in keep:
			if key[0] != id or not area.has_point(key[1]): continue
			cells[(key[1].y-area.position.y)*area.size.x+key[1].x-area.position.x] = keep[key]
		var rows: Array = Brush.Foundry.pack(cells,area.size)
		if id == "play": out.play = {"cells":rows,"carve":was.carve.map(func(b: Array) -> Array: return [b[0]+by.x,b[1]+by.y,b[2],b[3]])}
		elif not rows.is_empty(): out.rear[id] = {"cells":rows,"carve":[],"depth":0.45 if id == "background" else 0.0,"opacity":1.0}
	if out.play.cells.is_empty() and out.rear.is_empty(): return {"error":"Nothing is left of it."}
	return {"asset":Assembly.canonical(out),"at":area.position}


func input(event: InputEventMouse, cell: Vector2i) -> bool:
	if event is InputEventMouseMotion:
		if not dragging or cell.x < 0: return true
		if pinning: _pin(cell,event.ctrl_pressed); return true
		var last: Array = _path[-1]
		if Vector2(last[0]-cell.x,last[1]-cell.y).length() < 3.0: return true
		# A pen presses. A mouse does not, and then the numbers say how thick it is.
		_path.append([cell.x,cell.y,clampf(event.pressure,0.0,1.0) if event.pressure > 0.0 else 1.0])
		if _path.size() > Brush.MOST_PATH: _path = range(0,_path.size(),2).map(func(i: int) -> Array: return _path[i])
		recipe.path = _path.duplicate()
		if _cost < QUICK: redraw()
		return true
	if event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed: clear()
		return true
	if event.pressed:
		if cell.x < 0: return true
		dragging = true
		if pinning: _pin(cell,event.ctrl_pressed); return true
		if not editing.is_empty(): clear()
		smith.pinned = false
		pins = {}
		_path = [[cell.x,cell.y,1.0]]
		recipe.path = _path.duplicate()
		return true
	if not dragging: return true
	dragging = false
	if pinning: redraw(); return true
	redraw()
	return true


func _pin(cell: Vector2i, off: bool) -> void:
	if _old.is_empty() and made.has("asset"): _old = {"now":{},"hand":0,"asset":made.asset.duplicate(true),"at":made.at}
	var r: int = smith.mask_size
	for y: int in range(-r,r+1): for x: int in range(-r,r+1):
		if x*x+y*y > r*r: continue
		if off: pins.erase(cell+Vector2i(x,y))
		else: pins[cell+Vector2i(x,y)] = true


## Just before it goes in: where it was made, so a later move can be told from a later change.
func sealed() -> void:
	if smith.piece.has("recipe"): smith.piece.recipe.at = [smith.corner.x,smith.corner.y]


# ---- others ----------------------------------------------------------------------------------

func others() -> Array:
	var out := []
	for n: int in 4:
		var other := recipe.duplicate(true)
		other.seed = int(recipe.seed)+n+1
		out.append([other.seed,Brush.make(other,_sheets,_locks)])
	return out


func show_four() -> void:
	for child: Node in _ui.four.get_children():
		_ui.four.remove_child(child)
		child.queue_free()
	for row: Array in others():
		if row[1].has("error"): continue
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.icon = ImageTexture.create_from_image(Assembly.picture(row[1].asset,120))
		button.expand_icon = true
		button.custom_minimum_size = Vector2(118,72)
		button.tooltip_text = "Seed %d" % row[0]
		button.pressed.connect(func() -> void:
			recipe.seed = row[0]
			redraw())
		_ui.four.add_child(button)


# ---- kept recipes ----------------------------------------------------------------------------

static func bundled() -> Dictionary:
	var got: Variant = JSON.parse_string(FileAccess.get_file_as_string(PRESETS)) if FileAccess.file_exists(PRESETS) else null
	return got if got is Dictionary else {}


func _fill_kept() -> void:
	var menu: PopupMenu = _ui.kept.get_popup()
	menu.clear()
	menu.add_item("Keep these numbers…")
	for name_: String in smith.library.recipes(): menu.add_item(name_)
	menu.add_separator("Came with the kits")
	for name_: String in bundled(): menu.add_item(name_)


func _use_kept(i: int) -> void:
	var name_: String = _ui.kept.get_popup().get_item_text(i)
	if i == 0:
		smith._name_dialog("",func(title: String) -> void: if not title.is_empty(): smith.library.keep_recipe(title,{"brush":recipe.brush,"seed":recipe.seed,"params":recipe.params.duplicate()}.merged({"plane":recipe.plane} if recipe.has("plane") else {})))
		return
	use(smith.library.recipes().get(name_,bundled().get(name_,{})))


func use(kept: Dictionary) -> bool:
	var next := recipe.duplicate(true)
	next.merge({"brush":kept.get("brush",""),"seed":int(kept.get("seed",1)),"params":{}},true)
	if not Brush.KINDS.has(next.brush): return smith.say("That recipe is not one this build knows.",true)
	next.erase("plane")
	if kept.has("plane"): next.plane = kept.plane
	next.params = Brush.fresh(next.brush).params
	next.params.merge(kept.get("params",{}),true)
	var why := Brush.problem(next)
	if not why.is_empty(): return smith.say(why,true)
	recipe = next
	for k: int in _ui.kind.item_count: if _ui.kind.get_item_metadata(k) == recipe.brush: _ui.kind.select(k)
	_params()
	redraw()
	return true
