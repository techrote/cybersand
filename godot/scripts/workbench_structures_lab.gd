extends Window

## A non-modal editor over the same Workbench and native owner. Only Apply
## crosses the authoring boundary. No live body ID is ever copied into a start.
const Doc = preload("res://scripts/workbench_structures_document.gd")
const Overlay = preload("res://scripts/workbench_structures_overlay.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const NONE := Vector2i(-1,-1)
const LABELS := {"strength":"Strength","bending":"Bending","transfer":"Load transfer",
	"impact_threshold":"Impact onset","impact_transfer":"Impact transfer",
	"mass":"Mass","inertia":"Inertia","com_x":"Centre X","com_y":"Centre Y"}
const HISTORY := 32
const TOOLS := {"Idle":"The usual canvas tools are active.",
	"Pick":"Click a join, region, foreground or Play cell. Pick again to reach overlapping features.",
	"Fixed to hull":"Drag over existing Play cells. Damage can still remove a hardpoint.",
	"Region":"Drag a load or body region. A transfer of zero isolates a bay.",
	"Join":"Drag from fixed Play support A to load B. Two clicks work too.",
	"Foreground":"Drag a front panel. Assign actor contact, load bonds and fallout independently.",
	"Deck":"Drag a walkway over empty Play. Jump up from below. Down + Jump drops through.",
	"Ladder":"Drag a climbable strip. Up / Down grips, sideways or Jump releases.",
	"Paste":"Click the new origin. Copies settings and bonds, leaving Play paint unchanged.",
	"Move":"Redraw the selected box or drag between two new join endpoints."}

var ctl: Node
var wb: Control
var overlay: Control
var draft: Dictionary = {}
var applied: Dictionary = {}
var selected := ""
var table := "defaults"
var picked := NONE
var anchor := NONE
var cursor := NONE
var tool := "Idle"
var missing := {}
var live_joins := {}
var _clipboard := {}
var _undo: Array = []
var _redo: Array = []
var _generation := -1
var _hash := 0
var _due := 0
var _observed := {}
var _notice: Label
var _state: Label
var _event: Label
var _details: Label
var _settings: Label
var _warning: Label
var _guide: Label
var _name_field: LineEdit
var _target: OptionButton
var _tool: OptionButton
var _bond: OptionButton
var _links: Control
var _physical: CheckBox
var _fixed: CheckBox
var _front_material: OptionButton
var _traversal: OptionButton
var _break: Button
var _body_source: Button
var _pause: Button
var _breakable: CheckBox
var _save: Button
var _back: Button
var _forward: Button
var _fields := {}
var _names := {}
var _pages := {}
var _tabs := {}
var _page := "Inspect"
var _scroll: ScrollContainer
var _live := false
var _unsaved := false


func _button(parent: Control, caption: String, action: Callable, hint := "") -> Button:
	var button: Button = ctl._button(parent,caption,func() -> void:
		wb._commit_field(self)
		action.call())
	button.tooltip_text = hint
	button.focus_mode = Control.FOCUS_NONE
	return button


func _label(parent: Control, caption: String, color := Color("c2d1df")) -> Label:
	var label: Label = ctl._label(parent,caption)
	if parent is HBoxContainer: label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.add_theme_color_override("font_color",color)
	return label


func _choice(parent: Control, callback: Callable) -> OptionButton:
	var select := OptionButton.new()
	select.fit_to_longest_item = false
	select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	select.item_selected.connect(callback)
	parent.add_child(select)
	return select


func _check(parent: Control, caption: String, callback: Callable, on := false) -> CheckBox:
	var check := CheckBox.new()
	check.text = caption
	check.button_pressed = on
	check.toggled.connect(callback)
	parent.add_child(check)
	return check


func mount(controller: Node) -> VBoxContainer:
	ctl = controller
	wb = ctl.bench
	title = "Structures & Mechanics Lab"
	transient = true
	exclusive = false
	force_native = false
	min_size = Vector2i(438,370)
	content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	theme = wb.theme
	close_requested.connect(hide)
	overlay = Overlay.new()
	overlay.mount(self)
	visibility_changed.connect(func() -> void:
		overlay.visible = visible
		set_process(visible)
		if not visible: anchor = NONE)
	set_process(false)
	ctl.turn_finished.connect(_sample)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+side,12)
	add_child(margin)
	margin.draw.connect(func() -> void: margin.draw_rect(Rect2(Vector2.ZERO,margin.size),Color("0e1926")))
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(_scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",6)
	_scroll.add_child(body)
	var actions: HFlowContainer = ctl._row(body)
	_button(actions,"Apply",func() -> void: apply_draft(false),"Paused · update the authored start and active mechanics.")
	_button(actions,"Try live",func() -> void: apply_draft(true),"Only change the running experiment. Save start keeps the authored settings.")
	_button(actions,"Revert",revert,"Stage the last applied start. Apply to end an experiment.")
	_back = _button(actions,"Undo",func() -> void: history(false))
	_forward = _button(actions,"Redo",func() -> void: history(true))
	_save = _button(actions,"Save start",save)
	_state = _label(body,"",Color("66dfc3"))
	_notice = _label(body,"",Color("ffcd7d"))
	_warning = _label(body,"",Color("ff8b94"))
	var tabs: HFlowContainer = ctl._row(body)
	for caption: String in ["Inspect","Author","Tune","Advanced"]:
		var tab := _button(tabs,caption,show_page.bind(caption))
		tab.toggle_mode = true
		_tabs[caption] = tab
	var common := VBoxContainer.new()
	body.add_child(common)
	_pages["common"] = common
	var row := HBoxContainer.new()
	common.add_child(row)
	_tool = _choice(row,func(i: int) -> void: arm(_tool.get_item_text(i)))
	_tool.custom_minimum_size.x = 126
	_tool.size_flags_horizontal = Control.SIZE_FILL
	for name_: String in TOOLS: _tool.add_item(name_)
	_target = _choice(row,_select_target)
	_target.tooltip_text = "Map defaults, material rules and every authored connection or assembly."
	_guide = _label(common,"")
	var layers: HFlowContainer = ctl._row(common)
	_check(layers,"Play collision",func(on: bool) -> void: overlay.collision = on).tooltip_text = "Blue native fixed samples and loose body bounds, while Structures is active."
	_check(layers,"Connections",func(on: bool) -> void: overlay.connections = on,true).tooltip_text = "Mint roots, amber joins, pink missing or severed endpoints."
	_check(layers,"Occlusion",func(on: bool) -> void: overlay.occlusion = on).tooltip_text = "Purple outlines show the authored foreground coverage."
	for caption: String in ["Inspect","Author","Tune","Advanced"]:
		var panel := VBoxContainer.new()
		panel.add_theme_constant_override("separation",6)
		body.add_child(panel)
		_pages[caption] = panel
	_build_inspection(_pages.Inspect)
	_build_author(_pages.Author)
	_build_tuning(_pages.Tune)
	show_page("Inspect")
	return _pages.Advanced


func _build_inspection(page: Control) -> void:
	var actions: HFlowContainer = ctl._row(page)
	_breakable = _check(actions,"Breakable",func(on: bool) -> void: wb.breakable.want(on))
	_breakable.tooltip_text = "Start shared structural collapse. Switching off restores the authored start."
	_pause = _button(actions,"Pause",wb.toggle_pause)
	_button(actions,"Step",wb.step_once)
	_break = _button(actions,"Cut join",break_selected)
	_body_source = _button(actions,"Tune body source",tune_body_source)
	_body_source.tooltip_text = "Edit the original panel or stage a one-cell region at the captured source. Applies on the next release."
	_body_source.hide()
	_details = _label(page,"")
	page.add_child(HSeparator.new())
	_label(page,"WHY DID THIS FALL?",Color("ffcd7d"))
	_event = _label(page,"")
	page.add_child(HSeparator.new())
	_label(page,"EFFECTIVE SETTINGS · SOURCE",Color("66dfc3"))
	_settings = _label(page,"")


func _build_author(page: Control) -> void:
	var tools: HFlowContainer = ctl._row(page)
	for label: String in ["Fixed to hull","Region","Join","Foreground","Deck","Ladder"]:
		_button(tools,label,arm.bind(label),TOOLS[label])
	var edit: HFlowContainer = ctl._row(page)
	_button(edit,"Redraw",arm.bind("Move"))
	_button(edit,"Copy",copy)
	_button(edit,"Paste",arm.bind("Paste"))
	_button(edit,"Duplicate",func() -> void:
		if copy(): arm("Paste"))
	_button(edit,"Remove",remove)
	var named := HBoxContainer.new()
	page.add_child(named)
	_name_field = LineEdit.new()
	_name_field.placeholder_text = "Label for this connection or region"
	_name_field.max_length = 40
	_name_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_field.text_submitted.connect(func(_text: String) -> void: _rename())
	named.add_child(_name_field)
	_button(named,"Rename",_rename,"Stage a display name. Existing bonds keep their stable references.")
	_fixed = _check(page,"Fixed to hull",func(on: bool) -> void: _set_property("fixed",on))
	_links = VBoxContainer.new()
	page.add_child(_links)
	var material := HBoxContainer.new()
	_links.add_child(material)
	_label(material,"Front material")
	_front_material = _choice(material,func(i: int) -> void: _set_property("material",_front_material.get_item_id(i)))
	for i: int in wb._material.item_count:
		if wb._material.is_item_separator(i) or wb._material.get_item_id(i) <= 0: continue
		_front_material.add_item(wb._material.get_item_text(i),wb._material.get_item_id(i))
	var contact := HBoxContainer.new()
	_links.add_child(contact)
	_label(contact,"Contact")
	_traversal = _choice(contact,func(i: int) -> void:
		_set_property("traversal",null if i == 0 else Doc.TRAVERSAL[i-1]))
	for caption: String in ["Pass through","One-way deck","Deck · Down + Jump to drop","Ladder · Up / Down"]:
		_traversal.add_item(caption)
	_traversal.tooltip_text = "Attached decks support Afterimage and Cableworks. Afterimage can drop and climb. Play cells and released pieces remain solid."
	var options: HFlowContainer = ctl._row(_links)
	_physical = _check(options,"Physical fallout",func(on: bool) -> void: _set_property("physical",on))
	_physical.tooltip_text = "On release, wait for a clear Play destination and hand the whole panel to ObjectShard."
	_check(options,"Fade near pilot",func(on: bool) -> void: wb.foreground.fade = on,wb.foreground.fade).tooltip_text = "View only. Keeps both Play material and scenery intact."
	var row := HBoxContainer.new()
	_links.add_child(row)
	_bond = _choice(row,func(_i: int) -> void: pass)
	_button(row,"Link / unlink",_link)
	_label(_links,"Bonds carry Play load. The last broken bond releases this piece. Physical fallout becomes solid when Play is clear.")
	_label(page,"Use Idle to paint Play. Drag a join from a hardpoint to a beam. A visual overlap carries no load.")


func _build_tuning(page: Control) -> void:
	var row: HFlowContainer = ctl._row(page)
	_button(row,"Map defaults",func() -> void: select("defaults",""))
	_button(row,"Rule for picked material",material_rule)
	_label(page,"Checked fields override inherited values. Join or body overrides win, then the last covering region, material and map.")
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation",8)
	page.add_child(grid)
	for key: String in LABELS:
		var enabled := _check(grid,LABELS[key],_override.bind(key))
		var field := SpinBox.new()
		field.min_value = Doc.LIMITS[key][0]
		field.max_value = Doc.LIMITS[key][1]
		field.step = 0.001
		field.custom_minimum_size.x = 148
		field.prefix = "" if key in ["impact_threshold","com_x","com_y"] else "×"
		field.suffix = "cells/s" if key == "impact_threshold" else "cells" if key.begins_with("com_") else ""
		field.value_changed.connect(_tune.bind(key))
		grid.add_child(field)
		var source := _label(grid,"")
		source.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_fields[key] = {"enabled":enabled,"field":field,"source":source}
	_label(page,"Impact onset is speed lost in a turn. Transfer 0 isolates. Body tuning uses the first structural cell on release.")


func open() -> void:
	_sync_world()
	if _page == "Advanced": show_page("Inspect")
	arm("Pick")
	_refresh()
	var available := Vector2i(wb.get_window().get_visible_rect().size)
	var chosen := Vector2i(504,690).min(available-Vector2i(36,76)).max(min_size)
	popup(Rect2i(Vector2i(maxi(4,available.x-chosen.x-16),45),chosen))
	_sample()


func show_page(caption: String) -> void:
	_page = caption
	for name_: String in _tabs:
		_tabs[name_].set_pressed_no_signal(name_ == caption)
		_pages[name_].visible = name_ == caption
	_pages.common.visible = caption != "Advanced"
	if caption == "Advanced": arm("Idle")
	_scroll.scroll_vertical = 0


func extent() -> Vector2i:
	return Setup.extent_of(wb.applied)


func _sync_world() -> void:
	if wb.applied.is_empty(): return
	var generation: int = ctl.host.last_uploaded_world_generation
	var current: Dictionary = wb.applied.get("structures",Doc.fresh())
	if generation == _generation and current == applied: return
	_generation = generation
	applied = current.duplicate(true)
	draft = applied.duplicate(true)
	_live = false
	_unsaved = false
	_undo.clear()
	_redo.clear()
	_observed.clear()
	live_joins.clear()
	picked = NONE
	anchor = NONE
	selected = ""
	table = "defaults"
	_say("")
	_refresh()


func _say(message: String) -> bool:
	_notice.visible = not message.is_empty()
	_notice.text = message
	return false


func _process(_delta: float) -> void:
	if not visible or wb.applied.is_empty() or Time.get_ticks_msec() < _due: return
	_sync_world()
	_sample()


func _status() -> void:
	var run := "paused" if ctl.host.paused else "playing"
	var mode := "Breakable" if wb.breakable.awake else "Structures" if ctl.active() else "Mechanics off"
	var scope := "Staged" if draft != applied else "Applied · save pending" if _unsaved else "Authored start"
	_state.text = "%s · %s   /   %s%s" % [mode,run,scope," · live trial" if _live else ""]
	_pause.text = "Play" if ctl.host.paused else "Pause"
	_breakable.set_pressed_no_signal(wb.breakable.wanted)
	_break.visible = table in ["foreground","joins"]
	_break.text = "Cut join" if table == "joins" else "Release"
	_break.disabled = not ctl.active() or not ctl.host.paused
	_back.disabled = _undo.is_empty()
	_forward.disabled = _redo.is_empty()
	_save.disabled = draft != applied
	_save.tooltip_text = "Apply your staged edits first." if _save.disabled else "Save this start under the current Workbench name."


func _check_links() -> void:
	_hash = hash(wb.applied.edits)
	missing.clear()
	for join: Dictionary in draft.joins:
		var a := Doc.point(join.a)
		var b := Doc.point(join.b)
		if live_joins.get(join.id,{}).get("missing",false): missing[join.id] = "live endpoint lost"
		elif Doc.material_at(wb,a) != int(join.ma): missing[join.id] = "support A changed"
		elif Doc.material_at(wb,b) != int(join.mb): missing[join.id] = "load B changed"
		elif not Doc.effective(draft,a,join.ma).fixed: missing[join.id] = "A needs Fixed to hull"
	_warning.visible = not missing.is_empty()
	if _warning.visible:
		var id: String = selected if missing.has(selected) else missing.keys()[0]
		_warning.text = "%d incomplete · %s · %s. Redraw or repair." % [missing.size(),id,missing[id]]


func _ready_to_edit() -> bool:
	if not ctl.host.paused: return _say("Pause before editing or applying.")
	if wb.busy() or wb.step_requested or ctl._enable_pending or not wb._editable_authored_world() \
			or ctl.host.last_uploaded_world_generation != _generation:
		return _say("Wait for the current World or edit to settle.")
	if ctl.active() and (ctl.material.pending() or not ctl.material._boundary()): return _say("Waiting for a completed native turn.")
	return true


func _stage(next: Dictionary) -> bool:
	var reason := Doc.problem(next,extent(),Setup._stamp_material)
	if not reason.is_empty():
		_refresh()
		return _say(reason)
	if draft != next:
		_undo.append(draft)
		if _undo.size() > HISTORY: _undo.pop_front()
		_redo.clear()
		draft = next
	_say("")
	_refresh()
	return true


func history(forward: bool) -> void:
	var from: Array = _redo if forward else _undo
	if from.is_empty(): return
	(_undo if forward else _redo).append(draft)
	draft = from.pop_back()
	_say("Redo staged." if forward else "Undo staged.")
	_refresh()


func revert() -> void:
	_stage(applied.duplicate(true))
	if _live: _say("Apply to send the authored settings back to the World.")


func apply_draft(temporary: bool) -> bool:
	if not _ready_to_edit(): return false
	var reason := Doc.problem(draft,extent(),Setup._stamp_material)
	if not reason.is_empty(): return _say(reason)
	_check_links()
	if temporary and not ctl.active(): return _say("Enable Breakable for a live trial.")
	var result: Dictionary = ctl.structures.apply(draft.duplicate(true))
	if not result.get("accepted",false): return _say(str(result.get("reason","Structures refused the edit.")))
	_live = temporary
	if not temporary:
		_unsaved = _unsaved or draft != applied
		var was := applied
		applied = draft.duplicate(true)
		if applied == Doc.fresh(): wb.applied.erase("structures")
		else: wb.applied.structures = applied.duplicate(true)
		if was != applied and not ctl.active(): wb.paint_editor.record_owner_edit(preload("res://scripts/worldsmith/transaction.gd").done(wb,"Structures edit","structures",was,applied))
	_say("Live trial only. Save keeps the authored start." if temporary else "Applied. Save start to keep the changes.")
	_refresh()
	return true


func save() -> void:
	if draft != applied:
		_say("Apply first. Save start omits all staged edits.")
		return
	if wb.save_setup():
		_unsaved = false
		_say("Saved start · "+wb._name.text)
	else: _say(wb.message)
	_status()


func break_selected() -> void:
	if not ctl.active() or not _ready_to_edit(): return
	var accepted: bool = ctl.structures.cut_join(selected) if table == "joins" else ctl.structures.release(selected)
	_say("Live cut only. Again restores the authored start." if accepted else "No live attachment released. Check selection, occupancy and Apply.")
	_due = 0


# Never put a live handle in a start. Only intact, original capture geometry
# still identifies the first source cell. Split children inherit their parent.
func _body_origin(body: Dictionary) -> Dictionary:
	if not body.get("has_body",false): return {}
	for panel: Dictionary in draft.foreground:
		var state: Dictionary = wb.foreground.state(panel.id)
		if state.get("phase") == "physical" and state.body_id == body.id and state.generation == body.generation:
			return {"panel":panel.id}
	if body.get("fragment",true) or body.get("geometry_revision",0) != 1 or not body.has("roles"): return {}
	var index: int = body.roles.find(1)
	if index < 0: return {}
	var cell := Vector2i(body.origin_x+index%body.width,body.origin_y+floori(float(index)/body.width))
	var kind := Doc.material_at(wb,cell)
	if not kind or kind != body.materials[index]: return {}
	return {"cell":cell,"material":kind}


func tune_body_source() -> void:
	if not _ready_to_edit() or picked == NONE: return
	var body: Dictionary = ctl.structures.inspect(picked).get("body",{})
	var prior: Dictionary = _observed.get("body",{})
	for field: String in ["session","id","generation","geometry_revision"]:
		if not body.has(field) or body[field] != prior.get(field): return
	var source := _body_origin(body)
	if source.is_empty(): return
	if source.has("panel"):
		select("foreground",source.panel)
	else:
		var cell: Vector2i = source.cell
		var key := ""
		for row: Dictionary in draft.regions:
			if Doc.rect(row) == Rect2i(cell,Vector2i.ONE): key = row.id
		if key.is_empty():
			var next := draft.duplicate(true)
			key = _id("Area")
			next.regions.append({"id":key,"name":"Body "+str(cell),"box":[cell.x,cell.y,1,1],
				"fixed":Doc.effective(draft,cell,source.material).fixed})
			if not _stage(next): return
		select("regions",key)
	show_page("Tune")
	_say("Source selected. Apply and restore the start to test the next release.")

func arm(next: String) -> void:
	if next == "Paste" and _clipboard.is_empty():
		_say("Copy a join, region or foreground assembly first.")
		next = "Idle"
	if next == "Move" and table not in ["joins","regions","foreground"]:
		_say("Select a box or join to redraw.")
		next = "Idle"
	anchor = NONE
	tool = next
	_tool.select(TOOLS.keys().find(tool))
	_guide.text = TOOLS[tool]


func is_join_tool() -> bool:
	return tool == "Join" or (tool == "Move" and table == "joins")


func drag_box() -> Rect2i:
	return Rect2i(anchor.min(cursor),(cursor-anchor).abs()+Vector2i.ONE)


func world_input(event: InputEvent) -> bool:
	if tool == "Idle" or _page == "Advanced" or wb.applied.is_empty() or wb._pan: return false
	if event is InputEventMouseMotion:
		if anchor == NONE: return false
		var cell: Vector2i = ctl.host.world_cell_from_pointer_position(event.position,true)
		if cell.x >= 0: cursor = cell
		return true
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT: return false
	var p: Vector2i = ctl.host.world_cell_from_pointer_position(event.position,true)
	if p.x < 0:
		anchor = NONE
		return true
	cursor = p
	if event.pressed:
		if tool == "Pick": pick(p)
		elif tool == "Paste": paste(p)
		elif anchor == NONE or not is_join_tool(): anchor = p
	elif anchor != NONE:
		if is_join_tool() and p == anchor: return true
		if is_join_tool(): draw_join(anchor,p)
		else: draw_box(drag_box())
		anchor = NONE
	return true


func _id(prefix: String) -> String:
	return prefix+"-"+Crypto.new().generate_random_bytes(12).hex_encode()


func _key(row: Dictionary) -> String:
	return str(row.get("id",row.get("material","")))


func _short(id: String) -> String:
	if _names.has(id): return _names[id]
	return id.left(12)+"…" if id.length() > 16 else id


func _find(list: Array, id: String) -> int:
	return list.find_custom(func(row: Dictionary) -> bool: return _key(row) == id)


func _target_row(source: Dictionary) -> Dictionary:
	if table == "defaults": return source.defaults
	var i := _find(source[table],selected)
	return source[table][i] if i >= 0 else {}


func _rename() -> void:
	if table not in ["regions","joins","foreground"]: return
	var label := _name_field.text.strip_edges()
	_set_property("name",null if label.is_empty() else label)


func _select_target(index: int) -> void:
	var choice: Array = _target.get_item_metadata(index)
	select(choice[0],choice[1])


func select(kind: String, id: String) -> void:
	table = kind
	selected = id
	var row := _target_row(draft)
	if row.has("box"): picked = Doc.rect(row).position
	if row.has("b"): picked = Doc.point(row.b)
	_refresh()


func pick(cell: Vector2i) -> void:
	var hits := []
	var p := Vector2(cell)
	var tolerance := maxf(1.0,5.0/maxf(ctl._overlay._mapping().x.x,0.01))
	for row: Dictionary in draft.joins:
		var nearest := Geometry2D.get_closest_point_to_segment(p,Vector2(Doc.point(row.a)),Vector2(Doc.point(row.b)))
		if p.distance_to(nearest) <= tolerance: hits.append(["joins",row.id])
	for group: String in ["foreground","regions"]:
		for i: int in range(draft[group].size()-1,-1,-1):
			var row: Dictionary = draft[group][i]
			if Doc.rect(row).has_point(cell): hits.append([group,row.id])
	hits.append(["defaults",""])
	var index := (hits.find([table,selected])+1)%hits.size() if cell == picked else 0
	table = hits[index][0]
	selected = hits[index][1]
	picked = cell
	_say("")
	_refresh()


func draw_join(a: Vector2i, b: Vector2i) -> bool:
	var ma := Doc.material_at(wb,a)
	var mb := Doc.material_at(wb,b)
	if ma == 0 or mb == 0: return _say("Missing Play endpoint. Put support A and load B on existing Play material.")
	var next := draft.duplicate(true)
	var row := {"id":_id("Tie")}
	if tool == "Move" and table == "joins":
		row = _target_row(next)
		var prior := selected
		row.id = _id("Tie")
		for front: Dictionary in next.foreground:
			var i: int = front.joins.find(prior)
			if i >= 0: front.joins[i] = row.id
	else: next.joins.append(row)
	row.merge({"a":[a.x,a.y],"b":[b.x,b.y],"ma":ma,"mb":mb},true)
	if not _stage(next): return false
	select("joins",row.id)
	arm("Pick")
	return true


func draw_box(box: Rect2i) -> bool:
	var next := draft.duplicate(true)
	var group := "foreground" if tool in ["Foreground","Deck","Ladder"] else "regions"
	var row: Dictionary
	if tool == "Move":
		group = table
		row = _target_row(next)
		row.id = _id("Front" if group == "foreground" else "Area")
	else:
		if group == "foreground":
			row = {"id":_id("Front"),"material":wb.paint_editor.material_id,"physical":false,"joins":[]}
			if tool == "Deck": row.traversal = "drop"
			if tool == "Ladder": row.traversal = "ladder"
		else:
			row = {"id":_id("Area"),"fixed":tool == "Fixed to hull"}
			if not row.fixed: row.transfer = 1.0
		next[group].append(row)
	row.box = [box.position.x,box.position.y,box.size.x,box.size.y]
	if not _stage(next): return false
	select(group,row.id)
	arm("Pick")
	return true


func material_rule() -> void:
	var material := Doc.material_at(wb,picked)
	if material <= 0:
		_say("Pick a painted Play cell first.")
		return
	if _find(draft.materials,str(material)) < 0:
		var next := draft.duplicate(true)
		next.materials.append({"material":material})
		if not _stage(next): return
	select("materials",str(material))


func _set_property(key: String, value: Variant) -> void:
	var next := draft.duplicate(true)
	var row := _target_row(next)
	if value == null: row.erase(key)
	else: row[key] = value
	_stage(next)


func _tune(value: float, key: String) -> void:
	if _fields[key].enabled.button_pressed: _set_property(key,value)


func _override(on: bool, key: String) -> void:
	_set_property(key,_fields[key].field.value if on else null)


func _link() -> void:
	if _bond.selected < 0: return
	var id: String = _bond.get_item_metadata(_bond.selected)
	var next := draft.duplicate(true)
	var row := _target_row(next)
	if id in row.joins: row.joins.erase(id)
	else: row.joins.append(id)
	_stage(next)


func remove() -> void:
	if table == "defaults":
		_say("Select a material rule, region, join or assembly first.")
		return
	var next := draft.duplicate(true)
	next[table].remove_at(_find(next[table],selected))
	var unlinked := false
	if table == "joins":
		for front: Dictionary in next.foreground:
			if selected in front.joins:
				front.joins.erase(selected)
				unlinked = true
	if _stage(next) and unlinked: _say("Removed this bond from the foreground assembly too.")


func copy() -> bool:
	if table not in ["regions","joins","foreground"]: return _say("Select a region, join or assembly to copy.")
	var row := _target_row(draft).duplicate(true)
	var joins := []
	for id: String in row.get("joins",[]): joins.append(draft.joins[_find(draft.joins,id)].duplicate(true))
	_clipboard = {"table":table,"row":row,"joins":joins}
	_say("Copied "+_short(selected)+" and %d linked bonds. Paste at the new origin." % joins.size())
	return true


func _translate_join(row: Dictionary, offset: Vector2i) -> void:
	row.id = _id("Tie")
	for key: String in ["a","b"]:
		row[key][0] += offset.x
		row[key][1] += offset.y


func paste(at: Vector2i) -> bool:
	if _clipboard.is_empty(): return false
	var next := draft.duplicate(true)
	var row: Dictionary = _clipboard.row.duplicate(true)
	var group: String = _clipboard.table
	if group == "joins": _translate_join(row,at-Doc.point(row.a))
	else:
		var offset := at-Doc.rect(row).position
		row.box[0] = at.x
		row.box[1] = at.y
		row.id = _id("Front" if group == "foreground" else "Area")
		if group == "foreground":
			row.joins = []
			for join: Dictionary in _clipboard.joins.duplicate(true):
				_translate_join(join,offset)
				next.joins.append(join)
				row.joins.append(join.id)
	next[group].append(row)
	if not _stage(next): return false
	select(group,row.id)
	arm("Pick")
	return true

func _describe(group: String, row: Dictionary) -> String:
	match group:
		"defaults": return "Map defaults"
		"materials": return "Material %d" % row.material
		"joins": return "%s  %s → %s" % [_short(row.id),Doc.point(row.a),Doc.point(row.b)]
		"foreground": return "%s  %s · %s · %s" % [_short(row.id),Doc.rect(row).position,row.get("traversal","pass"),"physical" if row.physical else "visual"]
		_: return "%s  %s · %s" % [_short(row.id),Doc.rect(row).position,"fixed" if row.fixed else "region"]


func _refresh() -> void:
	if draft.is_empty(): return
	if table != "defaults" and _find(draft[table],selected) < 0:
		table = "defaults"
		selected = ""
		arm("Pick")
	var row := _target_row(draft)
	_names.clear()
	for group: String in ["joins","regions","foreground"]:
		for entry: Dictionary in draft[group]:
			if entry.has("name"): _names[entry.id] = entry.name
	_name_field.get_parent().visible = row.has("id")
	_name_field.text = row.get("name","")
	_name_field.tooltip_text = row.get("id","")
	_target.clear()
	_target.add_item("Map defaults")
	_target.set_item_metadata(0,["defaults",""])
	for group: String in ["joins","foreground","regions","materials"]:
		for entry: Dictionary in draft[group]:
			var i := _target.item_count
			_target.add_item(_describe(group,entry))
			_target.set_item_metadata(i,[group,_key(entry)])
			_target.set_item_tooltip(i,_key(entry))
			if group == table and _key(entry) == selected: _target.select(i)
	_fixed.visible = table == "regions"
	_fixed.set_pressed_no_signal(row.get("fixed",false))
	_links.visible = table == "foreground"
	if _links.visible:
		_physical.set_pressed_no_signal(row.physical)
		_front_material.select(_front_material.get_item_index(row.material))
		_traversal.select(1+Doc.TRAVERSAL.find(row.get("traversal","")))
		var previous: Variant = _bond.get_item_metadata(_bond.selected) if _bond.selected >= 0 else null
		_bond.clear()
		for join: Dictionary in draft.joins:
			var index := _bond.item_count
			_bond.add_item(("Linked · " if join.id in row.joins else "Free · ")+_describe("joins",join))
			_bond.set_item_metadata(index,join.id)
			for front: Dictionary in draft.foreground:
				if front.id != selected and join.id in front.joins:
					_bond.set_item_text(index,"Used by "+_short(front.id))
					_bond.set_item_disabled(index,true)
			if previous == join.id: _bond.select(index)
	_check_links()
	_status()
	_settings_for(row)
	_observed.clear()
	_due = 0
	_sample()


func _settings_for(row: Dictionary) -> void:
	var cell := picked
	if table == "joins": cell = Doc.point(row.b)
	if table == "foreground": cell = Doc.rect(row).position
	var material := int(row.get("material",row.get("mb",Doc.material_at(wb,cell))))
	var values := Doc.effective(draft,cell,material,row if table in ["joins","foreground"] else {})
	var lines := PackedStringArray()
	var local := values
	if table == "defaults": local = Doc.effective(draft,NONE,0)
	elif table == "materials": local = Doc.effective(draft,NONE,material)
	for key: String in _fields:
		var controls: Dictionary = _fields[key]
		var applies: bool = not Doc.LOCAL_FIELDS.has(table) or key in Doc.LOCAL_FIELDS[table]
		for control: Control in controls.values(): control.visible = applies
		if not applies: continue
		var on: bool = row.has(key)
		controls.enabled.set_pressed_no_signal(on)
		controls.field.editable = on
		controls.field.set_value_no_signal(row[key] if on else local[key])
		controls.source.text = "override" if on else _short(local.sources[key])
		controls.source.tooltip_text = local.sources[key]
		var unit := "%s cells/s" if key == "impact_threshold" else "%s cells" if key.begins_with("com_") else "×%s"
		lines.append("%s %s · %s" % [LABELS[key],unit % str(values[key]),_short(values.sources[key])])
	_settings.text = ("Staged · " if draft != applied else "Start · ")+"   /   ".join(lines)


func _sample() -> void:
	if not visible or Time.get_ticks_msec() < _due or draft.is_empty(): return
	if ctl.active() and (ctl.material.pending() or not ctl.material._boundary()): return
	if ctl.host.last_uploaded_world_generation != _generation: return
	var row := _target_row(draft)
	var cell := Doc.point(row.b) if table == "joins" else picked
	_observed = ctl.structures.inspect(cell if cell != NONE else Vector2i.ZERO)
	var previous := live_joins
	live_joins = {}
	for joint: Dictionary in _observed.get("joins",[]): live_joins[joint.id] = joint
	if _hash != hash(wb.applied.edits) or live_joins.keys().any(func(id: String) -> bool:
			return live_joins[id].get("missing",false) != previous.get(id,{}).get("missing",false)):
		_check_links()
		_settings_for(row)
	_status()
	var lines := PackedStringArray()
	var route: Dictionary = _observed.get("route",{})
	_body_source.hide()
	if cell != NONE:
		lines.append("Play %s · material %d" % [cell,_observed.get("material",0)])
		var body: Dictionary = _observed.get("body",{})
		if not body.is_empty():
			var source := _body_origin(body)
			_body_source.visible = not source.is_empty()
			_body_source.disabled = not ctl.host.paused
			lines.append("Body %d · mass %.2f · inertia %.2f" % [body.id,body.mass,body.inertia])
			lines.append("Local centre (%.2f, %.2f) · source %s" % [body.com_x,body.com_y,source.get("panel",source.get("cell","unavailable"))])
			lines.append("Settings below refer to the selected start location.")
			route = {}
		elif _observed.has("fixed"):
			var stress := "%.3f" % _observed.stress if ctl.strength and _observed.has("stress") else "unknown"
			lines.append("Fixed %s · rooted %s · stress %s" % [_observed.fixed,_observed.get("rooted","?"),stress])
		if not route.is_empty():
			var carrier := "root block (%d, %d)" % [route.root_x,route.root_y] if route.complete else "partial path"
			if not str(route.get("id","")).is_empty(): carrier += " via "+_short(route.id)
			lines.append("Dominant path · load %.2f → %s" % [route.load,carrier])
			lines.append("Peak stress %.2f at (%d, %d) · 8-cell blocks" % [route.limit_stress,route.x,route.y])
	if table == "foreground":
		var state: Dictionary = wb.foreground.state(row.id)
		lines.append("Front %s · %s · %s" % [_short(row.id),state.get("phase","staged"),"no load bonds" if row.joins.is_empty() else "%d load bonds" % row.joins.size()])
		lines.append("Contact · %s applied · %s staged" % [state.get("traversal","none"),row.get("traversal","pass")])
		if state.get("reason","") != "": lines.append(state.reason)
	var worst := -1.0
	var limit := ""
	for join: Dictionary in draft.joins:
		if join.id != selected and join.id not in row.get("joins",[]) and cell != Doc.point(join.a) and cell != Doc.point(join.b) \
				and not (table == "regions" and (Doc.rect(row).has_point(Doc.point(join.a)) or Doc.rect(row).has_point(Doc.point(join.b)))): continue
		var live: Dictionary = live_joins.get(join.id,{})
		var active: bool = live.get("active",false)
		var measured: bool = active and live.get("limit",0.0) > 0.0
		var status := ("carrying" if measured and live.get("load",0) > 0 else "attached") if active else "inactive" if live.has("active") else "unmeasured"
		var load_text := "%.2f / %.2f" % [live.load,live.limit] if measured else "unavailable"
		lines.append("%s · %s · load %s" % [_describe("joins",join),status,load_text])
		if measured and live.get("stress",-1.0) > worst:
			worst = live.stress
			limit = _short(join.id)
	if worst >= 0: lines.append("Highest measured stress among these joins · %s %.2f" % [limit,worst])
	elif cell != NONE and route.is_empty(): lines.append("Limiting connection unavailable.")
	if overlay.collision: lines.append("Blue · fixed samples every %d cells and loose bounds." % overlay.pitch if ctl.active() else "Enable Breakable to sample collision.")
	_details.text = "\n".join(lines) if not lines.is_empty() else "Pick a cell or choose an assembly above. Live loads need Breakable."
	var event: Dictionary = ctl.structures.last_event
	var kind := str(event.get("kind","Unknown"))
	var label := str({"impact":"Direct impact","overload":"Overload after redistribution","support_loss":"Support lost"}.get(kind,kind.capitalize()))
	_event.text = "No recorded failure." if event.is_empty() else "%s · %s (%s, %s) · turn %s" % [
		label,_short(str(event.get("id",""))),event.get("x","?"),event.get("y","?"),event.get("turn","?")]
	if kind == "impact" and event.has("speed"): _event.text += " · %.1f cells/s" % event.speed
	# A delayed sheet in a rear layer must not obscure the last mechanical cause.
	if ctl._walls != null and not ctl._walls.last_fall.is_empty():
		var fall: Dictionary = ctl._walls.last_fall
		_event.text += "\nCosmetic fallout · %s (%d, %d) · turn %d" % [fall.id,fall.x,fall.y,fall.turn]
	_due = Time.get_ticks_msec()+300
