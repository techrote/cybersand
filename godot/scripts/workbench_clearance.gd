extends Control

## Where the selected machine really fits. Reads the Play cells on screen and its authored size, and washes the room its
## body can stand in green. Openings that look open but are too tight stay amber, and rear walls and dressing never count:
## only solid Play stops a machine. It is a size check at the authored upright pose. It says nothing about slopes, jumps,
## fuel or doors that move, and it changes nothing.
const FITS := Color(0.25,1.0,0.55,0.20)
const TIGHT := Color(1.0,0.66,0.15,0.42)
const MAX_CELLS := 1300000
var wb: Control
var on := false
var summary := ""
var _picture := ImageTexture.new()
var _area := Rect2i()
var _key: Array = []
var _still := 0
var _solid := PackedByteArray()

func mount(bench: Control) -> void:
	wb = bench
	name = "Clearance"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 60
	visible = false
	var kinds := CyberMaterialShading.create_image()
	_solid.resize(256)
	# Built and loose material holds a body up; liquid, gas and flame do not.
	for id: int in kinds.get_width(): _solid[id] = int(id > 0 and kinds.get_pixel(id,0).a > 0.6)
	wb.host.world_view.add_child(self)

func toggle() -> bool:
	if not on and (not wb.host.paused or wb.selected_id() <= 0): return wb.refuse("Pause and select a machine to see where it fits.")
	on = not on
	visible = on
	_key = []
	wb.message = "Clearance on · green is room for the whole machine, amber is too tight." if on else "Clearance off."
	return true

static func size_for(model: String) -> Vector2i:
	var bounds: Rect2 = preload("res://scripts/workbench_actor_catalog.gd").bounds(model)
	var size_ := bounds.size.ceil()
	# Tracks hang below the authored hull rectangle.
	var tracked = preload("res://scripts/pixeltanks/workbench_tracked_profile.gd")
	if tracked.has_model(model): size_.y += 9
	return Vector2i(size_)

## Room for a body of `need` cells inside `area`. 0 solid, 1 open but too tight, 2 it fits here. solid: one byte a cell.
static func measure(solid: PackedByteArray, size_: Vector2i, need: Vector2i) -> PackedByteArray:
	var w := size_.x
	var h := size_.y
	var stride := w+1
	var sum := PackedInt32Array()
	sum.resize(stride*(h+1))
	for y: int in h:
		var run := 0
		for x: int in w:
			run += solid[y*w+x]
			sum[(y+1)*stride+x+1] = sum[y*stride+x+1]+run
	# Every free placement marks its whole box, by differences, so the cost does not grow with the machine.
	var mark := PackedInt32Array()
	mark.resize(stride*(h+1))
	for y: int in range(0,h-need.y+1):
		for x: int in range(0,w-need.x+1):
			if sum[(y+need.y)*stride+x+need.x]-sum[y*stride+x+need.x]-sum[(y+need.y)*stride+x]+sum[y*stride+x] == 0:
				mark[y*stride+x] += 1
				mark[y*stride+x+need.x] -= 1
				mark[(y+need.y)*stride+x] -= 1
				mark[(y+need.y)*stride+x+need.x] += 1
	var out := PackedByteArray()
	out.resize(w*h)
	var above := PackedInt32Array()
	above.resize(stride)
	for y: int in h:
		var run := 0
		for x: int in w:
			run += mark[y*stride+x]
			above[x] += run
			out[y*w+x] = 0 if solid[y*w+x] != 0 else 2 if above[x] > 0 else 1
	return out

func _process(_delta: float) -> void:
	if not on: return
	var host: Control = wb.host
	var id: int = wb.selected_id()
	if id <= 0 or not host.paused:
		visible = false
		return
	visible = true
	var origin := Vector2i(host.presentation_camera_origin().floor())
	var view: Vector2i = host.current_view_size
	var source: Texture2D = host.world_shader.get_shader_parameter("current_world_texture")
	var key := [origin,view,id,source,host.last_uploaded_revision]
	if key != _key:
		_key = key
		_still = 0
	_still += 1
	if _still == 6: _work(origin,view,source,str(wb.actor(wb.applied,id).get("model","")))      # when the camera has come to rest
	queue_redraw()

func _work(origin: Vector2i, view: Vector2i, source: Texture2D, model: String) -> void:
	var need := size_for(model)
	var cells := source.get_image()
	if cells == null: return
	# Look a machine's width past the edge, or every gap at the border would read as tight.
	_area = Rect2i(origin-need,view+need*2+Vector2i.ONE).intersection(Rect2i(Vector2i.ZERO,cells.get_size()))
	if _area.get_area() > MAX_CELLS:
		summary = "Zoom in to check clearance."
		return
	var region := cells.get_region(_area)
	region.convert(Image.FORMAT_R8)
	var bytes := region.get_data()
	for i: int in bytes.size(): bytes[i] = _solid[bytes[i]]
	var room := measure(bytes,_area.size,need)
	var picture := PackedByteArray()
	picture.resize(room.size()*4)
	for i: int in room.size():
		if room[i] == 0: continue
		var tint := FITS if room[i] == 2 else TIGHT
		picture[i*4] = tint.r8; picture[i*4+1] = tint.g8; picture[i*4+2] = tint.b8; picture[i*4+3] = tint.a8
	_picture = ImageTexture.create_from_image(Image.create_from_data(_area.size.x,_area.size.y,false,Image.FORMAT_RGBA8,picture))
	summary = "%s needs %d x %d cells" % [model,need.x,need.y]

func _draw() -> void:
	if not on or _picture.get_width() == 0: return
	var content: Rect2 = wb.host.view_content_rect()
	var scale_: Vector2 = content.size/Vector2(wb.host.current_view_size)
	var at: Vector2 = content.position+(Vector2(_area.position)-wb.host.presentation_camera_origin())*scale_
	draw_texture_rect(_picture,Rect2(at,Vector2(_area.size)*scale_),false)
	draw_rect(Rect2(content.position+Vector2(8,8),Vector2(230,22)),Color(0.03,0.05,0.08,0.86))
	draw_string(ThemeDB.fallback_font,content.position+Vector2(14,24),summary,HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("a8f5c8"))
