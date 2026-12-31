extends "res://tests/test_industry_heads.gd"

const Combat = preload("res://scripts/pressure_combat.gd")
const Start = preload("res://scripts/deckwalker_start.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
var tools: Dictionary


func _load(index: int) -> void:
	_start(index,tools)
	frame.targets = []


func _shot(owner: int = 0, turns: int = 34) -> Dictionary:
	var snap := _turn([_request("use",owner)])
	_check(snap.projectiles.size()==1 and snap.receipts[-1].accepted,"pressure launch")
	for i: int in turns:
		snap = _turn()
		if snap.projectiles.is_empty(): break
	return snap


func _unmounted() -> void:
	_load(17)
	frame.actors.append(_actor(12,1,Vector2(128.5,100.5),2))
	frame.actors.append(_actor(12,2,Vector2(142.5,100.5),3))
	_masks()
	frame.actors.pop_back()
	frame.targets.append({"actor_id":2,"generation":3,"first_proxy":3,"count":1})
	for invalid: Dictionary in [{"actor_id":0},{"generation":-1},{"first_proxy":2},
			{"first_proxy":1.0},{"count":0},{"count":4097},{"extra":true}]:
		var bad := frame.duplicate(true)
		bad.targets[0].merge(invalid,true)
		_check(not Runtime.frame_error(bad).is_empty(),"invalid target or duplicate proxy rejected")
	var hit := _shot(1)
	_check(hit.get("contacts",[]).size()==1 and hit.contacts[0].owner==1 and hit.contacts[0].target==2
		and hit.contacts[0].target_generation==3 and hit.contacts[0].target_body_id==3,
		"native policy projectile hits an unmounted craft using the exact generation")
	_check(hit.actors.size()==2 and Runtime.actor_row(frame,2).is_empty(),"target receives no equipment account")


func _capsules() -> void:
	for index: int in [17,20]:
		_load(index)
		frame.actors.append(_actor(12,1,Vector2(122.5,100.5),2))
		_masks()
		var snap := _shot()
		var material := int(Heads.entry(tools,index).material)
		var stock: Dictionary = snap.actors[0].stock
		var unit: int = stock.water_unit if material==3 else 1
		var cells := 0
		for y: int in range(90,111):
			for x: int in range(110,132):
				if world.material_at(x,y)==material: cells+=1
		_check(cells>0 and cells==snap.write_count_last and snap.hits_last.size()==1 and snap.hits_last[0].target==1,
			"incident face emits actual cargo on occupied contact")
		_check(stock.in_flight.is_empty() and stock.amounts[material]==(tools.stock.start[str(material)]-cells)*unit,
			"only actual cargo spent even on partial contact")
		_check(world.rigid_body_id_at(122,100)==2,"impact cannot consume the assembly")


func _cutter() -> void:
	_load(6)
	for x: int in range(114,121): _emit(Vector2i(x,100),31)
	var snap := _turn([_request()])
	_check(snap.write_count_last==5 and snap.receipts[0].beam.end.x==118.5 and world.material_at(119,100)==31,
		"laser stops at its exact work limit")
	_load(6)
	frame.actors.append(_actor(12,1,Vector2(114.5,100.5),2))
	_masks()
	_emit(Vector2i(125,100),31)
	snap = _turn([_request()])
	_check(snap.hits_last.is_empty() and not snap.receipts[0].accepted and snap.receipts[0].charge==100
		and snap.receipts[0].beam.end.x<115 and world.material_at(125,100)==31,
		"no damage, no cost and no tunnelling when a body intercepts the laser")
	_load(6)
	_emit(Vector2i(120,100),1)
	_emit(Vector2i(121,100),31)
	snap = _turn([_request()])
	_check(snap.receipts[0].beam.end.x==120.5 and snap.write_count_last==0,"protected wall ends the ray")


func _probes() -> void:
	_load(6)
	for items: Array in [[Vector2(2,2)],[Vector2i(-1,0)],[Vector2i(8192,0)]]:
		frame.probes = items
		_check(Runtime.frame_error(frame)=="probe_extent","malformed native probe")
	frame.probes = []
	frame.probes.resize(33)
	frame.probes.fill(Vector2i(90,90))
	_check(Runtime.frame_error(frame)=="probe_capacity","probe cap")
	frame.probes = [Vector2i(1024,80)]
	_check(runtime.advance(DT,world,frame,[],EXTENT)=="probe_extent","probe outside real extent")
	frame.probes = [Vector2i(109,100), Vector2i(120,100)]
	frame.erase("targets")
	_check(Runtime.frame_error(frame)=="probe_capacity","pressure probes require opt-in")
	frame.targets = []
	_emit(frame.probes[0],31)
	_emit(frame.probes[1],146)
	_emit(Vector2i(92,94),3)
	var before := _turn()
	var after := _turn([_request()])
	_check(before.pressure.cells==PackedInt32Array([31,146]) and before.pressure.around[0]==3
		and after.pressure.cells==PackedInt32Array([0,0]),"detached probe before and after actual accepted cut")


func _kinetic() -> void:
	for x: float in [117.5,145.5]:
		_load(12)
		frame.actors.append(_actor(12,1,Vector2(x,100.5),2))
		_masks()
		var snap := _shot()
		_check(snap.projectiles.is_empty() and snap.actors[0].stock.amounts[28]==tools.stock.start["28"]-1,
			"kinetic round spends a single Metal slot even on expiry")
		_check((snap.hits_last.size()==1 and snap.hits_last[0].damage==36) if x<120 else snap.hits_last.is_empty(),
			"bounded close-range kinetic hit, misses separated targets")


func _run() -> void:
	world = ClassDB.instantiate(&"CyberNativeCellWorld")
	var deck := Start.fresh(1)
	var actor := Setup.instance("acrobat",1,Vector2(120,130))
	Combat.equip(deck,actor)
	tools = deck.industry.tools
	_check(Kit.valid(deck.kit) and actor.control.usable_index==17 and
		Start.Industry.problem(deck.industry,EXTENT).is_empty() and tools.mode=="finite","valid Equipment Lab recipe")
	_check(Heads.canonical(JSON.parse_string(JSON.stringify(tools)))==tools,"editable combat settings round trip")
	_capsules()
	_cutter()
	_probes()
	_kinetic()
	_unmounted()
	print("PRESSURE COMBAT checks=",checks," failures=",failures)
	quit(1 if failures else 0)
