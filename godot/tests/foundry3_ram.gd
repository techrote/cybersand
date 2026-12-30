extends "res://tests/test_foundry.gd"
## Regenerate with python tools/worlds/foundry3_ram.py. Only Oil sockets
## and a deliberate cut and repair receive edits. Expected values are readback assertions, never cell state.
const BASE := Vector2i(40,32)
var origin := BASE
var expected := [0,0,0,0]
var address := 0
var stray := false
var raw_ticks := 0
var widened_ticks := 0
var lit_ticks := 0


func sample(x: int, y: int) -> int:
	return level(x+origin.x,y+origin.y)


func nibble(x: int, y: int, threshold := 240) -> int:
	var result := 0
	for bit in 4:
		if sample(x+136*bit,y) >= threshold:
			result |= 1<<bit
	return result


func oil(x: int, y: int, wet: bool) -> void:
	world.emit_disc(origin.x+x,origin.y+y,2,16 if wet else 0)


func watch(ticks: int, changing := 0) -> void:
	# Read every Seal every tick. Even a short unselected write fails.
	for t in ticks:
		advance(1)
		raw_ticks+=int(sample(132,0)>=240)
		widened_ticks+=int(sample(143,20)>=240)
		lit_ticks+=int(sample(152,29)>=48)
		for n in 4:
			var changed: int = nibble(192,128+80*n)^expected[n]
			if n==address:
				changed &= 15^changing
			if changed and not stray:
				stray=true
				require(false,"Unexpected write at tick %d word %d bits %d" % [world.tick_index,n,changed])


func verify(step: String) -> void:
	var stored := []
	var lamps := []
	var decoded := 0
	var faces := 0
	for i in 4:
		stored.append(nibble(192,128+80*i))
		lamps.append(nibble(182,139+80*i,48))
		if sample(70,110+i*80)>=240:
			decoded |= 1<<i
		if sample(64,110+i*80)>=48:
			faces |= 1<<i
	var q := nibble(204,431)
	var lens := nibble(214,411,48)
	print(world.tick_index," ",step," a=",address," select=",decoded," words=",stored," lamps=",lamps," q=",q," lens=",lens)
	require(decoded==1<<address and decoded==faces,"Address "+str(address))
	require(stored==expected,"Storage expected "+str(expected))
	require(lamps==stored,"Word lamps")
	require(q==expected[address] and lens==q,"Mux")


func select_word(n: int) -> void:
	oil(-24,17,bool(n&1))
	oil(-24,33,bool(n&2))
	address=n
	watch(550)
	verify("select")


func command(value: int, mask := 15) -> void:
	for wet in [true,false]:
		for bit in 4:
			if mask & (1<<bit):
				var pin := 132 if value & (1<<bit) else 156
				oil(pin+136*bit,-24,wet)
		watch(48 if wet else 552,mask)
	expected[address]=(expected[address] & (15^mask)) | (value & mask)
	verify("write "+str(value))


func stagger(value: int) -> void:
	var active := 0
	for bit in 4:
		var pin := 132 if value & (1<<bit) else 156
		oil(pin+136*bit,-24,true)
		active |= 1<<bit
		watch([19,28,41,52][bit],active)
		oil(pin+136*bit,-24,false)
	watch(600,active)
	expected[address]=value
	verify("stagger "+str(value))


func _initialize() -> void:
	var start := Time.get_ticks_msec()
	var path := "res://../build/ram3/fixture.json"
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Array:
		push_error("Generate the RAM bench first")
		quit(1)
		return
	var size:=Vector2i(736,512)
	var workers:=2
	if "--installed" in OS.get_cmdline_user_args():
		origin=Vector2i(624,352)
		size=Vector2i(1280,800)
	elif "--shifted" in OS.get_cmdline_user_args():
		origin+=Vector2i(13,17)
		workers=1
	print("RAM ",FileAccess.get_sha256(path)," origin ",origin," workers ",workers)
	if not world.diagnostic_reset({"workers":workers,"extent":size,"wave_flow":true,
			"liquid_policy":bridge.default_liquid_policy()}):
		quit(1)
		return
	world.set_simulation_window_enabled(true)
	world.set_simulation_window(Vector2i.ZERO,size,0,0)
	for rect: Array in data:
		require(world.diagnostic_fill_rect(Vector2i(rect[0],rect[1])+origin-BASE,Vector2i(rect[2],rect[3]),rect[4]),"Install")
	watch(550)
	verify("idle")
	command(5)
	print("Bit zero ONE input/stretched/lamp high ",raw_ticks,"/",widened_ticks,"/",lit_ticks)
	require(raw_ticks==8 and widened_ticks>60 and lit_ticks>0,"Input pulse capture")
	select_word(1)
	command(10)
	select_word(2)
	command(15)
	select_word(3)
	command(9)
	# Cover all twelve directed address transitions with distinct contents.
	for n in [0,1,3,2,0,3,1,2,3,0,2,1,0]:
		select_word(n)
	stagger(10)
	stagger(5)
	command(10)
	select_word(2)
	command(0)
	select_word(1)
	command(5,7)
	select_word(3)
	select_word(2)
	select_word(0)
	select_word(1)
	oil(-24,49,true)
	advance(200)
	oil(-24,49,false)
	advance(550)
	expected.fill(0)
	verify("clear")
	# Sever the top Odd Gate. The memory must not get bit zero.
	world.emit_disc(origin.x+132,origin.y,0,0)
	oil(132,-24,true)
	watch(48)
	oil(132,-24,false)
	watch(552)
	verify("cut")
	world.emit_disc(origin.x+132,origin.y,0,297)
	command(1,1)
	command(7)
	print("RAM ms=",Time.get_ticks_msec()-start," errors=",errors)
	quit(1 if errors else 0)
