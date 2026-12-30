extends SceneTree
## Build cells.json with tools/worlds/foundry3_alu.py. Only the input
## sockets are edited in a trial. Arithmetic, flags, write pulses and the
## response of the eight return wires are read from the native World.
const BASE := Vector2i(64,64)
const PORTS := [16,24,32,40,64,80,236]
const CASES := [
	[0,0,0], [0,3,6], [0,15,1], [0,13,11], [1,9,9], [1,4,7],
	[1,12,5], [2,5,12], [2,15,15], [3,9,6], [3,15,0], [0,1,14],
]
var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
var world: Variant
var origin := BASE
var failures := 0


func require(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1


func read(x: int, y: int) -> int:
	return world.inspect_pressure_cell(origin+Vector2i(x,y)).state_a


func pad(i: int, high: bool) -> void:
	var at := origin+Vector2i(-16-24*(i%2),PORTS[i]-3)
	world.emit_disc(at.x,at.y,2,24 if high else 0)


func operands(mode: int, a: int, b: int) -> void:
	for i in 4:
		var at := origin+Vector2i(60+136*i,-17)
		world.emit_disc(at.x,at.y,2,24 if a&(1<<i) else 0)
		pad(i,bool(b&(1<<i)))
	pad(4,bool(mode&1))
	pad(5,bool(mode&2))


func result(mode: int, a: int, b: int) -> int:
	var q := 0
	for i in 4:
		if read(80+136*i,319)>=240:
			q |= 1<<i
	var expected: int = [a+b,a-b,a^b,b][mode] & 15
	var flags := (int(read(607,156)>=240)<<2)|(int(read(607,192)>=240)<<1)|int(read(607,206)>=240)
	var carry := (mode==0 and a+b>15) or (mode==1 and a>=b)
	var wanted := (int(carry)<<2)|((expected&1)<<1)|int(expected==0)
	print("mode ",mode," A ",a," B ",b," Q ",q," COZ ",flags)
	require(q==expected and flags==wanted,"Expected Q %d COZ %d"%[expected,wanted])
	return q


func watch(ticks: int, word := -1, hold := 0) -> void:
	var edges := []
	for i in 16:
		edges.append([])
	var previous := 0
	var settling := 0
	for t in ticks:
		if hold and t==hold:
			pad(6,false)
		if not world.simulation_tick():
			require(false,world.get_last_tick_error())
			return
		var bits := 0
		for j in 8:
			var x := 112+136*(j>>1)+24*(j&1)
			var a := read(x,319)
			if a>0 and a<=4: bits |= 1<<j
			if read(x,351)>0: bits |= 256<<j
		if word>=0:
			for i in 4:
				if (read(80+136*i,319)>=240)!=bool(word&(1<<i)):
					settling = t+1
		var changed := bits^previous
		if changed:
			for j in 16:
				if changed&(1<<j): edges[j].append(t+1)
			previous = bits
	var ok := true
	for j in 16:
		var selected := word>=0 and ((word>>((j%8)>>1))&1)!=(j&1)
		var pair: Array = edges[j]
		if selected:
			ok = ok and pair.size()==2 and pair[1]-pair[0]==8
		else:
			ok = ok and pair.is_empty()
	if word>=0 or not ok:
		print("return ",word," held ",hold," last raw Q glitch ",settling," edges ",edges)
	require(ok,"Exactly eight ticks on selected rails only")


func controls() -> void:
	# A=1 plus B=14. Cut only A0 before the mode crossing.
	for stock in [0,297]:
		require(world.diagnostic_fill_rect(origin+Vector2i(60,66),Vector2i.ONE,stock),"Edit A0 lead")
		watch(440)
		result(0,int(stock!=0),14)
	# A brief write attempt should be rejected. Two subsequent commands
	# must be able to write the very same value with no operand edits.
	for duration in [8,72,72]:
		pad(6,true)
		watch(340,-1 if duration==8 else 15,duration)


func transitions() -> void:
	# Deterministic, staggered changes exercise the open write bus while
	# opcode, both data inputs and the carry path are in flight.
	for n in 64:
		var mode := n%4
		var a := (n*5+n/4)%16
		var b := (n*7+3)%16
		operands(mode,a,b^15)
		watch((n*11)%43+1)
		operands(mode,a,b)
		watch(440)
		result(mode,a,b)
		if failures>3: return


func trial(cells: Array, workers: int) -> void:
	world = ClassDB.instantiate(&"CyberNativeCellWorld")
	var size := Vector2i(768,448)
	print("ALU origin ",origin," workers ",workers)
	if not world.diagnostic_reset({"workers":workers,"extent":size,"wave_flow":true,
			"liquid_policy":bridge.default_liquid_policy()}):
		require(false,"Native World reset")
		return
	world.set_simulation_window_enabled(true)
	world.set_simulation_window(Vector2i.ZERO,size,0,0)
	for r: Array in cells:
		require(world.diagnostic_fill_rect(origin-BASE+Vector2i(r[0],r[1]),
				Vector2i(r[2],r[3]),r[4]),"Install ALU")
	for i in CASES.size():
		var c: Array = CASES[i]
		operands(c[0],c[1],c[2])
		watch(440)
		var value := result(c[0],c[1],c[2])
		if i in [1,2,5,8,9,11]:
			pad(6,true)
			watch(440,value,260 if i==1 else 72)
		if failures>3: break
	if not failures:
		controls()
		if "--transitions" in OS.get_cmdline_user_args():
			transitions()
	world = null


func _initialize() -> void:
	var cells: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://../build/alu3/cells.json"))
	if not cells is Array:
		push_error("Run python tools/worlds/foundry3_alu.py first")
		quit(1)
		return
	trial(cells,1)
	if not failures:
		origin += Vector2i(29,13)
		trial(cells,2)
	print("ALU failures ",failures)
	quit(mini(1,failures))
