extends RefCounted

# All four planes are ordinary, editable material recipes. The two bridge
# banks, gap, catch basin, coloured inlays and water remain in Play.
const C = preload("res://scripts/cell_world.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Document = preload("res://scripts/depth/workbench_layer_document.gd")
const SIZE := Vector2i(832,512)
const SPAWN := Vector2(265,274)
const TAKEOFF := 396
const LANDING := 436
const DECK := 294
const BANK := 290
const GOAL := [492,273,54,17]
const HELP := "Brass Heron Aviary · P to play · D to run · hold Space at the gold inlay · land on the teal bank"
const SKY := C.PAINTED_STEEL
const INK := C.WET_ASPHALT
const LIGHT := C.WAX_BLOCK
const BRASS := C.BRASS_PANEL
const COPPER := C.COPPER
const PATINA := C.VERDIGRIS_COPPER

static func open(wb: Control) -> bool:
	if wb.applied.is_empty(): return _install(wb,"")
	if not wb.host.paused or wb.busy() or wb._camera_gesture_active():
		return wb.refuse("Pause and finish edits before opening the Aviary.")
	var layers: Node = wb.ensure_strata()
	var dialog := ConfirmationDialog.new()
	dialog.name = "AviaryConfirmation"
	dialog.transient = true
	dialog.exclusive = true
	dialog.title = "Open Brass Heron Aviary?"
	dialog.dialog_text = "Replace this map and its layers with an editable Acrobat crossing?\nUnsaved changes will be lost."
	dialog.ok_button_text = "Open Aviary"
	dialog.confirmed.connect(_install.bind(wb,layers.replacement_fence()),CONNECT_DEFERRED)
	dialog.visibility_changed.connect(func() -> void:
		if not dialog.visible: dialog.queue_free())
	wb.add_child(dialog)
	dialog.popup_centered()
	return true

static func _install(wb: Control, fence: String) -> bool:
	if not is_instance_valid(wb) or not wb.is_inside_tree(): return false
	var layers: Node = wb.ensure_strata()
	if not fence.is_empty() and (not wb.host.paused or wb.busy() or wb._camera_gesture_active()
			or wb.modal_input_blocked() or fence != layers.replacement_fence()):
		return wb.refuse("The map changed. Reopen the Aviary command to confirm again.")
	var policy: PackedInt32Array = wb._liquids.bridge.default_liquid_policy()
	if not wb.applied.is_empty(): policy = PackedInt32Array(wb.applied.liquid_policy)
	if not layers.load_document(make(policy)): return false
	layers._demo_overview = true
	wb._pending_pilot_id = 1
	_present.call_deferred(wb,wb._pending_request_serial)
	return true

static func _present(wb: Control, serial: int) -> void:
	while is_instance_valid(wb) and wb.is_inside_tree() and wb._pending_request_serial == serial:
		await wb.get_tree().process_frame
	if not is_instance_valid(wb) or not wb.is_inside_tree() or wb.host._microscenario_request_serial != serial: return
	if not wb.applied.has(Setup.FINISH_REGION) or wb.applied[Setup.FINISH_REGION] != GOAL: return
	wb.workspace_layout.set_collapsed(true)
	wb._name.text = "brass-heron-" + str(int(Time.get_unix_time_from_system()))
	wb.message = HELP

static func make(policy: PackedInt32Array) -> Dictionary:
	var setup := Setup.fresh(policy,SIZE)
	setup.actors = [Setup.instance("acrobat",1,SPAWN)]
	setup.selected = 1
	setup.next_id = 2
	setup.brush = 3
	setup.material = Setup.WALL
	setup[Setup.FINISH_REGION] = GOAL.duplicate()
	_bridge(setup.edits,0,TAKEOFF,DECK)
	_bridge(setup.edits,LANDING,SIZE.x-LANDING,BANK)
	# The water is continuous beneath both abutments. No decorative support
	# shares the foot path. A missed jump can carry the actor under the goal.
	var play: Array = setup.edits
	_box(play,0,412,196,100,INK)
	_box(play,636,412,196,100,INK)
	_box(play,196,486,440,26,C.BASALT_COLUMNS)
	_box(play,196,414,440,72,Setup.WATER)
	for x: int in [0,636]:
		_box(play,x,407,196,6,PATINA)
		for n: int in 8:
			_box(play,x+8+23*n,414,11,2,SKY)
	for x: int in [372,380,388]:
		_box(play,x,DECK,5,6,C.NEON_AMBER)
	for x: int in [LANDING,492,510,528]:
		_box(play,x,BANK,14,5,C.NEON_CYAN)
	var document := Document.default_document(SIZE)
	document.presentation.enabled = true
	document.presentation.parallax_strength = 0.16
	document.presentation.fog_strength = 0.11
	var sky := Document.plane(document,"background")
	sky.opacity = 0.77
	_horizon(sky.rectangles)
	var light := Document.plane(document,"effects")
	light.depth = 0.52
	_sun(light.rectangles)
	var garden := Document.plane(document,"scripted")
	garden.depth = 0.19
	_aviary(garden.rectangles)
	return {"setup":setup,"document":document}

static func _box(rows: Array, x: int, y: int, w: int, h: int, m: int) -> void:
	var rect := Rect2i(x,y,w,h).intersection(Rect2i(Vector2i.ZERO,SIZE))
	if rect.has_area(): rows.append([rect.position.x,rect.position.y,rect.size.x,rect.size.y,m])

# Row spans and short square-ended strokes use the same rectangle format
# the editor can reopen. No sprites, private renderer or procedural shader.
static func _oval(rows: Array, x: int, y: int, a: int, b: int, m: int) -> void:
	for dy: int in range(-b,b+1):
		var dx := roundi(a*sqrt(maxf(0.0,1.0-pow(float(dy)/b,2.0))))
		_box(rows,x-dx,y+dy,dx*2+1,1,m)

static func _line(rows: Array, x: int, y: int, u: int, v: int, width: int, m: int) -> void:
	if x==u or y==v:
		_box(rows,mini(x,u)-width/2,mini(y,v)-width/2,absi(x-u)+width,absi(y-v)+width,m)
		return
	var steps := maxi(absi(x-u),absi(y-v))
	for i: int in steps+1:
		_box(rows,x+roundi(float((u-x)*i)/steps)-width/2,y+roundi(float((v-y)*i)/steps)-width/2,width,width,m)

static func _bridge(rows: Array, start: int, width: int, y: int) -> void:
	# Fluted columns and elliptical spandrels are physical. The inlaid top
	# stays level right up to the broken ends.
	_box(rows,start,y,width,21,INK)
	_box(rows,start,y,width,3,C.LIMESTONE_BLOCK)
	_box(rows,start,y+3,width,3,C.BRONZE)
	_box(rows,start,y+16,width,2,PATINA)
	var pier := start+width/2
	for dx: int in [-132,0,132]:
		var x := pier+dx
		_box(rows,x-11,y+20,22,466-y,C.WROUGHT_IRON)
		_box(rows,x-9,y+23,4,446-y,PATINA)
		_box(rows,x+3,y+23,6,446-y,INK)
		_box(rows,x-17,y+47,34,5,C.BRONZE)
		_box(rows,x-14,y+52,28,3,C.GOLD_LEAF)
		_box(rows,x-16,393,32,10,INK)
		_box(rows,x-20,400,40,12,SKY)
		for side: int in [-1,1]:
			for t: int in range(8,65,2):
				var depth := roundi(28.0*pow((66-t)/58.0,2.6))
				var edge := x+t*side
				_box(rows,edge-1,y+20,2,depth+1,INK)
				_box(rows,edge-1,y+20+depth,2,3,BRASS if t%10 else C.STEEL_PLATE)
		_oval(rows,x,y+29,11,11,C.BRONZE)
		_oval(rows,x,y+29,8,8,INK)
		_oval(rows,x,y+29,4,4,C.NEON_AMBER)
	for x: int in range(start+6,start+width-6,12):
		_box(rows,x,y+9,5,3,C.STEEL_GRATING)
		_box(rows,x+1,y+9,3,1,C.ADOBE_BRICK)

static func _horizon(rows: Array) -> void:
	_box(rows,0,0,SIZE.x,SIZE.y,SKY)
	_box(rows,0,0,SIZE.x,92,C.SOLAR_PANEL)
	# Staggered bands dissolve into a sky of blue enamel.
	for i: int in 39:
		var x := (143*i)%832
		_box(rows,x,65+i*2,46+(11*i)%174,2+(i%4),SKY if i<14 else C.SOLAR_PANEL)
	for i: int in 104:
		_box(rows,(53*i)%831,(37*i+11)%196,1+i%2,1,C.ZINC_SHEET)
	for x: int in range(0,832,9):
		var h := roundi(185+26*sin(x*0.019)+13*sin(x*0.093)+8*cos(x*0.24))
		_box(rows,x,h,9,120,PATINA)
		var hill := roundi(224+12*cos(x*0.046)+6*sin(x*0.109))
		_box(rows,x,hill,9,240,C.SLATE)
	for x: int in range(8,832,35):
		var h := 205+(x*19)%55
		_box(rows,x,h,18,77,SKY)
		_box(rows,x+4,h-5,10,7,SKY)
		_box(rows,x+8,h-21,2,19,SKY)
		_box(rows,x+8,h-22,2,2,C.GOLD_LEAF)
		for j: int in 3: _box(rows,x+4+4*j,h+6,2,6,C.BRONZE)
	_box(rows,0,265,SIZE.x,247,C.WROUGHT_IRON)
	for i: int in 92:
		_box(rows,(97*i)%832,276+(i*43)%137,3+(i*7)%55,1+(i%2),SKY if i%3 else PATINA)

static func _sun(rows: Array) -> void:
	var cx := 400
	var cy := 135
	for n: int in 48:
		var t := float(n)*TAU/48.0
		var ray := 92 + (14 if n%6==0 else 4)
		_line(rows,cx+roundi(cos(t)*87),cy+roundi(sin(t)*87),cx+roundi(cos(t)*ray),cy+roundi(sin(t)*ray),2,C.GOLD_LEAF)
	for band: Array in [[83,C.BRONZE],[80,C.GOLD_LEAF],[78,SKY],[73,C.NEON_AMBER],[70,C.GOLD_LEAF],[64,LIGHT],[56,C.LED_WHITE]]:
		_oval(rows,cx,cy,band[0],band[0],band[1])
	for i: int in 7:
		var y := 154+i*8
		_box(rows,300+(17*i)%23,y,152,1+i/2,C.NEON_AMBER if i<4 else COPPER)
		_box(rows,470+(7*i)%11,y,28+(23*i)%63,1+i/3,BRASS)
	for i: int in 48:
		var x := 209+(157*i)%415
		var y := 234+(13*i)%165
		_box(rows,x,y,1+19*(i%3),1,C.GOLD_LEAF if i%5==0 else C.PAINTED_STEEL)
	for i: int in 70:
		var x := 216+(43*i)%412
		var y := 30+(91*i)%200
		_box(rows,x,y,1+(i%2),2,LIGHT)
		if i%8==0:
			_box(rows,x-3,y,7,1,LIGHT)
			_box(rows,x,y-3,1,7,LIGHT)

static func _pavilion(rows: Array, x: int, y: int, r: int) -> void:
	# Two open bronze conservatories with a segmented copper roof and ribs.
	for h: int in range(0,r+1):
		var span := roundi(sqrt(float(r*r-h*h)))
		_box(rows,x-span-3,y-h,2*span+7,1,C.BRONZE)
		if span>5: _box(rows,x-span+3,y-h,span*2-5,1,PATINA)
		for f: int in [-2,-1,0,1,2]: _box(rows,x+roundi(span*f/3.0),y-h,2,1,BRASS)
	for dx: int in [-r,0,r]:
		_box(rows,x+dx-3,y,7,283-y,INK)
		_box(rows,x+dx-1,y,2,283-y,C.BRONZE)
		_box(rows,x+dx-6,y+8,13,3,BRASS)
		_box(rows,x+dx-9,271,18,15,INK)
	for f: int in [-3,-2,-1,1,2,3]:
		var u := x+f*r/4
		_box(rows,u,y,2,276-y,C.WROUGHT_IRON)
		_box(rows,u,y,1,276-y,C.BRONZE)
	for h: int in [y-4,y+4,274,283]:
		_box(rows,x-r-9,h,2*r+18,5,INK)
		_box(rows,x-r-9,h,2*r+18,1,BRASS)
	_box(rows,x-2,y-r-31,5,32,BRASS)
	_oval(rows,x,y-r-21,8,8,INK)
	_oval(rows,x,y-r-21,4,4,C.NEON_AMBER)
	for dx: int in [-r+10,r-10]:
		_box(rows,x+dx-1,y,2,40,INK)
		_box(rows,x+dx-4,y+39,9,18,INK)
		_box(rows,x+dx-2,y+42,5,12,C.NEON_AMBER)

static func _heron(rows: Array, x: int, y: int, facing: int) -> void:
	# Its folded S-neck is a train of articulated brass plates. Each leg
	# bends at a single pin. Mirror the standing bird, never the terrain.
	for d: int in [-1,1]:
		var knee := x+facing*(d*12-7)
		_line(rows,x+d*8,y,knee,y+37,4,INK)
		_line(rows,knee,y+37,x+d*18,274,4,INK)
		_line(rows,knee,y+37,x+d*18,274,1,BRASS)
		_oval(rows,knee,y+37,5,5,C.BRONZE)
		_oval(rows,knee,y+37,2,2,BRASS)
		_box(rows,x+d*18-7,271,17,3,BRASS)
	var neck := [[31,0],[47,-19],[48,-32],[26,-59],[27,-75],[43,-90],[63,-91]]
	for coat: Array in [[19,INK],[12,BRASS],[6,LIGHT]]:
		for i: int in range(1,neck.size()):
			var a: Array = neck[i-1]
			var b: Array = neck[i]
			_line(rows,x+facing*a[0],y+a[1],x+facing*b[0],y+b[1],coat[0],coat[1])
	var eye := x+facing*59
	_oval(rows,eye,y-91,19,13,INK)
	_oval(rows,eye,y-90,16,9,LIGHT)
	_oval(rows,eye+facing*4,y-92,7,7,C.BRONZE)
	_oval(rows,eye+facing*4,y-92,3,3,C.NEON_CYAN)
	for i: int in 47:
		var h := 1+(46-i)/5
		_box(rows,eye+facing*(16+i),y-93+i/7,1,h,C.GOLD_LEAF)
		_box(rows,eye+facing*(16+i),y-93+i/7+h,1,1,INK)
	for i: int in 3:
		_line(rows,eye-facing*4,y-103+i*4,eye-facing*(53-i*6),y-117+i*9,4,INK)
	_oval(rows,x,y,53,25,INK)
	_oval(rows,x+facing*6,y,43,20,LIGHT)
	for i: int in 6:
		var drop := y-18+i*6
		_line(rows,x+facing*(21-i*4),drop,x-facing*(72-i*4),drop+13,9,INK)
		_line(rows,x+facing*(21-i*4),drop,x-facing*(72-i*4),drop+13,6,BRASS if i%2==0 else COPPER)
	_oval(rows,x+facing*11,y,18,18,INK)
	_oval(rows,x+facing*11,y,13,13,BRASS)
	_oval(rows,x+facing*11,y,8,8,C.WROUGHT_IRON)
	_oval(rows,x+facing*11,y,4,4,C.NEON_CYAN)

static func _aviary(rows: Array) -> void:
	_pavilion(rows,121,141,88)
	_pavilion(rows,699,111,77)
	_heron(rows,128,193,1)
	_heron(rows,693,172,-1)
	for bird: Array in [[296,122,17],[322,101,11],[366,114,15],[462,150,14],[504,117,9],[546,87,16],[586,114,9]]:
		for d: int in [-1,1]:
			_line(rows,bird[0],bird[1],bird[0]+d*bird[2],bird[1]-bird[2]/2,3,INK)
			_line(rows,bird[0]+d*bird[2],bird[1]-bird[2]/2,bird[0]+d*(bird[2]+6),bird[1]-bird[2]/2+2,2,INK)
	for bank: int in [12,115,183,657,755,821]:
		for i: int in 12:
			var x := bank+(i*19)%41-19
			var h := 356+(i*29)%43
			var bend := (i*7)%14-8
			_line(rows,x,409,x+bend,h,2,INK)
			_box(rows,x+bend-2,h-7,4,9,C.BRONZE if i%3 else C.GOLD_LEAF)
	# Signals are rear-plane, high-contrast and sparse. The matching actual
	# takeoff and landing positions are marked by the physical inlays.
	for arrow: int in [309,335,361]:
		_line(rows,arrow,271,arrow+8,277,3,BRASS)
		_line(rows,arrow+8,277,arrow,283,3,BRASS)
	_box(rows,570,235,3,55,INK)
	_box(rows,573,236,29,9,C.NEON_CYAN)
	_box(rows,573,245,18,6,PATINA)
