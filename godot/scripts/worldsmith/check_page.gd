extends RefCounted

## The inspector's page: what was found, where it is, and what could be done about it. A repair is
## only ever an offer. Moving something puts it in hand where it would go, to be looked at and
## placed like anything else; linking a tie shows what changes before it is done.
const Inspector = preload("res://scripts/worldsmith/inspector.gd")
const Transaction = preload("res://scripts/worldsmith/transaction.gd")
const Groups = preload("res://scripts/worldsmith/groups.gd")
const HELP := "✕ is wrong as drawn. ! is worth a look. · is how it is.\n\nThe page reads the drawing. Touching cells, steel at a tie's end, sockets that meet: those it can see, and it says “drawn”. Whether a thing stands, breaks, falls or runs is for the World to show, and then it says “try”. Nothing here means safe.\n\nBodies: each colour is solid that hangs together. Ties: gold holds something, grey holds nothing, red has lost an end. Joints: mint is real contact, violet only looks joined, red does not touch."
const SHOWS := {"bodies":"Bodies","ties":"Ties","joints":"Joints","room":"Room"}

var smith: Control
var inspector: Inspector
var seen := {}
var shows := {"bodies":false,"ties":true,"joints":true,"room":false}
var at := -1
var _fence := {}
var _ui := {}
var _shown: Window


func _init(owner: Control) -> void:
	smith = owner
	inspector = Inspector.new(smith.wb,smith.planes)


func build(box: VBoxContainer) -> void:
	var line: HBoxContainer = smith._row(box)
	smith._button(line,"Selection",func() -> void: inspect(smith.selection.area),"Look into what is selected")
	smith._button(line,"What I see",func() -> void: inspect(_view()),"Look into what the window shows")
	smith._button(line,"?",func() -> void: _tell("How to read this",HELP),"What the marks mean")
	_ui.sum = smith._text(box,2)
	line = smith._row(box)
	for id: String in SHOWS: _ui[id] = smith._button(line,SHOWS[id],func() -> void: shows[id] = _ui[id].button_pressed,{"bodies":"Colour what hangs together","ties":"Ties and whether they hold something","joints":"Where pieces meet","room":"Shade what is not open"}[id],true)
	_ui.list = ItemList.new()
	_ui.list.custom_minimum_size.y = 190
	_ui.list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_ui.list.focus_mode = Control.FOCUS_NONE
	_ui.list.item_selected.connect(pick)
	_ui.list.item_activated.connect(func(i: int) -> void: smith.look_at(seen.findings[i].box))
	box.add_child(_ui.list)
	_ui.why = smith._text(box,4)
	_ui.fixes = VBoxContainer.new()
	box.add_child(_ui.fixes)
	line = smith._row(box)
	_ui.go = smith._button(line,"Show me",func() -> void: if at >= 0: smith.look_at(seen.findings[at].box),"Move the view there")
	_ui.report = smith._button(line,"As text",func() -> void: _tell("Construction report",Inspector.report(seen,smith._stock_name),true),"The whole list, to read or copy")


func _view() -> Rect2i:
	var host: Control = smith.wb.host
	return Rect2i(Vector2i(host.presentation_camera_origin().floor()),host.current_view_size)


func inspect(area: Rect2i) -> void:
	if not area.has_area(): smith.say("Select something first, or look into what you see.",true); return
	seen = inspector.look(area)
	_fence = smith.placement.fence()
	at = -1
	sync()


func stale() -> bool: return not seen.is_empty() and _fence != smith.placement.fence()


func sync() -> void:
	for id: String in SHOWS: _ui[id].set_pressed_no_signal(shows[id])
	_ui.list.clear()
	_ui.go.disabled = at < 0
	_ui.report.disabled = seen.is_empty() or seen.has("error")
	if seen.is_empty():
		_ui.sum.text = ""
		smith.say("See what holds what, what meets, and what does not.")
		_detail()
		return
	if seen.has("error"): smith.say(seen.error,true); return
	var s: Dictionary = seen.sums
	_ui.sum.text = "%d%% open · %s\n%d bodies · %d ties · %d joints" % [s.open*100/maxi(1,s.of),", ".join(s.stocks.slice(0,2).map(func(r: Array) -> String: return smith._stock_name(r[0]))),seen.bodies.size(),seen.ties.size(),seen.joints.size()]
	_ui.sum.tooltip_text = smith.Placement.budget_line(smith.placement.budget(),true)
	if smith.expert: _ui.sum.text += "\n"+_ui.sum.tooltip_text
	for row: Dictionary in seen.findings:
		var i: int = _ui.list.add_item("%s  %s" % [["✕","!","·"][row.rank],row.title])
		_ui.list.set_item_tooltip(i,row.why)
		if row.rank < 2: _ui.list.set_item_custom_fg_color(i,[smith.Overlay.CORAL,smith.Overlay.GOLD][row.rank])
	var wrong: int = seen.findings.filter(func(r: Dictionary) -> bool: return r.rank == 0).size()
	var look: int = seen.findings.filter(func(r: Dictionary) -> bool: return r.rank == 1).size()
	if at >= 0 and at < seen.findings.size(): _ui.list.select(at)
	smith.say("%d wrong as drawn, %d worth a look. What it does is for a try to show." % [wrong,look] if wrong+look > 0 else "Nothing to remark on as drawn. What it does is for a try to show.",wrong > 0)
	_detail()


