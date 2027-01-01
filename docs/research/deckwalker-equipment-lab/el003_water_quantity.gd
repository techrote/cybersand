extends "res://tests/test_physical_usables_runtime.gd"

# EL003: native Water quantity, old held actor processor vs later authored
# Industry machine. Authored port pulses only; no between-cycle fluid stepping.
# Three Industry scripts must be copied byte-exact from 94de86014a12.
const Machines = preload("res://scripts/industry_machines.gd")
const Stock = preload("res://scripts/industry_stock.gd")
const SZ := Vector2i(1024,1024)
const DT := 1.0/60.0
const WATER := 3
const SLUDGE := 32
const DUST := 14

func _run() -> void:
	if not ClassDB.class_exists(&"CyberNativeCellWorld"):
		push_error("EL003 native World unavailable")
		quit(1)
		return
	world = ClassDB.instantiate(&"CyberNativeCellWorld")
	for amount: int in [64,128,255]:
		_legacy(amount)
		_industry(amount)
	print("EL003 checks=%d failures=%d" % [checks,failures])
	quit(0 if failures == 0 else 1)

func _quantity(p: Vector2i) -> int:
	var info: Dictionary = world.inspect_pressure_cell(p)
	return int(info.get("state_a",0)) + int(info.get("overfill",0)) if int(info.get("material",0)) == WATER else 0

func _sum(a: Vector2i, b: Vector2i) -> int:
	return _quantity(a)+_quantity(b)

func _regional(a: Vector2i, b: Vector2i) -> int:
	var lo := Vector2i(mini(a.x,b.x)-1,mini(a.y,b.y)-1)
	var hi := Vector2i(maxi(a.x,b.x)+1,maxi(a.y,b.y)+1)
	return int(world.water_experiment_observation(lo,hi-lo+Vector2i.ONE).water_integer)

func _count(p: Vector2i, mat: int) -> bool:
	return int(world.stored_material_at(p.x,p.y)) == mat

func _fill(p: Vector2i, amount: int) -> void:
	_check(world.water_experiment_fill_rect(p,Vector2i.ONE,amount,0),"native water fixture accepted")
	_check(_quantity(p)==amount,"actual native amount "+str(amount)+" observed "+str(_quantity(p)))

func _legacy(amount: int) -> void:
	_reset(Catalog.index_for(&"sludge_scrubber"))
	_device_frame()
	_masks()
	var feed: Array[Vector2i] = _ports(false)
	var out: Array[Vector2i] = _ports(true)
	_emit(feed[0],SLUDGE)
	_fill(feed[1],amount)
	_emit(out[1],13)
	var start := _sum(feed[1],out[0])
	_check(_regional(feed[1],out[0])==start,"legacy native region census matches input")
	var result: Dictionary = _step([_request("deploy")])
	_check(result.objects.size()==1 and result.receipts.size()==1 and result.receipts[0].accepted,"legacy deployed")
	if result.objects.size()!=1: return
	result = _step([],0.40)
	var before: Dictionary = result.objects[0]
	_check(before.status=="blocked-output" and before.cycles==0 and before.stock==16,"legacy jam refuses")
	_check(_count(feed[0],SLUDGE) and _count(out[1],13) and _sum(feed[1],out[0])==start,"legacy jam leaves cells and exact water")
	_emit(out[1],0)
	result = _step([],0.40)
	var after: Dictionary = result.objects[0]
	var output := _quantity(out[0])
	_check(_regional(feed[1],out[0])==output,"legacy native region census matches output")
	_check(after.status=="processed" and after.cycles==1 and after.stock==15,"legacy resumes one cycle without redeploy")
	_check(_count(feed[0],0) and _count(feed[1],0) and _count(out[1],DUST) and output==255,"legacy accepted slot-to-slot product")
	var record := {"kind":"legacy","amount_before":start,"jam_water":start,"after":output,"net":output-start,"cycles":after.cycles,"stock":after.stock}
	print(JSON.stringify(record))

func _industry(amount: int) -> void:
	_check(world.diagnostic_reset({"workers":1}),"industry native reset")
	var stock = Stock.new()
	var bins: Dictionary = Stock.defaults()
	bins.start = {"28":31}
	_check(stock.install(0,{"mode":"finite","stock":bins},world),"finite configured")
	_check(stock.water_unit==255,"same native Water maximum")
	for x: int in range(92,110):
		world.emit_disc(x,122,0,58)
	var plan: Dictionary = Machines.fresh()
	var row: Dictionary = Machines.unit(1,"sludge_scrubber",Vector2i(100,120),{"period":1})
	plan.units = [row]
	plan.next_id = 2
	var plant = Machines.new()
	_check(plant.configure(plan,SZ).is_empty(),"industry plan configured")
	var feed: Array[Vector2i] = Machines._ports(row,false)
	var out: Array[Vector2i] = Machines._ports(row,true)
	var empty_frame := {"actors":[],"suspended":false}
	plant.advance(DT,world,stock,empty_frame)
	_emit(feed[0],SLUDGE)
	_fill(feed[1],amount)
	_emit(out[1],13)
	plant.advance(DT,world,stock,empty_frame)
	var blocked: Dictionary = plant.snapshot().units[0]
	_check(blocked.state=="blocked_output" and blocked.cycles==0 and blocked.stock==16,"industry refuses "+str(blocked))
	_check(_count(feed[0],SLUDGE) and _count(out[1],13) and _sum(feed[1],out[0])==amount,"industry leaves exact water and jam")
	_emit(out[1],0)
	plant.advance(DT,world,stock,empty_frame)
	var clear: Dictionary = plant.snapshot().units[0]
	var output := _quantity(out[0])
	_check(_regional(feed[1],out[0])==amount,"industry native region census matches before/after")
	_check(clear.cycles==(0 if amount<255 else 1) and clear.stock==(16 if amount<255 else 15),"industry safe clear state")
	_check(_sum(feed[1],out[0])==amount,"industry water quantity invariant after clearing")
	var record := {"kind":"industry","amount_before":amount,"initial_refusal":blocked.state,"clear_state":clear.state,"water_at_inlet":_quantity(feed[1]),"water_at_outlet":output,"net":_sum(feed[1],out[0])-amount,"cycles":clear.cycles,"stock":clear.stock}
	if amount<255:
		_check(clear.state=="partial_water" and _count(feed[0],SLUDGE) and _count(out[1],0),"partial stays waiting after jam removed")
		_fill(feed[1],255) # explicit authoring input, not inferred conservation
		plant.advance(DT,world,stock,empty_frame)
		var resumed: Dictionary = plant.snapshot().units[0]
		_check(resumed.cycles==1 and resumed.stock==15 and _quantity(out[0])==255 and _quantity(feed[1])==0 and _count(out[1],DUST),"industry full feed resumes exact single cycle")
		record["author_added"] = 255-amount
		record["after_explicit_full_feed"] = _quantity(out[0])
		record["resumed_cycles"] = resumed.cycles
	else:
		_check(clear.state=="processed" and _count(out[1],DUST) and _quantity(feed[1])==0,"industry full feed processed")
	print(JSON.stringify(record))
