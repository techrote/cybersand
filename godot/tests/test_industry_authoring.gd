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
	return true
