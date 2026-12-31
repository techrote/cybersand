extends SceneTree

# EL005: fictional game-world backpressure and finite operator recovery.
const Machines = preload("res://scripts/industry_machines.gd")
const Stock = preload("res://scripts/industry_stock.gd")
const SZ := Vector2i(1024,1024)
const DT := 1.0/60.0
const WATER := 3
const WALL := 58
const SEND := Vector2i(97,111)
const GAP := Vector2i(97,112)
const FEED := Vector2i(97,113)
const LO := Vector2i(89,107)
const SIZE := Vector2i(17,10)
const COUNT := 8
const CAP := 2
const TURNS := 40
var world: Object
var checks := 0
var failures := 0

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("EL005 "+label)

func _quantity(p: Vector2i) -> int:
	var info: Dictionary = world.inspect_pressure_cell(p)
	return int(info.get("state_a",0))+int(info.get("overfill",0)) if int(info.get("material",0))==WATER else 0

func _total() -> int:
	return int(world.water_experiment_observation(LO,SIZE).water_integer)

func _paint(p: Vector2i, material: int) -> void:
	world.emit_disc(p.x,p.y,0,material)

func _run() -> void:
	if not ClassDB.class_exists(&"CyberNativeCellWorld"):
		push_error("EL005 native World unavailable")
		quit(1)
		return
	world = ClassDB.instantiate(&"CyberNativeCellWorld")
	for mode: String in ["hold","recover","pack_full","pack_one","sealed","blocked","no_native_step"]:
		_trial(mode)
	print("EL005 checks=%d failures=%d" % [checks,failures])
	quit(0 if failures==0 else 1)

