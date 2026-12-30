extends Control
## V2.56. Read the published texture only. The two panels fit inside the
## unused margins of the square map. All probes are physical Play cells.
const BASELINE := "4cfcd16f55a5144696a6704fbdc807e2c7b49f5ed17a0265c746d6a271c6ef25"
const CYAN := Color("68e1e9")
const GOLD := Color("ffbb63")
const WHITE := Color("ecf3f5")
const STEEL := Color("95adbe")
const DARK := Color("101a25")
const LINE := Color("293c4a")
const OFF := Color("445664")
const VIEWS := {
	"Overview":Rect2i(0,0,1856,1856), "Controls":Rect2i(20,101,675,381),
	"Program":Rect2i(27,256,645,888), "RAM":Rect2i(537,297,832,500),
	"ALU":Rect2i(596,755,917,453), "Presses":Rect2i(956,1128,820,462),
	"Return":Rect2i(71,1127,909,656)
}
var wb: Control
var bar: HBoxContainer
var summary: Label
var meters: CheckButton
var prior_compact := false
var prior_focus := false
var wide := false
var pixels: Image
var pc := -1
var words := []
var output := -1
var elapsed := 0.0
var cold := true


func attach(owner: Control) -> void:
	wb=owner
	mouse_filter=MOUSE_FILTER_IGNORE
	wb.host.world_view.add_child(self)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	prior_compact=wb.navigator.compact
	prior_focus=wb.workspace_layout.canvas_only
	wb.navigator.set_compact(true)
	if not wb.workspace_layout.canvas_only: wb.workspace_layout.toggle_canvas()
	bar=HBoxContainer.new()
	wb.navigator.bar.add_child(bar)
	for title: String in VIEWS:
		var b := Button.new()
		b.text=title
		b.focus_mode=FOCUS_NONE
		b.pressed.connect(frame.bind(title))
		b.add_theme_color_override("font_color",CYAN if title=="Overview" else WHITE)
		bar.add_child(b)
	meters=CheckButton.new()
	meters.text="Meters"
	meters.button_pressed=true
	meters.focus_mode=FOCUS_NONE
	meters.tooltip_text="Magnify live Play signals in the Overview margins. A dash indicates a missing probe."
	bar.add_child(meters)
	summary=Label.new()
	summary.add_theme_color_override("font_color",GOLD)
	wb.navigator.bar.add_child(summary)


func detach() -> void:
	bar.hide()
	bar.queue_free()
	summary.hide()
	summary.queue_free()
	if not prior_focus and wb.workspace_layout.canvas_only: wb.workspace_layout.toggle_canvas()
	if not prior_compact and wb.navigator.compact: wb.navigator.set_compact(false)
	hide()
	queue_free()


func frame(title: String) -> void:
	if wb.navigator._blocked() or wb.busy(): return
	var box: Rect2i = VIEWS[title]
	wb.set_camera(2 if title=="Overview" else 0)
	wb._set_view(Vector2(box.position),box.size)


func _probe(x: int, y: int, material: int, threshold := 240) -> int:
	var c := pixels.get_pixel(x,y)
	if (c.r8 | (c.b8<<8))!=material: return -1
	return int(c.g8>=threshold)


func _word(x: int, y: int, pitch: int, material: int, count := 4) -> int:
	var v := 0
	for i in count:
		var bit := _probe(x+pitch*i,y,material)
		if bit<0: return -1
		v |= bit<<i
	return v


func _num(value: int) -> String:
	return str(value) if value>=0 else "–"


