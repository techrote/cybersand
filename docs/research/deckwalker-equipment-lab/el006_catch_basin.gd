extends SceneTree
# EL006: fictional water packet custody in a wider native catch basin.
const Machines = preload("res://scripts/industry_machines.gd")
const Stock = preload("res://scripts/industry_stock.gd")
const SZ := Vector2i(1024,1024)
const DT := 1.0/60.0
const WATER := 3
const WALL := 58
const FEED := Vector2i(97,113)
const THROAT := Vector2i(97,112)
const LO := Vector2i(89,104)
const SIZE := Vector2i(17,15)
const TURNS := 48
var world: Object
var checks := 0
var failures := 0
func _init() -> void:
	call_deferred("_run")
func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("EL006 "+label)
func _quantity(p: Vector2i) -> int:
	var info: Dictionary = world.inspect_pressure_cell(p)
	return int(info.get("state_a",0))+int(info.get("overfill",0)) if int(info.get("material",0))==WATER else 0
func _total() -> int:
	return int(world.water_experiment_observation(LO,SIZE).water_integer)
func _paint(p: Vector2i, material: int) -> void:
	world.emit_disc(p.x,p.y,0,material)
func _fill(p: Vector2i, amount: int) -> int:
	var success: bool = world.water_experiment_fill_rect(p,Vector2i.ONE,amount,0)
	var measured := _quantity(p)
	print(JSON.stringify({"seed":[p.x,p.y],"requested":amount,"actual":measured,"success":success}))
	return measured
func _run() -> void:
	if not ClassDB.class_exists(&"CyberNativeCellWorld"):
		push_error("EL006 native World unavailable")
		quit(1)
		return
	world = ClassDB.instantiate(&"CyberNativeCellWorld")
	for mode: String in ["split","exact_split","underfilled","sealed","no_source","frozen","full_control"]:
		_trial(mode)
	_wave_overfill()
	print("EL006 checks=%d failures=%d" % [checks,failures])
	quit(0 if failures==0 else 1)
func _trial(mode: String) -> void:
	_check(world.diagnostic_reset({"workers":1,"extent":SZ}),"reset "+mode)
	world.set_simulation_window_enabled(true)
	world.set_simulation_window(Vector2i.ZERO,SZ,0,0)
	var stock = Stock.new()
	var bins: Dictionary = Stock.defaults()
	bins.hold = 2
	bins.start = {}
	_check(stock.install(0,{"mode":"finite","stock":bins},world),"finite stock")
	_check(stock.water_unit==255,"native full unit")
	# Wide basin from x92..102, sloped shoulders to a single physical throat.
	for y: int in range(105,113):
		_paint(Vector2i(91,y),WALL)
		_paint(Vector2i(103,y),WALL)
	for x: int in range(92,103):
		if x!=97:
			_paint(Vector2i(x,112),WALL)
			_paint(Vector2i(x,113),WALL)
		if absi(x-97)>=4:
			_paint(Vector2i(x,110),WALL)
			_paint(Vector2i(x,111),WALL)
		elif absi(x-97)>=2:
			_paint(Vector2i(x,111),WALL)
	for x: int in range(96,99):
		_paint(Vector2i(x,114),WALL)
	for x: int in range(91,96):
		_paint(Vector2i(x,117),WALL)
	if mode=="sealed": _paint(THROAT,WALL)
	var initial := 0
	if mode in ["split","sealed","frozen"]:
		initial += _fill(Vector2i(94,109),220)
		initial += _fill(Vector2i(100,109),220)
	elif mode=="exact_split":
		initial += _fill(Vector2i(94,109),127)
		initial += _fill(Vector2i(100,109),128)
	elif mode=="underfilled":
		initial += _fill(Vector2i(94,109),63)
		initial += _fill(Vector2i(100,109),64)
	elif mode=="full_control":
		initial += _fill(FEED,255)
		initial += _fill(THROAT,255)
	_check(initial==_total(),"initial independent regional quantity")
	var totals := {"split":440,"exact_split":255,"underfilled":127,"sealed":440,"no_source":0,"frozen":440,"full_control":510}
	_check(initial==totals[mode],"exact requested stock")
	var plan: Dictionary = Machines.fresh()
	var receiver: Dictionary = Machines.unit(1,"hopper",Vector2i(93,115),{"inlet":[4,-2],"flow":"in","material":WATER,"stored":0,"capacity":2,"period":1})
	plan.units = [receiver]
	plan.next_id = 2
	_check(Machines._ports(receiver,false)==[FEED],"actual inlet")
	var plant = Machines.new()
	_check(plant.configure(plan,SZ).is_empty(),"plan configured")
	var frame := {"actors":[],"suspended":false}
	var first_stored := 0
	var first_partial := 0
	var max_feed := 0
	var previous_cycles := 0
	for turn: int in range(1,TURNS+1):
		var q := _quantity(FEED)
		var before := _total()
		plant.advance(DT,world,stock,frame)
		var unit: Dictionary = plant.snapshot().units[0]
		var after := _total()
		_check(unit.built and unit.damage==0,"intact frame")
		_check(unit.stored==unit.cycles and unit.stored<=2,"finite slots")
		_check(after+255*int(unit.stored)==initial,"before native custody "+mode+":"+str(turn))
		_check(stock.get_amount(0,WATER)==0,"no actor source")
		if unit.cycles>previous_cycles:
			_check(q==255 and unit.cycles==previous_cycles+1 and before-after==255,"exact real full-cell collection")
			if first_stored==0: first_stored=turn
		elif q!=255:
			_check(before==after,"refusal cannot alter quantity")
			if q>0:
				_check(unit.state=="partial_water","nonfull inlet refuses")
				if first_partial==0: first_partial=turn
		previous_cycles=unit.cycles
		if mode!="frozen":
			_check(world.simulation_tick(),"actual native tick")
		var post := _total()
		_check(post+255*int(unit.stored)==initial,"post native custody "+mode+":"+str(turn))
		max_feed=maxi(max_feed,_quantity(FEED))
		if turn<=12 or turn==TURNS or unit.state=="stored":
			print(JSON.stringify({"mode":mode,"turn":turn,"feed_before":q,"feed_after":_quantity(FEED),"state":unit.state,"stored":unit.stored,"world":post}))
	var last: Dictionary = plant.snapshot().units[0]
	_check(int(world.water_experiment_observation(Vector2i.ZERO,SZ).water_integer)==_total(),"whole world final audit")
	_check(int(world.get_tick_index())==(0 if mode=="frozen" else TURNS),"tick identity")
	if mode in ["underfilled","exact_split","sealed","no_source","frozen"]:
		_check(last.stored==0,"negative control no collection")
	if mode=="split":
		_check(first_stored==6 and first_partial==7 and max_feed==255 and last.stored==1 and _total()==185,"natural merging one full packet then partial refusal")
	if mode=="exact_split": _check(max_feed==191 and first_partial==6,"full total is not full inlet")
	if mode=="full_control": _check(last.stored==2 and _total()==0,"two exact packets accepted")
	print(JSON.stringify({"mode":mode,"initial":initial,"first_stored":first_stored,"first_partial":first_partial,"max_feed":max_feed,"stored":last.stored,"world":_total(),"final_state":last.state}))