func _trial(mode: String) -> void:
	_check(world.diagnostic_reset({"workers":1,"extent":SZ}),"native reset "+mode)
	world.set_simulation_window_enabled(true)
	world.set_simulation_window(Vector2i.ZERO,SZ,0,0)
	var stock = Stock.new()
	var bins: Dictionary = Stock.defaults()
	bins.hold = 1 if mode in ["pack_full","pack_one"] else COUNT
	bins.start = {"3":1} if mode=="pack_full" else {}
	_check(stock.install(0,{"mode":"finite","stock":bins},world),"finite stock configured")
	_check(stock.water_unit==255,"native full unit")
	var initial_pack: int = stock.get_amount(0,WATER)
	_check(initial_pack==(255 if mode=="pack_full" else 0),"initial pack quantity")
	var total_expected := COUNT*255+initial_pack
	for x: int in range(98,103):
		_paint(Vector2i(x,112),WALL)
	for x: int in range(91,96):
		_paint(Vector2i(x,114),WALL)
	for y: int in range(110,115):
		_paint(Vector2i(96,y),WALL)
	for y: int in range(112,115):
		_paint(Vector2i(98,y),WALL)
	_paint(Vector2i(97,110),WALL)
	_paint(Vector2i(97,114),WALL)
	if mode=="sealed": _paint(GAP,WALL)
	if mode=="blocked": _paint(SEND,WALL)
	var plan: Dictionary = Machines.fresh()
	var source: Dictionary = Machines.unit(1,"hopper",Vector2i(100,110),{"outlet":[-3,1],"flow":"out","material":WATER,"stored":COUNT,"capacity":COUNT,"period":1})
	var receiver: Dictionary = Machines.unit(2,"hopper",Vector2i(93,112),{"inlet":[4,1],"flow":"in","material":WATER,"stored":0,"capacity":CAP,"period":1})
	plan.units = [source,receiver]
	plan.next_id = 3
	_check(Machines._ports(source,true)==[SEND] and Machines._ports(receiver,false)==[FEED],"distinct actual ports")
	var plant = Machines.new()
	_check(plant.configure(plan,SZ).is_empty(),"plan configured")
	var empty_frame := {"actors":[],"suspended":false}
	# In-game operator API: no fake inventory withdrawal; action reaches actual receiver.
	var pose := {"actor_id":0,"position":Vector2(90.5,112.5),"aim":Vector2.RIGHT}
	var first_full := 0
	var first_block := 0
	var unloaded := 0
	var refused := 0
	var records := []
	for turn: int in range(1,TURNS+1):
		var result := ""
		if turn>=12 and mode in ["recover","pack_full","pack_one"]:
			var prev: Array = plant.snapshot().units
			if prev[1].stored>0:
				var target: Dictionary = plant.nearby(pose,world)
				_check(int(target.get("id",0))==2,"real receiver selected by operator")
				var prior_pack: int = stock.get_amount(0,WATER)
				var action: Dictionary = plant.operate("machine_unload",pose,world,stock)
				result=action.reason
				if mode=="pack_full" or (mode=="pack_one" and prior_pack==255):
					_check(not action.accepted and result=="no_room","full player bin refuses")
					_check(stock.get_amount(0,WATER)==prior_pack,"failed unload leaves stock unchanged")
					_check(plant.snapshot().units[1].stored==prev[1].stored,"failed unload leaves hopper unchanged")
					refused+=1
				else:
					_check(action.accepted and result=="unloaded" and action.id==2,"real receiver unload")
					_check(stock.get_amount(0,WATER)==prior_pack+255,"exact finite pack received")
					_check(plant.snapshot().units[1].stored==prev[1].stored-1,"actual machine lost one slot")
					unloaded+=1
		plant.advance(DT,world,stock,empty_frame)
		var units: Array = plant.snapshot().units
		var a: Dictionary = units[0]
		var b: Dictionary = units[1]
		var before := {"send":_quantity(SEND),"gap":_quantity(GAP),"feed":_quantity(FEED),"water":_total()}
		var pack: int = stock.get_amount(0,WATER)
		_check(a.built and b.built and a.damage==0 and b.damage==0,"intact frames")
		_check(a.stored>=0 and b.stored>=0 and b.stored<=CAP,"slot limits")
		_check(a.cycles+a.stored==COUNT,"exact source cycles")
		_check(b.cycles==b.stored+unloaded,"exact receiver cycles")
		_check(pack==initial_pack+255*unloaded,"pack debit independent")
		_check(before.water+255*(int(a.stored)+int(b.stored))+pack==total_expected,"combined custody before native "+mode+":"+str(turn))
		if mode!="no_native_step":
			_check(world.simulation_tick(),"actual native tick")
		var after := {"send":_quantity(SEND),"gap":_quantity(GAP),"feed":_quantity(FEED),"water":_total()}
		_check(after.send+after.gap+after.feed==after.water,"independent cell/region agreement")
		_check(after.water+255*(int(a.stored)+int(b.stored))+pack==total_expected,"combined custody after native "+mode+":"+str(turn))
		if b.state=="full" and first_full==0: first_full=turn
		if a.state=="blocked_output" and first_block==0: first_block=turn
		records.append({"turn":turn,"source":a.state,"receiver":b.state,"source_stored":a.stored,"receiver_stored":b.stored,"source_cycles":a.cycles,"receiver_cycles":b.cycles,"pack":pack,"unload":result,"before":before,"after":after})
		if turn<=15 or turn==TURNS or not result.is_empty():
			print(JSON.stringify({"mode":mode,"trace":records[-1]}))
	var last: Dictionary = records[-1]
	_check(int(world.water_experiment_observation(Vector2i.ZERO,SZ).water_integer)==last.after.water,"whole-world final audit")
	_check(int(world.get_tick_index())==(0 if mode=="no_native_step" else TURNS),"native tick identity")
	if mode in ["hold","recover","pack_full","pack_one"]:
		_check(first_full==5 and first_block==6,"real receiver and source backpressure")
		_check(records[10].receiver_stored==CAP and records[10].source_stored==3 and records[10].after.water==765,"held full prior to unload")
	if mode=="recover":
		_check(records[11].unload=="unloaded" and records[11].source=="blocked_output" and records[12].source=="dispensed","upstream resumes only after real native clearance")
		_check(records[16].receiver_cycles==COUNT and records[18].pack==COUNT*255,"receiver completes t17 and pack t19")
		_check(last.source_stored==0 and last.receiver_stored==0 and last.source_cycles==COUNT and last.receiver_cycles==COUNT and last.after.water==0 and last.pack==COUNT*255 and unloaded==COUNT,"all finite authored packets delivered and unloaded")
	elif mode=="pack_one":
		_check(last.source_stored==2 and last.receiver_stored==2 and last.receiver_cycles==3 and last.source_cycles==6 and last.after.water==765 and last.pack==255,"one free pack slot releases one upstream slot then backpressure returns")
		_check(unloaded==1 and refused==TURNS-12 and last.source=="blocked_output" and last.receiver=="full","finite pack fills and refuses subsequent unload")
	elif mode in ["hold","pack_full"]:
		_check(last.receiver_stored==CAP and last.receiver_cycles==CAP and last.source_stored>0 and last.source=="blocked_output" and last.receiver=="full","finite backpressure held")
		_check(unloaded==0 and (refused==TURNS-11 if mode=="pack_full" else refused==0),"expected unload outcomes")
	elif mode=="blocked":
		_check(last.source_stored==COUNT and last.source_cycles==0 and last.receiver_cycles==0 and last.after.water==0,"blocked outlet retained all stock")
	else:
		_check(last.source_stored==COUNT-1 and last.source_cycles==1 and last.receiver_cycles==0 and last.after.water==255 and last.after.send==255,"sealed or frozen control only one packet released")
	print(JSON.stringify({"mode":mode,"first_full":first_full,"first_block":first_block,"unloaded":unloaded,"refused":refused,"final":last}))
