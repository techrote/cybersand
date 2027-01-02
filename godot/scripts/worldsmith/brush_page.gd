extends RefCounted

## The page the brushes are on. A stroke is drawn, looked at, changed by its numbers as often as
## wanted, and then placed on purpose. A placed stroke remembers how it was made, so it can be
## taken up again: what was changed by hand since stays, and what is pinned stays as it was.
const Brush = preload("res://scripts/worldsmith/brush.gd")
const Assembly = preload("res://scripts/worldsmith/assembly.gd")
const Groups = preload("res://scripts/worldsmith/groups.gd")
const Marks = preload("res://scripts/worldsmith/marks.gd")
const CurveView = preload("res://scripts/worldsmith/curve_view.gd")
const PRESETS := "res://data/assemblies/brushes.json"
const QUICK := 45.0                 # ms: a stroke that took longer is redrawn when the hand rests

var smith: Control
var recipe := Brush.fresh("roots")
var made := {}                      # {"asset","at"} or {"error"}
var editing := ""                   # the piece being taken up again
var pinning := false
var clearing := false                # painting places to keep clear
var bending := false                 # the line itself in hand
var axis := ""                       # what the studio varies: "" the seed, else a number
var kept: Array = []                 # variants kept beside each other, up to two: [recipe, thumbnail]
var _node := -1
var _nodes: Array = []
var _bent: Array = []
var pins := {}                      # cells that stay as they were drawn
var dragging := false
var stance := {}                    # how a stroke taken up again stands, against how it was drawn
var _old := {}                      # the piece as it stood, with what the recipe laid
var _view: RefCounted                # the map without the mark that is being changed
var _path: Array = []
var _cost := 0.0
var _waited := 0.0
var _stale := false
var _ui := {}
var _filling := false
var _along := "width"               # which number the curve on the page is for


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
	_ui.plane = smith._choice(box,["Solid, on Play","Behind, rear architecture","Far behind, background","In between, middle distance"],func(i: int) -> void:
		recipe.plane = Brush.PLANES[i]
		redraw(),"Only what is on Play can be stood on, or break")
	_ui.about = smith._text(box,3)
	_ui.params = VBoxContainer.new()
	box.add_child(_ui.params)
	_ui.quick = smith._choice(box,["Even along it"]+Brush.SHAPES.keys().slice(1),func(i: int) -> void:
		var mine := curved()
		if not mine.is_empty(): shape(mine[0],Brush.SHAPES.keys()[i]),"How it goes from one end to the other. Expert shows the curve itself, for every number that can have one.")
	_ui.deep = VBoxContainer.new()
	box.add_child(_ui.deep)
	var line: HBoxContainer = smith._row(box)
	smith._button(line,"◂",func() -> void: reseed(-1),"The seed before. The same seed always grows the same.")
	_ui.seed = smith._value(line)
	smith._button(line,"▸",func() -> void: reseed(1),"The next seed")
	_ui.more = smith._button(line,"Six…",show_four,"Six others side by side, by seed or along one number. Click one to take it, right-click to keep it beside.")
	_ui.axis = smith._choice(box,["Vary the seed"],func(i: int) -> void:
		axis = "" if i == 0 else Brush.params(recipe.brush)[i-1][0]
		if _ui.four.get_child_count() > 0: show_four(),"What the variants differ in")
	_ui.four = GridContainer.new()
	_ui.four.columns = 3
	box.add_child(_ui.four)
	_ui.kept_row = smith._row(box)
	_ui.blend = HSlider.new()
	_ui.blend.min_value = 0.0
	_ui.blend.max_value = 1.0
	_ui.blend.step = 0.05
	_ui.blend.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ui.blend.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_ui.blend.focus_mode = Control.FOCUS_NONE
	_ui.blend.tooltip_text = "From the first kept variant to the second, number by number"
	_ui.blend.value_changed.connect(func(v: float) -> void: if not _filling: blend(v))
	_ui.blend.hide()
	_ui.kept_row.add_child(_ui.blend)
	line = smith._row(box)
	_ui.bend = smith._button(line,"Bend line",func() -> void:
		_mode("bending",_ui.bend.button_pressed),"Pull the line of the stroke. What is near the handle comes along.",true)
	_ui.clear = smith._button(line,"Keep clear",func() -> void:
		_mode("clearing",_ui.clear.button_pressed),"Paint places this stroke must leave open, such as a way through. Ctrl takes them off again.",true)
	line = smith._row(box)
	_ui.pin = smith._button(line,"Pin parts",func() -> void:
		_mode("pinning",_ui.pin.button_pressed),"Paint over what must stay as it is now. Everything else follows the seed and the numbers. Ctrl unpins.",true)
	_ui.again = smith._button(line,"Take up again",take_up,"Change the selected stroke. What you drew into it by hand stays.")
	_ui.regrow = smith._button(line,"Grow for here",regrow,"It was turned after it was drawn, and keeps the way it was drawn. This lets it grow for the way it stands: strands hang down again, moss lies on top.")
	line = smith._row(box)
	_ui.go = smith._button(line,"Place",smith.place_now,"Enter")
	_ui.go.modulate = smith.Overlay.MINT
	smith._button(line,"Drop it",clear,"Esc")
	_ui.shelve = smith._button(line,"Shelve…",func() -> void: smith.shelve(),"Keep this variant on the shelf as a piece, without placing it")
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
		if not recipe.params.has(row[0]): recipe.params[row[0]] = row[4]
		slide.value = recipe.params[row[0]]
		slide.value_changed.connect(func(v: float) -> void:
			if _filling: return
			recipe.params[row[0]] = v
			_later())
		_ui["p_"+row[0]] = slide
	_ui.axis.clear()
	_ui.axis.add_item("Vary the seed")
	for row: Array in Brush.params(recipe.brush): _ui.axis.add_item("Vary "+str(row[1]).to_lower())
	axis = ""
	_deep()
	_filling = false


