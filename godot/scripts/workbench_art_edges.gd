extends RefCounted
## Measure the visible material picture. Empty cells are not collision tests.
const Fit = preload("res://scripts/workbench_art_fit.gd")
var button: Button
var dialog := AcceptDialog.new()
var view := OptionButton.new()
var picture: TextureRect
var rows := ItemList.new()
var detail := Label.new()
var size := Vector2i()
var at := Vector2i()
var planes := []
var host := PackedInt32Array()
var cut := Rect2i()
var spans := []
var report := {}
var depth := SpinBox.new()
var advice: Label
var marks := CheckButton.new()
var selection := -1
var fragment := ""
var guide := CheckBox.new()
var band := {}


func mount(sheet: Window, line: Control) -> void:
	button = sheet._button(line,"Edges…","Inspect clear depth and edge contact against this layer before placing.",open)
	button.disabled = true
	dialog.title = "Edge fit   /   Material geometry"
	dialog.exclusive = true
	sheet.add_child(dialog)
	var stack := VBoxContainer.new()
	dialog.add_child(stack)
	var header: HBoxContainer = sheet._line(stack)
	for title: String in ["Fitted mix","Source only","Current cells"]: view.add_item(title)
	view.item_selected.connect(func(_index: int) -> void: refresh())
	header.add_child(view)
	sheet._label(header,"Probe depth")
	depth.min_value = 1
	depth.max_value = 128
	depth.value = 8
	depth.tooltip_text = "Minimum empty columns you need on this layer. This does not estimate actor clearance."
	header.add_child(depth)
	depth.value_changed.connect(func(_v: float) -> void: select(selection))
	marks.text = "Marks"
	marks.button_pressed = true
	marks.toggled.connect(func(_on: bool) -> void: select(selection))
	header.add_child(marks)
	guide.text = "Probe in scene"
	guide.tooltip_text = "Compare this fixed band across takes. Blue shows empty cells, red marks obstructions. Adoption never removes them."
	guide.toggled.connect(func(_on: bool) -> void: _band())
	header.add_child(guide)
	dialog.visibility_changed.connect(func() -> void:
		if not dialog.visible and sheet.visible and sheet._fresh: sheet._update())
	sheet._button(header,"Copy note","Copy measured rows, map coordinates and the proposed fix.",_copy)
	advice = sheet._label(stack,"","ffbf75")
	advice.clip_text = true
	sheet._label(stack,Fit.LEGEND).add_theme_font_size_override("font_size",12)
	var body: HBoxContainer = sheet._line(stack)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	picture = sheet._sample(body)
	rows.custom_minimum_size.x = 292
	rows.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.item_selected.connect(select)
	body.add_child(rows)
	detail.clip_text = true
	detail.max_lines_visible = 3
	detail.custom_minimum_size.y = 66
	stack.add_child(detail)
	sheet._label(stack,Fit.LIMIT).add_theme_font_size_override("font_size",12)


func bind(shape: Vector2i, origin: Vector2i, area: Rect2i, cells: PackedInt32Array, source: PackedInt32Array,
		fitted: PackedInt32Array, fit: Dictionary, identity: String) -> void:
	size = shape
	at = origin
	cut = area
	host = cells
	var current := PackedInt32Array()
	current.resize(size.x*size.y)
	for i: int in current.size():
		var p := at-cut.position+Vector2i(i%size.x,i/size.x)
		current[i] = cells[p.y*cut.size.x+p.x]
	planes = [fitted,source,current]
	report = fit
	fragment = identity
	button.disabled = false


func _copy() -> void:
	DisplayServer.clipboard_set("%s\n%s at %s\n%s\n%s\n%s"%[
		fragment,view.get_item_text(view.selected),at,detail.text,report.note if view.selected==0 else "",Fit.LIMIT])


static func measure(cells: PackedInt32Array, shape: Vector2i) -> Array:
	return Fit.measure(cells,shape)


