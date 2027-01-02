extends Control

## What the Worldsmith draws over the picture: the selection, the piece in hand in its own colours
## and depths, and a plain mark for everything that would change, stay or stand in the way.
const Assembly = preload("res://scripts/worldsmith/assembly.gd")
const Structures = preload("res://scripts/workbench_structures_document.gd")
const MINT := Color("70e5cf")
const GOLD := Color("ffcb80")
const CORAL := Color("ff8a70")
const SKY := Color("8fc8ff")
const SHADE := Color(0.03,0.05,0.07,0.85)
const SOCKET_INKS := {"support":GOLD,"edge":MINT,"pipe":SKY,"decor":Color("d6a5ff"),"mount":Color("ffe38a")}

var smith: Control
var _sheets := {}              # layer -> ImageTexture of the piece in hand
var _sheet_key: Variant
var _changed := {}
var _changed_for: Variant
var _veil_key := -1
var _veil_sheet: ImageTexture
var _parts := {}               # pieces of a run being drawn
var _lines := PackedVector2Array()
var _lines_key := -1


func _ready() -> void:
	name = "WorldsmithOverlay"
	set_meta("strata_independent_overlay",true)
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	clip_contents = true
	z_index = 86


func _process(_delta: float) -> void: if visible: queue_redraw()


func to_screen(cell: Vector2, plane := "play") -> Vector2:
	var wb: Control = smith.wb
	if is_instance_valid(wb.strata) and wb.strata.enabled(): return wb.strata.presenter.layer_to_screen(cell,plane)
	var area: Rect2 = wb.host.view_content_rect()
	return area.position+(cell-wb.host.presentation_camera_origin())/Vector2(wb.host.current_view_size)*area.size


func _box(box: Rect2i, plane := "play") -> Rect2:
	var a := to_screen(Vector2(box.position),plane)
	return Rect2(a,to_screen(Vector2(box.end),plane)-a)


## A layer as a picture, open where the piece's own Play parts stand in front of it.
static func sheet(layer: Dictionary, size: Vector2i, front: Array = []) -> ImageTexture:
	var image := Image.create_empty(size.x,size.y,false,Image.FORMAT_RGBA8)
	for box: Array in layer.cells: image.fill_rect(Assembly.rect(box),Assembly.ink(int(box[4])))
	for box: Array in front: image.fill_rect(Assembly.rect(box),Color.TRANSPARENT)
	return ImageTexture.create_from_image(image)


func _frame(box: Rect2, ink: Color, width := 1.0) -> void:
	draw_rect(box,SHADE,false,width+2.0)
	draw_rect(box,ink,false,width)


func _hatch(box: Rect2, ink: Color) -> void:
	_frame(box,ink)
	var step := 9.0
	var x := box.position.x-box.size.y
	while x < box.end.x:
		var a := Vector2(maxf(x,box.position.x),box.end.y-maxf(0.0,box.position.x-x))
		var b := Vector2(minf(x+box.size.y,box.end.x),box.end.y-minf(box.size.y,box.end.x-x))
		if b.x > a.x: draw_line(a,b,Color(ink,0.4),1.0)
		x += step


func _label(at: Vector2, text: String, ink: Color) -> void:
	var font := get_theme_default_font()
	var width := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x
	at = at.clamp(Vector2(4,16),size-Vector2(width+10,6))
	draw_rect(Rect2(at-Vector2(4,13),Vector2(width+8,17)),SHADE)
	draw_string(font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,12,ink)


