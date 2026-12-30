extends "res://tests/test_foundry2.gd"
## Native receipt bench. Keep the authored order, matrix and west return.
## A test-only Moist Cell touches the existing Synaptech in place of the
## two distant presses. No writes to the counter, decoder or pixel contacts.
const TOP := 640
const SIZE := Vector2i(800,640)
const SOURCE := Vector2i(70,692)
const ZERO := Vector2i(80,732)
const WINDOW := 760


func level(x: int, y: int) -> int:
	return super.level(x,y-TOP)


func crop() -> bool:
	var row := Maps.read("foundry2")
	if row.has("error"):
		push_error(row.error)
		return false
	print("EIGHT Play ",row.play.sha256)
	if not world.diagnostic_reset({"workers":2,"extent":SIZE,"wave_flow":true,
			"liquid_policy":bridge.default_liquid_policy()}):
		return false
	world.set_simulation_window_enabled(true)
	world.set_simulation_window(Vector2i.ZERO,SIZE,0,0)
	var bytes: PackedByteArray = row.cells
	for y in range(660,1252):
		var x := 32
		while x<SIZE.x:
			var pos := 3*(y*int(row.extent[0])+x)
			var value := bytes.decode_u32(pos) & 0xffffff
			var start := x
			x+=1
			while x<SIZE.x and (bytes.decode_u32(pos+3) & 0xffffff)==value:
				x+=1
				pos+=3
			if value and not world.diagnostic_fill_rect(Vector2i(start,y-TOP),Vector2i(x-start,1),value):
				return false
	# A sealed radius-two socket over the unaltered ACK line at y=696.
	if not world.diagnostic_fill_rect(Vector2i(66,688-TOP),Vector2i(9,8),1):
		return false
	world.emit_disc(SOURCE.x,SOURCE.y-TOP,2,0)
	return world.diagnostic_fill_rect(Vector2i(70,695-TOP),Vector2i.ONE,224)


func pulse(at: Vector2i) -> void:
	var high := 0
	var edges := 0
	var held := false
	world.emit_disc(at.x,at.y-TOP,2,16)
	for t in WINDOW:
		if t==48:
			world.emit_disc(at.x,at.y-TOP,2,0)
		advance(1)
		var on := level(94,755)>=240
		if on and not held:
			edges+=1
		high+=int(on)
		held=on
	print("command ",at," edges ",edges," high ticks ",high)
	require(edges==1 and (high>28 if at==ZERO else high<28),"One qualified command")


func verify(n: int, limits: int) -> void:
	var address := 0
	var selected := 0
	var wet := 0
	for i in 9:
		if level(144+53*i,967)>=240:
			selected |= 1<<i
		if i<8 and level(152+53*i,864)>=240:
			address |= 1<<i
		if i<8 and level(163+53*i,818)>=240:
			wet |= 1<<i
	var run := level(586,836)>=240
	var bath := level(580,901)>=240
	var image := frame(90,48)
	print("tick ",world.tick_index," count ",receipt()," address ",address," LIMIT ",wet,
		" RUN ",run," BATH ",bath," select ",selected," image ",image)
	require(wet==limits and receipt()==(1<<n)-1,"Wet LIMITs and retained prefix")
	require(address==((1<<n) if n<8 else 0) and bath==(n in [1,2,5,7]),"OBBOOBOB selection")
	require(run==(n<8) and (level(611,863)>=48)!=run,"Terminal interlock")
	require(selected==1<<n and frame(77,240)==ROM.FRAMES[n] and image==ROM.FRAMES[n],"Matrix "+str(n))


func _initialize() -> void:
	var began := Time.get_ticks_msec()
	if not crop():
		push_error("Install order and matrix crop")
		quit(1)
		return
	advance(WINDOW)
	verify(0,8)
	world.emit_disc(322,815-TOP,2,0) # Move LIMIT from four to eight.
	world.emit_disc(534,815-TOP,2,16)
	for n in range(1,9):
		pulse(SOURCE)
		verify(n,128)
	world.emit_disc(534,815-TOP,2,0)
	advance(200)
	verify(8,0)
	pulse(SOURCE)
	verify(8,0)
	pulse(ZERO)
	verify(0,0)
	print("EIGHT ms=",Time.get_ticks_msec()-began," errors=",errors)
	quit(1 if errors else 0)