# For those who want more: numbers that change along the stroke, and further layers on it.
func _deep() -> void:
	for child: Node in _ui.deep.get_children():
		_ui.deep.remove_child(child)
		child.queue_free()
	if not smith.expert: return
	var mine := curved()
	if not mine.is_empty():
		smith.studio._title(_ui.deep,"Along the stroke")
		var line: HBoxContainer = smith._row(_ui.deep)
		if _along not in mine: _along = mine[0]
		_ui.along = smith._choice(line,mine.map(func(k: String) -> String: return label_of(k)+(" •" if has_curve(k) else "")),func(i: int) -> void:
			_along = mine[i]
			_deep(),"Which number the curve is for. A dot marks those that have one.")
		_ui.along.select(mine.find(_along))
		_ui.shape = smith._choice(line,["Shape…"]+Brush.SHAPES.keys(),func(i: int) -> void:
			if i > 0: shape(_along,Brush.SHAPES.keys()[i-1])
			_deep(),"Begin from one of these, and pull its points")
		_ui.curve = CurveView.new()
		_ui.curve.put(curve_of(_along))
		_ui.curve.changed.connect(func(points: Array) -> void: bend_curve(_along,points))
		_ui.deep.add_child(_ui.curve)
	if Brush.KINDS[recipe.brush][2] in ["tone","open"]: return
	smith.studio._title(_ui.deep,"On top of it")
	var also: Array = recipe.get("also",[])
	for i: int in also.size():
		var line: HBoxContainer = smith._row(_ui.deep)
		var label: Label = smith.studio._label(line)
		label.text = Brush.KINDS[also[i].brush][0]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.size_flags_stretch_ratio = 3.0
		smith._button(line,"▸",func() -> void:
			recipe.also[i].seed = int(recipe.also[i].seed)+1
			redraw(),"Another seed for this layer")
		smith._button(line,"✕",func() -> void:
			recipe.also.remove_at(i)
			_deep()
			redraw(),"Leave this layer out")
	if also.size() < Brush.MOST_ALSO:
		var ids: Array = Brush.KINDS.keys().filter(func(id: String) -> bool: return Brush.KINDS[id][2] in ["bear","dress","tone"] and id != recipe.brush)
		smith._choice(_ui.deep,["Add a layer…"]+ids.map(func(id: String) -> String: return Brush.KINDS[id][0]),func(i: int) -> void: if i > 0: add_layer(ids[i-1]),"It finds what this stroke draws as its ground: moss on it, strands under it, rust over it")


## The numbers of this brush that may change along it, and its finish.
func curved() -> Array: return Brush.CURVED.get(recipe.brush,[])+([] if Brush.KINDS[recipe.brush][2] in ["tone","open"] else [Brush.SHADE])


func label_of(key: String) -> String:
	if key == Brush.SHADE: return "Light and dark"
	for row: Array in Brush.params(recipe.brush): if row[0] == key: return row[1]
	return key.capitalize()


func has_curve(key: String) -> bool: return recipe.get("curves",{}).has(key) or recipe.get("ramps",{}).has(key)


## The curve of a number. An older ramp reads as the three points it is.
func curve_of(key: String) -> Array:
	if recipe.get("curves",{}).has(key): return recipe.curves[key]
	if recipe.get("ramps",{}).has(key): return [[0.0,recipe.ramps[key][0]],[0.5,recipe.ramps[key][1]],[1.0,recipe.ramps[key][2]]]
	return [[0.0,1.0],[1.0,1.0]]


func bend_curve(key: String, points: Array) -> void:
	if not recipe.has("curves"): recipe["curves"] = {}
	recipe.curves[key] = points
	# What was a ramp is a curve from now on, and only since a hand touched it.
	if recipe.has("ramps"):
		recipe.ramps.erase(key)
		if recipe.ramps.is_empty(): recipe.erase("ramps")
	if points.all(func(p: Array) -> bool: return is_equal_approx(p[1],1.0)): recipe.curves.erase(key)
	if recipe.curves.is_empty(): recipe.erase("curves")
	_later()