func _draw() -> void:
	if smith == null or smith.wb.applied.is_empty(): return
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if smith.page == "place" and smith.snap > 1 and smith.corner != smith.NOWHERE: _grid()
	_selection()
	if smith.page == "select" and not smith.selection.area.has_area(): _changed_cells()
	match smith.page:
		"piece": _marks(smith.draft,smith.selection.area.position if not smith.draft.is_empty() else Vector2i.ZERO,true)
		"place":
			_ghost()
			_route()
		"brush": _stroke()
		"net","fill":
			if smith.pinned: _ghost()
			smith.maker().draw(self)
		"check": _findings()
		"try":
			var changed: Dictionary = smith.variants.changed()
			if not changed.is_empty(): draw_texture_rect(changed.pic,_box(changed.area),false)
			for act: Dictionary in smith.variants.plan.acts: if act.kind in ["open","valve"]: _hatch(_box(Assembly.rect(smith.variants.box_of(act))),CORAL)
			for row: Dictionary in smith.variants.plan.watch:
				_frame(_box(Assembly.rect(row.box)),SKY)
				_label(_box(Assembly.rect(row.box)).position-Vector2(0,5),row.label,SKY)
	_hint()


# The bodies of the machines in hand, as they would stand.
func _machines(crew: Array, by: Vector2) -> void:
	for actor: Dictionary in crew:
		for box: Dictionary in Assembly.Crew.boxes(actor,by):
			var x: Vector2 = box.x*box.half.x
			var y: Vector2 = box.y*box.half.y
			var shape := PackedVector2Array([to_screen(box.center-x-y),to_screen(box.center+x-y),to_screen(box.center+x+y),to_screen(box.center-x+y)])
			draw_colored_polygon(shape,Color(0.46,0.85,0.78,0.55))
			draw_polyline(shape+PackedVector2Array([shape[0]]),MINT,1.0)


# What the chosen tones and openings changed: they own no cells, and so have no outline.
var _laid_key := 0
var _laid: Array = []
func _changed_cells() -> void:
	var key := hash([smith.parts_list.chosen,smith.parts_list.taken])
	if key != _laid_key:
		_laid_key = key
		_laid.clear()
		for row: Dictionary in smith.parts_list.held().filter(smith.Marks.is_mark):
			var box: Rect2i = smith.Groups.rect(row)
			var image := Image.create_empty(box.size.x,box.size.y,false,Image.FORMAT_RGBA8)
			for layer: Dictionary in smith.Marks.standing(row).values(): for i: int in layer.laid.size(): if layer.laid[i] != smith.Marks.NONE: image.set_pixel(i%box.size.x,i/box.size.x,Color(GOLD,0.5))
			_laid.append([box,ImageTexture.create_from_image(image)])
	for row: Array in _laid:
		draw_texture_rect(row[1],_box(row[0]),false)
		_frame(_box(row[0]),GOLD)


# The grid the piece goes by, near it and no further.
func _grid() -> void:
	var n: int = smith.snap
	var unit := (to_screen(Vector2.RIGHT)-to_screen(Vector2.ZERO)).x
	if unit*n < 5.0 or smith.piece.is_empty(): return
	var near := Rect2i(smith.corner,Assembly.size_of(smith.piece)).grow(n*4)
	var a := Vector2i((Vector2(near.position)/n).floor())*n
	for x: int in range(a.x,near.end.x,n): draw_line(to_screen(Vector2(x,near.position.y)),to_screen(Vector2(x,near.end.y)),Color(MINT,0.10),1.0)
	for y: int in range(a.y,near.end.y,n): draw_line(to_screen(Vector2(near.position.x,y)),to_screen(Vector2(near.end.x,y)),Color(MINT,0.10),1.0)


func _hint() -> void:
	var text: String = smith.hint()
	if text.is_empty(): return
	var view: Rect2 = smith.wb.host.view_content_rect()
	var font := get_theme_default_font()
	var at := Vector2(view.position.x+10.0,minf(view.end.y,size.y)-10.0)
	draw_rect(Rect2(at-Vector2(6,14),Vector2(font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x+12,20)),Color(0.03,0.05,0.07,0.7))
	draw_string(font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("9fb6c6"))


