extends SceneTree
## Native plant at its integrated coordinates. Generate the input once with
## python tools/worlds/foundry_plant.py. A local Brine key on each west port
## stands in for the ALU. After installation, only stock equipment and ticks run.

const Equipment = preload("res://scripts/workbench_liquid_equipment.gd")
const SIZE := Vector2i(1536,896)
const SLATS := [Vector2i(521,246),Vector2i(559,219),Vector2i(105,241)]
var bridge: Variant
var world: Variant
var origin := Vector2i(780,458)
var failures: Array[String] = []

func check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)
		push_error(label)

func read_a(x: int, y: int) -> int:
	return int(world.inspect_pressure_cell(origin+Vector2i(x,y)).state_a)

func count(x: int, y: int, width: int, height: int, id: int) -> int:
	var info: Dictionary = world.diagnostic_snapshot(origin+Vector2i(x,y),Vector2i(width,height),false)
	return int(info.counts[id])

func paint(x: int, y: int, width: int, height: int, id: int) -> void:
	# Normal painting seeds the descriptors. diagnostic_fill_rect's default
	# state_b = 0 would incorrectly start every Shutter Cell open.
	for row in height:
		for col in width:
			world.emit_disc(origin.x+x+col,origin.y+y+row,0,id)

func key(y: int) -> void:
	paint(-5,y-3,4,5,1)
	paint(-4,y-2,2,3,24)
	paint(-2,y,1,1,287)
	paint(-1,y,1,1,294)

func trial(mode: String, ticks: int, workers := 1) -> void:
	world = ClassDB.instantiate(&"CyberNativeCellWorld")
	if not world.diagnostic_reset({"workers":workers,"extent":SIZE,
			"liquid_policy":bridge.default_liquid_policy(),"wave_flow":true}):
		check(false,"Plant World refused")
		return
	world.set_simulation_window_enabled(true)
	world.set_simulation_window(Vector2i.ZERO,SIZE,0,0)
	var setup: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://../build/plant.json"))
	for row: Array in setup.rects:
		paint(row[0],row[1],row[2],row[3],row[4])
	if mode in ["hot","both","cut","fresh"]: key(40)
	if mode in ["salt","both","cut"]: key(240)
	if mode == "cut":
		paint(139,160,1,1,0)
		paint(45,240,1,1,0)
	if mode == "fresh":
		paint(11,23,20,16,3)
	var equipment := Equipment.new()
	var config: Dictionary = setup.equipment
	var geometry: Array = [config.nozzle,config.drain]+config.valves
	for link: Dictionary in config.links: geometry.append(link.at)
	for item: Array in geometry:
		item[0] += origin.x
		item[1] += origin.y
	equipment.command(world,{"command":"configure","serial":1,"config":config},SIZE)
	if not equipment.configured:
		check(false,"Equipment refused")
		return
	check(count(39,41,96,1,300)==96 and count(295,161,98,1,253)==98,"Loaded both cassettes")
	var closed := [true,true,true]
	var swings := [0,0,0]
	var dew := 0
	for tick in range(1,ticks+1):
		equipment.before_tick(world)
		if not world.simulation_tick():
			check(false,str(world.get_last_tick_error()))
			return
		for i in 3:
			var at: Vector2i = origin+SLATS[i]
			var present: bool = world.stored_material_at(at.x,at.y)==229
			if closed[i] != present:
				closed[i] = present
				swings[i] += 1
		if tick % 12 == 0:
			dew = maxi(dew,read_a(569,218))
	var eq: Dictionary = equipment.receipt()
	var glass := count(11,91,156,69,213)
	var ore := count(184,83,129,57,235)
	var bolts := count(282,202,126,43,235)
	var steam := count(522,218,159,116,22)
	var brine := count(106,247,126,93,24)
	var glaze := count(280,354,128,1,210)
	var hot := mode in ["both","hot"]
	var salt := mode in ["both","salt"]
	var joint := hot and salt
	check((glass>0)==(hot or mode=="cut"),"Brine-keyed glass release")
	check(ore>0 and read_a(245,140)==255,"Independent ore inventory present")
	check(count(184,83,129,57,2)==0 and count(11,91,156,69,2)==0 and count(106,247,126,93,2)==0,"Screens retain sand")
	check(bolts==(98 if hot else 0),"Glass with ore authorises all bolts")
	check((steam>0)==hot and (dew>0)==hot and (read_a(719,217)==255)==hot,"Steam and condenser respond to ore")
	check((brine>0)==salt and (read_a(719,353)==255)==salt and glaze==(128 if salt else 0),"Brine writes a wet seam")
	check((swings[0]>=2 and swings[1]>=2) if hot else (swings[0]==0 and swings[1]==0),"Coolant and vapour curtain movement")
	check(swings[2]>=2 if salt else swings[2]==0,"Independent leach curtain")
	check(eq.valves[0].open==salt and eq.drain.open==salt and eq.nozzle.on==hot,"One-shot links sense separate phases")
	check((eq.nozzle.emitted>0)==joint and (eq.drain.drained_water>0)==salt,"Only dual production irrigates")
	check(eq.pipe.supplied==0 and eq.drain.drained_water==eq.nozzle.injected_water+eq.pipe.stock,"Return accounting")
	if joint and ticks>=7200:
		check(eq.nozzle.injected_water>4128*eq.water_unit,"More than one cistern passed through the nozzle")
	print("FOUNDRY PLANT ",JSON.stringify({"mode":mode,"origin":str(origin),"workers":workers,"ticks":ticks,
		"glass":glass,"ore":ore,"bolts":bolts,"steam":steam,"dew_peak":dew,"brine":brine,"glaze":glaze,
		"slat_changes":swings,"drained":eq.drain.drained_water,"emissions":eq.nozzle.emitted,
		"injected":eq.nozzle.injected_water,"stock":eq.pipe.stock,"failed":failures.size()}))
	world = null

func _initialize() -> void:
	if not FileAccess.file_exists("res://../build/plant.json"):
		push_error("Run python tools/worlds/foundry_plant.py first")
		quit(1)
		return
	bridge = ClassDB.instantiate(&"CyberDemoBridge")
	if "--long" in OS.get_cmdline_user_args():
		trial("both",7200)
	else:
		for mode: String in ["idle","fresh","cut","salt","hot","both"]:
			trial(mode,1200 if mode in ["both","hot","salt"] else 400)
		origin += Vector2i(19,13)
		trial("both",1500,4)
	quit(0 if failures.is_empty() else 1)