# This uses the existing engine test_wave_flow.gd sealed passage geometry
# to produce overfill naturally rather than requesting an invalid >255 seed.
func _wave_overfill() -> void:
	_check(world.diagnostic_reset({"extent":Vector2i(256,256),"workers":4,"wave_flow":true,"wave_substeps":3}),"Wave native reset")
	world.set_simulation_window_enabled(false)
	for r: Array in [[0,0,160,1,1],[0,159,160,1,1],[0,0,1,160,1],[159,0,1,160,1],[50,1,60,155,1],[1,40,49,119,3],[50,156,60,3,3],[110,120,49,39,3]]:
		_check(world.diagnostic_fill_rect(Vector2i(r[0],r[1]),Vector2i(r[2],r[3]),r[4]),"native passage seed")
	var total := (49*119+60*3+49*39)*255
	for turn: int in range(1,181):
		_check(world.simulation_tick(),"Wave step")
		_check(int(world.get_wave_flow_status().water_quantity)==total,"native Wave total")
		for x: int in range(48,112):
			var p := Vector2i(x,157)
			var cell: Dictionary = world.inspect_wave_flow_cell(p)
			if int(cell.stored_mass)<=255: continue
			var pressure: Dictionary = world.inspect_pressure_cell(p)
			var reported := int(pressure.state_a)+int(pressure.overfill)
			var stock = Stock.new()
			var bins: Dictionary = Stock.defaults()
			bins.hold=2
			bins.start={}
			_check(stock.install(0,{"mode":"finite","stock":bins},world),"finite Wave stock")
			for sx: int in range(x-2,x+3):
				_paint(Vector2i(sx,166),WALL)
			var plan: Dictionary = Machines.fresh()
			plan.units=[Machines.unit(1,"hopper",Vector2i(x,164),{"inlet":[0,-7],"flow":"in","material":WATER,"stored":0,"capacity":2,"period":1})]
			plan.next_id=2
			var plant=Machines.new()
			_check(plant.configure(plan,Vector2i(256,256)).is_empty(),"Wave receiver config")
			plant.advance(DT,world,stock,{"actors":[],"suspended":false})
			var unit: Dictionary=plant.snapshot().units[0]
			var after: Dictionary=world.inspect_wave_flow_cell(p)
			var actual_total := int(world.get_wave_flow_status().water_quantity)
			print(JSON.stringify({"wave_overfill_witness":true,"turn":turn,"inlet":[p.x,p.y],"before":cell.stored_mass,"pressure_reported":reported,"after":after.stored_mass,"state":unit.state,"stored":unit.stored,"built":unit.built,"world_before":total,"world_after":actual_total}))
			_check(unit.built and unit.damage==0,"Wave receiver built")
			_check(unit.state=="partial_water" and unit.stored==0 and unit.cycles==0,"actual overfill refused")
			_check(int(after.stored_mass)==int(cell.stored_mass) and actual_total==total,"overfill custody unchanged")
			return
	_check(false,"actual Wave overfill not reached")