func _selection() -> void:
	var held: RefCounted = smith.selection
	if smith.page == "select" and smith.tool == "piece":
		for row: Dictionary in smith.parts_list.rows(): if row.parent.is_empty(): draw_rect(_box(smith.Groups.rect(row)),Color(MINT,0.35),false,1.0)
	if smith.alone and held.area.has_area() and smith.page != "place": _veil(held)
	if held.area.has_area() and smith.page != "place":
		if _lines_key != held.edition:
			_lines_key = held.edition
			_lines = held.outline()
		var shown := PackedVector2Array()
		shown.resize(_lines.size())
		var from := to_screen(Vector2.ZERO)
		var unit := to_screen(Vector2.ONE)-from
		for i: int in _lines.size(): shown[i] = from+_lines[i]*unit
		if not shown.is_empty():
			draw_multiline(shown,SHADE,3.0)
			draw_multiline(shown,GOLD,1.0)
	var drag: Dictionary = smith.drag
	if drag.is_empty(): return
	if drag.has("dab"):
		draw_arc(to_screen(Vector2(drag.to)+Vector2(0.5,0.5)),(smith.mask_size+0.5)*(to_screen(Vector2.RIGHT)-to_screen(Vector2.ZERO)).x,0.0,TAU,40,GOLD if drag.dab > 0 else CORAL,1.5)
	elif drag.has("points"):
		var line := PackedVector2Array()
		for p: Vector2 in drag.points: line.append(to_screen(p+Vector2(0.5,0.5)))
		if line.size() > 1:
			draw_polyline(line,SHADE,3.0)
			draw_polyline(line,GOLD,1.0)
			draw_dashed_line(line[-1],line[0],Color(GOLD,0.6))
	else:
		var box: Rect2i = smith.drag_box()
		_frame(_box(box),GOLD)
		_label(_box(box).position-Vector2(0,5),"%d × %d" % [box.size.x,box.size.y],GOLD)


# Shade over all that is not selected.
func _veil(held: RefCounted) -> void:
	var box := _box(held.area)
	var ink := Color(0.01,0.02,0.03,0.72)
	draw_rect(Rect2(0,0,size.x,maxf(0.0,box.position.y)),ink)
	draw_rect(Rect2(0,box.end.y,size.x,maxf(0.0,size.y-box.end.y)),ink)
	draw_rect(Rect2(0,box.position.y,maxf(0.0,box.position.x),box.size.y),ink)
	draw_rect(Rect2(box.end.x,box.position.y,maxf(0.0,size.x-box.end.x),box.size.y),ink)
	if held.mask.is_empty(): return
	if _veil_key != held.edition:
		_veil_key = held.edition
		var raw := PackedByteArray()
		raw.resize(held.area.get_area()*2)
		for i: int in held.area.get_area(): raw[i*2+1] = 0 if held.mask[i] or held.rear.is_empty() or held.rear[i] else 184
		_veil_sheet = ImageTexture.create_from_image(Image.create_from_data(held.area.size.x,held.area.size.y,false,Image.FORMAT_LA8,raw))
	draw_texture_rect(_veil_sheet,box,false)


# While a run is being drawn: every piece of it, where it would go.
func _laying() -> void:
	var laid: Dictionary = smith.layout.laid
	for p: Vector2i in smith.layout.points.slice(0,1): _frame(_box(Rect2i(p-Vector2i(2,2),Vector2i(5,5))),MINT)
	for socket: Dictionary in [smith.layout.from,smith.layout.to]: if not socket.is_empty(): _frame(_box(Assembly.face(socket)).grow(3.0),MINT,2.0)
	if laid.has("error"):
		_label(to_screen(Vector2(smith.layout._last))+Vector2(12,-8),laid.error,CORAL)
		return
	for part: Dictionary in laid.get("parts",[]):
		var key := hash([part.asset.title,part.asset.size,part.asset.sockets])
		if not _parts.has(key):
			if _parts.size() > 64: _parts.clear()
			var flat := Image.create_empty(int(part.asset.size[0]),int(part.asset.size[1]),false,Image.FORMAT_RGBA8)
			for id: String in Assembly.REAR: if part.asset.rear.has(id): for box: Array in part.asset.rear[id].cells: flat.fill_rect(Assembly.rect(box),Color(Assembly.ink(int(box[4])).darkened(0.3),0.75))
			for box: Array in part.asset.play.cells: flat.fill_rect(Assembly.rect(box),Assembly.ink(int(box[4])))
			_parts[key] = ImageTexture.create_from_image(flat)
		var area := _box(Rect2i(part.at,Assembly.size_of(part.asset)))
		draw_texture_rect(_parts[key],area,false,Color(1,1,1,0.92))
		draw_rect(area,Color(MINT,0.35),false,1.0)
	if laid.has("parts"): _label(to_screen(Vector2(smith.layout._last))+Vector2(12,-8),"%d pieces" % laid.parts.size(),MINT)


