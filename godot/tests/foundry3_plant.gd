extends SceneTree
## Wired controls for both regulated Foundry presses. Only paint the world,
## never set a sensor, latch, coil or state register directly.
const SIZE := Vector2i(1792,1536)
const ORIGINS := {"oil":Vector2i(992,1216),"brine":Vector2i(1376,1216)}
const TRAY := Rect2i(97,210,244,54)
const FEED := Rect2i(50,55,184,67)
const ROOT := "res://../build/press-v3/"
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


func charge(boxes: Array, id: int) -> void:
	for box: Array in boxes:
		paint(box[0],box[1],box[2],box[3],id)


func trial(recipe: String, mode: String, workers := 1, compact := false) -> void:
	origin = Vector2i(39,51) if compact else ORIGINS[recipe]
	var size := Vector2i(512,384) if compact else SIZE
	world = ClassDB.instantiate(&"CyberNativeCellWorld")
	if not world.diagnostic_reset({"workers":workers,"extent":size,
			"liquid_policy":bridge.default_liquid_policy(),"wave_flow":true}):
		check(false,"World refused")
		return
	world.set_simulation_window_enabled(true)
	world.set_simulation_window(Vector2i.ZERO,size,0,0)
	var setup: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROOT+recipe+".json"))
	var code := 24 if recipe=="brine" else 16
	var product := 54 if recipe=="brine" else 95
	var wrong := 16 if code==24 else 24
	for r: Array in setup.rects:
		paint(r[0],r[1],r[2],r[3],r[4])
	check(count(FEED,code)==8122,"Full header")
	# A single Brine plug can source the command without touching the feed.
	paint(100,-5,5,5,1)
	paint(102,-1,1,1,287)
	paint(360,168,16,1,294)
	match mode:
		"dry": charge(setup.feed,0)
		"wrong": charge(setup.feed,wrong)
		"plug":
			paint(119,64,4,22,1)
			paint(123,55,45,67,0)
			paint(168,116,66,6,0)
		"cut": paint(102,10,1,1,0)
		"broken": paint(190,103,1,1,0)
	var prior := [false,false,false,false,false,false,false]
	var edges := [[],[],[],[],[],[],[]]
	var amounts := []
	var last := 0
	var ticks := 2000 if mode=="run" else 2500 if mode=="plug" else 1500 if mode in ["dry","wrong"] else 600
	var waiting := mode in ["dry","wrong","plug"]
	var label := recipe+" "+mode+" "
	for tick in range(1,ticks+1):
		# A second input while dry must coalesce into the same request.
		if mode!="idle" and (tick<500 or mode=="run"):
			if tick%500==40: paint(102,-2,1,1,24)
			if tick%500==48: paint(102,-2,1,1,0)
		if mode=="dry":
			if tick==320: paint(102,-2,1,1,24)
			if tick==328: paint(102,-2,1,1,0)
		if tick==520:
			if mode in ["dry","wrong"]: charge(setup.feed,code)
			if mode=="plug": paint(119,64,4,22,0)
		if not world.simulation_tick():
			check(false,str(world.get_last_tick_error()))
			return
		var active := [read_a(182,107)>=240,read_a(194,108)>=240,read_a(182,106)>=240,
			material(234,121)!=229,read_a(236,168)>0,read_a(359,168)>=240,read_a(375,168)>=240]
		for k in active.size():
			if active[k]!=prior[k]: edges[k].append(tick if active[k] else -tick)
		prior=active
		if waiting and tick==500:
			check(edges[0].size()==1 and active[0] and read_a(168,108)==0,label+"pending before recharge")
			check(read_a(156,137)>=240 and read_a(184,106)>0,label+"independent low and pending indicators")
			for k in range(1,edges.size()): check(edges[k].is_empty(),label+"no premature motion or receipt")
			check(count(TRAY,code)+count(TRAY,wrong)==0,label+"nothing in tray")
			if mode=="wrong": check(count(FEED,wrong)==8122,label+"wrong stock untouched")
			if mode=="plug": check(count(FEED,code)==4623 and read_a(119,91)>=240,label+"reserve alone cannot run")
		if tick%500==0:
			var qty := count(TRAY,code)
			amounts.append(qty-last)
			if mode=="run":
				check(qty>last and not active.has(true),label+"pulse settled and delivered")
				check(edges[5].size()==(tick/500)*2,label+"one receipt per cycle")
			last=qty
	var total := count(TRAY,code)
	var rust := count(Rect2i(97,254,244,10),29)
	if mode=="broken":
		check(prior[0] and edges[2].is_empty() and edges[1].size()>2,label+"return cut allowed repeat launch")
	else:
		var expected := 4 if mode=="run" else 1 if waiting else 0
		for k in edges.size():
			check(edges[k].size()==2*expected,label+"paired edges "+str(k))
		check(not prior.has(true),label+"pending, aperture and contacts settled")
		check((total>0)==(expected>0) and (count(TRAY,product)>0)==(expected>0),label+"transferred and reacted")
		check(total+count(FEED,code)==(4623 if mode=="plug" else 8122),label+"finite stock")
		check(read_a(156,137)==0 and read_a(168,108)>=240,label+"stock recovered")
		if mode=="run" and recipe=="brine":
			check(rust>0,label+"rust fell below the broken mesh")
	print("PRESS3 ",label,origin," w",workers," edges ",edges," delivered ",amounts,
		" reacted ",count(TRAY,product)," rust ",rust," held lamp ",read_a(203,84))
	world=null


func _initialize() -> void:
	if not FileAccess.file_exists(ROOT+"oil.json") or not FileAccess.file_exists(ROOT+"brine.json"):
		push_error("Run python tools/worlds/foundry3_plant.py first")
		quit(1)
		return
	bridge=ClassDB.instantiate(&"CyberDemoBridge")
	var modes := OS.get_cmdline_user_args()
	if modes.is_empty(): modes=PackedStringArray(["run","dry","wrong","plug","idle","cut","broken","compact"])
	for recipe in ["oil","brine"]:
		for mode in modes:
			if mode=="compact": trial(recipe,"run",4,true)
			else: trial(recipe,mode)
	print("PRESS3 errors ",errors)
	quit(1 if errors else 0)
