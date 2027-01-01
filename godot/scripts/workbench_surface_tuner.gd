extends VBoxContainer
## The Surfaces page's tool: pick something in the World or a family from the list, and set how it takes a highlight. Only what
## differs is kept: under the finish, under the stock, or under the whole family, each on top of the one before. Nothing here
## changes a material's rules, colour or number.
const Surface = preload("res://scripts/material_surface.gd")
const Finish = preload("res://scripts/material_finish.gd")
const ROWS := [["rough","Roughness","Spreads the highlight out, or draws it together"],["metal","Metal","Gives the highlight the material's own colour"],
	["shine","Shine","How strong the highlight is. 0 is quite dull"],["relief","Grain","How deep the drawn grain is for a highlight"]]
var panel: PopupPanel
var wb: Control
var picking := false
var stock := 62
var look := 0
var scope := "family"                  # "family", "stock" or "look"
var _family := OptionButton.new()
var _scope := OptionButton.new()
var _pick := Button.new()
var _name := Label.new()
var _rows := {}
var _swatch := ColorRect.new()
var _busy := false


func mount(owner_panel: PopupPanel) -> void:
	panel = owner_panel
	wb = panel.wb
	name = "SurfaceTuner"
	var line := HBoxContainer.new()
	add_child(line)
	for row: Array in Surface.FAMILIES: _family.add_item(row[1])
	_family.tooltip_text = "Every material and finish belongs to one family, by what it is called"
	_family.item_selected.connect(_to_family)
	line.add_child(_family)
	_pick.text = "Pick in World"
	_pick.toggle_mode = true
	_pick.tooltip_text = "Then click on any surface, front or back"
	_pick.toggled.connect(func(on: bool) -> void:
		picking = on
		if on: panel.hide())
	line.add_child(_pick)
	_scope.tooltip_text = "Who takes the change"
	_scope.item_selected.connect(func(i: int) -> void:
		scope = ["family","stock","look"][i]
		refresh())
	line.add_child(_scope)
	for row: Array in [["Reset","Back to what this was made with",func() -> void: _forget(false)],["Reset all","Every surface back to what it was made with. A map's own tuning stays",func() -> void: _forget(true)],
			["Keep with map","Moves your tuning into the map. Save start writes the file",keep_with_map]]:
		var b := Button.new()
		b.text = row[0]
		b.tooltip_text = row[1]
		b.pressed.connect(row[2])
		line.add_child(b)
	_name.add_theme_font_size_override("font_size",12)
	add_child(_name)
	var body := HBoxContainer.new()
	add_child(body)
	_swatch.custom_minimum_size = Vector2(192,96)
	_swatch.material = ShaderMaterial.new()
	(_swatch.material as ShaderMaterial).shader = preload("res://shaders/surface_swatch.gdshader")
	body.add_child(_swatch)
	var grid := GridContainer.new()
	grid.columns = 3
	body.add_child(grid)
	for row: Array in ROWS:
		var label := Label.new()
		label.text = row[1]
		label.custom_minimum_size.x = 90
		grid.add_child(label)
		var slider := HSlider.new()
		slider.min_value = Surface.TUNED[row[0]][0]
		slider.max_value = Surface.TUNED[row[0]][1]
		slider.step = 0.02
		slider.custom_minimum_size = Vector2(230,20)
		slider.tooltip_text = row[2]
		slider.value_changed.connect(tune.bind(row[0]))
		grid.add_child(slider)
		var figure := Label.new()
		figure.custom_minimum_size.x = 44
		grid.add_child(figure)
		_rows[row[0]] = [slider,figure]
	refresh()


func key() -> String:
	return "look:%d" % look if scope == "look" else "stock:%d" % stock if scope == "stock" else "family:"+Surface.family_of(stock,look)


func _to_family(i: int) -> void:
	# Something typical stands for the family in the swatch.
	scope = "family"
	look = 0
	for id: int in range(1,Surface.STOCK.size()):
		if Surface.family_of(id) == Surface.FAMILIES[i][0]:
			stock = id
			break
	refresh()


