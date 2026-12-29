extends TextureRect

## A sky plate lives below all four editable surfaces. It never contributes to
## visibility decisions for those surfaces, occupancy, lighting masks or wear.
const Codec = preload("res://scripts/depth/strata_import_codec.gd")
const CHOICES := ["", "skyline", "hollow", "basin", "custom"]
const CAPTIONS := ["Off", "Night skyline", "Quarry haze", "Ash basin", "Saved PNG"]
const PRESETS := {"tower":"skyline", "caldera":"basin", "bunker":"hollow"}

# A single decoded image across validation and upload, never a file path
# from an untrusted document. Avoid decoding again on unrelated edits.
static var _last_data := ""
static var _last_image: Image

var _loaded := ""
var _loaded_data := ""


static func _path(key: String) -> String:
	return "res://data/horizons/" + key + ".png"


static func for_site(document: Dictionary, recipe: Dictionary) -> void:
	var edition := str(recipe.get("places", {}).get("edition", ""))
	for site: String in PRESETS:
		if edition != site + "-l" and edition != site + "-xl": continue
		var key: String = PRESETS[site]
		if not FileAccess.file_exists(_path(key)): return
		document.presentation.far_bitmap = {"source":key}
		# In the six surveyed starts only, the fourth layer is the earlier
		# material skyline. Keep the exact drawing and its independent toggle.
		for plane: Dictionary in document.planes:
			if plane.id == "background": plane.visible = false
		return


static func _decode(data: String) -> Image:
	if data.is_empty(): return null
	if _last_data == data: return _last_image
	if not data.begins_with("89504e47") or data.length()%2 != 0 or not data.is_valid_hex_number(false): return null
	var read := Codec.inspect_png(data.hex_decode())
	if not read.ok: return null
	_last_image = read.source_image
	_last_data = data
	return _last_image


static func valid(value: Variant) -> bool:
	if not value is Dictionary or not value.get("source") is String or value.source not in CHOICES: return false
	if value.has("png"):
		if value.size() != 2 or not value.png is String: return false
		return _decode(value.png) != null
	return value.size() == 1 and value.source != "custom"


static func import_png(path: String) -> Dictionary:
	if path.get_extension().to_lower() != "png": return {"error":"Select one PNG image."}
	var read := Codec.inspect_source(path, PackedInt32Array())
	if not read.ok: return {"error":read.error}
	# Save only pixels. In particular, drop paths, source metadata and any
	# colour profile chunks. A saved copy needs no external results folder.
	var image: Image = read.source_image
	var data := image.save_png_to_buffer()
	if data.is_empty(): return {"error":"Could not encode the selected bitmap."}
	return {"source":"custom", "png":data.hex_encode()}


func _init() -> void:
	name = "FarBitmap"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	visible = false


func configure(settings: Dictionary, stacked: bool) -> void:
	var choice: Dictionary = settings.get("far_bitmap", {})
	var source := str(choice.get("source",""))
	var data := str(choice.get("png","")) if source == "custom" else ""
	if source != _loaded or data != _loaded_data:
		_loaded = source
		_loaded_data = data
		texture = null
		if source == "custom":
			var custom := _decode(data)
			if custom != null: texture = ImageTexture.create_from_image(custom)
		elif source in CHOICES and not source.is_empty() and FileAccess.file_exists(_path(source)):
			var image := Image.new()
			if image.load_png_from_buffer(FileAccess.get_file_as_bytes(_path(source))) == OK:
				texture = ImageTexture.create_from_image(image)
	visible = texture != null and stacked and settings.get("mode","stack") == "stack" and settings.get("solo","") == ""


func align(world: Vector2, origin: Vector2, view: Vector2, panel: Vector2, pixels: Vector2, strength: float) -> void:
	if texture == null: return
	# Cover without distorting the image, anchored about the centre of the map.
	# A vertical cutaway needs its sky to stay over the ground. The atmosphere
	# therefore tracks more of a vertical camera move than a horizontal pan.
	var bitmap := texture.get_size()
	var span := world.max(view)
	var plate := bitmap * maxf(span.x / bitmap.x, span.y / bitmap.y)
	var delta := origin + view * 0.5 - world * 0.5
	var drift := Vector2(0.94,0.24) if _loaded == "hollow" else Vector2(0.94,0.62)
	var motion := Vector2.ONE - (drift * strength).min(Vector2(0.98,0.98))
	var offset := (view - plate) * 0.5 - delta * motion
	position = (offset * pixels).round() / pixels * panel / view
	size = plate * panel / view
