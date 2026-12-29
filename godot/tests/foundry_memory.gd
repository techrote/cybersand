extends SceneTree
## Native observer. Only brine sockets and an intentional cut are edited.
var world: Variant
var bridge: Variant
var fails: Array[String] = []
var dx := 0
var dy := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		fails.append(label)
		push_error(label)

func put(x: int, y: int, w: int, h: int, id: int) -> void:
	check(world.diagnostic_fill_rect(Vector2i(x+dx,y+dy),Vector2i(w,h),id),"edit %d,%d" % [x,y])

func probe(x: int, y: int) -> int:
	return bridge.inspect_material_lab_cell(world,Vector2i(x+dx,y+dy)).state_a

func read_word(bank: int) -> int:
	var word := 0
	for i in 4:
		if probe(262+136*i,126+103*bank) >= 240:
			word |= 1<<i
	return word

func paint(x: int, y: int, high: bool) -> void:
	world.emit_disc(x+dx,y+dy-3,2,24 if high else 0)

func data(word: int) -> void:
	for i in 4:
		paint(214+136*i,23,bool(word & (1<<i)))

func advance(n: int) -> void:
	for i in n:
		if not world.simulation_tick():
			check(false, "native tick failed")
			return

func observe(label: String, lo: int, hi: int) -> void:
	var a := read_word(0)
	var b := read_word(1)
	print("%s %d A=%d B=%d" % [label,world.tick_index,a,b])
	check(a==lo and b==hi,label+" expected %d/%d" % [lo,hi])

func command(bank: int, clear: bool) -> void:
	paint(65 if clear else 128,76+103*bank,true)
	advance(200)
	paint(65 if clear else 128,76+103*bank,false)
	advance(180)

func unary() -> int:
	var code := 0
	for i in 8:
		if probe(275+53*i,339)>=240:
			code |= 1<<i
	return code

func binary() -> int:
	var code := 0
	for bit in 4:
		if probe(684,366+15*bit)>=240:
			code |= 1<<bit
	return code

func count_is(target: int, label: String) -> void:
	var count := unary()
	var word := binary()
	print("%s %d U=%d B=%d" % [label,world.tick_index,count,word])
	check(count==(1<<target)-1 and word==target,label+" expected "+str(target))

func press(key: int) -> void:
	paint(key,288,true)
	advance(300)
	paint(key,288,false)
	advance(240)

func track() -> void:
	var previous := 0
	var edges: Array[int] = []
	var stages: Array[int] = []
	var high := false
	var first_seen: Array[int] = []
	var pulse_widths: Array[int] = []
	var program_edges: Array[int] = []
	var active := false
	for i in 1450:
		advance(1)
		var now := probe(225,306)>=240
		if now and not high:
			edges.append(world.tick_index)
		if high and not now:
			pulse_widths.append(world.tick_index-edges.back())
		high = now
		var enabled := probe(720,360)>=240
		if active!=enabled:
			program_edges.append(world.tick_index)
		active=enabled
		var current := unary()
		if current!=previous:
			stages.append(world.tick_index)
			check(current==(previous<<1)+1,"single forward shift")
			previous=current
		if first_seen.size()<8 and binary()==first_seen.size()+1:
			first_seen.append(world.tick_index)
	print("PGM edge ticks ",program_edges)
	check(program_edges.size()>=2 and not active,"program changed and settled low")
	print("clock=",edges," width=",pulse_widths," shifts=",stages," binary=",first_seen)
	check(edges.size()>=9 and pulse_widths.size()>=9,"repeated trigger")
	for width in pulse_widths:
		check(width==8,"8-tick clock width")
	for i in range(1,edges.size()):
		check(edges[i]-edges[i-1]==118,"118-tick clock")
	check(stages.size()==8 and first_seen.size()==8,"eight rises and eight decoded words")
	count_is(8,"saturate")

