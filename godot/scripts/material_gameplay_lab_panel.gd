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
		_confirm.dialog_text = "Replace the current World with this finite authored environment? Save your existing authored start first if needed. Applied Water settings are preserved."
		_confirm.popup_centered(Vector2i(520,200)))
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
	_confirm.confirmed.connect(load_selected)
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

func _selection() -> void:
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
	var owner: Variant = _owner.get_ref() if _owner != null else null
	if owner == null:
		_status.text = "Open Materials Lab from Development workbench to load these worlds."
		return {"ok":false,"error":_status.text}
	var result: Dictionary = owner.request_material_audition_demo(selected_scene())
	_status.text = "Installing environment…" if result.get("ok",false) else str(result.get("error","Load refused."))
	return result

func _intervene() -> void:
	var owner: Variant = _owner.get_ref() if _owner != null else null
	if owner == null: return
	var result: Dictionary = owner.request_material_gameplay_intervention(selected_scene(),_interventions.selected)
	_status.text = "Waiting for ordinary PAINT acknowledgement…" if result.get("ok",false) else str(result.get("error","Intervention refused."))

func refresh_state() -> void:
	var owner: Variant = _owner.get_ref() if _owner != null else null
	var state: Dictionary = owner.material_gameplay_state() if owner != null else {"ok":false}
	_load.disabled = owner == null or bool(state.get("busy",false))
	_apply.disabled = not bool(state.get("can_intervene",false)) or str(state.get("scene_id","")) != selected_scene()
	if not state.get("ok",false):
		_status.text = "Open Materials Lab from Development workbench to load and explore these environments."
		return
	var active_scene := str(state.get("scene_id",""))
	if active_scene.is_empty(): active_scene = "No laboratory environment loaded"
	_status.text = "%s · completed native tick %d · %s" % [active_scene,int(state.get("tick",0)),"Paused" if state.get("paused",false) else "Playing"]
	var last: Dictionary = state.get("last_intervention",{})
	if not last.is_empty():
		var receipt: Dictionary = last.get("receipt",{})
		_status.text += "\n%s: %s · %d changed cells. %s" % [str(last.intervention_id),str(receipt.get("status","unavailable")),int(receipt.get("changed",0)),str(receipt.get("reason",receipt.get("error","")))]

func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= 0.25 and is_visible_in_tree():
		_elapsed = 0.0
		refresh_state()
