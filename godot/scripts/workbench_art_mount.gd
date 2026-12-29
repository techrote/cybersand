extends RefCounted
## Edit the proposed mounting cells on the captured selection. A pin requests
## contact in a brief. It neither creates support nor modifies the material map.
const Foundry = preload("res://scripts/workbench_art_foundry.gd")
const CYAN := Color("65f5de")
const AMBER := Color("ffb867")
const NONE := Vector2i(-999,-999)

var sockets := []
var vary := ""
var sheet: Window
var button := Button.new()
var dialog := ConfirmationDialog.new()
var canvas := Control.new()
var status := Label.new()
var legend := Label.new()
var variation := LineEdit.new()
var auto := Button.new()
var draft := []
var _fixed := false
var _automatic := false
var _image: ImageTexture
var _area := Rect2i()
var _cut := Rect2i()
var _locks: Array[Rect2i] = []
var _cursor := NONE
var _step := 1.0
var _origin := Vector2.ZERO


static func automatic(window: Window, edge: int) -> Array:
	var w: int = window.area.size.x
	var h: int = window.area.size.y-int(window.clear_rows.value)
	var x := w-1
	var y := h-1
	match edge:
		0,1:
			var at := y if edge==0 else 0
			return [[w/6,at],[x-w/6,at]]
		2,3:
			var at := 0 if edge==2 else x
			return [[at,y/4],[at,y-y/4]]
		4:
			return [[0,Foundry._socket(window.current,window.cut,window.area,0,h)],
				[x,Foundry._socket(window.current,window.cut,window.area,1,h)]]
	return []


func mount(window: Window, row: HBoxContainer) -> void:
	sheet = window
	button.text = "Pins…"
	button.tooltip_text = "Set attachment cells and describe which details can change."
	button.pressed.connect(open)
	row.add_child(button)
	dialog.exclusive = true
	dialog.confirmed.connect(_accept)
	window.add_child(dialog)
	var box := VBoxContainer.new()
	dialog.add_child(box)
	var tools := HBoxContainer.new()
	box.add_child(tools)
	legend.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	legend.clip_text = true
	tools.add_child(legend)
	auto.text = "Auto"
	auto.tooltip_text = "Restore the selected mounting edge."
	auto.pressed.connect(_defaults)
	tools.add_child(auto)
	var fit := Button.new()
	fit.text = "Fit"
	fit.tooltip_text = "Show the whole footprint and rim."
	fit.pressed.connect(_fit)
	tools.add_child(fit)
	canvas.custom_minimum_size = Vector2(320,144)
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas.clip_contents = true
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	canvas.gui_input.connect(_input)
	canvas.draw.connect(_draw)
	canvas.resized.connect(_fit)
	canvas.mouse_exited.connect(func() -> void: _hover(NONE))
	box.add_child(canvas)
	status.clip_text = true
	status.modulate = CYAN
	box.add_child(status)
	var line := HBoxContainer.new()
	box.add_child(line)
	var label := Label.new()
	label.text = "May vary"
	line.add_child(label)
	variation.placeholder_text = "Use the default, or specify details such as vents and lighting"
	variation.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(variation)


func reset(points: Array = []) -> void:
	sockets = points.duplicate(true)
	button.tooltip_text = "Automatic pins · click to customise." if sockets.is_empty() else "Pinned cells · "+str(sockets)