func open() -> void:
	if button.disabled: return
	depth.set_value_no_signal(minf(depth.value,size.x))
	depth.max_value = size.x
	view.select(0)
	refresh()
	dialog.popup_centered_clamped(Vector2i(725,450),0.94)


func refresh() -> void:
	spans = measure(planes[view.selected],size)
	rows.clear()
	var pick := -1
	for span: Dictionary in spans:
		if pick<0 and span.first>0 and span.last<size.y-1: pick = rows.item_count
		rows.add_item("%s   y %d–%d   ·   %d deep%s"%["Right" if span.right else "Left",span.first,span.last,span.depth,"   border" if span.first==0 or span.last==size.y-1 else ""])
	if not spans.is_empty():
		pick = maxi(0,pick)
		rows.select(pick)
	select(pick)


func select(index: int) -> void:
	selection = index
	guide.disabled = index<0
	_band()
	var image := Image.create(size.x+2,size.y,false,Image.FORMAT_RGBA8)
	image.fill(Color("121d27"))
	var plane: PackedInt32Array = planes[view.selected]
	var fit_marks := PackedByteArray()
	fit_marks.resize(plane.size())
	var sides := Fit.sides(size,at,cut,host,plane,fit_marks)
	if view.selected==0: fit_marks = report.marks
	advice.text = report.label+" · "+report.hint if view.selected==0 else "Side profile only · return to Fitted mix for pin and occupancy checks."
	advice.modulate = Color("ffbf75") if report.warning and view.selected==0 else Color("83e1dd")
	advice.tooltip_text = report.note if view.selected==0 else advice.text
	for y: int in size.y:
		for x: int in range(-1,size.x+1):
			var outside := x==-1 or x==size.x
			var word := 0
			if outside:
				var point := at+Vector2i(x,y)
				if not cut.has_point(point): continue
				word = host[(point.y-cut.position.y)*cut.size.x+point.x-cut.position.x]
			else: word = plane[y*size.x+x]
			if not word: continue
			var id := CyberMaterialFinish.material_of(word)
			var color := Color.hex(CyberMaterialAppearanceLut.BASE_RGBA8[id])
			color.a = 1
			image.set_pixel(x+1,y,Color("b7c5d2") if outside else color)
	var edge := []
	for side: Dictionary in sides:
		edge.append("%d contacts, %d unmatched"%[side.contacts,side.rows.size()] if side.rim else ("empty rim" if side.sampled else "outside map"))
	detail.text = "Silver host rim     Left %s   ·   Right %s\n"%edge
	if index>=0:
		var span: Dictionary = spans[index]
		var start: int = size.x-span.depth if span.right else 0
		var short := int(depth.value)-int(span.depth)
		if short>0 and (not report.warning or view.selected!=0):
			advice.text = "Shallow recess · %d cells short. Choose a deeper span or trim the inner wall."%short
			advice.modulate = Color("ffbf75")
		image.fill_rect(Rect2i(start+1,span.first,span.depth,span.last-span.first+1),Color("984932" if short>0 else "226d74"))
		var next: int = span.last+1
		var ledge := "crop ends" if next==size.y else "first occupied row %d"%next
		detail.text += "Map x %d–%d, y %d–%d   ·   %d high   ·   %s"%[at.x+start,at.x+start+span.depth-1,at.y+span.first,at.y+span.last,span.last-span.first+1,ledge]
		detail.text += "\n%s · %d clear · probe %d · "%["Right" if span.right else "Left",span.depth,int(depth.value)]
		detail.text += "%d short. Recess the wall or choose another span."%short if short>0 else "Enough empty columns on this layer."
	else: detail.text += "Both sides filled. No edge recess."
	if marks.button_pressed: Fit.tint(image,fit_marks,size,1)
	picture.texture = ImageTexture.create_from_image(image)


func _band() -> void:
	band = {}
	if selection<0 or not guide.button_pressed: return
	band = spans[selection].duplicate()
	band.depth = int(depth.value)


func reset() -> void:
	band = {}
	selection = -1
	guide.set_pressed_no_signal(false)
