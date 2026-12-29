extends SceneTree
## Run python tools/worlds/foundry_display.py first. Install a crop translated
## 1024 cells left, operate the three brine pads, and inspect native A.
## Append -- --shifted for a second chunk alignment and two workers.
const SIZE := Vector2i(512,512)
const GLYPHS := [[4,4,31,4,4],[0,0,31,0,0],[17,10,4,10,17],[0,31,0,31,0]]
var world: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
var errors := 0
var offset := Vector2i(-1024,0)


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		errors += 1


func fill(x: int, y: int, w: int, h: int, id: int) -> void:
	check(world.diagnostic_fill_rect(Vector2i(x,y)+offset,Vector2i(w,h),id),"Material edit failed")


func read(x: int, y: int) -> int:
	return world.inspect_pressure_cell(Vector2i(x,y)+offset).state_a


func pad(y: int, high: bool) -> void:
	world.emit_disc(1244+offset.x,y-3+offset.y,2,24 if high else 0)


func verify(mode: int, carry: bool, patched := false) -> void:
	var lead_tick := 0
	var lamp_tick := 0
	var lead_on := read(1345,271)>=240
	var lamp_on := read(1345,274)>=48
	for tick in 600:
		if not world.simulation_tick():
			check(false,world.get_last_tick_error())
			return
		if lead_on != (read(1345,271)>=240):
			lead_on = not lead_on
			lead_tick = tick + 1
		if lamp_on != (read(1345,274)>=48):
			lamp_on = not lamp_on
			lamp_tick = tick + 1
	var lamps := 0
	var code := 0
	for i in 4:
		if read(1361+35*i,226) >= 48:
			lamps |= 1<<i
		if read(1327-16*i,183) >= 240:
			code |= 1<<i
	var rows := []
	var drivers := []
	for r in 5:
		var pixels := 0
		var leads := 0
		for c in 5:
			if read(1345+19*c,274+27*r) >= 48:
				pixels |= 1<<c
			if read(1345+19*c,271+27*r) >= 240:
				leads |= 1<<c
		rows.append(pixels)
		drivers.append(leads)
	var c8 := read(1461,286) >= 48
	print("DISPLAY mode=",mode," carry=",carry," decoded=",code," lamps=",lamps,
			" C8=",c8," leads=",drivers," pixels=",rows,
			" last change NW driver/lamp=",lead_tick,"/",lamp_tick)
	var expected: Array = GLYPHS[mode].duplicate()
	if patched:
		expected[0] ^= 1
	check(code==1<<mode and lamps==code,"One-hot mode")
	check(c8 == (mode<2 and carry),"Arithmetic carry mask")
	check(drivers==expected and rows==expected,"Five independent pixel rows")


func _initialize() -> void:
	var shifted := "--shifted" in OS.get_cmdline_user_args()
	if shifted:
		offset += Vector2i(-13,19)
	var rects: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://../build/foundry-display.json"))
	if not rects is Array or not world.diagnostic_reset({"workers":2 if shifted else 1,"extent":SIZE,"wave_flow":true,
			"liquid_policy":bridge.default_liquid_policy()}):
		push_error("Generate the display fixture before running this test")
		quit(1)
		return
	world.set_simulation_window_enabled(true)
	world.set_simulation_window(Vector2i.ZERO,SIZE,0,0)
	for row: Array in rects:
		fill(row[0],row[1],row[2],row[3],row[4])
	verify(0,false)
	pad(246,true)
	for mode: int in [1,3,2,0]:
		pad(154,bool(mode&1))
		pad(170,bool(mode&2))
		verify(mode,true)
	fill(1344,270,1,1,0)
	verify(0,true,true)
	fill(1344,270,1,1,294)
	verify(0,true)
	quit(errors)
