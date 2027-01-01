extends HBoxContainer

const Plate = preload("res://scripts/depth/strata_far_bitmap.gd")
var _owner: Node
var _choice := OptionButton.new()
var _remove := Button.new()
var _picker: FileDialog
var _current := {}


func mount(mediator: Node) -> void:
	_owner = mediator
	name = "FarSky"
	var title := Label.new()
	title.text = "Distant sky"
	title.custom_minimum_size.x = 130
	add_child(title)
	_choice.name = "Sky"
	_choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choice.tooltip_text = "Static bitmap behind all layers. Use Stack without Solo. The editable Background layer can cover the sky."
	for caption: String in Plate.CAPTIONS: _choice.add_item(caption)
	_choice.item_selected.connect(_choose)
	add_child(_choice)
	var load_png := Button.new()
	load_png.text = "PNG…"
	load_png.tooltip_text = "Replace the saved bitmap. Embed one PNG up to 2048 pixels per side within the scene's remaining save space."
	load_png.pressed.connect(_browse)
	add_child(load_png)
	_remove.text = "×"
	_remove.tooltip_text = "Remove the embedded PNG from this scene."
	_remove.pressed.connect(_forget)
	add_child(_remove)


func refresh(settings: Dictionary) -> void:
	_current = settings.get("far_bitmap", {})
	_choice.select(Plate.CHOICES.find(_current.get("source","")))
	_choice.set_item_disabled(Plate.CHOICES.find("custom"), not _current.has("png"))
	_remove.disabled = not _current.has("png")


func _choose(index: int) -> void:
	var next := _current.duplicate()
	next.source = Plate.CHOICES[index]
	_owner.set_far_bitmap(next)


func _forget() -> void:
	var source := str(_current.get("source",""))
	_owner.set_far_bitmap({"source":"" if source == "custom" else source})


func _browse() -> void:
	if OS.has_feature("web"):
		var error: Error = preload("res://scripts/web_file_transfer.gd").request(self, ".png,image/png",
			Plate.Codec.MAX_PNG_BYTES, _receive_png, func(reason: String) -> void: _owner._refuse(reason))
		if error != OK: _owner._refuse("Sky picker unavailable: " + error_string(error))
		return
	if _picker == null:
		_picker = FileDialog.new()
		_picker.title = "Choose a distant bitmap"
		_picker.access = FileDialog.ACCESS_FILESYSTEM
		_picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		_picker.add_filter("*.png", "PNG image")
		_picker.file_selected.connect(_import)
		add_child(_picker)
	_picker.popup_centered_clamped(Vector2i(760,510))


func _import(path: String) -> void:
	var result := Plate.import_png(path)
	if result.has("error"):
		_owner._refuse(result.error)
		return
	_owner.set_far_bitmap(result)


func _receive_png(filename: String, bytes: PackedByteArray) -> void:
	if filename.get_extension().to_lower() != "png":
		_owner._refuse("Select one PNG image.")
		return
	var staged := preload("res://scripts/web_file_transfer.gd").stage_bytes(bytes, ".png")
	if staged.has("error"):
		_owner._refuse(staged.error)
		return
	_import(staged.path)
	DirAccess.remove_absolute(staged.path)
