extends VBoxContainer

# Catalogue values only. Scene owns the pointer, placement and admission.
signal place_requested(model: String)
signal model_changed(model: String)

const Catalog = preload("res://scripts/workbench_actor_catalog.gd")
const ACCENT := Color("79e5d0")
const HINT := Color("90acbd")

var search := LineEdit.new()
var family := OptionButton.new()
var recent := Button.new()
var models := ItemList.new()
var place := Button.new()
var _cards := {}
var _history: Array[String] = []
var _selected := ""
var _preview := TextureRect.new()
var _title := Label.new()
var _facts := Label.new()
var _description := Label.new()
var _controls := Label.new()


func mount(wb: Control) -> void:
	name = "SceneLibrary"
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	add_theme_constant_override("separation",5)
	search.placeholder_text = "Find a model or control"
	search.tooltip_text = "Search names, model IDs, capabilities and controls. Try rope, Wisp or brake."
	search.clear_button_enabled = true
	search.text_changed.connect(func(_text: String) -> void: _filter())
	search.text_submitted.connect(func(_text: String) -> void:
		if models.item_count > 0: models.grab_focus())
	add_child(search)
	var filters := HBoxContainer.new()
	add_child(filters)
	family.size_flags_horizontal = SIZE_EXPAND_FILL
	family.fit_to_longest_item = false
	family.clip_text = true
	family.item_selected.connect(func(_index: int) -> void: _filter())
	filters.add_child(family)
	recent.text = "Recent"
	recent.toggle_mode = true
	recent.tooltip_text = "Filter to models in the opening scene and recent placement choices."
	recent.add_theme_color_override("font_pressed_color",ACCENT)
	recent.toggled.connect(func(_on: bool) -> void: _filter())
	filters.add_child(recent)

	models.name = "Models"
	models.custom_minimum_size.y = 152
	models.size_flags_vertical = SIZE_EXPAND_FILL
	models.allow_search = false
	models.fixed_icon_size = Vector2i(48,24)
	models.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	models.add_theme_constant_override("v_separation",4)
	models.add_theme_constant_override("icon_margin",6)
	models.add_theme_color_override("font_selected_color",Color("e9fff9"))
	for state: String in ["selected","selected_focus"]:
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color("205750")
		fill.set_corner_radius_all(3)
		models.add_theme_stylebox_override(state,fill)
	models.item_selected.connect(_choose)
	models.item_activated.connect(func(index: int) -> void:
		_choose(index)
		_request())
	add_child(models)

	var action := HBoxContainer.new()
	add_child(action)
	_label(action,_title,2,ACCENT)
	place.text = "Place"
	place.tooltip_text = "Choose a position on the canvas. Double-click a model for the same action."
	place.add_theme_color_override("font_color",ACCENT)
	place.pressed.connect(_request)
	action.add_child(place)
	var plate := PanelContainer.new()
	var backing := StyleBoxFlat.new()
	backing.bg_color = Color("0c161f")
	backing.set_corner_radius_all(4)
	plate.add_theme_stylebox_override("panel",backing)
	add_child(plate)
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview.custom_minimum_size.y = 84
	plate.add_child(_preview)
	_label(self,_facts,1,HINT)
	_label(self,_description,2,Color("d0dce4"))
	_label(self,_controls,3,HINT)

	var groups: Array[String] = ["PixelTanks","Pixelboats","PixelFlyers"]
	for id: String in Catalog.ids(true):
		if id==Catalog.PixelFlyers.FRAGMENT or not Catalog.has_model(id): continue
		var entry := Catalog.entry(id)
		if entry.is_empty() or entry.parts<1: continue
		if entry.family not in groups: groups.append(entry.family)
		entry.icon = _silhouette(Catalog.definition(id))
		entry.keywords = " ".join([id,entry.name,entry.family,entry.description,entry.controls,
			" ".join(entry.capabilities)," ".join(entry.controllers)]).to_lower()
		_cards[id] = entry
	family.add_item("All families")
	for group: String in groups: family.add_item(group)
	var initial := Catalog.Tracked.ID
	for actor: Dictionary in wb.applied.get("actors",[]):
		if not _cards.has(actor.model): continue
		_remember(actor.model)
		if actor.id==wb.applied.selected: initial = actor.model
	_filter(initial)


func _label(parent: Control, item: Label, lines: int, color: Color) -> void:
	item.mouse_filter = MOUSE_FILTER_PASS
	item.clip_text = true
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.max_lines_visible = lines
	item.custom_minimum_size.y = lines * 22

	item.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	item.size_flags_horizontal = SIZE_EXPAND_FILL
	item.add_theme_color_override("font_color",color)
	parent.add_child(item)