func open() -> void:
	if not sheet._check() or sheet.current.size()!=sheet.cut.get_area(): return
	_area = sheet.area
	_cut = sheet.cut
	var fixed_brief := {}
	var proposal: Variant = sheet.inbox.proposal
	if proposal!=null and proposal.recipe.get("operation")=="repair":
		fixed_brief = proposal.recipe.brief
	elif proposal==null and sheet.last_mode=="repair" and sheet._fresh and not sheet.source.is_empty():
		fixed_brief = sheet.source.brief
	_fixed = not fixed_brief.is_empty()
	_locks.clear()
	for row: Array in sheet.frozen:
		var rect := Rect2i(row[0],row[1],row[2],row[3]).intersection(_area)
		if rect.has_area(): _locks.append(Rect2i(rect.position-_area.position,rect.size))
	if _fixed:
		for row: Array in fixed_brief.protect: _locks.append(Rect2i(row[0],row[1],row[2],row[3]))
	else:
		var h := _area.size.y-int(sheet.clear_rows.value)
		if h<_area.size.y: _locks.append(Rect2i(0,h,_area.size.x,_area.size.y-h))
		if sheet.role.selected==2 and _area.size.x>=40 and h>=28:
			var lintel := 8+mini(_area.size.x/4,h/3)
			_locks.append(Rect2i(11,lintel,_area.size.x-22,h-lintel))
	_image = ImageTexture.create_from_image(_surface())
	draft = []
	var positions: Array = fixed_brief.sockets if _fixed else sockets
	_automatic = not _fixed and positions.is_empty()
	if _automatic: positions = automatic(sheet,sheet.inbox.edge.selected)
	for point: Array in positions: draft.append([int(point[0]),int(point[1])])
	_cursor = NONE
	dialog.title = "Attachment cells  ·  %d × %d"%[_area.size.x,_area.size.y]
	dialog.get_ok_button().text = "Close" if _fixed else "Use pins"
	dialog.get_cancel_button().visible = not _fixed
	legend.text = "Original attachment · repair keeps these pins" if _fixed else "Click to toggle a pin   ·   Orange protects cells"
	variation.text = fixed_brief.vary if _fixed else vary
	variation.editable = not _fixed
	auto.disabled = _fixed
	dialog.popup_centered_clamped(Vector2i(552,444),.92)
	_fit()
	_hover(NONE)


func _surface() -> Image:
	var image := Image.create(_cut.size.x,_cut.size.y,false,Image.FORMAT_RGBA8)
	for i: int in sheet.current.size():
		var x := i%_cut.size.x
		var y := i/_cut.size.x
		var word: int = sheet.current[i]
		var id := CyberMaterialFinish.material_of(word)
		var finish := CyberMaterialFinish.finish_of(word)
		var ink := Color("142332") if (x/4+y/4)%2 else Color("101d2a")
		if id>0 and id<CyberMaterialAppearanceLut.BASE_RGBA8.size():
			ink = Color.hex(CyberMaterialAppearanceLut.BASE_RGBA8[id])
			if finish and CyberMaterialFinish.valid_value(word):
				ink = Color.hex(CyberMaterialFinish.ROWS[finish-1][6])
			ink.a = 1.0
		elif not _area.has_point(_cut.position+Vector2i(x,y)):
			ink = Color("253748")
		image.set_pixel(x,y,ink)
	return image


func _fit_scale() -> float:
	var room := canvas.size-Vector2(18,18)
	return clampf(floorf(minf(room.x/_cut.size.x,room.y/_cut.size.y)),1,36)


func _fit() -> void:
	if not _cut.has_area(): return
	_step = _fit_scale()
	_origin = ((canvas.size-Vector2(_cut.size)*_step)*.5).floor()+Vector2(_area.position-_cut.position)*_step
	canvas.queue_redraw()


func _pan(delta: Vector2) -> void:
	var offset := Vector2(_area.position-_cut.position)*_step
	var space := canvas.size-Vector2(_cut.size)*_step
	var start := Vector2(minf(space.x,0),minf(space.y,0))
	_origin = ((_origin+delta-offset).clamp(start,space-start)+offset).floor()


func _blocked(p: Vector2i) -> bool:
	if not Rect2i(Vector2i.ZERO,_area.size).has_point(p): return true
	for rect: Rect2i in _locks:
		if rect.has_point(p): return true
	return false


