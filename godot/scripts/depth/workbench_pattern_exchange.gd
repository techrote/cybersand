extends RefCounted

## Manual exchange only. The shelf owns all writes, and the canvas owns
## proposal validation, preview and the separate decision to apply paint.
const Shelf = preload("res://scripts/depth/workbench_pattern_shelf.gd")
const WindowPolicy = preload("res://scripts/workbench_lab_window_policy.gd")
const MINT := Color("85e6d6")
const DIM := Color("a3bbcc")
const AMBER := Color("ffbd80")

var dialog: Window
var editor: TextEdit
var action: Button
var all_button: Button
var remove_button: Button
var confirmation: ConfirmationDialog
var _panel: Control
var _heading: Label
var _note: Label
var _brief: TextEdit
var _view: Button
var _copy_brief: Button
var _current: Button
var _example: Button

var _copy: Button
var _recipe := true
var _draft := ""
var _pending := ""


func open(owner: Control, mode: String = "recipe") -> bool:
	if mode not in ["recipe","library"] or owner.wb.modal_input_blocked(): return false
	_panel = owner
	if not is_instance_valid(dialog): _build()
	dialog.theme = owner.wb.theme
	_recipe = mode == "recipe"
	dialog.title = "STRATA  ·  Art brief" if _recipe else "STRATA  ·  Exchange patterns"
	_view.visible = _recipe
	_copy_brief.visible = _recipe
	_current.visible = not _recipe
	_example.visible = _recipe

	all_button.visible = not _recipe
	remove_button.visible = not _recipe
	action.text = "Review on canvas" if _recipe else "Add to shelf"
	_view.set_pressed_no_signal(false)
	_show_brief(false)
	if _recipe:
		_heading.text = "Recipe · "+owner.wb.strata.active_layer().capitalize()
		_brief.text = owner.recipe_guide()
		editor.placeholder_text = "Paste the proposal JSON here."
		editor.text = _draft
		_status("Try Example here or copy the brief and paste a proposal. Review on the map before you apply.")
	else:
		editor.placeholder_text = "Paste one pattern or a pack here."
		_export()
	_heading.tooltip_text = _heading.text
	if not WindowPolicy.open(dialog):
		owner.say("Enlarge the Workbench to open pattern exchange.")
		return false
	editor.grab_focus()
	if not editor.text.is_empty(): editor.select_all()
	return true


func _show_brief(on: bool) -> void:
	_view.text = "Edit proposal" if on else "View brief"
	_brief.visible = on
	editor.visible = not on
	_copy.visible = not on
	action.visible = not on
	if dialog.visible:
		if on: _brief.grab_focus()
		else: editor.grab_focus()


func _status(text: String, color: Color = DIM) -> void:
	_note.text = text
	_note.tooltip_text = text
	_note.add_theme_color_override("font_color",color)


func _copy_text(brief: bool) -> void:
	var text := _brief.text if brief else editor.text
	if text.is_empty():
		_status("There is no text to copy.",AMBER)
		return
	if not DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		_status("Clipboard unavailable. Select and copy the text manually.",AMBER)
		return
	DisplayServer.clipboard_set(text)
	if brief:
		_view.set_pressed_no_signal(false)
		_show_brief(false)
	_status("Brief copied. Paste the reply here to review it." if brief else "JSON copied.",MINT)


# Keep one tile row per line. A full shelf can otherwise be a multi-megabyte
# line in TextEdit. Built-ins and personal patterns use the same wire format.
static func _pack(assets: Array) -> String:
	var patterns := PackedStringArray()
	for asset: Dictionary in assets:
		var size: Vector2i = asset.size
		var ids: PackedInt32Array = asset.ids
		var rows := PackedStringArray()
		for y: int in size.y:
			var row := ids.slice(y * size.x,(y + 1) * size.x)
			rows.append(JSON.stringify(Array(row)).trim_prefix("[").trim_suffix("]"))
		patterns.append('  {"title":%s, "size":[%d,%d], "ids":[\n    %s\n  ]}' % [
			JSON.stringify(asset.title),size.x,size.y,",\n    ".join(rows)])
	return '{"format":"%s", "patterns":[\n%s\n]}' % [Shelf.FORMAT,",\n".join(patterns)]


func _export(all: bool = false) -> void:
	var asset: Dictionary = _panel.asset()
	_current.disabled = asset.is_empty()
	remove_button.disabled = _panel.book.get_asset(_panel.selected).is_empty()
	_heading.text = "Choose a pattern" if asset.is_empty() else "%s  ·  %d × %d" % [
		asset.title,asset.size.x,asset.size.y]
	var patterns: Array = _panel.book.list_assets() if all else [asset]
	if all and patterns.is_empty():
		_status("No personal patterns to export yet.",AMBER)
		return
	editor.text = "" if not all and asset.is_empty() else _pack(patterns)
	if dialog.visible:
		editor.grab_focus()
		editor.select_all()
	var source := "Current pattern"
	if all: source = "%d saved pattern%s" % [patterns.size(),"" if patterns.size() == 1 else "s"]
	_status(source+"  ·  Copy or paste JSON. Use new titles. Material 0 is transparent.")


func _submit() -> void:
	if not dialog.visible or _panel.wb.modal_input_blocked(dialog): return
	var text := editor.text
	if text.strip_edges().is_empty():
		_status("Paste a proposal first." if _recipe else "Paste a pattern or pack first.",AMBER)
		editor.grab_focus()
		return
	if _recipe:
		dialog.hide()
		_draft = text if text.length() <= Shelf.MAX_BYTES else ""
		if _panel.review_text(text): _draft = ""
		return
	var result: Dictionary = _panel.book.ingest(text)
	if not result.ok:
		_status(result.error,AMBER)
		return
	dialog.hide()
	_panel.reload_assets(result.id)
	editor.text = ""

	_panel.say("Added %d pattern%s to your shelf." % [result.count,"" if result.count == 1 else "s"])


