extends Control

## World-space editor marks, separate from release and Play collision. Sample
## fixed terrain only at completed owner boundaries while that layer is visible.
const Doc = preload("res://scripts/workbench_structures_document.gd")
const ROOT := Color("60e4c4")
const JOIN := Color("ffc566")
const FRONT := Color("df95ff")
const INACTIVE := Color("ff6986")
const PLAY := Color("5cbcffbe")
var lab: Window
var connections := true
var occlusion := false
var collision := false
var fixed: Array = []
var pitch := 1
var due := 0


func mount(owner_lab: Window) -> void:
	lab = owner_lab
	hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_priority = 11
	z_index = 43
	lab.ctl.host.world_view.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lab.ctl.turn_finished.connect(sample)


func sample() -> void:
	if not visible or not collision or Time.get_ticks_msec() < due: return
	var ctl: Node = lab.ctl
	if not ctl.active():
		fixed.clear()
		return
	if ctl.material.pending() or not ctl.material._boundary(): return
	var window := Rect2i(Vector2i(ctl.host.presentation_camera_origin().floor()),ctl.host.current_view_size)
	pitch = maxi(1,ceili(maxf(window.size.x/160.0,window.size.y/96.0)))
	var points := []
	var bounds := Rect2i(Vector2i.ZERO,lab.extent())
	window = window.intersection(bounds)
	for y: int in range(window.position.y,window.end.y,pitch):
		for x: int in range(window.position.x,window.end.x,pitch): points.append(Vector2i(x,y))
	fixed = ctl.material._fixed_of(points)
	due = Time.get_ticks_msec()+350


func _process(_delta: float) -> void:
	if not visible: return
	sample()
	queue_redraw()


func _box(mapping: Transform2D, screen: Rect2, box: Rect2i, color: Color, selected: bool) -> void:
	var area := (mapping*Rect2(box)).intersection(screen)
	if not area.has_area(): return
	draw_rect(area,Color(color,0.16))
	draw_rect(area,color,false,2.0)
	if selected: draw_rect(area.grow(2),Color.WHITE,false,1.0)


func _draw() -> void:
	if not visible or not is_instance_valid(lab) or lab.draft.is_empty(): return
	var ctl: Node = lab.ctl
	var mapping: Transform2D = ctl._overlay._mapping()
	if not mapping.is_finite(): return
	var screen: Rect2 = ctl.host.view_content_rect()
	if collision and ctl.active():
		var dot := Vector2.ONE*clampf(mapping.x.x*pitch*0.46,1.0,6.0)
		for cell: Vector2i in fixed:
			var center := mapping*(Vector2(cell)+Vector2.ONE*0.5)
			if screen.has_point(center): draw_rect(Rect2(center-dot*0.5,dot),PLAY)
		for body: Dictionary in ctl._overlay._rows:
			var area: Rect2 = ((mapping*body.pose)*Rect2(Vector2.ZERO,body.size)).intersection(screen)
			if area.has_area(): draw_rect(area,PLAY,false,2.0)
	if occlusion:
		for row: Dictionary in lab.draft.foreground:
			_box(mapping,screen,Doc.rect(row),FRONT,row.id == lab.selected)
	if connections:
		for row: Dictionary in lab.draft.regions:
			_box(mapping,screen,Doc.rect(row),ROOT if row.fixed else JOIN,row.id == lab.selected)
		for row: Dictionary in lab.draft.joins:
			var a := mapping*(Vector2(Doc.point(row.a))+Vector2.ONE*0.5)
			var b := mapping*(Vector2(Doc.point(row.b))+Vector2.ONE*0.5)
			if not Rect2(a,b-a).abs().grow(5).intersects(screen): continue
			var hot: bool = row.id == lab.selected
			var bad: bool = lab.missing.has(row.id) or not lab.live_joins.get(row.id,{}).get("active",true)
			var color := INACTIVE if bad else JOIN
			draw_line(a,b,Color.WHITE if hot else Color("101c28"),6.0 if hot else 4.0)
			draw_line(a,b,color,2.0)
			draw_rect(Rect2(a-Vector2.ONE*4,Vector2.ONE*8),INACTIVE if bad else ROOT)
			draw_circle(b,4.0,color)
	if lab.anchor.x >= 0:
		if lab.is_join_tool(): draw_line(mapping*(Vector2(lab.anchor)+Vector2.ONE*0.5),mapping*(Vector2(lab.cursor)+Vector2.ONE*0.5),JOIN,2)
		else: _box(mapping,screen,lab.drag_box(),Color.WHITE,false)
	if lab.picked.x >= 0 and lab.tool == "Pick":
		var p := mapping*(Vector2(lab.picked)+Vector2.ONE*0.5)
		draw_circle(p,7.0,Color.WHITE,false,1.5)
