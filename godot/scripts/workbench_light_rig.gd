extends Node

## Placed lights and backdrop sheets, edited where they are seen. A narrow dock beside the picture, not a
## window: the World stays in view and in play. While it is open on Lights, a left drag on a lamp moves it and
## a left drag on its far mark turns it and sets how far it reaches. Every other click goes where it always did.
const Lights = preload("res://scripts/light_fixtures.gd")
const Sheets = preload("res://scripts/depth/strata_backdrops.gd")
const FIELDS := {"lights":[["aim","Aim°",1.0,"Clockwise from the right. 90 points down"],["spread","Spread°",1.0,"How wide the light opens. 360 shines all round"],["reach","Reach",4.0,"Cells"],
		["strength","Strength",0.05,""],["falloff","Falloff",0.05,"0 stays bright to its end"],["soft","Softness",0.05,"Edge of the beam and of every shadow it casts"],
		["length","Length",2.0,"Of a tube, or the long side of a panel"],["width","Width",1.0,"The short side of a panel"],["scale","Pattern size",0.05,""],["drift","Pattern drift",0.05,"Turns or slides the pattern"],["flicker","Failing",0.05,"How badly it stutters. 0 is steady"]],
	"backdrops":[["depth","Depth",0.05,"1 is furthest and hardly moves"],["opacity","Opacity",0.05,""],["parallax","Parallax",0.05,"How much this sheet follows the depth above"],["scale","Size",0.05,""],
		["height","Height",0.02,"Raises or lowers it"],["density","Density",0.05,"More towers, thicker mist, heavier rain"],["drift","Drift",0.05,""]]}
var wb: Control
var dock := PanelContainer.new()
var rows := {"lights":[],"backdrops":[]}
var chosen := {"lights":-1,"backdrops":-1}
var _before := {}
var _tabs := TabContainer.new()
var _ui := {}
var _overlay := Control.new()
var _held := ""                     # "place", "aim" or a drag of either
var _note := Label.new()
var _commit := Timer.new()
var _busy := false

func mount(bench: Control) -> void:
	wb = bench
	name = "LightRig"
	dock.name = "LightRigDock"
	dock.custom_minimum_size.x = 292
	dock.hide()
	dock.top_level = true            # beside the picture, not a row above it
	wb.add_child(dock)
	dock.z_index = 60
	var box := VBoxContainer.new()
	dock.add_child(box)
	var top := HBoxContainer.new()
	box.add_child(top)
	var title := Label.new()
	title.text = "Lights and backdrops"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	_button(top,"Picture…","WebGL preview, daylight and torch" if OS.has_feature("web") else "Relief, bloom, haze, exposure and quality",func() -> void: wb.lighting.open())
	_button(top,"Undo","Takes back the last change made here",undo)
	_button(top,"×","Close. Lights and backdrops stay as they are",close)
	box.add_child(_tabs)
	_page("lights","Lights",Lights.KIND_NAMES)
	_page("backdrops","Backdrops",Sheets.KIND_NAMES)
	_tabs.tab_changed.connect(func(_i: int) -> void: _overlay.queue_redraw())
	_note.add_theme_font_size_override("font_size",12)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size.x = 270
	box.add_child(_note)
	_overlay.name = "LightRigOverlay"
	_overlay.set_meta("strata_independent_overlay",true)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.clip_contents = true
	_overlay.z_index = 91
	_overlay.draw.connect(_draw_marks)
	wb.host.world_view.add_child(_overlay)
	_commit.one_shot = true
	_commit.wait_time = 0.3
	_commit.timeout.connect(commit)
	add_child(_commit)
	set_process(false)

