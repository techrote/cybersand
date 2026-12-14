extends VBoxContainer

signal close_requested
const Scenes = preload("res://scripts/material_gameplay_lab_scenes.gd")
var _owner: WeakRef
var _entries: Array = []
var _picker := OptionButton.new()
var _interventions := OptionButton.new()
var _description := TextEdit.new()
var _status := Label.new()
var _load := Button.new()
var _apply := Button.new()
var _confirm := ConfirmationDialog.new()
var _elapsed := 0.0
var _notice := ""
var _confirmed_scene := ""

func _ready() -> void:
	add_theme_constant_override("separation",10)
	var title := Label.new()
	title.text = "MATERIAL GAMEPLAY LABORATORY · EXPERIMENTAL"
	title.add_theme_font_size_override("font_size",18)
	add_child(title)
	var intro := Label.new()
	intro.text = "Explore connected environments, then change a support, flow path or living habitat. All movement and reactions come from the ordinary native World."
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(intro)
	_entries = Scenes.descriptions()
	for entry: Dictionary in _entries: _picker.add_item(str(entry.label))
	_picker.item_selected.connect(func(_index: int) -> void: _selection())
	add_child(_picker)
	var row := HFlowContainer.new()
	add_child(row)
	_load.text = "Load environment…"
	_load.pressed.connect(func() -> void:
		_confirmed_scene = selected_scene()
		_confirm.dialog_text = "Load %s? This reconstructs its initial geometry and replaces the current World, including unsaved changes and evolved state. Save your authored start first if needed. Existing named files are not written by gallery Load. Applied Water settings are preserved." % _scene_title(_confirmed_scene)
		_confirm.popup_centered(Vector2i(580,220)))
	row.add_child(_load)
	var close := Button.new()
	close.text = "Back to World"
	close.pressed.connect(func() -> void: close_requested.emit())
	row.add_child(close)
	_description.editable = false
	_description.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_description.custom_minimum_size.y = 270
	_description.add_theme_color_override("font_readonly_color",Color(0.86,0.89,0.93))
	add_child(_description)
	var instruction := Label.new()
	instruction.text = "Use Play to observe, then Pause before a precise intervention. WaveFlow is recommended for these starts; select it explicitly in Water Lab if desired. Reloading the environment restores the initial geometry."
	instruction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(instruction)
	add_child(_interventions)
	_apply.text = "Apply selected intervention"
	_apply.pressed.connect(_intervene)
	add_child(_apply)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_status)
	_confirm.title = "Load material gameplay environment"
	_confirm.confirmed.connect(func() -> void: _request_load(_confirmed_scene))
	add_child(_confirm)
	_selection()

func bind_current_scene(owner: Object) -> void:
	_owner = weakref(owner) if owner != null else null
	if is_node_ready(): refresh_state()

func selected_scene() -> String:
	return str(_entries[_picker.selected].id) if _picker.selected >= 0 and _picker.selected < _entries.size() else ""

func select_scene(id: String) -> bool:
	for index: int in range(_entries.size()):
		if str(_entries[index].id) == id:
			_picker.select(index)
			_selection()
			return true
	return false

func _scene_title(id: String) -> String:
	return str(Scenes.metadata(id).get("title",id))

func _selection() -> void:
	_notice = ""
	var id := selected_scene()
	var meta := Scenes.metadata(id)
	var lines: Array[String] = [str(meta.get("title",id)),str(meta.get("question","")),""]
	for entry: Dictionary in _entries:
		if str(entry.id) == id: lines.append(str(entry.get("help","")))
	lines.append("\nSuggested interventions (the current tick is shown below):")
	_interventions.clear()
	for action: Dictionary in Scenes.interventions(id):
		_interventions.add_item(str(action.title))
		lines.append("• Tick %s — %s\n%s" % [str(action.get("at_tick","manual")),str(action.title),str(action.get("expected_source_behavior",""))])
	lines.append("\nThese are source-based expectations to investigate, not guarantees. Water configuration is preserved. Biological growth uses finite resources; no hidden replenishment runs.")
	_description.text = "\n".join(lines)
	refresh_state()

func load_selected() -> Dictionary:
	# Test and scripted ordinary control entry. The visible button uses the
	# exact selection pinned when its replacement confirmation was shown.
	return _request_load(selected_scene())

func _request_load(id: String) -> Dictionary:
	var owner: Variant = _owner.get_ref() if _owner != null else null
	if owner == null:
		_notice = "Open Materials Lab from Development workbench to load these worlds."
		refresh_state()
		return {"ok":false,"error":_notice}
	var result: Dictionary = owner.request_material_audition_demo(id)
	_notice = "" if result.get("ok",false) else str(result.get("error","Load refused."))
	refresh_state()
	return result

func _intervene() -> void:
	var owner: Variant = _owner.get_ref() if _owner != null else null
	if owner == null: return
	var result: Dictionary = owner.request_material_gameplay_intervention(selected_scene(),_interventions.selected)
	_notice = "" if result.get("ok",false) else str(result.get("error","Intervention refused."))
	refresh_state()

func refresh_state() -> void:
	var owner: Variant = _owner.get_ref() if _owner != null else null
	var state: Dictionary = owner.material_gameplay_state() if owner != null else {"ok":false}
	var active_id := str(state.get("scene_id",""))
	_load.disabled = not bool(state.get("ok",false)) or bool(state.get("busy",false)) or selected_scene().is_empty()
	_load.text = "Reload / reset environment…" if active_id == selected_scene() and not active_id.is_empty() else "Load environment…"
	_apply.disabled = not bool(state.get("can_intervene",false)) or active_id != selected_scene() or _interventions.selected < 0
	if not state.get("ok",false):
		_status.text = "Open Materials Lab from Development workbench to load and explore these environments."
		return
	var active_scene := "No laboratory environment loaded" if active_id.is_empty() else _scene_title(active_id)
	_status.text = "%s · completed native tick %d · %s" % [active_scene,int(state.get("tick",0)),"Paused" if state.get("paused",false) else "Playing"]
	var load_receipt: Dictionary = state.get("last_load",{})
	match str(load_receipt.get("status","")):
		"pending": _status.text += "\nInstalling %s; waiting for native acknowledgement…" % _scene_title(str(load_receipt.scene_id))
		"completed": _status.text += "\nLoaded %s (native generation %d)." % [_scene_title(str(load_receipt.scene_id)),int(load_receipt.generation)]
		"refused": _status.text += "\nReplacement not acknowledged: %s. %s" % [_scene_title(str(load_receipt.scene_id)),str(load_receipt.get("reason",""))]
	if state.get("status","") == "editing": _status.text += "\nWaiting for ordinary PAINT acknowledgement…"
	if not _notice.is_empty(): _status.text += "\n"+_notice
	var last: Dictionary = state.get("last_intervention",{})
	if not last.is_empty():
		var receipt: Dictionary = last.get("receipt",{})
		_status.text += "\n%s: %s · %d changed cells. %s" % [str(last.intervention_id),str(receipt.get("status","unavailable")),int(receipt.get("changed",0)),str(receipt.get("reason",receipt.get("error","")))]

func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= 0.25 and is_visible_in_tree():
		_elapsed = 0.0
		refresh_state()
