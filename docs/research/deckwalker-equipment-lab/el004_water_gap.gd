extends SceneTree

# EL004: two real Industry hoppers linked only by a one-cell vertical gap.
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
var world: Object
var checks := 0
var failures := 0

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("EL004 "+label)

func _quantity(p: Vector2i) -> int:
	var info: Dictionary = world.inspect_pressure_cell(p)
	return int(info.get("state_a",0))+int(info.get("overfill",0)) if int(info.get("material",0))==WATER else 0

func _total() -> int:
	return int(world.water_experiment_observation(LO,SIZE).water_integer)

func _paint(p: Vector2i, material: int) -> void:
	world.emit_disc(p.x,p.y,0,material)

func _run() -> void:
	if not ClassDB.class_exists(&"CyberNativeCellWorld"):
		push_error("EL004 native World unavailable")
		quit(1)
		return
	world = ClassDB.instantiate(&"CyberNativeCellWorld")
	for mode: String in ["open","sealed","blocked","no_native_step","reopen","unblock"]:
		_trial(mode)
	print("EL004 checks=%d failures=%d" % [checks,failures])
	quit(0 if failures==0 else 1)

func _trial(mode: String) -> void:
	_check(world.diagnostic_reset({"workers":1,"extent":SZ}),"native reset "+mode)
	world.set_simulation_window_enabled(true)
	world.set_simulation_window(Vector2i.ZERO,SZ,0,0)
	var stock = Stock.new()
	var bins: Dictionary = Stock.defaults()
	bins.start = {"28":64}
	_check(stock.install(0,{"mode":"finite","stock":bins},world),"finite stock configured")
	_check(stock.water_unit==255,"native full unit")
	# True native hard-lined drop tube: one empty cell between distinct ports.
	# Source frame makes east wall beside SEND; receiver frame sits west of tube.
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
	if mode in ["sealed","reopen"]:
		_paint(GAP,WALL)
	if mode in ["blocked","unblock"]:
		_paint(SEND,WALL)
	var plan: Dictionary = Machines.fresh()
	var source: Dictionary = Machines.unit(1,"hopper",Vector2i(100,110),{"outlet":[-3,1],"flow":"out","material":WATER,"stored":1,"capacity":4,"period":1})
	var receiver: Dictionary = Machines.unit(2,"hopper",Vector2i(93,112),{"inlet":[4,1],"flow":"in","material":WATER,"stored":0,"capacity":4,"period":1})
	plan.units = [source,receiver]
	plan.next_id = 3
	_check(Machines._ports(source,true)==[SEND] and Machines._ports(receiver,false)==[FEED],"distinct actual ports")
	var plant = Machines.new()
	_check(plant.configure(plan,SZ).is_empty(),"plan configured")
	var empty_frame := {"actors":[],"suspended":false}
	var records := []
	for turn: int in range(1,21):
		if turn==6 and mode in ["reopen","unblock"]:
			var obstacle := GAP if mode=="reopen" else SEND
			_check(world.stored_material_at(obstacle.x,obstacle.y)==WALL,"actual wall before cut")
			_check(_total()==(255 if mode=="reopen" else 0),"actual custody before cut")
			_paint(obstacle,0)
			_check(world.stored_material_at(obstacle.x,obstacle.y)==0,"ordinary authoring cut cleared")
		plant.advance(DT,world,stock,empty_frame)
		var units: Array = plant.snapshot().units
		var a: Dictionary = units[0]
		var b: Dictionary = units[1]
		var before := {"send":_quantity(SEND),"gap":_quantity(GAP),"feed":_quantity(FEED),"water":_total()}
		_check(a.built and b.built and a.damage==0 and b.damage==0,"intact frame")
		_check(before.water+255*(int(a.stored)+int(b.stored))==255,"combined slot/cell custody before native "+mode+":"+str(turn))
		if mode!="no_native_step":
			_check(world.simulation_tick(),"actual native tick")
		var after := {"send":_quantity(SEND),"gap":_quantity(GAP),"feed":_quantity(FEED),"water":_total()}
		_check(after.send+after.gap+after.feed==after.water,"independent cell/region quantity agreement")
		_check(after.water+255*(int(a.stored)+int(b.stored))==255,"combined slot/cell custody after native "+mode+":"+str(turn))
		records.append({"turn":turn,"source":a.state,"receiver":b.state,"source_stored":a.stored,"receiver_stored":b.stored,"source_cycles":a.cycles,"receiver_cycles":b.cycles,"before":before,"after":after})
		if turn<=9 or turn==20:
			print(JSON.stringify({"mode":mode,"trace":records[-1]}))
	var last: Dictionary = records[-1]
	_check(int(world.water_experiment_observation(Vector2i.ZERO,SZ).water_integer)==last.after.water,"full world audit no escaped Water")
	_check(int(world.get_tick_index())==(0 if mode=="no_native_step" else 20),"actual native turn identity")
	if mode in ["open","reopen","unblock"]:
		_check(last.source_stored==0 and last.receiver_stored==1 and last.source_cycles==1 and last.receiver_cycles==1 and last.after.water==0,"transfer completed exactly once")
		var first_receive := 0
		for record: Dictionary in records:
			if record.receiver_cycles==1 and first_receive==0: first_receive=record.turn
		_check(first_receive==(3 if mode=="open" else 8),"receiver cycles only after two completed gravity ticks")
		if mode!="open":
			for record: Dictionary in records.slice(0,5):
				_check(record.receiver_cycles==0 and record.receiver_stored==0,"no early delivery during closed state")
	elif mode=="blocked":
		_check(last.source=="blocked_output" and last.source_stored==1 and last.source_cycles==0 and last.receiver_stored==0 and last.after.water==0,"blocked outlet retained source stock")
	else:
		_check(last.source_stored==0 and last.receiver_stored==0 and last.source_cycles==1 and last.receiver_cycles==0 and last.after.water==255,"source released but no delivery")
		if mode=="sealed":
			_check(world.stored_material_at(GAP.x,GAP.y)==WALL and last.after.feed==0,"sealed cell retained")
		else:
			_check(last.after.send==255 and last.after.feed==0,"static no-step controls")
