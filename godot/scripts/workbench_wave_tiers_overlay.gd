extends Control
## Which law every chunk of awake Water is under, drawn over the canvas. It reads the
## last copied list and nothing else. Asleep and dry chunks have no colour.
const COLOURS := [Color("42d6a4"),Color("ffc145"),Color("c77dff")]
const NAMES := ["near","coarse","far"]
var _tiers := PackedInt32Array()
var _chunk := 128
var _origin := Vector2.ZERO
var _view := Vector2.ONE

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	hide()

func present(tiers: PackedInt32Array, chunk: int, origin: Vector2, view_size: Vector2i, content: Rect2) -> void:
	_tiers = tiers
	_chunk = chunk
	_origin = origin
	_view = Vector2(view_size)
	position = content.position
	size = content.size
	visible = chunk > 0
	queue_redraw()

func _draw() -> void:
	var zoom := size/_view
	for at: int in range(0,_tiers.size()-2,3):
		var box := Rect2((Vector2(_tiers[at],_tiers[at+1])-_origin)*zoom,Vector2(_chunk,_chunk)*zoom)
		if not box.intersects(Rect2(Vector2.ZERO,size)): continue
		var colour: Color = COLOURS[clampi(_tiers[at+2],0,2)]
		draw_rect(box,Color(colour,0.16))
		draw_rect(box.grow(-1.0),Color(colour,0.7),false,1.0)
