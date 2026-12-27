extends Control

## Diagnostic only. Use the same native fixed-cell query as a cut, between
## completed turns. Never inspect a World during an asynchronous interval.
const FIXED := Color("56f3d5ba")
const THIN := Color("ffe280")
const LOST := Color("ff4879")
const LOOSE := Color("ff9841")
var owner_bar: Control
var legend := Label.new()
var before := {}
var fixed := {}
var lost := {}
var region := Rect2i()
var pitch := 0
var due := 0


func mount(bar: Control) -> void:
	owner_bar = bar
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(self)
	bar.move_child(self,0)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	legend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	legend.add_theme_color_override("font_outline_color",Color.BLACK)
	legend.add_theme_constant_override("outline_size",5)
	legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(legend)
	legend.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.ctl().turn_finished.connect(_completed)
	visibility_changed.connect(_reset)
	_reset()


func _reset() -> void:
	before.clear()
	fixed.clear()
	lost.clear()
	due = 0
	legend.text = "Waiting for a completed turn…"
	if visible: sample()
	queue_redraw()


func _process(_delta: float) -> void:
	if not visible or not owner_bar.awake: return
	legend.position.y = owner_bar._bar.get_rect().end.y + 4
	if Time.get_ticks_msec() >= due: sample()
	queue_redraw()


# With overlapped mechanics the ordinary GUI frame may always arrive
# during the next pending interval. Observe the publication boundary too.
func _completed() -> void:
	if visible and owner_bar.awake and Time.get_ticks_msec() >= due: sample()


func sample() -> void:
	var ctl: Node = owner_bar.ctl()
	if ctl == null or not ctl.active() or ctl.material.pending() or not ctl.material._boundary(): return
	var host: Control = owner_bar.wb.host
	var extent: Vector2i = host.current_view_size
	var window := Rect2i(Vector2i(host.presentation_camera_origin().floor()),extent)
	var stride := maxi(4,ceili(maxf(extent.x/160.0,extent.y/96.0)))
	var points: Array = []
	for y: int in range(window.position.y,window.end.y,stride):
		for x: int in range(window.position.x,window.end.x,stride):
			points.append(Vector2i(x,y))
	fixed.clear()
	for p: Vector2i in ctl.material._fixed_of(points): fixed[p] = true
	if window != region or pitch != stride or before.is_empty():
		region = window
		pitch = stride
		before = fixed.duplicate()
	lost.clear()
	for p: Vector2i in before:
		if not fixed.has(p): lost[p] = true
	legend.text = "  Mint fixed   ·   Yellow thin   ·   Orange loose bounds   ·   Pink lost %d   /   %d-cell samples, turn %d   ·   Geometry only. Run Test to see failure." % [lost.size(),stride,ctl.completed_intervals]
	due = Time.get_ticks_msec()+350


func _draw() -> void:
	if not visible or not owner_bar.awake or owner_bar.ctl() == null: return
	var layer: Control = owner_bar.ctl()._overlay
	if not is_instance_valid(layer): return
	var mapping: Transform2D = layer._mapping()
	if not mapping.is_finite(): return
	var screen: Rect2 = owner_bar.wb.host.view_content_rect()
	var side := clampf(pitch*mapping.x.x*0.38,1.0,6.0)
	var dot := Vector2.ONE*side
	for p: Vector2i in fixed:
		var at := mapping*(Vector2(p)+Vector2.ONE*0.5)
		if not screen.has_point(at): continue
		# A narrow web or isolated edge is a place to inspect, not a
		# prediction of load, leverage, reactions or failure.
		var thin := not fixed.has(p+Vector2i(pitch,0)) and not fixed.has(p-Vector2i(pitch,0))
		thin = thin or (not fixed.has(p+Vector2i(0,pitch)) and not fixed.has(p-Vector2i(0,pitch)))
		draw_rect(Rect2(at-dot*0.5,dot),THIN if thin else FIXED)
	for p: Vector2i in lost:
		var at := mapping*(Vector2(p)+Vector2.ONE*0.5)
		if screen.has_point(at): draw_rect(Rect2(at-dot*0.5,dot),LOST)
	for row: Dictionary in layer._rows:
		var box: Rect2 = (mapping*row.pose)*Rect2(Vector2.ZERO,row.size)
		if box.intersects(screen): draw_rect(box.intersection(screen),LOOSE,false,2.0)
