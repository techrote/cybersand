extends "res://tests/test_deckwalker_input.gd"

const Maps = preload("res://scripts/workbench_exemplar_maps.gd")
const Layers = preload("res://scripts/depth/workbench_layer_document.gd")
const Shelf = preload("res://scripts/industry_library.gd")
const Orders = preload("res://scripts/workbench_work_orders.gd")


func exercise() -> bool:
	if not await until(paused_publication,"initial"): return false
	for id: String in ["industry","equipment-lab","deckwalker"]:
		var row := Maps.read(id)
		if not check(not row.has("error"),"map opens "+str(row.get("error",""))): return false
		var start := Maps.make(row,ui.session_policy())
		var why := Setup.validate(start.setup,false)
		if why.is_empty(): why = Layers.validate(start.document)
		if not check(why.is_empty(),id+" "+why):
			print("START_REFUSAL ",why)
			return false
		check(start.setup.deckwalker.has("industry")==(id!="deckwalker"),"opt in only")
		var decoded: Dictionary = JSON.parse_string(JSON.stringify(start.setup,"",true,true))
		check(Setup.validate(decoded,false).is_empty() and Setup.canonical_start(decoded)==start.setup,"exact reopen "+id)
	var shelf := Shelf.new()
	shelf.path = "user://test-shelf-%s.json" % Time.get_ticks_usec()
	for preset: Dictionary in Shelf.Heads.presets():
		check(shelf.store(preset.base,preset.values).is_empty(),"save copy "+preset.name)
	check(shelf.read() and shelf.rows.size()==Shelf.Heads.presets().size(),"reload all")
	check(not shelf.store("unknown",{}).is_empty(),"refuse unknown copy")
	for source: String in ["[]","{",Shelf.pack("stone_grinder",{"rays":2}),Shelf.pack("water_lance",{"cost":-1}), "a".repeat(4097)]:
		check(Shelf.parse(source).is_empty(),"reject invalid import")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(shelf.path))
	var orders := Orders.new()
	var u := {"kind":"stone_grinder","id":3,"generation":1,"cycles":2,"cell":[6,7],"packed_by":-1,"built":true}
	var item := {"body_id":2,"instance_id":"rig","equipment_epoch":7,"machines":{"units":[u],"tick":4,"held":false}}
	var area := Rect2(4,5,10,10)
	for i: int in 7:
		if i==1: u.cycles+=1
		if i==2: u.generation+=1
		if i==3: item.equipment_epoch+=1
		if i!=1: item.machines.tick+=1
		if i>=2 and i!=4: u.cycles+=1
		if i==6: area.position.x=70
		check(orders.device("produce",item,i,area).accepted==(i==5),"fresh installed batch %d" % i)
	for pair: Array in [["service","machine_repair","repaired"],["service","machine_place","placed"],["supply","machine_load","loaded"]]:
		orders.reset()
		for i: int in 9:
			var receipt := {"request_id":str(mini(i,7)), "accepted":i!=1, "consumed":i!=2,
				"equipment_epoch":item.equipment_epoch+int(i==3), "body_id":item.body_id,
				"operation":"machine_use" if i==4 else pair[1],
				"target":{"reason":"blocked" if i==5 else pair[2],"cell":Vector2i(8,6) if i==6 else Vector2i(72,6)}}
			item["last_receipt"] = receipt
			check(orders.device(pair[0],item,i,area).accepted==(i==7),"%s fresh regional receipt %d" % [pair[1],i])
	return await _retained_world()


func _retained_world() -> bool:
	var config := _fixture()
	config.deckwalker.industry = Start.Industry.fresh()
	config.deckwalker.kit.items = ["sand_scatter"]
	config.actors[0].control.usable_index = 0
	var profile: Dictionary = config.deckwalker.industry.tools
	profile.mode = "finite"
	profile.stock.start = {"2":12}
	var job := {"label":"Install","actor":1,"target":0,"region":[200,220,8,8],"action":"service"}
	config[Setup.ROUTE_EVENTS] = [job]
	for op: String in ["produce","supply","service"]:
		job.action = op
		job.actor = 1
		check(Setup.validate(config).is_empty(),op+" accepts runner")
		job.actor = 2
		check("Industry runner" in Setup.validate(config),op+" rejects a different driver")
		job.actor = 0
		check(Setup.validate(config).is_empty(),op+" accepts current pilot")
		var disabled := config.duplicate(true)
		disabled.deckwalker.erase("industry")
		check("Enable Industry" in Setup.validate(disabled),op+" protects a required start")
	config.erase(Setup.ROUTE_EVENTS)
	if not check(ui.apply(config),"ordinary Industry start"): return false
	if not await until(paused_publication,"enrolled"): return false
	if not check(ui.toggle_pause(),"play"): return false
	ui._set_view(Vector2(120,180),Vector2i(320,180))
	ui.set_camera(1)
	if not await advance("settled wrist",58): return false
	_press(KEY_Y,true)
	if not await advance("spend",9): return false
	_press(KEY_Y,false)
	if not await advance("release",4): return false
	print("SPENT ",_item().last_receipt)
	if not check(ui.toggle_pause(),"pause after spending"): return false
	if not await until(paused_publication,"settled on pause"): return false
	var remaining: int = _item().stock.amounts[2]
	var before := identity()
	check(remaining<12,"stock spent")
	check(not ui.apply(config,true) and "Use Again" in ui.message,"live stock blocks retained owner change")
	check(before==identity() and _item().stock.amounts[2]==remaining,"no new owner or refill")
	if not check(ui.restore_start(),"restore both cells and stock"): return false
	if not await until(paused_publication,"fresh"): return false
	config.actors.append(Setup.instance("acrobat",3,Vector2(710,266)))
	config.next_id = 4
	if not check(ui.apply(config,true),"cast edits before play / "+ui.message): return false
	if not await until(paused_publication,"new cast"): return false
	return check(ui.applied.actors.size()==3,"ordinary editing still available")
