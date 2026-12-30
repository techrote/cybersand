extends SceneTree
## One painted Brine contact per requested cycle. The material pulse former,
## shutter, identity gate and receipt are all the same Play cells used in situ.

const SIZE := Vector2i(1536,1216)
const ORIGINS := {"oil":Vector2i(818,938),"brine":Vector2i(1154,938)}
const TRAY := Rect2i(65,186,221,42)
const FEED := Rect2i(182,44,100,54)
const ROOT := "res://../build/press-v2/"
var origin: Vector2i
var world: Variant
var bridge: Variant
var errors := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		push_error(label)

func read_a(x: int, y: int) -> int:
	return int(world.inspect_pressure_cell(origin+Vector2i(x,y)).state_a)

func material(x: int, y: int) -> int:
	return world.stored_material_at(origin.x+x,origin.y+y)

func count(area: Rect2i, id: int) -> int:
	var info: Dictionary = world.diagnostic_snapshot(origin+area.position,area.size,false)
	return int(info.counts[id])

func paint(x: int, y: int, w: int, h: int, id: int) -> void:
	for row in h:
		for col in w:
			world.emit_disc(origin.x+x+col,origin.y+y+row,0,id)

func trial(recipe: String, mode: String, rounds: int, workers := 1, shift := Vector2i.ZERO) -> void:
	origin = ORIGINS[recipe]+shift
	world = ClassDB.instantiate(&"CyberNativeCellWorld")
	if not world.diagnostic_reset({"workers":workers,"extent":SIZE,
			"liquid_policy":bridge.default_liquid_policy(),"wave_flow":true}):
		check(false,"World refused")
		return
	world.set_simulation_window_enabled(true)
	world.set_simulation_window(Vector2i.ZERO,SIZE,0,0)
	var setup: Array = JSON.parse_string(FileAccess.get_file_as_string(ROOT+recipe+".json"))
	var code := 24 if recipe=="brine" else 16
	var product := 54 if recipe=="brine" else 95
	var wrong := 16 if code==24 else 24
	var fill := wrong if mode=="wrong" else (0 if mode=="empty" else code)
	for row: Array in setup:
		var id := int(row[4])
		paint(row[0],row[1],row[2],row[3],fill if id==code else id)
	paint(100,-5,5,5,1)
	paint(102,-1,1,1,287)
	if mode=="rearm":
		rearm()
		world = null
		return
	if mode=="cut": paint(102,33,1,1,0)
	if mode=="block": paint(180,102,1,1,1)
	if mode=="blind": paint(181,140,1,1,1)
	var expect := mode=="run"
	var flow := mode in ["run","wrong","blind"]
	var charged := mode not in ["empty","wrong"]
	var prior := [false,false,false,false,false,false]
	var qty := 0
	var details := []
	# Each row records delivered cells, cumulative product, slat changes,
	# ID contacts, Moist, AND, receipt and downstream raw pulses.
	# Edge ticks are positive on rise and negative on fall.
	check(count(FEED,code)==(5241 if charged else 0),"Initial inventory")
	for i in rounds:
		var edges := [[],[],[],[],[],[]]
		for tick in range(1,401):
			if mode!="idle":
				if tick==40: paint(102,-2,1,1,24)
				if tick==48: paint(102,-2,1,1,0)
			if not world.simulation_tick():
				check(false,str(world.get_last_tick_error()))
				return
			var active := [material(181,97)!=229,read_a(181,140)>=240,read_a(181,144)>0,
				read_a(190,144)>=240,read_a(299,144)>=240,read_a(299,180)>=240]
			for k in active.size():
				if active[k]!=prior[k]: edges[k].append(tick if active[k] else -tick)
			prior=active
		var n := count(TRAY,fill) if fill!=0 else 0
		var reacted := count(TRAY,product)
		var label := "%s %s cycle %d "%[recipe,mode,i+1]
		check((read_a(299,91)>=240)==charged,label+"stock")
		check((n>qty)==flow,label+"material discharge")
		check((reacted>0)==(mode in ["run","blind"]),label+"tray conversion")
		if mode in ["idle","cut"]:
			check(edges[0].is_empty(),label+"unpowered slat stayed shut")
		elif mode!="block":
			check(edges[0].size()==2 and not prior[0],label+"shutter opened and reclosed")
		check(edges[2].size()==(2 if flow else 0),label+"Moist Cell response")
		check(edges[3].size()==(2 if expect else 0),label+"identity coincidence")
		check(edges[4].size()==(2 if expect else 0),label+"receipt")
		check((edges[5].size()>0)==(mode in ["run","blind"]),label+"downstream identity")
		if expect:
			check(not prior.has(true) and read_a(182,140)==0,label+"dry and rearmed")
			if edges[4].size()==2:
				var width: int = -edges[4][1]-edges[4][0]
				check(width>=6 and width<=10,label+"pulse width")
				if edges[1].size()>=1: check(edges[4][0]>edges[1][0],label+"identity first")
			check((count(FEED,code)+n)==5241,label+"finite stock transferred")
		details.append([n-qty,reacted,edges[0],edges[1].size()/2,edges[2],edges[3],edges[4],edges[5].size()/2])
		qty=n
	print("PRESS ",recipe," ",mode," ",origin," w",workers," ",details)
	world=null

