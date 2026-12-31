extends "res://tests/test_industry_heads.gd"

const Liquids = preload("res://scripts/workbench_liquid_equipment.gd")


func _finite() -> Dictionary:
	var config := Heads.defaults()
	config.mode = "finite"
	config.stock.initial = 40
	return config


func _switch(index: int) -> void:
	frame.actors[0].equipment_epoch += 1
	frame.actors[0].usable_index = index
	for delay: int in 10: _turn()


func _validation() -> void:
	for change: Dictionary in [{"capacity":30},{"hold":0},{"charge":1},{"recharge":INF},{"start":{"01":1}},
			{"start":{"1":2}},{"start":{"2":257}},{"start":{"2":0.5}},{"start":{"3":-1}}]:
		var config := _finite()
		config.stock.merge(change,true)
		_check(not Heads.problem(config).is_empty(),"invalid starting allowance: " + str(change.keys()))
	var valid := _finite()
	valid.stock.start = {"2":4,"3":2}
	_check(Heads.canonical(JSON.parse_string(JSON.stringify(valid))) == valid,"stock survives authored JSON")


func _powder() -> void:
	var config := _finite()
	config.stock.hold = 2
	config.heads.powder_vacuum = {"filter":2,"collect":1}
	_start(8,config)
	for y: int in range(99,102): _emit(Vector2i(112,y),2)
	_emit(Vector2i(113,100),14)
	var result := _turn([_request()])
	_check(result.receipts[0].accepted and result.receipts[0].collected[2] == 2 \
		and result.actors[0].stock.amounts[2] == 2 and world.material_at(113,100) == 14, "collect two Sand, preserve Dust")
	var left := 0
	for y: int in range(99,102): left += int(world.material_at(112,y) == 2)
	_check(left == 1,"full bin leaves the excess in the native World")
	var supplied: Dictionary = result.actors[0].stock.duplicate(true)
	var charged: float = result.actors[0].charge
	_switch(0)
	result = _turn([_request()])
	_check(result.receipts[0].spent[2] == 2 and result.write_count_last == 2 \
		and result.actors[0].stock.amounts[2] == 0, "actual two-cell Sand fan spends only collected inventory")
	_check(supplied.amounts[2] == 2 and result.actors[0].charge < charged, "immutable previous readback and shared cost")
	_switch(0)
	charged = result.actors[0].charge
	result = _turn([_request()])
	_check(not result.receipts[0].accepted and result.receipts[0].reason == "empty_bin" and result.write_count_last == 0 \
		and result.actors[0].charge == charged,"no stock or power conjured by selection")
	config = _finite()
	config.heads.rotary_borer = {"collect":0}
	_start(7,config)
	_emit(Vector2i(112,100),13)
	result = _turn([_request()])
	_check(result.receipts[0].accepted and world.material_at(112,100)==0 and result.actors[0].stock.amounts.is_empty(),
		"explicit sink gives no stock")


func _repair_and_reload() -> void:
	var config := _finite()
	config.stock.start = {"27":1}
	config.heads.rotary_borer = {"filter":28,"collect":1}
	config.heads.line_cutter = {"filter":29,"replacement":28}
	_start(7,config)
	_emit(Vector2i(111,100),28)
	var result := _turn([_request()])
	_check(result.actors[0].stock.amounts[28] == 1 and world.material_at(111,100)==0, "recover one Metal")
	var before: float = result.actors[0].charge
	result = _turn([_request("refill")])
	_check(result.receipts[0].accepted and result.actors[0].charge == before + 25 and result.actors[0].stock.amounts[27]==0,
		"one real Coal slot charges battery")
	result = _turn([_request("refill")])
	_check(not result.receipts[0].accepted and result.actors[0].charge == before + 25,"no duplicate refill")
	_switch(6)
	_emit(Vector2i(111,100),29)
	_emit(Vector2i(112,100),29)
	result = _turn([_request()])
	_check(result.actors[0].stock.amounts[28]==0 and result.write_count_last == 1 \
		and world.material_at(111,100)==28 and world.material_at(112,100)==29, "one Metal repairs only one Rust")
	var stale := _finite()
	stale.stock.start = {"28":50}
	frame.actors[0].industry = {"tools":stale,"machines":Layout.fresh()}
	_check(runtime.advance(DT,world,frame,[],EXTENT,null,true) == "industry_changed" \
		and runtime.snapshot().actors[0].stock.amounts[28] == 0, "same epoch cannot smuggle in a reconfigured store")


func _water() -> void:
	var config := _finite()
	config.heads.liquid_drain = {"filter":3,"limit":2}
	_start(9,config)
	_emit(Vector2i(110,100),3)
	var before := int(world.water_experiment_observation(Vector2i(100,96),Vector2i(20,8)).water_integer)
	var result := _turn([_request()])
	var raw: int = result.actors[0].stock.amounts[3]
	_check(raw == before and before > 0 and world.material_at(110,100) == 0,"drain stores exact native water")
	var pipe := Liquids.new()
	var nozzle := Liquids.empty_config()
	nozzle.nozzle = [90,100,0.0,1.0,1]
	pipe.command(world,{"command":"configure","serial":1,"config":nozzle},EXTENT)
	_emit(Vector2i(91,100),13)
	result = _turn([_request("deposit")],pipe)
	_check(result.receipts[0].reason == "blocked_nozzle" and pipe.receipt().pipe.stock == 0 and result.actors[0].stock.amounts[3]==raw,
		"cannot transfer inventory through a solid wall")
	_emit(Vector2i(91,100),0)
	result = _turn([_request("deposit")],pipe)
	_check(result.receipts[0].accepted and pipe.receipt().pipe.stock == raw and result.actors[0].stock.amounts[3]==0,
		"move native Water into accessible reservoir")
	result = _turn([_request("deposit")],pipe)
	_check(not result.receipts[0].accepted and pipe.receipt().pipe.stock == raw,"empty pack cannot refill a second time")
	result = _turn([_request("refill")],pipe)
	_check(result.receipts[0].accepted and pipe.receipt().pipe.stock==0 and result.actors[0].stock.amounts[3]==raw,
		"draw the same quantity back")
	_switch(1)
	result = _turn([_request()])
	var restored := int(world.water_experiment_observation(Vector2i(100,96),Vector2i(20,8)).water_integer)
	_check(restored == raw and result.actors[0].stock.amounts[3]==0,"Water Lance returns exactly the recovered quantity")


