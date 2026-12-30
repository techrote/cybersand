extends SceneTree
## Exercise the authored Play plane in a native World. No injected cell state.
const DisplayTest = preload("res://tests/foundry_display.gd")
const Maps = preload("res://scripts/workbench_exemplar_maps.gd")
var world: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
var errors := 0


func require(ok: bool, why: String) -> void:
	if not ok:
		push_error(why)
		errors += 1


func level(x: int, y: int) -> int:
	return world.inspect_pressure_cell(Vector2i(x,y)).state_a


func word(x: int, y: int, threshold := 240) -> int:
	var v := 0
	for i in 8:
		if level(x+136*i,y) >= threshold:
			v |= 1<<i
	return v


func install(workers: int, deck_only := false, map_id := "foundry") -> bool:
	var row := Maps.read(map_id)
	if row.has("error"):
		push_error(row.error)
		return false
	var size := Vector2i(int(row.extent[0]),int(row.extent[1]))
	if deck_only: size.y = 416
	if not world.diagnostic_reset({"workers":workers,"extent":size,"wave_flow":true,"liquid_policy":bridge.default_liquid_policy()}):
		push_error(world.get_last_tick_error())
		return false
	world.set_simulation_window_enabled(true)
	world.set_simulation_window(Vector2i.ZERO,size,0,0)
	var bytes: PackedByteArray = row.cells
	for y in size.y:
		var x := 0
		while x < size.x:
			var pos := 3*(y*size.x+x)
			var value := bytes.decode_u16(pos) | (bytes[pos+2]<<16)
			x += 1
			if value == 0:
				continue
			var start := x-1
			while x < size.x:
				pos += 3
				if (bytes.decode_u16(pos) | (bytes[pos+2]<<16)) != value:
					break
				x += 1
			# Preserve closed heads and hung slats. Rectangle fill's default
			# state_b=0 would turn this into an unpowered release.
			if (value & 65535) in [228,229]:
				for k in range(start,x): world.emit_disc(k,y,0,value)
			elif not world.diagnostic_fill_rect(Vector2i(start,y),Vector2i(x-start,1),value):
				push_error("Could not install %d at %d,%d"%[value,start,y])
				return false
	return true


func advance(n: int) -> void:
	for i in n:
		if not world.simulation_tick():
			require(false,world.get_last_tick_error())
			return


func set_inputs(a: int, b: int, mode: int) -> void:
	for i in 8:
		world.emit_disc(176+136*i,131,2,24 if (a>>i)&1 else 0)
		world.emit_disc(214+136*i,131,2,24 if (b>>i)&1 else 0)
	world.emit_disc(72,151,2,24 if mode&1 else 0)
	world.emit_disc(116,167,2,24 if mode&2 else 0)


func test_bus() -> void:
	if not install(2,true):
		require(false,"ALU install")
		return
	for row in [[0,0,0],[255,1,0],[93,78,0],[0,1,1],[200,57,1],[170,85,2],[7,93,3],[9,9,1],[93,78,0]]:
		var a: int = row[0]
		var b: int = row[1]
		var mode: int = row[2]
		set_inputs(a,b,mode)
		advance(850)
		var q := word(214,390)
		var carry := level(1461,268)>=240
		var expected: int = [a+b,a-b,a^b,255^(a^b)][mode]&255
		var flag := (mode==0 and a+b>255) or (mode==1 and a>=b)
		print(row, " => Q ",q," C ",carry," high ",word(211,355,48)," low ",word(254,330,48)," decoder ",level(1327-mode*16,183))
		var operand := b^255 if mode&1 else b
		require(word(248,194)==(a & operand) and word(214,212)==(a ^ operand),"Half adder "+str(row))
		require(expected==q and flag==carry,"Wrong ALU for "+str(row))
		require(word(211,355,48)==q and word(254,330,48)==255-q and word(270,357,48)==255,"Digit bleed or decay")
		for i in 4:
			require((level(1327-i*16,183)>=240)==(mode==i),"Decode %d"%i)
			require((level(1361+i*35,226)>=48)==(mode==i),"Mode lamp %d"%i)
		require((level(1461,286)>=48)==flag,"C8 lens")
		for r in 5:
			for c in 5:
				var lit := bool(DisplayTest.GLYPHS[mode][r] & (1<<c))
				require((level(1345+c*19,271+r*27)>=240)==lit,"Pixel lead %d,%d"%[r,c])
				require((level(1345+c*19,274+r*27)>=48)==lit,"Pixel lamp %d,%d"%[r,c])


func count_at(x: int,y: int,w: int,h: int,id: int) -> int:
	return world.diagnostic_snapshot(Vector2i(x,y),Vector2i(w,h),false).counts[id]


func test_plant(case: String) -> void:
	if not install(2 if case=="blank" else 1):
		require(false,"Plant install")
		return
	if case=="idle": set_inputs(0,0,0)
	if case=="low": set_inputs(2,1,0)
	if case=="b0": world.emit_disc(214,131,2,24)
	if case=="cut": world.emit_disc(405,414,0,0)
	if case=="blank":
		for x in [338,497]: world.emit_disc(x,770,0,297)
	var program := false
	for t in range(100,2201,100):
		advance(100)
		program = program or level(720,770)>=240
		print(case," ",t," Q ",word(214,390)," keys ",level(745,479),"/",level(759,479)," pins ",level(779,498),"/",level(779,698)," glass ",count_at(819,499,96,1,300)," bolts ",count_at(1075,619,98,1,253)," steam ",count_at(1302,676,159,116,22)," brine ",count_at(886,705,126,93,24)," banks ",level(262,536),"/",level(262,639))
	var count := 0
	for j in 4:
		if level(684,776+j*15)>=240: count |= 1<<j
	print("counter ",count," steam latch ",level(1467,675)," nozzle enable ",level(1499,675))
	require(count==(0 if case in ["idle","b0"] else 8),"Q0 auto count "+case)
	var dose := count_at(830,777,44,34,16)
	print("PGM ",program," oil ",dose," arrived ",level(852,811))
	require(word(214,390)==int({"idle":0,"b0":172,"low":3}.get(case,171)),"Settled byte "+case)
	var dosed := case not in ["idle","blank","b0"]
	require(program==dosed and (dose>0)==dosed and (level(852,811)>=240)==dosed,"Oil program "+case)
	var on := case in ["live","low","blank"]
	require((level(1467,675)>=240)==on and (level(1499,675)>=240)==(case in ["live","blank"]),"Steam and Q7 "+case)
	require(count_at(819,499,96,1,300)==(0 if on else 96),"glass "+case)
	require(count_at(1075,619,98,1,253)==(0 if on else 98),"bolts "+case)
	require((count_at(1302,676,159,116,22)>0)==on,"steam "+case)
	require((count_at(886,705,126,93,24)>0)==(case not in ["idle","b0"]),"brine "+case)


func _initialize() -> void:
	var cases := OS.get_cmdline_user_args()
	if cases.is_empty(): cases = PackedStringArray(["bus","live","idle","cut","low","blank","b0"])
	for name in cases:
		if name=="bus": test_bus()
		else: test_plant(name)
	print("Foundry errors ",errors)
	quit(1 if errors else 0)
