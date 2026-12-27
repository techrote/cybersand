extends RefCounted
## Measure the visible material picture. Empty cells are not collision tests.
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
	sheet._label(header,"Local rows · minimum clear depth · no traversal or support test")
	var body: HBoxContainer = sheet._line(stack)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	picture = sheet._sample(body)
	rows.custom_minimum_size.x = 292
	rows.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.item_selected.connect(select)
	body.add_child(rows)
	detail.clip_text = true
	detail.max_lines_visible = 2
	detail.custom_minimum_size.y = 48
	stack.add_child(detail)


func bind(shape: Vector2i, origin: Vector2i, area: Rect2i, cells: PackedInt32Array, source: PackedInt32Array, fitted: PackedInt32Array) -> void:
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
	button.disabled = false


static func measure(cells: PackedInt32Array, shape: Vector2i) -> Array:
	var result := []
	for right: bool in [false,true]:
		var start := -1
		var depth := shape.x
		for y: int in shape.y+1:
			var n := 0
			if y<shape.y:
				while n<shape.x and not cells[y*shape.x+(shape.x-1-n if right else n)]: n+=1
			if n:
				if start<0: start = y
				depth = mini(depth,n)
			elif start>=0:
				result.append({"right":right,"first":start,"last":y-1,"depth":depth})
				start = -1
				depth = shape.x
	return result


func open() -> void:
	if button.disabled: return
	view.select(0)
	refresh()
	dialog.popup_centered_clamped(Vector2i(725,450),0.94)


func refresh() -> void:
	spans = measure(planes[view.selected],size)
	rows.clear()
	for span: Dictionary in spans:
		rows.add_item("%s   y %d–%d   ·   %d deep%s"%["Right" if span.right else "Left",span.first,span.last,span.depth,"   border" if span.first==0 or span.last==size.y-1 else ""])
	if not spans.is_empty(): rows.select(0)
	select(-1 if spans.is_empty() else 0)


func select(index: int) -> void:
	var image := Image.create(size.x+2,size.y,false,Image.FORMAT_RGBA8)
	image.fill(Color("121d27"))
	var plane: PackedInt32Array = planes[view.selected]
	var contacts := [0,0]
	var steps := [0,0]
	var missing := [false,false]
	for y: int in size.y:
		for x: int in range(-1,size.x+1):
			var outside := x==-1 or x==size.x
			var word := 0
			if outside:
				var point := at+Vector2i(x,y)
				var side := int(x==size.x)
				if not cut.has_point(point):
					missing[side] = true
					continue
				word = host[(point.y-cut.position.y)*cut.size.x+point.x-cut.position.x]
				var inside := plane[y*size.x+clampi(x,0,size.x-1)]
				if word and inside: contacts[side]+=1
				if bool(word)!=bool(inside): steps[side]+=1
			else: word = plane[y*size.x+x]
			if not word: continue
			var id := CyberMaterialFinish.material_of(word)
			var color := Color.hex(CyberMaterialAppearanceLut.BASE_RGBA8[id])
			color.a = 1
			image.set_pixel(x+1,y,Color("eda449") if outside else color)
	var edge := []
	for i: int in 2:
		edge.append("no rim" if missing[i] else "%d contacts, %d unmatched"%[contacts[i],steps[i]])
	detail.text = "Orange host rim     Left %s   ·   Right %s\n"%edge
	if index>=0:
		var span: Dictionary = spans[index]
		var start: int = size.x-span.depth if span.right else 0
		image.fill_rect(Rect2i(start+1,span.first,span.depth,span.last-span.first+1),Color("226d74"))
		var next: int = span.last+1
		var ledge := "crop ends" if next==size.y else "first occupied row %d"%next
		detail.text += "Map x %d–%d, y %d–%d   ·   %d high   ·   %s"%[at.x+start,at.x+start+span.depth-1,at.y+span.first,at.y+span.last,span.last-span.first+1,ledge]
	else: detail.text += "Both sides filled. No edge recess."
	picture.texture = ImageTexture.create_from_image(image)