func _button(parent: Control, text: String, hint: String, act: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = hint
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(act)
	parent.add_child(b)
	return b

func _page(list: String, title: String, kinds: Array) -> void:
	var page := VBoxContainer.new()
	page.name = title
	_tabs.add_child(page)
	var ui := {}
	_ui[list] = ui
	var line := HBoxContainer.new()
	page.add_child(line)
	ui.pick = OptionButton.new()
	ui.pick.clip_text = true
	ui.pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui.pick.item_selected.connect(func(i: int) -> void: chosen[list] = i; refresh())
	line.add_child(ui.pick)
	ui.on = CheckBox.new()
	ui.on.text = "On"
	ui.on.toggled.connect(func(on: bool) -> void: change(list,"on",on))
	line.add_child(ui.on)
	var add := MenuButton.new()
	add.text = "Add"
	add.flat = false
	for kind: String in kinds: add.get_popup().add_item(kind)
	if list == "lights":
		add.get_popup().add_separator("Ready-made")
		for row: Array in Lights.STARTERS: add.get_popup().add_item(row[0])
	add.get_popup().index_pressed.connect(func(i: int) -> void: add_row(list,i))
	line.add_child(add)
	ui.remove = _button(line,"Delete","",func() -> void: remove_row(list))
	var choice := HBoxContainer.new()
	page.add_child(choice)
	ui.colour = ColorPickerButton.new()
	ui.colour.custom_minimum_size = Vector2(44,24)
	ui.colour.edit_alpha = false
	ui.colour.color_changed.connect(func(c: Color) -> void: change(list,"colour",c.to_html(false)))
	choice.add_child(ui.colour)
	ui.select = OptionButton.new()
	ui.select.clip_text = true
	ui.select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for text: String in (Lights.PATTERN_NAMES if list == "lights" else Sheets.FRONT_NAMES): ui.select.add_item(text)
	ui.select.item_selected.connect(func(i: int) -> void: change(list,"pattern" if list == "lights" else "front_of",Lights.PATTERNS[i] if list == "lights" else Sheets.FRONT_OF[i]))
	choice.add_child(ui.select)
	if list == "lights":
		var switches := HBoxContainer.new()
		page.add_child(switches)
		for row: Array in [["shadows","Casts shadows","Cells, doors and falling pieces stand in its way"],["mounted","Goes out if its mount breaks","The lamp dies when nothing firm is left beside it"],["rear","Hangs on the wall behind","It lights that wall past whatever stands in front. Play takes only an edge of it, and throws no shadow from it"]]:
			ui[row[0]] = CheckBox.new()
			ui[row[0]].text = row[1]
			ui[row[0]].tooltip_text = row[2]
			if OS.has_feature("web"):
				ui[row[0]].text = {"shadows":"Shadows","mounted":"Breakable mount","rear":"On rear wall"}[row[0]]
				ui[row[0]].tooltip_text = row[2] + ". Saved for Vulkan. No effect in WebGL preview."
			ui[row[0]].add_theme_font_size_override("font_size",12)
			ui[row[0]].toggled.connect(func(on: bool) -> void: change(list,row[0],on))
			switches.add_child(ui[row[0]])
		ui.profile = OptionButton.new()
		for text: String in Lights.PROFILE_NAMES: ui.profile.add_item(text)
		ui.profile.tooltip_text = "How the light spreads over its cone. Even to the edge, fading to the sides like a bare tube, or a bright middle with a dim spill"
		ui.profile.item_selected.connect(func(i: int) -> void: change(list,"profile",Lights.PROFILES[i]))
		choice.add_child(ui.profile)
		_button(choice,"Place","Click in the World to put this lamp there",func() -> void: _held = "place"; _say("Click in the World to put the lamp there."))
	else:
		_button(choice,"↑","Further back in the list",func() -> void: move_row(-1))
		_button(choice,"↓","Nearer the front",func() -> void: move_row(1))
		ui.source = OptionButton.new()
		for key: String in Sheets.SOURCES: ui.source.add_item(key.capitalize())
		ui.source.item_selected.connect(func(i: int) -> void: change(list,"source",Sheets.SOURCES[i]))
		choice.add_child(ui.source)
		ui.seed = SpinBox.new()
		ui.seed.max_value = 9999
		ui.seed.tooltip_text = "Another arrangement"
		ui.seed.value_changed.connect(func(v: float) -> void: change(list,"seed",int(v)))
		choice.add_child(ui.seed)
	var grid := GridContainer.new()
	grid.columns = 3
	page.add_child(grid)
	var ranges: Dictionary = Lights.RANGES if list == "lights" else Sheets.RANGES
	for field: Array in FIELDS[list]:
		var label := Label.new()
		label.text = field[1]
		label.tooltip_text = field[3]
		label.mouse_filter = Control.MOUSE_FILTER_PASS
		label.custom_minimum_size.x = 88
		label.add_theme_font_size_override("font_size",12)
		grid.add_child(label)
		var slider := HSlider.new()
		var limit: Array = ranges.get(field[0],Lights.EXTRA.get(field[0],[0.0,1.0]))
		slider.min_value = 0.0 if field[0] == "aim" else limit[0]
		slider.max_value = limit[1]
		slider.step = field[2]
		slider.custom_minimum_size = Vector2(130,18)
		slider.focus_mode = Control.FOCUS_NONE
		slider.value_changed.connect(func(v: float) -> void: change(list,field[0],v))
		grid.add_child(slider)
		var figure := Label.new()
		figure.custom_minimum_size.x = 40
		figure.add_theme_font_size_override("font_size",12)
		grid.add_child(figure)
		ui[field[0]] = [label,slider,figure]

func open(tab: int = 0) -> bool:
	if wb.applied.is_empty(): return wb.refuse("Wait for the Workbench to finish opening its canvas.")
	pull()
	_tabs.current_tab = tab
	dock.show()
	set_process(true)
	if OS.has_feature("web"):
		_say(("WebGL preview on." if wb.lighting.values.on else "Turn preview on in Picture…") + " Shadows and mount damage are saved for Vulkan.")
	else:
		_say("Vulkan draws these. They are kept with the scene when you save it." if CyberMaterialRelief.available().is_empty() else CyberMaterialRelief.available())
	return true

func close() -> void:
	commit()
	_held = ""
	dock.hide()
	set_process(false)
	_overlay.queue_redraw()

func _process(_d: float) -> void:
	var area: Rect2 = wb.host.world_view.get_global_rect()
	dock.reset_size()
	dock.global_position = Vector2(area.end.x-dock.size.x-8,area.position.y+8)
	if not _commit.is_stopped() or not _held.is_empty(): _overlay.queue_redraw()
	elif _overlay.visible: _overlay.queue_redraw()        # the camera may have moved
	if _commit.is_stopped() and _held.is_empty() and _signature() != _seen: pull()

var _seen := []
func _signature() -> Array: return [wb.strata.placed_lights(),wb.strata.backdrops()] if is_instance_valid(wb.strata) else [[],[]]

# From the scene, when it was opened, replaced or changed elsewhere.
func pull() -> void:
	_seen = _signature().duplicate(true)
	rows = {"lights":_seen[0].duplicate(true),"backdrops":_seen[1].duplicate(true)}
	refresh()

func _row(list: String) -> Dictionary:
	return rows[list][chosen[list]] if chosen[list] >= 0 and chosen[list] < rows[list].size() else {}

func refresh() -> void:
	_busy = true
	# How finely long lamps are cut up just now. One section is a lamp seen from its middle alone.
	var quality := clampi(int(wb.lighting.values.quality),0,2)
	var shared := CyberLightEmitters.share(rows.lights,1.0,quality,0)
	for list: String in rows:
		var ui: Dictionary = _ui[list]
		chosen[list] = clampi(chosen[list],-1 if rows[list].is_empty() else 0,rows[list].size()-1)
		ui.pick.clear()
		for i: int in rows[list].size():
			var kind := int((Lights.KINDS if list == "lights" else Sheets.KINDS).find(rows[list][i].kind))
			var lean: bool = list == "lights" and shared[i] > 0 and shared[i]*3 < CyberLightEmitters.wanted(rows.lights[i],quality)
			ui.pick.add_item("%d  %s%s" % [i+1,rows[list][i].name if list == "lights" else Sheets.KIND_NAMES[kind],"  · coarse" if lean else ""])
		if chosen[list] >= 0: ui.pick.select(chosen[list])
		var row := _row(list)
		var none := row.is_empty()
		for key: String in ["on","colour","select","remove"]: ui[key].disabled = none
		for field: Array in FIELDS[list]: ui[field[0]][1].editable = not none
		if none: continue
		ui.on.set_pressed_no_signal(row.on)
		ui.colour.color = Color.html(row.colour)
		ui.select.select(Lights.PATTERNS.find(row.pattern) if list == "lights" else Sheets.FRONT_OF.find(row.front_of))
		if list == "lights":
			for key: String in ["shadows","mounted","rear"]: ui[key].set_pressed_no_signal(row.get(key,false))
			ui.profile.select(Lights.PROFILES.find(row.get("profile",Lights.OPTIONAL.profile)))
			ui.profile.disabled = row.kind == "key"
			if row.kind in ["strip","panel"] and row.on:
				var got: int = shared[chosen.lights]
				var want := CyberLightEmitters.wanted(row,quality)
				_say("Lit from %d section%s along it%s." % [got,"" if got == 1 else "s","" if got >= want else ". %d would be finer, and the scene's %d are shared out" % [want,CyberLightEmitters.STATIONS]])
		else:
			ui.source.visible = row.kind == "picture"
			ui.source.select(Sheets.SOURCES.find(row.source))
			ui.seed.visible = row.kind != "picture"
			ui.seed.set_value_no_signal(row.seed)
		for field: Array in FIELDS[list]:
			var shown := true
			if list == "lights": shown = not (field[0] == "length" and row.kind not in ["strip","panel"]) and not (field[0] == "width" and row.kind != "panel") and not (row.kind == "key" and field[0] in ["reach","spread","falloff"]) and not (field[0] in ["scale","drift"] and row.pattern == "none")
			for part: Control in ui[field[0]]: part.visible = shown
			var raw := float(row.get(field[0],Lights.OPTIONAL.get(field[0],0.0)))
			var value := fposmod(raw,360.0) if field[0] == "aim" else raw
			ui[field[0]][1].set_value_no_signal(value)
			ui[field[0]][2].text = "%d" % value if float(field[2]) >= 1.0 else "%.2f" % value
	_busy = false
	_overlay.queue_redraw()

func change(list: String, key: String, value: Variant) -> void:
	var row := _row(list)
	if _busy or row.is_empty() or row.get(key) == value: return
	_remember()
	row[key] = value
	refresh()
	_show()

func _remember() -> void:
	if _commit.is_stopped() and _held not in ["place!","aim!"]: _before = rows.duplicate(true)

# Shown at once, written to the scene when the hand rests.
func _show() -> void:
	if wb.host.material_relief != null: wb.host.material_relief.fixtures = rows.lights
	_commit.start()

func commit() -> void:
	_commit.stop()
	if wb.host.material_relief != null: wb.host.material_relief.fixtures = null
	if [rows.lights,rows.backdrops] == _signature(): return
	var patch := {"lights":rows.lights.duplicate(true)}
	if rows.backdrops != _signature()[1]: patch.backdrops = rows.backdrops.duplicate(true)
	var was: Array = _signature()[0].duplicate(true)
	if not wb.ensure_strata().set_scenery(patch):
		_say(str(wb.message))
		pull()
		return
	if was != _signature()[0]: wb.paint_editor.record_owner_edit(preload("res://scripts/worldsmith/transaction.gd").done(wb,"Lamp edit","lights",was,_signature()[0]))
	_seen = _signature().duplicate(true)

func undo() -> void:
	if _before.is_empty(): return
	var now := rows.duplicate(true)
	rows = _before
	_before = now
	refresh()
	_show()
	commit()

func add_row(list: String, kind: int) -> void:
	if rows[list].size() >= (Lights.MOST if list == "lights" else Sheets.MOST):
		_say("That is as many as a scene can hold.")
		return
	_remember()
	if list == "lights":
		var middle: Vector2 = wb.host.camera_origin+Vector2(wb.host.current_view_size)*0.5
		var extent := Vector2(wb.host.world_extent)
		var at := middle.clamp(Vector2.ZERO,extent-Vector2.ONE)
		rows.lights.append(Lights.fresh(Lights.KINDS[kind],at) if kind < Lights.KINDS.size() else Lights.starter(clampi(kind-Lights.KINDS.size()-1,0,Lights.STARTERS.size()-1),at))
	else:
		if Sheets.KINDS[kind] == "city3d" and rows.backdrops.any(func(r: Dictionary) -> bool: return r.kind == "city3d"):
			_say("One 3D city at a time. Use a skyline or a ridge for more.")
			return
		rows.backdrops.append(Sheets.fresh(Sheets.KINDS[kind]))
	chosen[list] = rows[list].size()-1
	refresh()
	_show()
	commit()

func remove_row(list: String) -> void:
	if _row(list).is_empty(): return
	_remember()
	rows[list].remove_at(chosen[list])
	refresh()
	_show()
	commit()

func move_row(by: int) -> void:
	var at: int = chosen.backdrops
	if at < 0 or at+by < 0 or at+by >= rows.backdrops.size(): return
	_remember()
	var row: Dictionary = rows.backdrops.pop_at(at)
	rows.backdrops.insert(at+by,row)
	chosen.backdrops = at+by
	refresh()
	_show()
	commit()

func _say(text: String) -> void: _note.text = text

# ---- on the canvas
func _screen(cell: Vector2) -> Vector2:
	var area: Rect2 = wb.host.view_content_rect()
	return area.position+(cell-Vector2(wb.host.camera_origin))/Vector2(wb.host.current_view_size)*area.size

func _far_mark(row: Dictionary) -> Vector2:
	# Held inside the picture, so a long beam can still be turned.
	var from := _screen(Vector2(row.at[0],row.at[1])+Vector2(0.5,0.5))
	var step := Vector2.from_angle(deg_to_rad(row.aim))
	var area: Rect2 = wb.host.view_content_rect().grow(-14.0)
	var far := from+step*(90.0 if row.kind == "key" else float(row.reach)*area.size.x/float(wb.host.current_view_size.x))
	return far if area.has_point(far) or not area.has_point(from) else from+step*minf(from.distance_to(far),_to_edge(area,from,step))

static func _to_edge(area: Rect2, from: Vector2, step: Vector2) -> float:
	var x := (area.end.x-from.x)/step.x if step.x > 0.0001 else (area.position.x-from.x)/step.x if step.x < -0.0001 else INF
	var y := (area.end.y-from.y)/step.y if step.y > 0.0001 else (area.position.y-from.y)/step.y if step.y < -0.0001 else INF
	return minf(x,y)

func editing() -> bool: return dock.visible and _tabs.current_tab == 0

func _draw_marks() -> void:
	if not editing(): return
	for i: int in rows.lights.size():
		var row: Dictionary = rows.lights[i]
		var at := _screen(Vector2(row.at[0],row.at[1])+Vector2(0.5,0.5))
		var ink := Color.html(row.colour) if row.on else Color(0.5,0.5,0.5)
		_overlay.draw_circle(at,7.0,Color(0,0,0,0.65))
		_overlay.draw_circle(at,5.0,ink)
		if i != chosen.lights: continue
		var far := _far_mark(row)
		_overlay.draw_arc(at,10.0,0.0,TAU,24,Color.WHITE,1.5)
		_overlay.draw_line(at,far,Color(ink,0.7),1.0)
		_overlay.draw_circle(far,5.0,Color(0,0,0,0.65))
		_overlay.draw_circle(far,3.5,Color.WHITE)
		if row.kind in ["spot","projector"] and row.spread < 359.0:
			for side: float in [-0.5,0.5]: _overlay.draw_line(at,at+(far-at).rotated(deg_to_rad(row.spread)*side),Color(ink,0.4),1.0)
		if row.kind in ["strip","panel"]:
			# The lamp itself, as long and as wide as it shines, and how far its light spreads from its two ends.
			var aim := Vector2.from_angle(deg_to_rad(row.aim))
			var along := aim.orthogonal()*float(row.length)*0.5
			var deep := aim*float(row.get("width",Lights.OPTIONAL.width))*0.5 if row.kind == "panel" else Vector2.ZERO
			var middle := Vector2(row.at[0],row.at[1])+Vector2(0.5,0.5)
			if row.kind == "panel":
				var corners := PackedVector2Array([_screen(middle-along-deep),_screen(middle+along-deep),_screen(middle+along+deep),_screen(middle-along+deep)])
				_overlay.draw_colored_polygon(corners,Color(ink,0.35))
				corners.append(corners[0])
				_overlay.draw_polyline(corners,ink,1.5)
			else: _overlay.draw_line(_screen(middle-along),_screen(middle+along),ink,3.0)
			if row.spread < 359.0:
				for side: float in [-1.0,1.0]:
					var end := _screen(middle-along*side+deep)
					_overlay.draw_line(end,end+(far-at).rotated(deg_to_rad(row.spread)*0.5*side)*0.6,Color(ink,0.4),1.0)

# True when the click was for a lamp. Everything else goes on to the tool in hand.
func world_input(event: InputEvent) -> bool:
	if not editing() or not event is InputEventMouse: return false
	if event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT: return false
		if not event.pressed:
			var was := _held
			_held = ""
			if was in ["place!","aim!"]: commit(); return true
			return false
		if _held == "place" and not _row("lights").is_empty():
			_remember()
			_held = "place!"
			_drag(event.position)
			return true
		if not _row("lights").is_empty() and _far_mark(_row("lights")).distance_to(event.position) < 10.0:
			_remember()
			_held = "aim!"
			return true
		for i: int in rows.lights.size():
			if _screen(Vector2(rows.lights[i].at[0],rows.lights[i].at[1])+Vector2(0.5,0.5)).distance_to(event.position) < 11.0:
				_remember()
				chosen.lights = i
				_held = "place!"
				refresh()
				return true
		return false
	if event is InputEventMouseMotion and _held in ["place!","aim!"]:
		_drag(event.position)
		return true
	return false

func _drag(at: Vector2) -> void:
	var row := _row("lights")
	if row.is_empty(): return
	var area: Rect2 = wb.host.view_content_rect()
	var cell: Vector2 = Vector2(wb.host.camera_origin)+(at-area.position)/area.size*Vector2(wb.host.current_view_size)
	if _held == "place!":
		cell = cell.floor().clamp(Vector2.ZERO,Vector2(wb.host.world_extent)-Vector2.ONE)
		row.at = [int(cell.x),int(cell.y)]
	else:
		var arm := cell-Vector2(row.at[0],row.at[1])-Vector2(0.5,0.5)
		if arm.length() < 3.0: return
		row.aim = roundf(fposmod(rad_to_deg(arm.angle()),360.0))
		if row.kind != "key" and area.grow(-20.0).has_point(at): row.reach = clampf(roundf(arm.length()),Lights.RANGES.reach[0],Lights.RANGES.reach[1])
	refresh()
	if wb.host.material_relief != null: wb.host.material_relief.fixtures = rows.lights
