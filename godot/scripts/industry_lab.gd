extends Window

const Policy = preload("res://scripts/workbench_lab_window_policy.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Industry = Setup.Deckwalker.Industry
const Editor = preload("res://scripts/industry_editor.gd")
var strip: Control
var wb: Control
var editor := Editor.new()
var machines := preload("res://scripts/industry_machine_panel.gd").new()
var grip := preload("res://scripts/industry_grip_panel.gd").new()
var hits := CheckBox.new()
var tabs := TabContainer.new()
var _message := Label.new()
var _job := OptionButton.new()
var _job_ids: Array[int] = []
var _actor := Label.new()
var _active := CheckBox.new()
var _brief := Label.new()
var _test: Button
var _save: Button
var _draft := {}
var _live := Label.new()
var _loading := false


func _tab(caption: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = caption
	tabs.add_child(scroll)
	var page := VBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(page)
	return page


func mount(owner_strip: Control) -> void:
	strip = owner_strip
	wb = strip.wb
	hide()
	name = "EquipmentLab"
	title = "Deckwalker   /   Equipment Lab"
	exclusive = true
	transient = true
	Policy.configure(self,wb.get_window(),Vector2i(960,608),Vector2i(600,360))
	wb.add_child(self)
	close_requested.connect(hide)
	var frame := PanelContainer.new()
	add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	frame.add_child(margin)
	for edge: String in ["left","top","right","bottom"]: margin.add_theme_constant_override("margin_"+edge,9)
	var body := VBoxContainer.new()
	margin.add_child(body)
	var top := Editor.row(body)
	_active.text = "Industry"
	_active.tooltip_text = "Enable for this runner. Clearing this removes Industry settings and installations on Apply."
	top.add_child(_active)
	_active.toggled.connect(func(_on: bool) -> void: _stage())
	top.add_child(_actor)
	_actor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_actor.clip_text = true
	Editor.button(top,"Apply + restart",apply_start,"Rebuild the editable start. Discards transient inventory, damage and live motion.")
	_save = Editor.button(top,"Save start",_launch.bind(wb.save_setup))
	_test = Editor.button(top,"Test copy",_launch.bind(wb.test_play.request))
	_test.visible = not OS.has_feature("web")
	Editor.button(top,"Done",hide,"Discard unapplied changes and return to the World")
	body.add_child(tabs)
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	editor.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tab("Heads").add_child(editor)
	editor.note.connect(_note)
	editor.changed.connect(_stage)
	var resources := _tab("Resources")
	editor.mount_resources(resources)
	_live.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_live.modulate = Color("9ee1d2")
	resources.add_child(_live)
	var plant := _tab("Machines")
	plant.add_child(machines)
	var preview := preload("res://scripts/industry_network_view.gd").new()
	preview.panel = machines
	plant.add_child(preview)
	machines.changed.connect(preview.queue_redraw)
	visibility_changed.connect(preview.queue_redraw)
	machines.changed.connect(_stage)
	machines.pick_requested.connect(_pick)
	var hand := _tab("Handling")
	hand.add_child(grip)
	hand.add_child(HSeparator.new())
	hits.text = "Payload knockback and runner damage"
	hits.tooltip_text = "Direct hits shove physical rigs. Foreign shots cost one point when runner health is enabled. Brace to soften knockback."
	hand.add_child(hits)
	hits.toggled.connect(func(_on: bool) -> void: _stage())
	for control: Node in grip.find_children("*","SpinBox",true,false):
		control.value_changed.connect(func(_n: float) -> void: _stage())
	for control: Node in grip.find_children("*","CheckBox",true,false):
		control.toggled.connect(func(_v: bool) -> void: _stage())
	grip._key.item_selected.connect(func(_i: int) -> void: _stage())
	Editor.button(Editor.row(hand),"Runner, health and keys",_launch.bind(strip.open))
	var jobs := _tab("Contracts")
	var bar := Editor.row(jobs)
	Editor.label(bar,"Course")
	bar.add_child(_job)
	_job.get_popup().max_size = Vector2i(0,452)
	_job.item_selected.connect(func(i: int) -> void:
		_job_hint(i)
		_stage())
	Editor.button(bar,"Edit applied course",_launch.bind(wb.route.design))
	jobs.add_child(_brief)
	_brief.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tabs.tab_changed.connect(func(i: int) -> void:
		if i==4 and not _loading: _contracts(_job.selected))
	body.add_child(_message)
	_message.clip_text = true
	_message.modulate = Color("ffd190")


func _pick() -> void:
	var rect: Rect2i = wb.paint_editor.selection
	if not rect.has_area():
		_note("Use PAINT → Select on the map, then return here.")
		return
	machines.pick(rect.get_center())


func _note(text: String) -> void:
	_message.text = text
	_message.tooltip_text = text


func _stage() -> void:
	if _loading: return
	_test.disabled = true
	_save.disabled = true
	_note("Staged · Apply rebuilds the live World. Done discards these edits.")


func _launch(action: Callable) -> void:
	if _save.disabled:
		_note("Apply staged changes first or close to discard them.")
		return
	hide()
	action.call_deferred()


func present() -> bool:
	_loading = true
	_draft = wb.applied.deckwalker.duplicate(true)
	var active: bool = _draft.has("industry")
	if not active: _draft.industry = Industry.fresh()
	var data: Dictionary = _draft.industry
	_actor.text = "Afterimage #%d  ·  Live %s" % [_draft.actor,data.tools.mode.capitalize() if active else "Preview"]
	_active.button_pressed = true
	editor.configure(data.tools,_draft.kit)
	grip.configure(data.grip)
	hits.button_pressed = data.hits
	machines.configure(data.machines)
	var tool: Dictionary = wb.actor_observation(_draft.actor).get("equipment",{})
	machines.refresh(tool.get("machines",{}))
	_live.text = bins(tool.get("stock",{}))
	_contracts(0)
	_loading = false
	_save.disabled = not active
	_test.disabled = wb.test_play.child or not active
	_note("Applied · Save start keeps the map and its definitions. Personal copies stay on this computer." if active else "Preview · Apply to enroll this runner and rebuild the start with Creative tools.")
	wb._cancel()
	return Policy.open(self)


static func bins(stock: Dictionary) -> String:
	if stock.is_empty(): return "No accepted inventory yet."
	var summary := PackedStringArray()
	for key: int in stock.amounts:
		var amount: int = stock.amounts[key]
		if amount<=0: continue
		var count := str(amount)
		if key==3: count = "%.3f (%d units)" % [float(amount)/maxi(1,stock.water_unit),amount]
		summary.append("%s %s" % [Editor.Stock.MATERIALS.get(key,str(key)),count])
	return "Live bins  ·  "+("   ".join(summary) if summary.size()>0 else "Empty")


func _contracts(index: int) -> void:
	var previous := _job_ids[index] if index>=2 and index<_job_ids.size() else -1
	_job_ids.assign([-1,-1])
	_job.clear()
	_job.add_item("Keep current course")
	_job.add_item("Free exploration")
	var selection := 1 if index==1 else 0
	for unit: Dictionary in machines.value().units:
		var action := "produce"
		match unit.kind:
			"switch": action = "operate"
			"hopper": action = "supply"
			"sensor","conveyor","transfer": action = "service"
		var box := Industry.Layout.box(unit)
		_job_ids.append(unit.id)
		var title := "%s · %s #%d" % [Setup.route_action_label(action),Industry.Layout.name_for(unit.kind),unit.id]
		var step := {"label":title.left(40).strip_edges(),"actor":_draft.actor,"target":0,"action":action,
			"region":[box.position.x,box.position.y,box.size.x,box.size.y]}
		_job.add_item(title)
		_job.set_item_metadata(_job.item_count-1,step)
		if previous==unit.id: selection = _job.item_count-1
	_job.select(selection)
	_job_hint(selection)


func _job_hint(index: int) -> void:
	if index==0:
		_brief.text = "Leave the current Course intact. Choose a machine to replace it with one optional regional work order. Use Course for hand-edited regions and multi-stage jobs."
	elif index==1:
		_brief.text = "Apply to clear all Course steps. Machines work during free exploration."
	else:
		var step: Dictionary = _job.get_item_metadata(index)
		_brief.text = "%s\nAny matching device inside %s qualifies. A fresh receipt is required. Applying replaces the current course." % [Setup.route_action_hint(step.action),step.region]


func apply_start() -> bool:
	var next: Dictionary = wb.authored_start().duplicate(true)
	var runner: Dictionary = wb.actor(next,_draft.actor)
	if runner.is_empty(): return false
	if _active.button_pressed:
		_draft.industry.tools = editor.tools.duplicate(true)
		_draft.industry.grip = grip.value()
		_draft.industry.hits = hits.button_pressed
		_draft.industry.machines = machines.value()
		_draft.kit = editor.kit.duplicate(true)
		next.deckwalker = _draft.duplicate(true)
		runner.control = wb.ActorCatalog.control_for(runner)
		runner.control.usable_index = Setup.Deckwalker.Kit.first_index(_draft.kit)
	else:
		next.deckwalker.erase("industry")
	if _job.selected==1: next.erase(Setup.ROUTE_EVENTS)
	elif _job.selected>1:
		_contracts(_job.selected)
		if _job.selected<2 or not _active.button_pressed:
			_note("Select an available machine under Contracts or choose free exploration.")
			return false
		next[Setup.ROUTE_EVENTS] = [_job.get_item_metadata(_job.selected).duplicate(true)]
	var error := Setup.validate(next,false)
	if error.is_empty(): error = wb.course_draft_block_reason()
	if not error.is_empty() or wb.busy() or not wb.host.paused or not wb._editable_authored_world():
		_note(error if error else "Wait for a paused, settled start.")
		return false
	Setup.Deckwalker.canonical(next.deckwalker)
	error = machines.stage_frames(wb,next)
	if not error.is_empty():
		_note(error)
		return false
	var ok: bool = wb.apply(next,false,0,false,false,wb._generated_active,wb._material_baseline,false,{},{},true,{},{},true)
	if ok: hide()
	else: _note(wb.message)
	return ok