func pick(i: int) -> void:
	at = i
	_ui.go.disabled = false
	_detail()


func _detail() -> void:
	for child: Node in _ui.fixes.get_children():
		_ui.fixes.remove_child(child)
		child.queue_free()
	if at < 0 or at >= seen.get("findings",[]).size(): _ui.why.text = ""; return
	var row: Dictionary = seen.findings[at]
	_ui.why.text = "%s\n%s" % [row.why,"Seen in the drawing." if row.sure == "drawn" else "Only a try can tell."]
	for fix: Dictionary in row.fixes: smith._button(_ui.fixes,fix.label,repair.bind(fix),"You see it first. Nothing is changed until you say so.")


## Gets a repair ready to be looked at. Only `apply` or Place changes the map.
func repair(fix: Dictionary) -> bool:
	if stale():
		inspect(seen.area)
		return smith.say("The map changed since this was looked at. Look again.",true)
	match fix.do:
		"move":
			var row := Groups.find(Groups.of(smith.wb.applied),fix.id)
			if row.is_empty(): return smith.say("That piece is gone.",true)
			smith.select_pieces([row])
			if smith.draft.is_empty() and not smith.pick_up(): return false
			smith.move_selected()
			if smith.lifted.is_empty(): return false
			smith.pin_at(smith.lifted.area.position+fix.by)
			smith._look()
			return true
		"try":
			# The same question put to the World: in a copy, with what is asked for written down first.
			var tries: RefCounted = smith.variants
			if not tries.ours("A"): tries.pin("A")
			tries.plan = tries.Witness.fresh()
			tries.plan.acts = fix.acts.duplicate(true)
			var box: Rect2i = fix.watch.box
			if box.has_area(): tries.plan.watch = [{"label":str(fix.watch.label).left(32),"box":[box.position.x,box.position.y,box.size.x,box.size.y]}]
			tries.plan.after = 240
			smith.show_page("try")
			smith.say("Version A is as the map is now. By plan plays it in a copy and comes back with what happened.")
			return tries.ours("A")
		"link":
			var before: Dictionary = smith.wb.applied.structures
			var front: Dictionary = before.foreground.filter(func(f: Dictionary) -> bool: return f.id == fix.id)[0]
			smith._ask("%s is held by: %s\nAfter this: %s\n\nNothing is drawn. One Undo takes it back." % [Inspector._named(front),_tie_names(front.joins),_tie_names(front.joins+[fix.tie])],apply.bind(fix))
			return true
	return false


func _tie_names(ids: Array) -> String: return ", ".join(ids.map(func(id: String) -> String: return id.get_slice("~",0))) if not ids.is_empty() else "nothing"


func apply(fix: Dictionary) -> bool:
	if stale(): return smith.say("The map changed since this was looked at. Look again.",true)
	var stop: String = smith.placement.obstacle()
	if not stop.is_empty(): return smith.say(stop,true)
	var before: Dictionary = smith.wb.applied.structures.duplicate(true)
	var after := before.duplicate(true)
	for front: Dictionary in after.foreground: if front.id == fix.id and fix.tie not in front.joins: front.joins.append(fix.tie)
	var parts := Transaction.remembering(smith.wb,"Link a tie",Groups.of(smith.wb.applied).duplicate(true))
	parts.structures = {"before":before,"after":after}
	parts.fence = smith.placement.fence()
	parts.check = smith.placement.fence
	smith._waiting = {"what":"names","said":"Linked. Ctrl+Z takes it back."}
	smith._serial += 1
	if smith.wb.paint_editor.commit_assembly(parts,PackedInt32Array(),PackedInt32Array(),"Link a tie",smith._serial): return true
	smith._waiting = {}
	return smith.say(str(smith.wb.paint_editor._message),true)


func _tell(title: String, text: String, copy := false) -> void:
	if not is_instance_valid(_shown):
		_shown = AcceptDialog.new()
		smith.add_child(_shown)
		var field := TextEdit.new()
		field.name = "Words"
		field.editable = false
		field.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		field.custom_minimum_size = Vector2(520,320)
		_shown.add_child(field)
		_shown.add_button("Copy",true,"copy")
		_shown.custom_action.connect(func(_a: StringName) -> void: DisplayServer.clipboard_set(_shown.get_node("Words").text))
	_shown.title = title
	_shown.get_node("Words").text = text
	_shown.popup_centered(Vector2i(560,400))