func rearm() -> void:
	# Hold a physical column against both instruments. Erasing only its
	# temporary support lets it fall. All detector state is native.
	paint(180,145,1,1,1)
	paint(180,140,1,5,16)
	var moist: Array[int] = []
	var receipts: Array[int] = []
	var first_clear := 0
	var dry := 0
	var held := 0
	# Only the secondary translation fits the material lab adapter's
	# 1024 x 1024 demo boundary. Observe contact edges on both.
	var sensor := origin+Vector2i(181,144)
	var lab := Rect2i(0,0,1024,1024).has_point(sensor)
	var prior_moist := false
	var prior_receipt := false
	for tick in range(1,1321):
		if tick==601: paint(180,145,1,1,0)
		if tick==921: paint(102,-2,1,1,24)
		if tick==929: paint(102,-2,1,1,0)
		if not world.simulation_tick():
			check(false,str(world.get_last_tick_error()))
			return
		var wet := read_a(181,144)>0
		var pulse := read_a(299,144)>=240
		if wet!=prior_moist: moist.append(tick if wet else -tick)
		if pulse!=prior_receipt: receipts.append(tick if pulse else -tick)
		prior_moist=wet
		prior_receipt=pulse
		if tick<=600:
			if material(180,140)==16 and material(180,144)==16: held+=1
			if tick==600:
				check(held==600 and read_a(181,140)>=240,"Held both probes continuously")
				check(moist.size()==2 and receipts.size()==2,"One event through 600 ticks")
				check(count(TRAY,16)==0 and count(FEED,16)==5241,"Plug held, shutter untouched")
				if lab:
					check(bridge.inspect_material_lab_cell(world,sensor).get("state_b",-1)==24,"Wet hold inhibits rearm")
		elif tick<=920:
			var clear := true
			for y in range(139,146):
				if material(180,y)!=0: clear=false
			dry = dry+1 if clear else 0
			if first_clear==0 and clear: first_clear=tick
			if tick==920:
				check(dry>=240 and read_a(181,140)==0 and read_a(182,140)==0,"Empty throat after removal")
				if lab:
					check(bridge.inspect_material_lab_cell(world,sensor).get("state_b",-1)==0,"Moist Cell recovered")
				check(moist.size()==2 and receipts.size()==2,"No departure double count")
				check(count(TRAY,16)==5,"All five released cells fell to the tray")
	var collected := count(TRAY,16)
	check(moist.size()==4 and receipts.size()==4 and not prior_receipt,"One further event on delivery")
	check(collected>5 and count(FEED,16)+collected==5246,"New stock physically arrived")
	print("PRESS rearm ",origin," b_read ",lab," held ",held," first_clear ",first_clear," dry ",dry,
			" Moist ",moist," receipts ",receipts," collected ",collected)


func _initialize() -> void:
	if not FileAccess.file_exists(ROOT+"oil.json") or not FileAccess.file_exists(ROOT+"brine.json"):
		push_error("Run python tools/worlds/foundry2_press.py first")
		quit(1)
		return
	bridge = ClassDB.instantiate(&"CyberDemoBridge")
	if "--run-only" not in OS.get_cmdline_user_args():
		trial("oil","rearm",1)
		trial("oil","rearm",1,1,Vector2i(0,-128))
	if "--rearm" in OS.get_cmdline_user_args():
		quit(1 if errors else 0)
		return
	for recipe in ["oil","brine"]:
		trial(recipe,"run",8)
		if "--run-only" not in OS.get_cmdline_user_args():
			for mode in ["idle","cut","empty","wrong","blind","block"]:
				trial(recipe,mode,1)
			trial(recipe,"run",4,4,Vector2i(19,13))
	quit(1 if errors else 0)