func _hover(cell: Vector2i) -> void:
	_cursor = cell
	var count := "1 pin" if draft.size()==1 else "%d pins"%draft.size()
	if _automatic: count += " · Auto"
	var hint := "Wheel zooms · right-drag pans · outer rim is read-only"
	if _cut.has_point(cell+_area.position):
		var message := "Click to pin"
		if not Rect2i(Vector2i.ZERO,_area.size).has_point(cell): message = "Read-only rim"
		elif draft.has([cell.x,cell.y]): message = "Remove pin"
		elif _blocked(cell): message = "Protected"
		var at := cell+_area.position-_cut.position
		var word: int = sheet.current[at.y*_cut.size.x+at.x]
		if word:
			message += " · ID %d"%CyberMaterialFinish.material_of(word)
			var finish := CyberMaterialFinish.finish_of(word)
			if finish: message += " · "+CyberMaterialFinish.label(finish)
		hint = "(%d, %d)  ·  "%[cell.x,cell.y]+message
	var invalid: bool = draft.is_empty() and sheet.inbox.edge.selected!=5
	if invalid: hint = "Add a pin, restore Auto or select Free for none."
	for point: Array in draft:
		if _blocked(Vector2i(point[0],point[1])):
			invalid = true
			hint = "Remove the pin in protected cells or change the mount."
			break
	dialog.get_ok_button().disabled = invalid and not _fixed
	if _fixed: hint = "Repair keeps the original pins and variation."
	status.modulate = AMBER if dialog.get_ok_button().disabled else CYAN
	status.text = count+"   ·   "+hint
	status.tooltip_text = status.text
	canvas.queue_redraw()


func _defaults() -> void:
	if _fixed: return
	draft = automatic(sheet,sheet.inbox.edge.selected)
	_automatic = true
	_hover(NONE)


func _input(event: InputEvent) -> void:
	if not event is InputEventMouse: return
	canvas.accept_event()
	var local: Vector2 = (event.position-_origin)/_step
	if event is InputEventMouseMotion and event.button_mask & (MOUSE_BUTTON_MASK_RIGHT|MOUSE_BUTTON_MASK_MIDDLE):
		_pan(event.relative)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var zoom := ceilf(_step*1.4) if event.button_index==MOUSE_BUTTON_WHEEL_UP else floorf(_step/1.4)
			_step = clampf(zoom,_fit_scale(),48)
			_pan(event.position-local*_step-_origin)
		elif not _fixed and event.button_index==MOUSE_BUTTON_LEFT:
			var p := Vector2i(local.floor())
			var cell := [p.x,p.y]
			if cell in draft:
				draft.erase(cell)
				_automatic = false
			elif not _blocked(p):
				draft.append(cell)
				_automatic = false
	_hover(Vector2i(((event.position-_origin)/_step).floor()))


func _draw() -> void:
	if _image==null: return
	canvas.draw_rect(Rect2(Vector2.ZERO,canvas.size),Color("07101a"))
	var start := _origin+Vector2(_cut.position-_area.position)*_step
	canvas.draw_texture_rect(_image,Rect2(start,Vector2(_cut.size)*_step),false)
	for rect: Rect2i in _locks:
		var box := Rect2(_origin+Vector2(rect.position)*_step,Vector2(rect.size)*_step).intersection(Rect2(Vector2.ZERO,canvas.size))
		if not box.has_area(): continue
		canvas.draw_rect(box,Color("ff972a45"))
		for d: int in range(0,int(box.size.x+box.size.y),7):
			var p := box.position+Vector2(maxf(0,d-box.size.y),minf(d,box.size.y))
			var q := box.position+Vector2(minf(d,box.size.x),maxf(0,d-box.size.x))
			canvas.draw_line(p,q,Color("ffae5499"),1)
	canvas.draw_rect(Rect2(_origin,Vector2(_area.size)*_step),Color("77b8d9"),false,1)
	if _cut.has_point(_cursor+_area.position):
		canvas.draw_rect(Rect2(_origin+Vector2(_cursor)*_step,Vector2.ONE*_step),Color.WHITE,false,1)
	for pin: Array in draft:
		var p := Vector2i(pin[0],pin[1])
		var center := _origin+(Vector2(p)+Vector2(.5,.5))*_step
		var radius := clampf(_step*.4,4,8)
		canvas.draw_circle(center,radius+2,Color("051017"))
		canvas.draw_circle(center,radius,AMBER if _blocked(p) else CYAN)
		canvas.draw_circle(center,radius*.4,Color("051017"))


func _accept() -> void:
	if _fixed or dialog.get_ok_button().disabled or sheet.area!=_area or not sheet._check(): return
	reset([] if _automatic else draft)
	vary = variation.text.strip_edges()
	sheet._edited()
