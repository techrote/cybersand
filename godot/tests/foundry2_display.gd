extends SceneTree
## Generate with python tools/worlds/foundry2_display.py. These masks are
## expected observations only. Every image is produced by native materials.
const SIZE := Vector2i(896,512)
const BASE := Vector2i(132,184)
const FRAMES := [
	[0xe0,0xa0,0xb1,0xb1,0xee], [0x44,0xc0,0x51,0x51,0xee],
	[0xe0,0x24,0xf1,0x91,0xee], [0xe0,0x20,0xf5,0x31,0xee],
	[0xa0,0xa0,0xf1,0x35,0x2e], [0xe4,0x80,0xf1,0x3f,0xee],
	[0xe0,0x84,0xf1,0xbf,0xee], [0xe0,0x20,0x5f,0x5f,0x4e],
	[0xe0,0xa1,0xe2,0xb4,0xe8],
]
var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
var world: Variant
var origin := BASE
var errors := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		errors += 1


func level(x: int, y: int) -> int:
	return world.inspect_pressure_cell(origin+Vector2i(x,y)).state_a


func edit(x: int, y: int, stock: int) -> void:
	check(world.diagnostic_fill_rect(origin+Vector2i(x,y),Vector2i.ONE,stock),"Contact edit")


func press(bit: int, reset: bool, wet: bool) -> void:
	var pad := origin+Vector2i(12+53*bit,0)+(Vector2i(0,-45) if reset else Vector2i(-16,-25))
	world.emit_disc(pad.x,pad.y,2,24 if wet else 0)


func advance(ticks: int) -> void:
	for _i in ticks:
		if not world.simulation_tick():
			check(false,world.get_last_tick_error())
			return


func face(gates: bool) -> Array:
	var result := []
	for r in 5:
		var mask := 0
		for c in 8:
			if level(470+26*c,(77 if gates else 90)+40*r) >= (240 if gates else 48):
				mask |= 128>>c
		result.append(mask)
	return result


func settle(frame: int, label: String, elapsed := 0, patched := false) -> void:
	var expected: Array = FRAMES[frame].duplicate()
	if patched:
		expected[0] ^= 1
	var last_miss := Vector2i.ZERO
	for tick in range(elapsed+20,501,20):
		advance(20)
		if face(true) != expected:
			last_miss.x = tick
		if face(false) != expected:
			last_miss.y = tick
	var rails := 0
	var flags := 0
	for n in 9:
		if level(12+53*n,15) >= 240:
			rails |= 1<<n
		if level(20+53*n,28) >= 48:
			flags |= 1<<n
	print(label," frame ",frame," select ",rails,"/",flags," last miss ",last_miss," pixels ",face(false))
	check(rails == 1<<frame and rails == flags, label+" one frame selected")
	check(face(true) == expected,label+" forty drivers")
	check(face(false) == expected,label+" forty lenses")


func trial(rects: Array, workers: int) -> void:
	print("MATRIX origin ",origin," workers ",workers)
	world = ClassDB.instantiate(&"CyberNativeCellWorld")
	if not world.diagnostic_reset({"workers":workers,"extent":SIZE,"wave_flow":true,
			"liquid_policy":bridge.default_liquid_policy()}):
		check(false,world.get_last_tick_error())
		return
	world.set_simulation_window_enabled(true)
	world.set_simulation_window(Vector2i.ZERO,SIZE,0,0)
	for r: Array in rects:
		check(world.diagnostic_fill_rect(origin-BASE+Vector2i(r[0],r[1]),
				Vector2i(r[2],r[3]),r[4]),"Install matrix")
	settle(0,"idle")
	for i in 8:
		press(i,false,true)
		advance(40)
		press(i,false,false)
		settle(i+1,"stored",40)
		if i == 0:
			edit(12,-1,0)
			settle(0,"cut")
			edit(12,-1,297)
			settle(1,"repaired")
		if i == 2:
			edit(14+3*53,46,294)
			settle(3,"patched",0,true)
	for i in 8:
		press(i,true,true)
	advance(40)
	for i in 8:
		press(i,true,false)
	settle(0,"reset",40)
	for i in 3:
		press(i,false,true)
	advance(40)
	for i in 3:
		press(i,false,false)
	settle(3,"patch retained",40,true)
	edit(14+3*53,46,297)
	settle(3,"patch restored")
	world = null


func _initialize() -> void:
	var rects: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://../build/matrix-v2/cells.json"))
	if not rects is Array:
		push_error("Run python tools/worlds/foundry2_display.py first")
		quit(1)
		return
	trial(rects,1)
	origin += Vector2i(-29,11)
	trial(rects,2)
	print("MATRIX failures ",errors)
	quit(mini(1,errors))