const TINTS := [Color("5fb4ff"),Color("ffc56b"),Color("86e08a"),Color("e58cff"),Color("ff8f8f"),Color("6ff0e0"),Color("d8d070"),Color("a7a3ff")]

func _findings() -> void:
	var page: RefCounted = smith.checks
	var seen: Dictionary = page.seen
	if seen.is_empty() or seen.has("error"): return
	_frame(_box(seen.area),Color(MINT,0.7))
	if page.stale(): _label(_box(seen.area).position-Vector2(0,5),"changed since. Look again",GOLD)
	var left := 9000
	if page.shows.bodies or page.shows.room:
		for i: int in seen.bodies.size():
			var ink := Color(TINTS[i%TINTS.size()],0.34) if page.shows.bodies else Color(0.02,0.04,0.06,0.6)
			for run: Array in seen.bodies[i].runs:
				left -= 1
				if left < 0: break
				draw_rect(_box(Rect2i(run[0],run[1],run[2],1)),ink)
	if page.shows.ties:
		for tie: Dictionary in seen.ties:
			var a := to_screen(Vector2(tie.a)+Vector2(0.5,0.5))
			var b := to_screen(Vector2(tie.b)+Vector2(0.5,0.5))
			draw_line(a,b,SHADE,5.0)
			draw_line(a,b,CORAL if not tie.ok else GOLD if tie.linked else Color("aab4bd"),2.0)
	if page.shows.joints:
		for joint: Dictionary in seen.joints: _frame(_box(joint.box).grow(2.0),Color("d6a5ff") if joint.kind == "decor" else MINT if joint.touch > 0 else CORAL,2.0)
	for i: int in seen.findings.size():
		var row: Dictionary = seen.findings[i]
		if row.rank == 2 and i != page.at: continue
		_frame(_box(row.box).grow(3.0),[CORAL,GOLD,SKY][row.rank],3.0 if i == page.at else 1.5)
	if page.at >= 0 and page.at < seen.findings.size(): _label(_box(seen.findings[page.at].box).position-Vector2(0,8),seen.findings[page.at].title,GOLD)


# The corners and ends of a run in hand, and what would change of a kept one.
func _route() -> void:
	var lay: RefCounted = smith.layout
	if lay.mode != "run" or lay.points.size() < 2 or not lay.laid.has("parts"): return
	var line := PackedVector2Array()
	for p: Vector2i in lay.points: line.append(to_screen(Vector2(p)+Vector2(0.5,0.5)))
	draw_polyline(line,SHADE,3.0)
	draw_polyline(line,Color(MINT,0.8),1.0)
	for i: int in line.size():
		draw_rect(Rect2(line[i]-Vector2(5,5),Vector2(10,10)),SHADE)
		draw_rect(Rect2(line[i]-Vector2(4,4),Vector2(8,8)),GOLD if i == lay._grip else MINT,i == lay._grip or i in [0,line.size()-1],1.0 if not (i == lay._grip or i in [0,line.size()-1]) else -1.0)
	if lay.picked >= 0 and lay.picked < lay.laid.parts.size():
		var part: Dictionary = lay.laid.parts[lay.picked]
		_frame(_box(Rect2i(part.at,Assembly.size_of(part.asset))),GOLD,2.0)
	if lay.dragging or smith.corner == smith.NOWHERE: return
	if not is_same(_changed_for,smith.piece):
		_changed_for = smith.piece
		_changed = lay.changes()
	for row: Dictionary in _changed.get("gone",[]): _hatch(_box(smith.Groups.rect(row)),CORAL)
	for row: Dictionary in _changed.get("added",[]): _frame(_box(smith.Groups.rect(row)),MINT,2.0)


