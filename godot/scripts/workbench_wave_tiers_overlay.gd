extends Control
## How far every chunk of awake Water is slowed by distance detail. What is in view is near by definition,
## so the whole World is drawn small in a corner with the view marked on it. In the canvas
## itself only Water that still runs slower is tinted, as just after zooming out. Asleep
## and dry chunks have no colour. It reads the last copied list and nothing else.
const COLOURS := [Color("42d6a4"),Color("ffc145"),Color("c77dff")]
const MOST := Vector2(300,170)
var _tiers := PackedInt32Array()
var _chunk := 128
var _extent := Vector2.ONE
var _origin := Vector2.ZERO
var _view := Vector2.ONE

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	hide()

func present(tiers: PackedInt32Array, chunk: int, extent: Vector2i, origin: Vector2, view_size: Vector2i, content: Rect2) -> void:
	_tiers = tiers
	_chunk = chunk
	_extent = Vector2(extent)
	_origin = origin
	_view = Vector2(view_size)
	position = content.position
	size = content.size
	visible = chunk > 0 and content.has_area()
	queue_redraw()

func map_rect() -> Rect2:
	var scale_by := minf(minf(MOST.x,size.x*0.3)/_extent.x,minf(MOST.y,size.y*0.3)/_extent.y)
	return Rect2(Vector2(size.x-_extent.x*scale_by-8.0,8.0),_extent*scale_by)

func _draw() -> void:
	var zoom := size/_view
	var map := map_rect()
	var small := map.size/_extent
	draw_rect(map.grow(3.0),Color(0.02,0.04,0.06,0.82))
	for at: int in range(0,_tiers.size()-2,3):
		var tier := clampi(_tiers[at+2],0,2)
		var corner := Vector2(_tiers[at],_tiers[at+1])
		draw_rect(Rect2(map.position+corner*small,Vector2(_chunk,_chunk)*small).intersection(map),Color(COLOURS[tier],0.85))
		if tier == 0: continue
		var box := Rect2((corner-_origin)*zoom,Vector2(_chunk,_chunk)*zoom)
		if box.intersects(Rect2(Vector2.ZERO,size)):
			draw_rect(box,Color(COLOURS[tier],0.16))
			draw_rect(box.grow(-1.0),Color(COLOURS[tier],0.7),false,1.0)
	draw_rect(Rect2(map.position+_origin*small,_view*small).intersection(map),Color.WHITE,false,1.5)
	draw_rect(map.grow(3.0),Color(1,1,1,0.35),false,1.0)