func refresh() -> void:
	_busy = true
	var family := Surface.family_of(stock,look)
	for i: int in Surface.FAMILIES.size(): if Surface.FAMILIES[i][0] == family: _family.select(i)
	_scope.clear()
	for text: String in ["Whole family","This material","This finish"]: _scope.add_item(text)
	_scope.set_item_disabled(2,look == 0)
	if scope == "look" and look == 0: scope = "stock"
	_scope.select(["family","stock","look"].find(scope))
	var mine: Dictionary = panel.values.surfaces.get(key(),{})
	for name_: String in _rows:
		var now := float(mine.get(name_,Surface.TUNED[name_][2]))
		_rows[name_][0].set_value_no_signal(now)
		_rows[name_][1].text = ("%+.2f" if name_ in ["rough","metal"] else "×%.2f") % now
	var title: String = wb.host.material_name(stock)
	_name.text = "%s%s · rough %.2f, %s" % [title," · "+Finish.label(look) if look > 0 else "",row()[0],"metal" if row()[2] > 0.5 else "not a metal"]
	var paint: ShaderMaterial = _swatch.material
	var now := row()
	paint.set_shader_parameter("row_a",Vector4(now[0],now[1],now[2],now[3]))
	paint.set_shader_parameter("deep",now[6])
	paint.set_shader_parameter("colour",Color(int(Finish.ROWS[look-1][7])) if look > 0 else Color(CyberMaterialShading.ROWS[stock][12],CyberMaterialShading.ROWS[stock][13],CyberMaterialShading.ROWS[stock][14])*0.62)
	_busy = false


## The numbers the World uses for what is picked, with every tuning on top.
func row() -> Array:
	var family := Surface.family_of(stock,look)
	var base: Array = Surface.LOOKS[look-1] if look > 0 else Surface.STOCK[stock]
	return Surface._tune(base,family,"look:%d" % look if look > 0 else "stock:%d" % stock,panel.surface_sets())


func tune(value: float, name_: String) -> void:
	if _busy: return
	var mine: Dictionary = panel.values.surfaces.get(key(),{}).duplicate()
	mine[name_] = value
	var all: Dictionary = panel.values.surfaces.duplicate(true)
	all[key()] = mine
	all = Surface.canonical(all)
	if all.size() > Surface.MOST_TUNED: return
	panel.change("surfaces",all)
	refresh()


func _forget(all: bool) -> void:
	var left: Dictionary = {} if all else panel.values.surfaces.duplicate(true)
	left.erase(key())
	panel.change("surfaces",left)
	refresh()


func keep_with_map() -> bool:
	if panel.values.surfaces.is_empty(): return true
	var own: Dictionary = wb.strata.surfaces().duplicate(true) if is_instance_valid(wb.strata) else {}
	for name_: String in panel.values.surfaces:
		# The map's tuning and the player's add up to what was seen.
		var was: Dictionary = own.get(name_,{})
		var add: Dictionary = panel.values.surfaces[name_]
		var sum := {}
		for part: String in Surface.TUNED:
			var limit: Array = Surface.TUNED[part]
			var a := float(was.get(part,limit[2]))
			var b := float(add.get(part,limit[2]))
			sum[part] = clampf(a+b if part in ["rough","metal"] else a*b,limit[0],limit[1])
		own[name_] = sum
	own = Surface.canonical(own)
	if not wb.ensure_strata().set_scenery({"surfaces":own}): return false
	panel.change("surfaces",{})
	refresh()
	return true


## A click in the World while picking: the front-most thing there, in Play, on the dressing or on the wall.
func world_input(event: InputEvent) -> bool:
	if not picking or not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT or not event.pressed: return false
	var area: Rect2 = wb.host.view_content_rect()
	if not area.has_point(event.position): return false
	pick(Vector2i((Vector2(wb.host.camera_origin)+(event.position-area.position)/area.size*Vector2(wb.host.current_view_size)).floor()))
	picking = false
	_pick.set_pressed_no_signal(false)
	panel.open()
	return true


func pick(cell: Vector2i) -> bool:
	var found := 0
	var source: Texture2D = wb.host.world_shader.get_shader_parameter("current_world_texture")
	if source != null and Rect2i(Vector2i.ZERO,Vector2i(source.get_size())).has_point(cell):
		var c := source.get_image().get_pixelv(cell)
		found = c.r8 | (c.b8 << 8)
		var looks: Texture2D = wb.host.world_shader.get_shader_parameter("finish_texture")
		if found > 0 and looks != null and bool(wb.host.world_shader.get_shader_parameter("finish_enabled")):
			var n := looks.get_image().get_pixelv(cell).r8
			if n > 0 and Finish.ROWS[n-1][2] == found: found |= n << 16
	if found == 0 and is_instance_valid(wb.strata):
		for id: String in ["scripted","effects"]:
			found = maxi(wb.strata.layer_owner.paint_at(id,cell),0)
			if found > 0: break
	if found == 0: return false
	stock = found & 65535
	look = (found >> 16) & 255
	scope = "look" if look > 0 else "stock"
	refresh()
	return true