func shape(key: String, name_: String) -> void: bend_curve(key,Brush.SHAPES[name_].duplicate(true))


func ramp(key: String, k: int, v: float) -> void:
	if not recipe.has("ramps"): recipe.ramps = {}
	if not recipe.ramps.has(key): recipe.ramps[key] = [1.0,1.0,1.0]
	recipe.ramps[key][k] = v
	if recipe.ramps[key] == [1.0,1.0,1.0]: recipe.ramps.erase(key)
	if recipe.ramps.is_empty(): recipe.erase("ramps")
	_later()


func add_layer(id: String) -> bool:
	if not recipe.has("also"): recipe.also = []
	if recipe.also.size() >= Brush.MOST_ALSO: return false
	recipe.also.append({"brush":id,"params":Brush.fresh(id).params,"seed":int(recipe.seed)})
	_deep()
	redraw()
	return true


func _mode(name_: String, on: bool) -> void:
	for other: String in ["pinning","clearing","bending"]: set(other,on and other == name_)
	sync()


func sync() -> void:
	var kind: Array = Brush.KINDS[recipe.brush]
	var plane := Brush.plane_of(recipe)
	_ui.plane.visible = kind[2] in ["bear","dress"]
	_ui.plane.select(Brush.PLANES.find(plane))
	_ui.quick.visible = not smith.expert and not curved().is_empty()
	var now_ := curve_of(curved()[0]) if not curved().is_empty() else []
	_ui.quick.select(maxi(0,Brush.SHAPES.values().find(now_)))
	_ui.about.text = {"tone":"Changes only the finish. ","open":"Opens what is there. "}.get(kind[2],"Solid. " if plane == "play" else "Behind Play, holds nothing. ")+kind[3]
	_ui.seed.text = "seed %d" % recipe.seed
	_ui.pin.set_pressed_no_signal(pinning)
	_ui.pin.disabled = made.is_empty() or made.has("error") or marking()
	_ui.bend.set_pressed_no_signal(bending)
	_ui.clear.set_pressed_no_signal(clearing)
	_ui.bend.disabled = recipe.path.size() < 3
	_ui.clear.disabled = recipe.path.is_empty()
	_ui.axis.visible = not recipe.path.is_empty()
	_ui.kept_row.visible = not kept.is_empty()
	_ui.more.disabled = recipe.path.is_empty()
	_ui.shelve.disabled = not smith.pinned
	var row := _stroke_row()
	_ui.again.disabled = row.is_empty() or not editing.is_empty()
	_ui.regrow.visible = stance.get("turns",0) != 0 or stance.get("mirror",false)
	_ui.go.text = "Place" if editing.is_empty() else "Change it"
	_ui.go.disabled = not smith.pinned or smith.found.is_empty() or not smith.found.conflicts.is_empty() or smith.wb.busy()
	var told := PackedStringArray()
	if made.has("error"): told.append(made.error)
	for clash: Dictionary in smith.found.get("conflicts",[]).slice(0,3): told.append("✕ "+clash.why)
	_ui.trouble.text = "\n".join(told)
	if made.is_empty(): smith.say("Draw a stroke. It is only looked at until you place it.")
	elif pinning: smith.say("Paint over what must stay. Ctrl unpins.")
	elif clearing: smith.say("Paint what it must leave open. Ctrl takes that off.")
	elif bending: smith.say("Pull a handle. What is near it comes along.")
	elif told.is_empty() and smith.pinned: smith.say("Change the numbers or the seed, or place it with Enter." if editing.is_empty() else _standing())


func _standing() -> String:
	var out := PackedStringArray()
	if int(_old.get("other",0)) > 0: out.append("The ground here is not what it grew on: %d cells come out otherwise. Esc leaves it as it is." % _old.other)
	if int(_old.get("hand",0)) > 0: out.append("%d cells that changed since it was drawn stay. Enter changes the rest." % _old.hand)
	return " ".join(out) if not out.is_empty() else "As it was drawn. Enter changes it."


func reseed(by: int) -> void:
	recipe.seed = maxi(1,int(recipe.seed)+by)
	redraw()


func clear() -> void:
	made = {}
	recipe.path = []
	_path = []
	pins = {}
	pinning = false
	clearing = false
	bending = false
	_node = -1
	dragging = false
	_stale = false
	editing = ""
	stance = {}
	_view = null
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
	# A stroke that only tones or opens makes no thing of its own. It is remembered as a mark.
	return {"overlap":"replace" if what in ["tone","open","bore"] or not editing.is_empty() else "keep","rear":"replace","openings":true,"any_support":true,"surfaces":"keep","group":what in ["bear","dress","bore"],"mark":marking()}


func marking() -> bool: return Brush.KINDS[recipe.brush][2] in ["tone","open"]