func _process(delta: float) -> void:
	elapsed+=delta
	if elapsed<0.033: return
	elapsed=0.0
	if not is_instance_valid(wb): return
	var host: Node=wb.host
	var area: Rect2=host.view_content_rect()
	var focused: bool=wb.workspace_layout.canvas_only and wb.navigator.compact
	bar.visible=focused
	wide=focused and meters.button_pressed and area.position.x>=218 and size.y>=480
	summary.visible=focused and meters.button_pressed and not wide and wb.size.x>1230
	pixels=host.image
	if not is_visible_in_tree() or pixels==null or pixels.get_size().x<1856 or pixels.get_size().y<1856:
		summary.text=""
		wide=false
		queue_redraw()
		return
	cold=host.latest_snapshot==null or host.latest_snapshot.tick_index==0
	pc=_word(148,246,64,298,2)
	words.clear()
	for i in 4: words.append(_word(816,480+80*i,136,298))
	output=_word(848,1119,136,297)
	summary.text="   PC %s    RAM   %s  %s  %s  %s    Q %s"%[_num(pc),_num(words[0]),_num(words[1]),_num(words[2]),_num(words[3]),_num(output)]
	queue_redraw()


func _label(x: float, y: float, text: String, ink := WHITE, px := 16) -> void:
	draw_string(ThemeDB.fallback_font,Vector2(x,y),text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)


func _box(x: float, y: float, w: float, h: float, ink: Color) -> void:
	draw_rect(Rect2(x,y,w,h),ink)


func _plate(title: String, ink: Color) -> void:
	_box(0,0,282,640,DARK)
	_box(0,0,282,3,ink)
	_box(0,3,282,49,Color("172635"))
	_label(16,35,title,ink,19)
	for x in range(226,264,10):
		draw_line(Vector2(x,34),Vector2(x+7,19),ink,3)


func _bits(y: int, title: String, value: int, ink: Color) -> void:
	_label(16,y+20,title,STEEL)
	for i in 4:
		var lit := value>=0 and (value & (1<<i))!=0
		var x := 59+41*i
		_box(x,y,34,28,ink if lit else LINE)
		_label(x+12,y+20,str(1<<i) if value>=0 else "–",DARK if lit else STEEL)
	_label(234,y+21,_num(value),ink,21)


func _signal(x: int, y: int, text: String, bit: int, ink: Color) -> void:
	_box(x,y,10,14,ink if bit==1 else OFF)
	_label(x+17,y+13,text if bit>=0 else text+" ?",ink if bit==1 else STEEL,15)


func _left() -> void:
	_plate("01   /   PROGRAM",CYAN)
	_label(16,84,"PROGRAM COUNTER",STEEL,14)
	var op := _probe(767,864,294)
	var logic := _probe(767,880,294)
	if _probe(599,924,294)==1 and op>=0 and logic>=0:
		_label(220,84,["ADD","SUB","XOR","LDB"][op+2*logic],GOLD,15)
	for i in 4:
		var x := 16+i*64
		_box(x,98,56,52,CYAN if pc==i else LINE)
		_label(x+20,134,str(i),DARK if pc==i else WHITE,26)
		_box(x,156,56,5,GOLD if _probe(240+78*i,300,297)==1 else OFF)
	_signal(16,187,"AUTO",_probe(550,200,286),CYAN)
	_signal(103,187,"EXEC",_probe(599,924,294),CYAN)
	_signal(191,187,"WR",_probe(767,1036,294),GOLD)
	_box(16,226,250,1,LINE)
	_label(16,260,"02   /   RAM",GOLD,19)
	_label(16,286,"SELECTED ROW",STEEL,14)
	_box(148,275,4,12,CYAN)
	_label(205,286,"VALUE",STEEL,14)
	for i in 4:
		_bits(307+44*i,"R"+str(i),words[i],GOLD)
		if _probe(694,462+80*i,297)==1: _box(5,307+44*i,4,28,CYAN)
	_box(16,494,250,1,LINE)
	_label(16,527,"EDIT   /   OIL 16",CYAN,16)
	_label(16,554,"Radius 2   ·   Left 1   Right 0")
	_label(16,585,"Clear AUTO to hold after",STEEL)
	_label(16,608,"the next delivery.",STEEL)