func _stroke() -> void:
	var page: RefCounted = smith.brushes
	if smith.pinned: _ghost()
	if page.dragging or not smith.pinned:
		var line := PackedVector2Array()
		for p: Array in page.recipe.path: line.append(to_screen(page.Brush.outward(page.stance,Vector2(p[0],p[1]))))
		if line.size() > 1: draw_polyline(line,Color(MINT,0.5),1.0)
	for c: Array in page.recipe.get("avoid",[]): draw_arc(to_screen(page.Brush.outward(page.stance,Vector2(c[0],c[1]))+Vector2(0.5,0.5)),c[2]*(to_screen(Vector2.RIGHT)-to_screen(Vector2.ZERO)).x,0.0,TAU,28,SKY,1.5)
	if page.bending:
		for i: int in page.nodes():
			var at := to_screen(page.Brush.outward(page.stance,Vector2(page.recipe.path[i][0],page.recipe.path[i][1])))
			draw_circle(at,7.0,SHADE)
			draw_circle(at,5.0,GOLD if i == page._node else MINT)
	for c: Vector2i in page.pins: draw_rect(_box(Rect2i(c,Vector2i.ONE)),Color(GOLD,0.22))


func _ghost() -> void:
	if smith.page == "place" and smith.layout.dragging: _laying(); return
	var asset: Dictionary = smith.piece
	if asset.is_empty() or smith.corner == smith.NOWHERE: return
	var size_ := Assembly.size_of(asset)
	if not is_same(_sheet_key,asset):
		_sheet_key = asset
		_sheets.clear()
		for id: String in asset.rear: _sheets[id] = sheet(asset.rear[id],size_,asset.play.cells)
		if not asset.play.cells.is_empty(): _sheets.play = sheet(asset.play,size_)
	if not smith.lifted.is_empty():
		var home := _box(smith.lifted.area)
		draw_rect(home,Color(0.03,0.05,0.07,0.45))
		_frame(home,GOLD)
		_label(Vector2(home.position.x,home.end.y+14.0),"stands here until you put it down",GOLD)
	var area := Rect2i(smith.corner,size_)
	var wb: Control = smith.wb
	var layered: bool = is_instance_valid(wb.strata) and wb.strata.enabled()
	for id: String in Assembly.REAR+["play"]:
		if not _sheets.has(id) or (id == "play" and smith.shown_truly()): continue
		draw_texture_rect(_sheets[id],_box(area,id if layered else "play"),false,Color(1,1,1,{"background":0.5,"scripted":0.62,"effects":0.5,"play":0.94}[id]))
	_machines(asset.get("crew",[]),Vector2(smith.corner))
	var found: Dictionary = smith.found
	if not found.is_empty() and found.corner == smith.corner:
		for kind: Array in [["cleared",SKY,0.35],["kept",GOLD,0.4],["replaced",GOLD,0.0],["blocked",CORAL,0.6]]:
			var rows: Array = found.marks[kind[0]]
			for i: int in mini(rows.size(),3000):
				if kind[2] > 0.0: draw_rect(_box(rows[i]),Color(kind[1],kind[2]))
				else: draw_rect(_box(rows[i]).grow(0.5),Color(kind[1],0.7),false,1.0)
		for clash: Dictionary in found.conflicts: if clash.box.has_area(): _frame(_box(clash.box).grow(2),CORAL,2.0)
	var fits: bool = not found.is_empty() and found.conflicts.is_empty()
	_frame(_box(area),MINT if fits else CORAL)
	_marks(asset,smith.corner,false)
	for line: Dictionary in smith.guides:
		var other := _box(line.box).merge(_box(area))
		var p := to_screen(Vector2(line.at,line.at))
		if line.axis == 0: draw_dashed_line(Vector2(p.x,other.position.y-8),Vector2(p.x,other.end.y+8),Color(MINT,0.8),1.0)
		else: draw_dashed_line(Vector2(other.position.x-8,p.y),Vector2(other.end.x+8,p.y),Color(MINT,0.8),1.0)
	var line := "%s · %d, %d" % [asset.title,smith.corner.x,smith.corner.y]
	if not smith.meeting.is_empty():
		var other: Dictionary = smith.meeting.other
		var ok: bool = smith.meeting.why.is_empty()
		var face := Assembly.face(other)
		_frame(_box(face).grow(2.0),MINT if ok else CORAL,2.0)
		if not ok or smith.corner == smith.meeting.corner: line += " · joins %s" % str(other.get("piece",other.id)) if ok else " · "+smith.meeting.why
	_label(_box(area).position-Vector2(0,5),line,MINT if fits else CORAL)