func _sheets(id: String) -> Image: return _view.image(id) if _view != null and _view.sheets.has(id) else smith.placement._image(id)
func _locks(id: String) -> Array: return smith.placement._locks(id)


func redraw() -> void:
	_stale = false
	if recipe.path.is_empty(): sync(); return
	var started := Time.get_ticks_usec()
	made = _grown(recipe)
	if made.has("asset") and not _old.is_empty(): made = _over(made) if marking() else _with_hand(made)
	_cost = (Time.get_ticks_usec()-started)/1000.0
	if made.has("error"):
		smith.pinned = false
		smith.corner = smith.NOWHERE
		smith.piece = {}
		smith.found = {}
		sync()
		return
	smith.policy = policy()
	smith.hold_one(made.asset)
	smith.pin_at(made.at)
	sync()


## The stroke as it would stand, in its own colours, with what the recipe itself laid kept in it.
func _grown(recipe_: Dictionary) -> Dictionary:
	var out := Brush.make(recipe_,_sheets,_locks,stance)
	if out.has("error") or Brush.KINDS[recipe_.brush][2] in ["tone","open"]: return Brush.stand(out,stance)
	out.asset = smith.Palettes.dressed(out.asset,recipe_.get("paint",{}))
	lay(out.asset,out.at)
	return Brush.stand(out,stance)


# What the recipe laid goes with it, so a later change can tell a hand's work from its own. And
# where that was: from there it finds its way to wherever, and however turned, it stands later.
static func lay(asset: Dictionary, at: Vector2i) -> void:
	var laid := {}
	var size := Assembly.size_of(asset)
	for id: String in Brush.PLANES:
		var layer: Dictionary = asset.play if id == "play" else asset.rear.get(id,{})
		if layer.is_empty() or layer.cells.is_empty(): continue
		laid[id] = Marshalls.raw_to_base64(Assembly.raster({"cells":layer.cells,"carve":[]},size).to_byte_array().compress(FileAccess.COMPRESSION_DEFLATE))
	asset.recipe.laid = laid
	asset.recipe.size = [size.x,size.y]
	asset.recipe.at = [at.x,at.y]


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
	if Marks.is_mark(row): return _take_mark(row)
	if not smith.take_down(): return false
	var was: Dictionary = row.recipe.duplicate(true)
	var area: Rect2i = smith.selection.area
	# It may have been moved or turned since it was drawn.
	stance = Brush.stance_of(was,Vector2i(int(row.area[0]),int(row.area[1]))+(Vector2i(int(was.off[0]),int(was.off[1])) if was.has("off") else Vector2i.ZERO))
	var now := {}
	var hand := 0
	for id: String in Brush.PLANES:
		var laid := laid_values(was,id)
		if laid.is_empty(): continue
		var size := Vector2i(int(was.size[0]),int(was.size[1]))
		var own := Rect2i(Vector2i(int(was.at[0]),int(was.at[1])),size)
		var there := Brush.box_by(Brush.outward,stance,own)
		var raw: PackedByteArray = smith.planes.bytes(id,there)
		for i: int in laid.size():
			if laid[i] < 0: continue
			var c := Vector2i(Brush.outward(stance,Vector2(own.position+Vector2i(i%size.x,i/size.x))))
			var n: int = ((c.y-there.position.y)*there.size.x+c.x-there.position.x)*3
			var value := raw[n] | raw[n+1] << 8 | raw[n+2] << 16
			if value != laid[i]:
				now[[id,c]] = value
				hand += 1
	_old = {"now":now,"hand":hand,"asset":smith.draft.duplicate(true),"at":area.position}
	editing = row.id
	pins = {}
	recipe = {"kind":"brush","brush":was.brush,"version":1,"seed":int(was.seed),"params":was.params,"path":was.path}
	for key: String in ["plane","ramps","curves","also","paint","avoid","map","joint"]: if was.has(key): recipe[key] = was[key].duplicate(true) if was[key] is Array or was[key] is Dictionary else was[key]
	smith.placement.lift(smith.lifted.asset,area,smith.lifted.pieces)
	for i: int in _ui.kind.item_count: if _ui.kind.get_item_metadata(i) == recipe.brush: _ui.kind.select(i)
	_params()
	redraw()
	# The same numbers on the same ground give the same cells. Where they do not, the ground is another.
	if made.has("asset") and was.has("laid"):
		var other := 0
		var a := Rect2i(Vector2i(int(was.at[0]),int(was.at[1])),Vector2i(int(was.size[0]),int(was.size[1])))
		var b := Rect2i(Vector2i(int(made.asset.recipe.at[0]),int(made.asset.recipe.at[1])),Vector2i(int(made.asset.recipe.size[0]),int(made.asset.recipe.size[1])))
		for id: String in Brush.PLANES:
			var x := laid_values(was,id)
			var y := laid_values(made.asset.recipe,id)
			for i: int in x.size():
				var c := a.position+Vector2i(i%a.size.x,i/a.size.x)-b.position
				var v: int = y[c.y*b.size.x+c.x] if not y.is_empty() and Rect2i(Vector2i.ZERO,b.size).has_point(c) else -1
				if maxi(0,x[i]) != maxi(0,v): other += 1
			for i: int in y.size(): if y[i] > 0 and (x.is_empty() or not a.has_point(b.position+Vector2i(i%b.size.x,i/b.size.x))): other += 1
		_old.other = other
		sync()
	elif made.has("error"):
		made.error += " It grew on something that is not here." if was.has("laid") else ""
		sync()
	return true


