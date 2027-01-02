extends RefCounted

## What the author drew, cell by cell, for any part of any layer. Composed from the accepted
## documents: a generated or flattened base plus ordered boxes and discs. It never reads the
## running World, so captures and previews describe the start and not what has happened since.
##
## A layer is kept as an RGB8 image of identity low, identity high, finish: the saved baseline's
## own three bytes a cell. Boxes are then one native fill each, and a small region is one copy.
const Setup = preload("res://scripts/workbench_setup.gd")
const Document = preload("res://scripts/depth/workbench_layer_document.gd")

var wb: Control
var _images := {}
var _keys := {}
var builds := 0


func _init(bench: Control) -> void: wb = bench


static func _paint(value: int) -> Color:
	# Half a step up, so the narrowing in Image cannot lose one.
	return Color(((value & 255)+0.5)/255.0,((value >> 8 & 255)+0.5)/255.0,((value >> 16 & 255)+0.5)/255.0)


static func _stamp(image: Image, row: Array) -> void:
	if row.size() == 5:
		image.fill_rect(Rect2i(int(row[0]),int(row[1]),int(row[2]),int(row[3])),_paint(int(row[4])))
		return
	# The brush's own integer circle.
	var r := int(row[2])
	var ink := _paint(int(row[3]))
	for dy: int in range(-r,r+1):
		var half := floori(sqrt(r*r-dy*dy))
		image.fill_rect(Rect2i(int(row[0])-half,int(row[1])+dy,2*half+1,1).intersection(Rect2i(Vector2i.ZERO,image.get_size())),ink)


static func compose(extent: Vector2i, base: PackedByteArray, rows: Array) -> Image:
	var image := Image.create_from_data(extent.x,extent.y,false,Image.FORMAT_RGB8,base) if not base.is_empty() else Image.create_empty(extent.x,extent.y,false,Image.FORMAT_RGB8)
	for row: Array in rows: _stamp(image,row)
	return image


func _base() -> PackedByteArray:
	if not wb._material_baseline.is_empty(): return wb._material_baseline.cells
	if wb._generated_active.is_empty(): return PackedByteArray()
	var flat: PackedByteArray = wb._generated_active.cells
	var out := PackedByteArray()
	out.resize(flat.size()*3)
	for i: int in flat.size(): out[i*3] = flat[i]
	return out


func _rows(plane: String) -> Array:
	if plane == "play": return wb.applied.edits
	return Document.plane(wb.strata._document,plane).get("rectangles",[]) if is_instance_valid(wb.strata) and wb.strata.has_document() else []


## Cheap to ask on every pointer move: a layer is looked at again only when its owner says it changed.
func _edition(plane: String) -> Array:
	var extent := Setup.extent_of(wb.applied)
	if plane != "play":
		if not is_instance_valid(wb.strata) or not wb.strata.has_document(): return [[extent],0,0]
		var row: Dictionary = Document.plane(wb.strata._document,plane)
		return [[extent,wb.strata.layer_owner.generation()],int(row.revision),row.rectangles.size()]
	return [[extent,wb.host.last_uploaded_world_generation,wb._material_baseline.get("sha256",""),wb._generated_active.get("sha256","")],
		wb.paint_editor.completed_actions,wb.applied.edits.size()]


func image(plane: String) -> Image:
	var key := _edition(plane)
	var held: Dictionary = _keys.get(plane,{})
	if held.get("key") == key: return _images[plane]
	var rows := _rows(plane)
	# A new edit is appended. Lay only what is new when the rest is as it was.
	var laid: int = held.get("count",0)
	if not held.is_empty() and held.key[0] == key[0] and laid > 0 and rows.size() >= laid and rows.slice(0,laid).hash() == held.hash:
		for row: Array in rows.slice(laid): _stamp(_images[plane],row)
	else:
		_images[plane] = compose(key[0][0],_base() if plane == "play" else PackedByteArray(),rows)
		builds += 1
	_keys[plane] = {"key":key,"count":rows.size(),"hash":rows.hash()}
	return _images[plane]


func forget() -> void:
	_images.clear()
	_keys.clear()


## Three bytes a cell, row by row. The part of `area` outside the canvas reads as open.
func bytes(plane: String, area: Rect2i) -> PackedByteArray: return region(image(plane),area)


static func region(whole: Image, area: Rect2i) -> PackedByteArray:
	if Rect2i(Vector2i.ZERO,whole.get_size()).encloses(area): return whole.get_region(area).get_data()
	var out := Image.create_empty(area.size.x,area.size.y,false,Image.FORMAT_RGB8)
	var seen := area.intersection(Rect2i(Vector2i.ZERO,whole.get_size()))
	if seen.has_area(): out.blit_rect(whole,seen,seen.position-area.position)
	return out.get_data()


func at(plane: String, cell: Vector2i) -> int: return value(image(plane),cell)


static func value(whole: Image, cell: Vector2i) -> int:
	if not Rect2i(Vector2i.ZERO,whole.get_size()).has_point(cell): return 0
	var c := whole.get_pixelv(cell)
	return c.r8 | c.g8 << 8 | c.b8 << 16


static func values(raw: PackedByteArray) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(raw.size()/3)
	for i: int in out.size(): out[i] = raw[i*3] | raw[i*3+1] << 8 | raw[i*3+2] << 16
	return out