func selected_model() -> String:
	return _selected


func _filter(preferred: String = "") -> void:
	var group := family.get_item_text(family.selected)
	family.tooltip_text = group
	var words := search.text.strip_edges().to_lower().split(" ",false)
	var ids: Array = _history if recent.button_pressed else _cards.keys()
	models.clear()
	var chosen := 0
	for id: String in ids:
		var card: Dictionary = _cards[id]
		if family.selected>0 and card.family!=group: continue
		var matches := true
		for word: String in words:
			if word not in card.keywords:
				matches = false
				break
		if not matches: continue
		var index := models.add_item(card.name.replace(" · virtual tracks"," · V"),card.icon)
		models.set_item_metadata(index,id)
		models.set_item_tooltip(index,"%s · %s\n%s\n%s" % [card.name,card.family,card.description,card.controls])
		if id==(preferred if not preferred.is_empty() else _selected): chosen = index
	if models.item_count>0:
		models.select(chosen)
		models.ensure_current_is_visible()
	_choose(chosen if models.item_count>0 else -1)


func _choose(index: int) -> void:
	var id: String = models.get_item_metadata(index) if index>=0 else ""
	var card: Dictionary = _cards.get(id,{})
	place.disabled = card.is_empty()
	_preview.get_parent().visible = not card.is_empty()
	_preview.texture = card.get("icon")
	_title.text = card.get("name","No matches")
	_title.tooltip_text = _title.text+"  ·  "+id if not card.is_empty() else ""
	_facts.text = "%s · %d %s" % [card.family,card.parts,"part" if card.parts==1 else "parts"] if not card.is_empty() else ""
	_facts.tooltip_text = _facts.text+"\n"+", ".join(card.capabilities) if not card.is_empty() else ""
	_description.text = card.get("description","Try another family or clear the filters.")
	_controls.text = card.get("controls","")
	for item: Label in [_description,_controls]: item.tooltip_text = item.text
	if id!=_selected:
		_selected = id
		model_changed.emit(id)


func _remember(id: String) -> void:
	_history.erase(id)
	_history.push_front(id)


func _request() -> void:
	if _selected.is_empty(): return
	for item: Control in [search,family,recent,models,place]:
		if item.has_focus(): item.release_focus()
	_remember(_selected)
	place_requested.emit(_selected)


# Draw the same authored offsets, angles and rectangle unions at both sizes.
# Sampled rollers show the resting suspension without creating a vehicle.
func _silhouette(data: Dictionary) -> Texture2D:
	var bounds: Rect2 = data.bounds
	var shapes := PackedStringArray()
	for part: Dictionary in data.parts:
		var tint: Color = part.get("color",ACCENT)
		var at: Vector2 = part.offset
		var angle := rad_to_deg(float(part.get("angle",0.0)))
		shapes.append('<g transform="translate(%f %f) rotate(%f)" fill="#%s">' % [at.x,at.y,angle,tint.to_html(false)])
		for rect: Dictionary in part.get("collision_rects",[{"center":Vector2.ZERO,"size":part.size}]):
			var extent: Vector2 = rect.size
			var corner: Vector2 = rect.center-extent*0.5
			shapes.append('<rect x="%f" y="%f" width="%f" height="%f"/>' % [corner.x,corner.y,extent.x,extent.y])
		if data.has("vehicle") and part.id in ["chassis","rear_chassis"]:
			var vehicle: Dictionary = data.vehicle
			var span: float = part.size.x*float(vehicle.get("support_span_ratio",0.72))
			var y: float = part.size.y*0.25+vehicle.suspension_rest
			var radius: float = vehicle.wheel_radius
			bounds = bounds.expand(at+Vector2(0,y+radius))
			for i: int in vehicle.wheel_count:
				var x := lerpf(-span*0.5,span*0.5,float(i)/(vehicle.wheel_count-1))
				shapes.append('<circle cx="%f" cy="%f" r="%f" fill="#294351" stroke="#%s"/>' % [x,y,radius,tint.to_html(false)])
		shapes.append("</g>")
	var width := maxf(bounds.size.x,bounds.size.y*2.0)*1.16
	var origin := bounds.get_center()-Vector2(width*0.5,width*0.25)
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="192" height="96" viewBox="%f %f %f %f">%s</svg>' % [
		origin.x,origin.y,width,width*0.5,"".join(shapes)]
	var image := Image.new()
	if image.load_svg_from_string(svg)!=OK: return null
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