## Turned since it was drawn, a stroke still grows the way it was drawn: a strand that hung goes
## on sideways. This lets it grow for the way it stands: down is down again.
func regrow() -> void:
	if stance.is_empty() or recipe.path.is_empty(): return
	var turned := func(p: Array) -> Array:
		var q := Brush.outward(stance,Vector2(p[0],p[1]))
		return [q.x,q.y,p[2]]
	recipe.path = recipe.path.map(turned)
	if recipe.has("avoid"): recipe.avoid = recipe.avoid.map(turned)
	for key: String in ["map","joint"]: recipe.erase(key)
	stance = {}
	_old.other = 0
	redraw()
	if made.has("error"): return
	smith.say("It grows for the way it stands now. Enter changes it, Esc leaves it as it is.")


## A tone or an opening in hand again. The map is then seen without it, wherever it still shows.
func _take_mark(row: Dictionary) -> bool:
	if not Marks.sound(row.recipe): return smith.say("What this stroke changed can no longer be read.",true)
	smith._let_go()
	var was: Dictionary = row.recipe.duplicate(true)
	stance = Brush.stance_of(was,Groups.rect(row).position)
	_view = Marks.View.new(smith.planes)
	var got := Marks.lifted(row,smith.planes)
	for id: String in got.back: _view.put(id,Groups.rect(row),got.back[id])
	_old = {"now":{},"hand":got.kept,"area":Groups.rect(row),"back":got.back,"held":got.held}
	editing = row.id
	pins = {}
	recipe = was
	for key: String in ["at","size","laid","under","frame"]: recipe.erase(key)
	for i: int in _ui.kind.item_count: if _ui.kind.get_item_metadata(i) == recipe.brush: _ui.kind.select(i)
	_params()
	redraw()
	return true


# The new mark, and what the old one gives back where the new one does not go. Cells that somebody
# has changed since are left alone, and are no longer part of it.
func _over(next: Dictionary) -> Dictionary:
	var box := Rect2i(next.at,Assembly.size_of(next.asset))
	var row := {"area":[box.position.x,box.position.y,box.size.x,box.size.y],"recipe":next.asset.recipe}
	var got := Marks.standing(row)
	var old: Rect2i = _old.area
	var area := box.merge(old)
	var values := {}
	for id: String in Marks.LAYERS:
		if not got.has(id) and not _old.back.has(id): continue
		var all := PackedInt32Array()
		all.resize(area.get_area())
		all.fill(Marks.NONE)
		if _old.back.has(id): for i: int in _old.back[id].size(): all[(old.position.y-area.position.y+i/old.size.x)*area.size.x+old.position.x-area.position.x+i%old.size.x] = _old.back[id][i]
		if got.has(id):
			var laid: PackedInt32Array = got[id].laid
			var held: PackedByteArray = _old.held.get(id,PackedByteArray())
			var lost := false
			for i: int in laid.size():
				if laid[i] == Marks.NONE: continue
				var c := box.position+Vector2i(i%box.size.x,i/box.size.x)
				if not held.is_empty() and old.has_point(c) and held[(c.y-old.position.y)*old.size.x+c.x-old.position.x]:
					laid[i] = Marks.NONE
					lost = true
				else: all[(c.y-area.position.y)*area.size.x+c.x-area.position.x] = laid[i]
			if lost: Marks._write(row,id,"laid",laid)
		values[id] = all
	var out := Marks.as_asset(next.asset.title,area,values)
	if out.is_empty(): return {"error":"Nothing is left that it may change."}
	out.asset.recipe = row.recipe
	out.asset.recipe.off = [box.position.x-out.at.x,box.position.y-out.at.y]
	for key: String in ["category","tags","provenance"]: out.asset[key] = next.asset[key]
	return out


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
	for key: String in ["category","tags","provenance","recipe","structures","sockets"]: out[key] = next.asset[key].duplicate(true) if not next.asset[key] is String else next.asset[key]
	var moved: Vector2i = next.at-area.position
	if moved != Vector2i.ZERO:
		out.recipe.off = [moved.x,moved.y]
		for zone: Dictionary in out.structures.regions: zone.box = [zone.box[0]+moved.x,zone.box[1]+moved.y,zone.box[2],zone.box[3]]
		for socket: Dictionary in out.sockets: socket.at = [socket.at[0]+moved.x,socket.at[1]+moved.y]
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
		elif not rows.is_empty(): out.rear[id] = {"cells":rows,"carve":[],"depth":Brush.FAR[id],"opacity":1.0}
	if out.play.cells.is_empty() and out.rear.is_empty(): return {"error":"Nothing is left of it."}
	return {"asset":Assembly.canonical(out),"at":area.position}