func _right() -> void:
	_plate("03   /   ARITHMETIC",GOLD)
	_bits(76,"A",_word(828,783,136,297),CYAN)
	var b := 0
	for i in 4:
		var bit := _probe(767,816+i*8,294)
		if bit<0:
			b=-1
			break
		b |= bit<<i
	_bits(120,"B",b,CYAN)
	_bits(164,"Q",output,GOLD)
	_signal(16,212,"CARRY",_probe(1375,956,294),GOLD)
	_signal(108,212,"ODD",_probe(1375,992,294),GOLD)
	_signal(182,212,"ZERO",_probe(1375,1006,294),GOLD)
	_label(16,259,"Q is live. WR writes to RAM.",STEEL,15)
	_box(16,278,250,1,LINE)
	_label(16,312,"04   /   DISPATCH",CYAN,19)
	if cold:
		_label(16,345,"P    /    Start the machine",WHITE,17)
		_label(16,369,"Wait for the signals to arrive.",STEEL,15)
	else:
		_route()
	_presses()


func _route() -> void:
	_label(16,341,"TEST",STEEL,15)
	var test := _probe(602,1155,297)
	_label(81,341,["Odd","Zero"][test] if test>=0 else "–",WHITE)
	_label(16,368,"Oil → PC "+_num(_word(526,1102,40,297,2)),GOLD,15)
	_label(143,368,"Brine → PC "+_num(_word(546,1102,40,297,2)),CYAN,15)
	_signal(158,328,"True",_probe(1398,1164,297),CYAN)


func _presses() -> void:
	for i in 2:
		var x := 992+384*i
		var y := 392+78*i
		var ink := GOLD if i==0 else CYAN
		_label(16,y+13,"OIL    /    TAR" if i==0 else "BRINE    /    RUST",ink)
		_signal(16,y+29,"Stock",_probe(x+168,1324,286+i),ink)
		_signal(96,y+29,"Order",_probe(x+182,1323,298),ink)
		_signal(178,y+29,"ACK",_probe(x+290,1390,231,48),ink)
	_box(16,541,250,1,LINE)
	_label(16,574,"05   /   RETURN",CYAN,17)
	_signal(189,559,"ACK",_probe(753,1550,231,48),CYAN)
	_label(16,605,"A wet edge selects the jump.",STEEL,15)


# Enlarge the actual lit lenses when the whole map is smaller than a pixel
# per cell. No timer, event history or inferred motion between contacts.
func _beacon(x: int, y: int, tint: Color, width: float) -> void:
	if _probe(x,y,231,48)!=1: return
	var point := Vector2(x,y)
	draw_circle(point,width+5,Color(tint,0.25))
	draw_circle(point,width,tint)
	draw_circle(point,width*0.46,WHITE)


func _traces() -> void:
	if wb.host.current_view_size!=Vector2i(1856,1856): return
	var rect: Rect2=wb.host.view_content_rect()
	draw_set_transform(rect.position,0,rect.size/1856.0)
	for x in range(36,77,10):
		for y in range(307,1700,61): _beacon(x+2,y+9,CYAN,9)
	for k in 8:
		for y in range(338,1100,51): _beacon(1410+9*k,y+9,GOLD,9)
	for i in 4:
		_beacon(256+78*i,308,GOLD,12)
		_beacon(858+136*i,1035,CYAN,13)
		for j in 4: _beacon(806+136*i,491+80*j,GOLD,14)
	_beacon(670,1041,GOLD,11)
	_beacon(1282,1390,GOLD,14)
	_beacon(1666,1390,CYAN,14)
	_beacon(753,1550,CYAN,13)


func _draw() -> void:
	if not wide or words.size()!=4: return
	var margin: float=wb.host.view_content_rect().position.x
	var k := minf(1.25,minf((margin-28.0)/282.0,(size.y-30.0)/640.0))
	var edge := (margin-282*k)/2
	for side in 2:
		draw_set_transform(Vector2(edge+side*(size.x-margin),(size.y-640*k)/2),0,Vector2(k,k))
		if side==0: _left()
		else: _right()
	_traces()