func _projectile_cargo() -> void:
	var config := _finite()
	config.stock.start = {"3":2}
	config.heads.water_capsule = {"radius":1,"gravity":0,"cooldown":0.04}
	_start(17,config)
	world.diagnostic_fill_rect(Vector2i(124,96),Vector2i(1,9),13)
	var result := _turn([_request()])
	var unit: int = result.actors[0].stock.water_unit
	_check(result.actors[0].stock.in_flight.get(3) == 2 * unit and result.actors[0].stock.amounts.get(3) == 0,
		"pack exactly two cells of Water into the live capsule")
	for i: int in 3: result = _turn()
	result = _turn([_request()])
	_check(result.receipts[0].reason == "empty_ammo" and result.projectiles.size() == 1,
		"cannot launch twice on one reserve")
	for i: int in 12: result = _turn()
	var raw := int(world.water_experiment_observation(Vector2i(120,96),Vector2i(8,9)).water_integer)
	_check(raw == 2 * unit and result.actors[0].stock.in_flight.is_empty() and result.actors[0].stock.amounts[3] == 0,
		"pod spends only actual native writes on contact")
	config.heads.water_capsule.ttl = 0.2
	_start(17,config)
	result = _turn([_request()])
	for i: int in 14: result = _turn()
	_check(result.projectiles.is_empty() and result.actors[0].stock.amounts[3] == 2 * unit and result.actors[0].stock.in_flight.is_empty(),
		"expired pod releases only its own reserved contents")
	config.stock.start = {"28":1}
	_start(12,config)
	result = _turn([_request()])
	_check(result.receipts[0].spent.get(28) == 1 and result.actors[0].stock.amounts.get(28) == 0,
		"non-cargo launch consumes one Metal")
	config.stock.materials = false
	_start(12,config)
	result = _turn([_request()])
	_check(result.receipts[0].accepted and result.actors[0].stock.amounts[28] == 1 and result.actors[0].charge < 40,
		"unrestricted ammunition still costs charge")
	config.stock.charge = false
	config.stock.materials = true
	_start(12,config)
	result = _turn([_request()])
	_check(result.receipts[0].accepted and result.actors[0].stock.amounts[28] == 0 and result.actors[0].charge == 100,
		"unrestricted power still costs ammunition")


func _pressure() -> void:
	var config := _finite()
	config.heads.liquid_drain = {"filter":3,"limit":2}
	_start(9,config)
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var policy: PackedInt32Array = bridge.default_liquid_policy()
	policy[21] = 3 # The native LCB Water assignment selects PressureFlow.
	_check(world.diagnostic_reset({"workers":1,"liquid_policy":policy}), "pressure test owner")
	world.set_simulation_window_enabled(false)
	frame.actors[0].industry.tools.heads.liquid_drain.radius = 1
	# Same pressure-producing 400-cell column as the retained-edit control.
	world.diagnostic_fill_rect(Vector2i(110,1),Vector2i(1,400),3)
	world.diagnostic_fill_rect(Vector2i(109,400),Vector2i.ONE,1)
	world.diagnostic_fill_rect(Vector2i(112,400),Vector2i.ONE,1)
	world.diagnostic_fill_rect(Vector2i(109,401),Vector2i(4,1),1)
	world.diagnostic_fill_rect(Vector2i(111,400),Vector2i.ONE,3)
	_check(world.simulation_tick(), "native pressure turn")
	var row := _actor(9,0,Vector2(111.5,390.5))
	row.direction = Vector2.DOWN
	row.muzzle = row.position + Vector2.DOWN * 4.0
	frame.actors[0].merge(row,true)
	_masks()
	# Approach from the open side and strip the newly spread film first.
	var result := _turn([_request()])
	var initial: int = result.actors[0].stock.amounts.get(3,0)
	_check(initial > result.actors[0].stock.water_unit and initial < 2 * result.actors[0].stock.water_unit,
		"recover one full and one partial native Water cell")
	for i: int in 8: result = _turn()
	var before: Dictionary = world.water_experiment_observation(Vector2i(104,393),Vector2i(12,14))
	result = _turn([_request()])
	var after: Dictionary = world.water_experiment_observation(Vector2i(104,393),Vector2i(12,14))
	var stored: int = result.actors[0].stock.amounts.get(3,0) - initial
	_check(stored > 0 and before.water_overfill > after.water_overfill and stored == before.water_integer - after.water_integer,
		"drain accounts visible pressure Water and overfill " + str([stored,before.water_overfill,after.water_overfill]))
	_check(stored != result.write_count_last * result.actors[0].stock.water_unit,
		"preserve the measured quantity instead of assuming full slots")
	print("INDUSTRY PRESSURE inventory=",stored," cells=",result.write_count_last," overfill=",before.water_overfill-after.water_overfill)


func _run() -> void:
	world = ClassDB.instantiate(&"CyberNativeCellWorld")
	_validation()
	_powder()
	_repair_and_reload()
	_water()
	_projectile_cargo()
	_pressure()
	print("INDUSTRY STOCK checks=",checks," failures=",failures)
	quit(1 if failures else 0)