func _request_remove() -> void:
	var asset: Dictionary = _panel.book.get_asset(_panel.selected)
	if asset.is_empty() or _recipe or not dialog.visible: return
	_pending = asset.id
	confirmation.dialog_text = "Remove “%s” from your shelf? Painted cells will stay on the canvas." % asset.title
	confirmation.popup_centered(Vector2i(360,136))


func _remove() -> void:
	var id := _pending
	_pending = ""
	if _recipe or not dialog.visible or id.is_empty() or _panel.wb.modal_input_blocked(dialog): return
	if id != _panel.selected:
		_status("Selection changed. Choose the pattern again.",AMBER)
		return
	var result: Dictionary = _panel.book.remove(id)
	if not result.ok:
		_status(result.error,AMBER)
		return
	dialog.hide()
	_panel.reload_assets("")
	_panel.say("Pattern removed from your shelf.")

func _example_at_camera() -> void:
	if not editor.text.strip_edges().is_empty():
		_status("Clear the proposal to insert an example.",AMBER)
		return
	_view.set_pressed_no_signal(false)
	_show_brief(false)
	var host: Control = _panel.wb.host
	var view: Rect2 = host.view_content_rect()
	var plane: Node = _panel.wb.strata
	var pixel: Vector2 = plane.presenter.screen_to_layer(view.position+view.size*Vector2(0.5,0.35),plane.active_layer())
	var point := Vector2i(pixel.floor()).clamp(Vector2i(64,12),plane.presenter.extent-Vector2i(65,34))
	var x := point.x
	var y := point.y
	var demo := {"title":"Lantern line","layer":plane.active_layer(),"operations":[
		{"id":"cable","style":"ribbon","a":[x-64,y],"b":[x+63,y],"local":true},
		{"id":"beacon","style":"stamp","a":[x-22,y+2]},
		{"id":"beacon","style":"stamp","a":[x+42,y+2]}]}
	var lines := PackedStringArray()
	for operation: Dictionary in demo.operations:
		lines.append("    "+JSON.stringify(operation,"",false))
	editor.text = '{\n  "title": "Lantern line",\n  "layer": "%s",\n  "operations": [\n%s\n  ]\n}' % [demo.layer,",\n".join(lines)]
	_status("Three motifs on "+plane.active_layer()+". Review, then Apply or Cancel.")




static func _button(row: Control, title: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.pressed.connect(callback)
	row.add_child(button)
	return button


func _build() -> void:
	dialog = Window.new()
	dialog.name = "PatternExchange"
	dialog.hide()
	dialog.transient = true
	dialog.exclusive = true
	dialog.handle_input_locally = true
	dialog.transparent = false

	WindowPolicy.configure(dialog,_panel.wb.get_window(),Vector2i(628,412),Vector2i(404,290))
	_panel.wb.add_child(dialog)
	var background := ColorRect.new()
	background.color = Color("0d1822")
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dialog.add_child(background)

	dialog.close_requested.connect(dialog.hide)
	dialog.window_input.connect(func(event: InputEvent) -> void:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE and not confirmation.visible:
			dialog.set_input_as_handled()
			dialog.hide())
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge: String in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+edge,12)
	dialog.add_child(margin)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation",8)
	margin.add_child(body)
	var row := HBoxContainer.new()
	body.add_child(row)
	_heading = Label.new()
	_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_heading.clip_text = true
	_heading.add_theme_color_override("font_color",MINT)
	row.add_child(_heading)
	_view = _button(row,"View brief",func() -> void: _show_brief(_view.button_pressed))
	_view.toggle_mode = true
	_example = _button(row,"Example",_example_at_camera)
	_example.tooltip_text = "Insert a short tram line over the visible map into an empty proposal."

	_copy_brief = _button(row,"Copy brief",_copy_text.bind(true))
	_current = _button(row,"Current",_export)
	_current.tooltip_text = "Replace the editor text with the selected pattern."
	all_button = _button(row,"All saved",_export.bind(true))
	all_button.tooltip_text = "Replace the editor text with your entire personal shelf."
	remove_button = _button(row,"Remove…",_request_remove)
	remove_button.add_theme_color_override("font_color",AMBER)
	_brief = TextEdit.new()
	_brief.editable = false
	editor = TextEdit.new()
	for field: TextEdit in [_brief,editor]:
		field.size_flags_vertical = Control.SIZE_EXPAND_FILL
		field.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		var paper := StyleBoxFlat.new()
		paper.bg_color = Color("091118")
		paper.set_content_margin_all(8)
		paper.set_corner_radius_all(4)
		field.add_theme_stylebox_override("normal",paper)
		field.add_theme_color_override("font_color",Color("cae2ed"))
		body.add_child(field)
	_note = Label.new()
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.max_lines_visible = 2
	_note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	body.add_child(_note)
	row = HBoxContainer.new()
	body.add_child(row)
	action = _button(row,"",_submit)
	action.add_theme_color_override("font_color",MINT)
	action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_copy = _button(row,"Copy JSON",_copy_text.bind(false))
	_button(row,"Close",dialog.hide)
	confirmation = ConfirmationDialog.new()
	confirmation.title = "Remove pattern?"
	confirmation.ok_button_text = "Remove"
	confirmation.dialog_autowrap = true
	confirmation.confirmed.connect(_remove,CONNECT_DEFERRED)
	confirmation.canceled.connect(func() -> void: _pending = "")
	dialog.add_child(confirmation)