func input(event: InputEventMouse, cell: Vector2i) -> bool:
	if event is InputEventMouseMotion:
		if not dragging or cell.x < 0: return true
		if pinning: _pin(cell,event.ctrl_pressed); return true
		if clearing: _keep_clear(cell,event.ctrl_pressed); return true
		if bending:
			if _node >= 0: _pull(cell)
			return true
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
		if clearing: _keep_clear(cell,event.ctrl_pressed); return true
		if bending:
			_node = node_at(cell)
			_bent = recipe.path.duplicate(true)
			return true
		if not editing.is_empty(): clear()
		smith.pinned = false
		pins = {}
		recipe.erase("joint")
		_path = [_met(cell)]
		_join("start")
		recipe.path = _path.duplicate()
		return true
	if not dragging: return true
	dragging = false
	if pinning or clearing or bending:
		_node = -1
		redraw()
		return true
	if _path.size() > 2:
		_path[-1] = _met(Vector2i(int(_path[-1][0]),int(_path[-1][1])))
		_join("end")
		recipe.path = _path.duplicate()
	redraw()
	return true


# A drawn run that begins or ends by an open socket is drawn to it exactly, and takes its width.
func _met(cell: Vector2i) -> Array:
	if Brush.KINDS[recipe.brush][2] != "bore" or not smith.joining: return [cell.x,cell.y,1.0]
	var best := {}
	var near := 20.0
	for socket: Dictionary in smith.placement.sockets_here():
		var far := Vector2(int(socket.at[0])-cell.x,int(socket.at[1])-cell.y).length()
		if socket.kind != "pipe" or socket.has("join") or far >= near: continue
		near = far
		best = socket
	if best.is_empty(): return [cell.x,cell.y,1.0]
	var span := float(best.get("span",recipe.params.width))
	if recipe.path.size() < 2 and _ui.has("p_width"): _ui.p_width.value = span
	var step := Assembly.step(best.facing)
	var across := Vector2(absi(step.y),absi(step.x))
	var p := Vector2(int(best.at[0]),int(best.at[1]))+across*0.5+(Vector2(step)*0.5)
	return [p.x,p.y,1.0]


# What a stroke may lead out of, or into, and what of it is open.
const INTO := {"roots":["roots","arch"],"passage":["passage","cavity"],"pipe":["pipe"],"cavity":["passage"]}

## The stroke already there that this end of the new one is on: it then begins in the middle of
## that one, as a branch does, and no wall is built across an open way.
func _join(end: String) -> void:
	if not INTO.has(recipe.brush) or not smith.joining: return
	var tip: Array = _path[0 if end == "start" else -1]
	var here := Vector2(tip[0],tip[1])
	var best := {}
	var near := 1e9
	for row: Dictionary in Groups.of(smith.wb.applied):
		var other: Dictionary = row.get("recipe",{})
		if other.get("kind","") != "brush" or other.brush not in INTO[recipe.brush] or row.id == editing or not Groups.rect(row).grow(10).has_point(Vector2i(here)): continue
		var stands := Brush.stance_of(other,Groups.rect(row).position+(Vector2i(int(other.off[0]),int(other.off[1])) if other.has("off") else Vector2i.ZERO))
		for i: int in other.path.size():
			var p := Brush.outward(stands,Vector2(other.path[i][0],other.path[i][1]))
			var half := float(other.params.get("width",20.0))*0.5
			var far := p.distance_to(here)
			if far > half+9.0 or far-half >= near: continue
			near = far-half
			var a := Brush.outward(stands,Vector2(other.path[maxi(0,i-2)][0],other.path[maxi(0,i-2)][1]))
			var b := Brush.outward(stands,Vector2(other.path[mini(other.path.size()-1,i+2)][0],other.path[mini(other.path.size()-1,i+2)][1]))
			var hollow: bool = other.brush == "cavity"
			best = {"at":[p.x,p.y],"way":[0.0,0.0] if hollow else [(b-a).normalized().x,(b-a).normalized().y],"half":half*(float(other.params.get("flat",1.0))*0.85 if hollow else 1.0),"bore":other.brush in ["passage","pipe","cavity"],"title":row.title}
	if best.is_empty(): return
	var title: String = best.title
	best.erase("title")
	if best.bore and recipe.brush != "cavity" or not best.bore: _path[0 if end == "start" else -1] = [best.at[0],best.at[1],1.0]
	if not recipe.has("joint"): recipe["joint"] = {}
	recipe.joint[end] = best
	smith.say("%s in “%s”." % ["Begins" if end == "start" else "Ends",title])