func _marks(asset: Dictionary, corner: Vector2i, all: bool) -> void:
	if asset.is_empty(): return
	var at := func(cell: Array) -> Vector2: return to_screen(Vector2(corner)+Vector2(cell[0],cell[1])+Vector2(0.5,0.5))
	for front: Dictionary in asset.structures.foreground:
		var box := _box(Rect2i(Structures.rect(front).position+corner,Structures.rect(front).size))
		draw_rect(box,Color(Assembly.ink(int(front.material)),0.55))
		_frame(box,Color("b6c8ff"))
	for join: Dictionary in asset.structures.joins:
		draw_line(at.call(join.a),at.call(join.b),SHADE,4.0)
		draw_line(at.call(join.a),at.call(join.b),GOLD,2.0)
		for end: String in ["a","b"]: draw_rect(Rect2(at.call(join[end])-Vector2(3,3),Vector2(6,6)),GOLD)
	for light: Dictionary in asset.lights:
		var p: Vector2 = at.call(light.at)
		var ink := Color.html(light.colour)
		draw_circle(p,6.0,SHADE)
		draw_circle(p,4.0,ink)
		for side: float in [-0.5,0.5]: draw_line(p,p+Vector2.from_angle(deg_to_rad(float(light.aim)+side*minf(float(light.spread),170.0)))*26.0,Color(ink,0.8),1.0)
	for socket: Dictionary in asset.sockets:
		var p: Vector2 = at.call(socket.at)
		var ink: Color = SOCKET_INKS[socket.kind]
		var way := Vector2.from_angle(Assembly.FACINGS.find(socket.facing)*PI/2.0)
		var side := Vector2(-way.y,way.x)
		draw_colored_polygon(PackedVector2Array([p+way*11.0,p+side*6.0,p-side*6.0]),SHADE)
		draw_colored_polygon(PackedVector2Array([p+way*9.0,p+side*4.0,p-side*4.0]),ink)
	for box: Array in asset.protect: _hatch(_box(Rect2i(Assembly.rect(box).position+corner,Assembly.rect(box).size)),CORAL)
	for box: Array in asset.clearance: _hatch(_box(Rect2i(Assembly.rect(box).position+corner,Assembly.rect(box).size)),SKY)
	if all and asset.has("fit"):
		var across: bool = asset.fit.axis == "x"
		var from := int(asset.fit.from)
		var wide := int(asset.fit.to)-from
		var box := Rect2i(corner+(Vector2i(from,0) if across else Vector2i(0,from)),Vector2i(wide,int(asset.size[1])) if across else Vector2i(int(asset.size[0]),wide))
		_frame(_box(box),Color("d6a5ff"),2.0)
		_label(_box(box).position+Vector2(4,16),"repeats 1–%d" % int(asset.fit.most),Color("d6a5ff"))
	if all:
		var o: Vector2 = at.call(asset.origin)
		draw_line(o-Vector2(7,0),o+Vector2(7,0),MINT,1.0)
		draw_line(o-Vector2(0,7),o+Vector2(0,7),MINT,1.0)
