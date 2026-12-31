extends "res://tests/test_industry_stock.gd"

const SIZE := Vector2i(256,256)


func _native(ticks: int) -> void:
	for i: int in ticks:
		if not world.simulation_tick():
			_check(false,"native step refused")
			return


func _preset(id: String, material: int, units: int) -> void:
	var config := _finite()
	if units: config.stock.start[str(material)] = units
	for preset: Dictionary in Heads.presets():
		if preset.id != id: continue
		config.heads[preset.base] = preset.values
		_start(Catalog.index_for(preset.base),config)
		_check(world.diagnostic_reset({"extent":SIZE,"workers":1}),"small native control")
		world.set_simulation_window_enabled(false)
		_masks()
		return
	_check(false,"unknown preset " + id)


func _shot(material: int, units: int) -> void:
	var result := _turn([_request()])
	_check(result.receipts[0].accepted and result.receipts[0].spent.get(material,0) == units \
		and result.actors[0].stock.amounts.get(material,-1) == 0, "authored stock spent on material " + str(material))


func _flood(x: int) -> void:
	world.diagnostic_fill_rect(Vector2i(x-1,101),Vector2i(3,1),1)
	_emit(Vector2i(x-1,100),1)
	_emit(Vector2i(x,100),3)


func _garden() -> void:
	_preset("bed",214,7)
	_shot(214,7)
	_check(world.material_at(118,97)==214 and world.material_at(118,103)==214,"seven-cell soil strip")
	_preset("moss",216,3)
	_shot(216,3)
	_flood(119)
	_native(48)
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	_check(int(bridge.inspect_material_lab_cell(world,Vector2i(120,100)).state_b)>0,"moss absorbs moisture")
	_preset("bud",236,1)
	_shot(236,1)
	world.diagnostic_fill_rect(Vector2i(114,101),Vector2i(6,1),214)
	_emit(Vector2i(114,100),1)
	_native(60)
	_check(world.material_at(116,99)==0,"dry Trellis Bud stays dormant")
	_emit(Vector2i(115,100),3)
	_native(140)
	_check(world.material_at(116,99)==236 and int(world.inspect_pressure_cell(Vector2i(116,99)).state_a)==1,
		"native stem grows one level over the watered root")
	# A grown segment would reset to a root if stocked as a fresh Bud.
	_switch(7)
	var row := _actor(7,0,Vector2(105.5,99.5))
	row.equipment_epoch = frame.actors[0].equipment_epoch
	frame.actors[0].merge(row,true)
	_masks()
	var result := _turn([_request()])
	_check(result.receipts[0].accepted and world.material_at(116,99)==236 and world.material_at(116,100)==0 \
		and result.actors[0].stock.amounts.get(236,0)==1,
		"spent living cells and stem segments cannot become fresh seed stock")


func _alarm() -> void:
	_preset("wire",146,5)
	_shot(146,5)
	_check(world.material_at(107,100) == 146,"Synaptech trace")
	_preset("lamp",231,1)
	_shot(231,1)
	_check(world.material_at(116,100)==231,"single Signal Lamp")
	_preset("sense",224,1)
	_shot(224,1)
	world.diagnostic_fill_rect(Vector2i(117,100),Vector2i(5,1),146)
	_emit(Vector2i(122,100),231)
	var peak := 0
	_native(40)
	_check(world.inspect_pressure_cell(Vector2i(122,100)).state_a==0,"dry wire stays dark")
	_flood(115)
	for i: int in 90:
		_native(1)
		peak = maxi(peak,int(world.inspect_pressure_cell(Vector2i(122,100)).state_a))
	_check(peak>0,"real liquid contact sends a native pulse through the wire to its lamp")


func _repairs() -> void:
	_preset("plug",233,1)
	_shot(233,1)
	var grain := Vector2i(-1,-1)
	for y: int in range(96,105):
		for x: int in range(105,121):
			if world.material_at(x,y)==233: grain = Vector2i(x,y)
	_check(grain.x>0,"real Swell Clay slot")
	if grain.x>0:
		world.diagnostic_fill_rect(grain + Vector2i.DOWN,Vector2i(3,1),1)
		_emit(grain + Vector2i(2,0),1)
		_emit(grain + Vector2i.RIGHT,3)
		_native(50)
		_check(world.material_at(grain.x,grain.y)==234,"wet clay expands into a plug")
	_preset("reclaim",233,0)
	_emit(Vector2i(110,100),233)
	_emit(Vector2i(110,101),234)
	var result := _turn([_request()])
	_check(world.material_at(110,101)==234 and result.actors[0].stock.amounts.get(233)==1,
		"only the dry powder can be recovered by vacuum")
	_preset("mortar",238,1)
	_emit(Vector2i(112,100),29)
	_shot(238,1)
	_flood(111)
	_native(12)
	_check(world.material_at(112,100)==238 and world.inspect_pressure_cell(Vector2i(112,100)).state_a==255,
		"wet mortar stays uncured")
	_emit(Vector2i(111,100),0)
	_native(420)
	_check(world.material_at(112,100)==31,"dry joint becomes real Concrete")


func _run() -> void:
	world = ClassDB.instantiate(&"CyberNativeCellWorld")
	_world_extent = SIZE
	_garden()
	_alarm()
	_repairs()
	print("INDUSTRY MATERIALS checks=",checks," failures=",failures)
	quit(1 if failures else 0)