# ---- the line --------------------------------------------------------------------------------

## Handles along the stroke, as indices of its path.
func nodes() -> Array:
	var n: int = recipe.path.size()
	if n < 3: return []
	var count := clampi(n/10+2,3,9)
	return range(0,count).map(func(i: int) -> int: return roundi(float(i)*(n-1)/(count-1)))


func node_at(cell: Vector2i) -> int:
	var best := -1
	var near := 16.0
	for i: int in nodes():
		var far := (Brush.outward(stance,Vector2(recipe.path[i][0],recipe.path[i][1]))-Vector2(cell)).length()
		if far < near:
			near = far
			best = i
	return best


func _pull(cell: Vector2i) -> void:
	var by := Brush.inward(stance,Vector2(cell))-Vector2(_bent[_node][0],_bent[_node][1])
	var reach := maxf(4.0,_bent.size()/4.5)
	for i: int in _bent.size():
		var much := 1.0-smoothstep(0.0,1.0,absf(i-_node)/reach)
		recipe.path[i] = [_bent[i][0]+by.x*much,_bent[i][1]+by.y*much,_bent[i][2]]
	if _cost < QUICK: redraw()


func _keep_clear(cell_: Vector2i, off: bool) -> void:
	var cell := Vector2i(Brush.inward(stance,Vector2(cell_)))
	var r: int = smith.mask_size
	var list: Array = recipe.get("avoid",[])
	if off: list = list.filter(func(c: Array) -> bool: return Vector2(c[0]-cell.x,c[1]-cell.y).length() > r)
	elif list.size() < Brush.MOST_AVOID and not list.any(func(c: Array) -> bool: return Vector2(c[0]-cell.x,c[1]-cell.y).length() < r*0.4): list.append([cell.x,cell.y,r])
	if list.is_empty(): recipe.erase("avoid")
	else: recipe.avoid = list


func _pin(cell: Vector2i, off: bool) -> void:
	if _old.is_empty() and made.has("asset"): _old = {"now":{},"hand":0,"asset":made.asset.duplicate(true),"at":made.at}
	var r: int = smith.mask_size
	for y: int in range(-r,r+1): for x: int in range(-r,r+1):
		if x*x+y*y > r*r: continue
		if off: pins.erase(cell+Vector2i(x,y))
		else: pins[cell+Vector2i(x,y)] = true


# ---- others ----------------------------------------------------------------------------------

## Six more of the same stroke on the same ground: further seeds, or one number from least to most.
func others() -> Array:
	var out := []
	for n: int in 6:
		var other := recipe.duplicate(true)
		if axis.is_empty(): other.seed = int(recipe.seed)+n+1
		else:
			var row: Array = Brush.params(recipe.brush).filter(func(r: Array) -> bool: return r[0] == axis)[0]
			other.params[axis] = snappedf(lerpf(row[2]+(row[3]-row[2])*0.04,lerpf(row[2],row[3],0.9),n/5.0),row[5])
		out.append([other.seed if axis.is_empty() else other.params[axis],_grown(other),other])
	return out


func keep_beside(other: Dictionary, icon: Texture2D) -> void:
	kept.append([{"params":other.params.duplicate(),"seed":other.seed,"brush":other.brush},icon])
	if kept.size() > 2: kept.pop_front()
	_show_kept()


func _show_kept() -> void:
	for child: Node in _ui.kept_row.get_children():
		if child == _ui.blend: continue
		_ui.kept_row.remove_child(child)
		child.queue_free()
	_ui.blend.visible = kept.size() == 2
	for n: int in kept.size():
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.icon = kept[n][1]
		button.expand_icon = true
		button.custom_minimum_size = Vector2(56,40)
		button.tooltip_text = "Kept. Click to take its numbers."
		button.pressed.connect(func() -> void:
			if kept[n][0].brush != recipe.brush: return
			recipe.params = kept[n][0].params.duplicate()
			recipe.seed = kept[n][0].seed
			_params()
			redraw())
		_ui.kept_row.add_child(button)
		if n == 0: _ui.kept_row.move_child(button,0)
	_ui.kept_row.visible = not kept.is_empty()