func tape() -> void:
	var pulses := [[],[],[],[]]
	var state := 0
	for t in range(1450):
		if t==0 or t==360:
			paint(117,288,true)
		if t==100 or t==460:
			paint(117,288,false)
		advance(1)
		for j in 4:
			var mask := 1<<j
			var high := probe(130+25*j,343)>=240
			if high and not (state & mask):
				pulses[j].append(t)
			if high:
				state |= mask
			else:
				state &= ~mask
		if t==359:
			count_is(1,"first STEP")
	print("tape ",pulses)
	for j in 4:
		check(pulses[j].size()==2,"pair of command pulses at tap "+str(j))
		if j>0 and pulses[j].size()==2 and pulses[j-1].size()==2:
			for i in 2:
				var gap := int(pulses[j][i])-int(pulses[j-1][i])
				check(gap>=220 and gap<=280,"8-delay transit")
	count_is(2,"second STEP")

func program_is(expected: bool, label: String) -> void:
	var wire := probe(720,360)
	var lamp := probe(699,349)
	print("%s PGM=%d lamp=%d" % [label,wire,lamp])
	check((wire>=240)==expected and (lamp>=48)==expected,label+" program output")

func test_program() -> void:
	# The tape trial has just shifted steps 1 and 2. Change a physical patch.
	program_is(true,"steps 2 and 5 patched, count 2")
	world.emit_disc(338+dx,360+dy,0,297)
	advance(420)
	program_is(false,"step 2 unpatched")
	count_is(2,"count unaffected")
	world.emit_disc(338+dx,360+dy,0,294)
	advance(300)
	program_is(true,"step 2 repaired")
	for n in range(3,6):
		press(117)
		count_is(n,"STEP to "+str(n))
		program_is(n<5,"count "+str(n))
	world.emit_disc(497+dx,360+dy,0,297)
	advance(300)
	program_is(true,"step 5 unpatched")
	world.emit_disc(497+dx,360+dy,0,294)
	advance(420)
	program_is(false,"step 5 repaired")
	count_is(5,"count still retained")

func trial(rects: Array, workers: int) -> void:
	print("origin offset=",dx,",",dy," workers=",workers)
	world=ClassDB.instantiate(&"CyberNativeCellWorld")
	var extent := Vector2i(768,512)
	check(world.diagnostic_reset({"workers":workers,"extent":extent,"liquid_policy":bridge.default_liquid_policy(),"wave_flow":true}),"reset")
	world.set_simulation_window_enabled(true)
	world.set_simulation_window(Vector2i.ZERO,extent,0,0)
	for row: Array in rects:
		put(row[0],row[1],row[2],row[3],row[4])
	advance(240)
	observe("cold",0,0)
	count_is(0,"no input")
	data(1)
	track()
	paint(168,288,false)
	advance(300)
	press(65)
	count_is(0,"ZERO")
	advance(640)
	tape()
	test_program()
	press(65)
	count_is(0,"ZERO again")
	put(400,306,1,1,0)
	paint(168,288,true)
	advance(950)
	count_is(3,"trunk cut")
	put(400,306,1,1,294)
	advance(950)
	count_is(8,"trunk restored")
	paint(168,288,false)
	advance(300)
	press(65)
	data(5)
	advance(360)
	observe("idle",0,0)
	command(0,false)
	observe("write A",5,0)
	data(10)
	advance(360)
	observe("hold",5,0)
	command(1,false)
	observe("write B",5,10)
	command(0,false)
	observe("OR without clear",15,10)
	command(0,true)
	observe("clear A",0,10)
	data(15)
	advance(360)
	command(0,false)
	observe("refill",15,10)
	command(1,true)
	observe("clear B",15,0)
	count_is(0,"disabled")
	world=null

func run() -> void:
	bridge=ClassDB.instantiate(&"CyberDemoBridge")
	var rects: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://../build/foundry-memory.json"))
	if not rects is Array:
		push_error("Run python tools/worlds/foundry_memory.py first")
		quit(1)
		return
	trial(rects,1)
	dx=13
	dy=11
	trial(rects,2)
	print("MEMORY EVIDENCE ", fails)
	quit(0 if fails.is_empty() else 1)