## Between the two kept variants. Seeds do not blend, so the nearer one's is used.
func blend(t: float) -> void:
	if kept.size() < 2 or kept[0][0].brush != recipe.brush or kept[1][0].brush != recipe.brush: return
	for row: Array in Brush.params(recipe.brush): recipe.params[row[0]] = snappedf(lerpf(kept[0][0].params[row[0]],kept[1][0].params[row[0]],t),row[5])
	recipe.seed = kept[0 if t < 0.5 else 1][0].seed
	_params()
	_later()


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
		button.custom_minimum_size = Vector2(78,60)
		button.tooltip_text = ("Seed %d" % row[0] if axis.is_empty() else "%s %s" % [Brush.params(recipe.brush).filter(func(r: Array) -> bool: return r[0] == axis)[0][1],row[0]])+". Right-click keeps it beside."
		button.pressed.connect(func() -> void:
			recipe.seed = row[2].seed
			recipe.params = row[2].params.duplicate()
			_params()
			redraw())
		button.gui_input.connect(func(event: InputEvent) -> void: if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT: keep_beside(row[2],button.icon))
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
		smith._name_dialog("",func(title: String) -> void: if not title.is_empty(): smith.library.keep_recipe(title,{"brush":recipe.brush,"seed":recipe.seed,"params":recipe.params.duplicate()}.merged(_more(recipe))))
		return
	var got: Dictionary = smith.library.recipes().get(name_,bundled().get(name_,{}))
	# On another brush, or with nothing in hand, it is simply taken.
	if got.get("brush","") != recipe.brush or made.is_empty(): use(got)
	else: compare(name_,got)


static func _more(r: Dictionary) -> Dictionary:
	var out := {}
	for key: String in ["plane","ramps","curves","also"]: if r.has(key): out[key] = r[key].duplicate(true) if not r[key] is String else r[key]
	return out


## What a kept recipe has otherwise than the stroke in hand: [[key, name, here, there], …].
func apart(kept: Dictionary) -> Array:
	var out := []
	for row: Array in Brush.params(recipe.brush):
		var there: float = kept.get("params",{}).get(row[0],row[4])
		if not is_equal_approx(there,float(recipe.params.get(row[0],row[4]))): out.append([row[0],row[1],str(snappedf(recipe.params.get(row[0],row[4]),0.01)),str(snappedf(there,0.01))])
	if int(kept.get("seed",1)) != int(recipe.seed): out.append(["seed","Seed",str(recipe.seed),str(int(kept.get("seed",1)))])
	var theirs := _more(kept)
	var mine := _more(recipe)
	for key: String in ["plane","curves","ramps","also"]:
		if theirs.get(key) == mine.get(key): continue
		var told := func(v: Variant) -> String: return "none" if v == null else str(v) if v is String else ", ".join(v.keys().map(label_of)) if v is Dictionary else ", ".join(v.map(func(r: Dictionary) -> String: return Brush.KINDS[r.brush][0]))
		out.append([key,{"plane":"Layer","curves":"Curves","ramps":"Ramps","also":"On top of it"}[key],told.call(mine.get(key)),told.call(theirs.get(key))])
	return out


## Only these of it. The line, the seed and what was done by hand stay unless they are asked for.
func adopt(kept: Dictionary, keys: Array) -> bool:
	var next := recipe.duplicate(true)
	for key: String in keys:
		if key == "seed": next.seed = int(kept.get("seed",1))
		elif key in ["plane","curves","ramps","also"]:
			next.erase(key)
			if kept.has(key): next[key] = _more(kept)[key]
		else: next.params[key] = kept.get("params",{}).get(key,Brush.fresh(recipe.brush).params[key])
	var why := Brush.problem(next)
	if not why.is_empty(): return smith.say(why,true)
	recipe = next
	_params()
	redraw()
	return true


func compare(name_: String, kept: Dictionary) -> void:
	var rows := apart(kept)
	if rows.is_empty(): smith.say("The stroke in hand is “%s” already." % name_); return
	var dialog := ConfirmationDialog.new()
	dialog.title = "Take from “%s”" % name_
	dialog.ok_button_text = "Take the ticked"
	var box := VBoxContainer.new()
	dialog.add_child(box)
	var ticks := {}
	for row: Array in rows:
		var tick := CheckBox.new()
		tick.text = "%s: %s  →  %s" % [row[1],row[2],row[3]]
		tick.button_pressed = row[0] != "seed"
		tick.focus_mode = Control.FOCUS_NONE
		box.add_child(tick)
		ticks[row[0]] = tick
	dialog.confirmed.connect(func() -> void:
		adopt(kept,ticks.keys().filter(func(k: String) -> bool: return ticks[k].button_pressed))
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	smith.add_child(dialog)
	dialog.popup_centered()


func use(kept: Dictionary) -> bool:
	var next := recipe.duplicate(true)
	next.merge({"brush":kept.get("brush",""),"seed":int(kept.get("seed",1)),"params":{}},true)
	if not Brush.KINDS.has(next.brush): return smith.say("That recipe is not one this build knows.",true)
	for key: String in ["plane","ramps","curves","also"]: next.erase(key)
	next.merge(_more(kept),true)
	next.params = Brush.fresh(next.brush).params
	next.params.merge(kept.get("params",{}),true)
	var why := Brush.problem(next)
	if not why.is_empty(): return smith.say(why,true)
	recipe = next
	for k: int in _ui.kind.item_count: if _ui.kind.get_item_metadata(k) == recipe.brush: _ui.kind.select(k)
	_params()
	redraw()
	return true
