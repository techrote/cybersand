extends "res://tests/test_physical_usables_runtime.gd"

const Heads = preload("res://scripts/industry_heads.gd")
const Preview = preload("res://scripts/industry_preview.gd")
const Editor = preload("res://scripts/industry_editor.gd")
const Overlay = preload("res://scripts/industry_overlay.gd")
const Layout = preload("res://scripts/industry_machine_layout.gd")
const Session = preload("res://scripts/physical_actor_session.gd")
const Kit = preload("res://scripts/deckwalker_kit.gd")
const Equipment = preload("res://scripts/physical_usable_equipment.gd")
const DT := 1.0 / 60.0
const EXTENT := Vector2i(1024,1024)
var _world_extent := EXTENT


# Exercise the retained physical suite with the Industry owner present.
# All 32 base operations, ports and projectile state machines must agree.
func _reset(index: int) -> void:
	var config := Heads.defaults()
	config.mode = "legacy"
	_start(index,config)


func _start(index: int, tools: Dictionary, machines: Dictionary = Layout.fresh()) -> void:
	super._reset(index)
	var row: Dictionary = frame.actors[0]
	row.rack = true
	row.machine_kind = "stone_grinder"
	row.industry = {"tools":tools.duplicate(true),"machines":machines.duplicate(true)}
	_check(Runtime.frame_error(frame).is_empty(),"valid industry frame")


func _turn(requests: Array = [], devices = null) -> Dictionary:
	frame.tick += 1
	var error: String = runtime.advance(DT,world,frame,requests,_world_extent,devices,true)
	_check(error.is_empty(),"joined turn " + error)
	frame.actors[0].erase("industry")
	return runtime.snapshot()


func _schema() -> void:
	var standard := Heads.defaults()
	_check(standard.mode == "creative" and Heads.problem(standard).is_empty(), "free play by default")
	for index: int in Catalog.count():
		var base := str(Catalog.USABLE_IDS[index])
		var row := {}
		for field: Dictionary in Heads.fields(base):
			row[field.key] = Heads.value(standard,base,field.key)
		var edited := standard.duplicate(true)
		edited.heads[base] = row
		var reopened: Dictionary = JSON.parse_string(JSON.stringify(edited))
		_check(Heads.problem(reopened).is_empty() and Heads.entry(Heads.canonical(reopened),index) == Heads.entry(standard,index),
			"all effective fields survive save " + base)
		var original := Catalog.entry(index)
		_check(Heads.entry(standard,index).id == original.id and Heads.entry(standard,index).operation == original.operation,
			"stable identity and operation " + base)
	for preset: Dictionary in Heads.presets():
		var edited := standard.duplicate(true)
		edited.heads[preset.base] = preset.values
		_check(Heads.problem(edited).is_empty() and Heads.entry(edited,Catalog.index_for(preset.base)).name == preset.name,
			"selectable preset " + preset.id)
	for bad: Dictionary in [{"version":2},{"mode":"more"},{"extra":"unknown"},{"heads":{"unknown":{}}},
			{"heads":{"water_lance":{"name":"\na"}}},{"heads":{"water_lance":{"cost":NAN}}},
			{"heads":{"line_cutter":{"filter":29,"replacement":29}}},{"heads":{"rotary_borer":{"filter":99}}},{"heads":{"water_lance":{"speed":1}}},
			{"heads":{"powder_vacuum":{"filter":3}}},{"heads":{"water_lance":{"limit":5.2}}},
			{"heads":{"sand_scatter":{"steps":1,"stride":3}}},{"heads":{"timer_airburst":{"fuse":3,"ttl":2}}}]:
		var edited := standard.duplicate(true)
		edited.merge(bad,true)
		_check(not Heads.problem(edited).is_empty(), "reject malformed setting " + str(bad.keys()))
	_check(Equipment.normalized_action({"instance_id":"foo","equipment_epoch":1,"usable_index":2,"machine_kind":"fake"}).is_empty(),
		"unknown machine kind refused")


func _display() -> void:
	var tools := Heads.defaults()
	_check(Preview.ray_angle({"rays":1,"spread":0.9},0)==0.0 and
		Preview.samples(Heads.entry(tools,4))==PackedInt32Array([2,4]),"single straight ray and sparse fan samples")
	for shape: int in 3:
		tools.heads.brick_stamper = {"shape":shape,"range":20}
		_start(3,tools)
		var command := _request()
		command.power = 0.1
		var report := _turn([command])
		var reach := Preview.reach_cells(Heads.entry(tools,3),command.power)
		var center := Vector2i((Vector2(frame.actors[0].muzzle)+Vector2.RIGHT*reach).floor())
		var offsets := Preview.stamp_offsets(shape)
		var matches: bool = report.write_count_last==offsets.size()
		for offset: Vector2i in offsets:
			var cell := center+offset
			matches = matches and world.material_at(cell.x,cell.y)==57
		_check(matches,"low-power stamp preview matches native cells, shape %d" % shape)
	_check(Preview.stamp_offsets(3)==Preview.stamp_offsets(2),"patch candidates span the block")
	_start(12,tools)
	var shot := _request()
	shot.power = 0.1
	var launch := _turn([shot])
	_check(launch.projectiles.size()==1 and is_equal_approx(launch.projectiles[0].velocity.x,
		Preview.launch_speed(Heads.entry(tools,12),shot.power)),"low-power preview matches launch")

	tools.mode = "finite"
	var editor := Editor.new()
	var resources := VBoxContainer.new()
	root.add_child(editor)
	root.add_child(resources)
	editor.mount_resources(resources)
	editor.tools = tools.duplicate(true)
	editor.choose(1)
	editor._edit(16,"material")
	editor._edit(5.5,"cost")
	var hint := editor._items.get_item_tooltip(1)
	_check("Oil" in hint and "5.50 charge" in hint and "Water deposition" not in editor._tip.text,
		"head list and detail refresh after editing")
	editor._stock_edit(false,"charge")
	editor._stock_edit(false,"materials")
	_check("Free" in editor._items.get_item_tooltip(1) and "no charge" in editor._rate.text and
		"Oil unlimited" in editor._rate.text,"lab reports independently waived costs")
	editor.free()
	resources.free()

	var stock := {"mode":"finite","materials":true,"amounts":{3:254},"water_unit":255}
	_check(Overlay.supply_label(stock,Heads.entry(tools,1))=="Water 0.996","partial water cannot read as one usable slot")
	_check(Overlay.supply_label(stock,Heads.entry(tools,7))=="Collect" and
		Overlay.supply_label(stock,Heads.entry(tools,6))=="Finite" and
		Overlay.supply_label(stock,Heads.entry(tools,22))=="Finite","no phantom metal on non-spending heads")
	stock.materials = false
	tools.heads.liquid_drain = {"filter":3}
	_check(Overlay.supply_label(stock,Heads.entry(tools,1))=="Water unlimited" and
		Overlay.supply_label(stock,Heads.entry(tools,9))=="Water 0.996","unlimited deposition retains actual collection readback")
	tools.heads.liquid_drain.collect = 0
	_check(Overlay.supply_label(stock,Heads.entry(tools,9))=="Sink","sink identified explicitly")


func _tools() -> void:
	var config := Heads.defaults()
	config.heads.water_lance = {"name":"Short Oil feed","range":5,"limit":2,"material":16,"cooldown":0.5}
	_check(Heads.entry(config,1).color == Color.hex(Heads.Palette.BASE_RGBA8[16]) and
		Heads.entry(Heads.defaults(),1).color == Catalog.entry(1).color, "custom material cue and original identity")
	_start(1,config)
	var result := _turn([_request()])
	_check(result.write_count_last == 2 and result.receipts[0].accepted and world.material_at(105,100) == 16,
		"real Oil, controlled width and rate")
	_check(result.receipts[0].charge == 100.0 and result.receipts[0].cooldown == 0.5,"free play retains actual cooldown")
	result = _turn([_request()])
	_check(not result.receipts[0].accepted and result.receipts[0].reason == "cooldown","repeated trigger refused")
	for sample: Array in [[0,5],[1,5],[2,9]]:
		config = Heads.defaults()
		config.heads.brick_stamper = {"shape":sample[0],"range":12}
		_start(3,config)
		result = _turn([_request()])
		_check(result.write_count_last == sample[1],"stamp footprint")
	config = Heads.defaults()
	config.heads.line_cutter = {"filter":29,"replacement":28,"range":20}
	_start(6,config)
	_emit(Vector2i(111,100),29)
	_emit(Vector2i(112,100),13)
	result = _turn([_request()])
	_check(result.write_count_last == 1 and world.material_at(111,100) == 28 and world.material_at(112,100) == 13,
		"repair only the selected material")
	config = Heads.defaults()
	config.mode = "legacy"
	_start(7,config)
	_emit(Vector2i(110,100),13)
	result = _turn([_request()])
	_check(result.receipts[0].charge < 100.0 and result.actors[0].stock.amounts.is_empty(),
		"legacy default borer remains destructive")


func _payloads() -> void:
	var config := Heads.defaults()
	config.heads.timer_airburst = {"children":3,"fuse":0.05,"speed":240.0,"gravity":12.0}
	_start(16,config)
	var result := _turn([_request()])
	_check(result.projectiles.size() == 1 and is_equal_approx(result.projectiles[0].velocity.x,240.0),"launch speed")
	for _tick: int in 4: result = _turn()
	_check(result.projectiles.size() == 3 and result.projectiles[0].usable_index == 12, "configured timed airburst")
	config = Heads.defaults()
	config.heads.impact_slug = {"damage":34,"speed":300}
	_start(12,config)
	frame.actors.append(_actor(1,1,Vector2(112.5,100.5),2))
	_masks()
	result = _turn([_request()])
	for _tick: int in 3:
		result = _turn()
		if not result.hits_last.is_empty(): break
	_check(result.hits_last.size() == 1 and result.hits_last[0].target == 1 \
		and result.hits_last[0].target_body_id == 2 and result.hits_last[0].damage == 34,
		"direct hit on a foreign native body publishes bounded damage")


func _hit_capacity() -> void:
	var config := Heads.defaults()
	config.heads.impact_slug = {"damage":17}
	_start(12,config)
	frame.actors.append(_actor(1,1,Vector2(112.5,100.5),2))
	frame.actors.append(_actor(12,2,Vector2(140.5,100.5),3))
	frame.actors.append(_actor(1,3,Vector2(152.5,100.5),4))
	_masks()
	var result := _turn([_request(),_request("use",2)])
	_check(result.projectiles.size() == 2, "one real shot per actor")
	runtime._engine._hit_limit = 1
	for i: int in 4:
		result = _turn()
		if not result.hits_last.is_empty(): break
	_check(result.projectiles.is_empty() and result.hits_last.size() == 1 and result.hits_last[0].target == 1 \
		and result.hits_last[0].target_body_id == 2 and result.hits_last[0].owner == 0 and result.hits_last[0].damage == 17,
		"a second physical hit cannot overwrite a full receipt buffer")


func _processors() -> void:
	for mode: String in ["finite","creative"]:
		var config := Heads.defaults()
		config.mode = mode
		config.heads.stone_grinder = {"stock":1,"period":0.1,"lifetime":2}
		_start(22,config)
		_device_frame()
		_emit(_ports(false)[0],13)
		_emit(_ports(true)[0],1)
		_turn([_request("deploy")])
		var result := _turn()
		_check(result.objects[0].cycles == 0 and world.material_at(_ports(false)[0].x,_ports(false)[0].y) == 13,
			"blocked output does not consume")
		_emit(_ports(true)[0],0)
		result = _turn()
		_check(result.objects[0].cycles == 1 and result.objects[0].cooldown == 0.1, "configured processor period")
		_emit(_ports(false)[0],13)
		_emit(_ports(true)[0],0)
		for _tick: int in 8: result = _turn()
		_check(result.objects[0].cycles == (1 if mode == "finite" else 2),"processor wear switch " + mode)


func _owner_protocol() -> void:
	_reset(1)
	var owner := Node2D.new()
	root.add_child(owner)
	var session := Session.new()
	owner.add_child(session)
	var config := Heads.defaults()
	config.mode = "finite"
	config.stock.initial = 55
	config.stock.start = {"28":15}
	config.heads.water_lance = {"name":"River pump","aim_speed":1.5,"cooldown":0.45}
	var kit := {"items":["water_lance","rotary_borer"],"power":0.6}
	var industry := {"tools":config,"machines":Layout.fresh()}
	_check(session.configure([{"model":&"acrobat","producer":&"policy","position":Vector2(110,102),
		"usable_index":1}],owner.get_world_2d().space,1),"live physical rig")
	if not session.active():
		owner.free()
		return
	_check(Kit.configure(session,0,kit,industry),"bind custom head to original equipment")
	var old: Dictionary = session.observation(0).equipment
	_check(old.name == "River pump" and old.charge == 55,"applied name and battery before worker acknowledgement")
	_check(session.submit_local(0,{"equipment":{"machine_place":true,"machine_kind":"hopper"}},&"policy",18),
		"policy uses normal actor envelope")
	session.advance(DT)
	frame = session.equipment_frame()
	var requests := session.drain_equipment_requests()
	_check(frame.actors[0].has("industry") and frame.actors[0].machine_kind == "hopper" and requests.size() == 1,
		"first flight carries start once and a request")
	_masks()
	var result := _turn(requests)
	_check(result.receipts[0].reason == "no_clear_support" and not result.receipts[0].accepted,
		"unsupported machine denied by actual native owner")
	_check(session.accept_equipment_feedback(result) == 1 and session.accept_equipment_feedback(result) == 0,
		"no duplicate equipment feedback")
	var observed: Dictionary = session.observation(0).equipment
	_check(observed.stock.amounts[28] == 15 and observed.machines.units.is_empty() and not observed.pending,
		"same stock and machine snapshot reach the actor through the refusal")
	_check(not session.equipment_frame().actors[0].has("industry"),"boot config no longer copied after acknowledgement")
	session._equipment[0].damage(25)
	_check(session.observation(0).equipment.jam > 0.0 and not session.observation(0).equipment.ready,
		"hard impact jams the mounted head")
	_check(session.submit_local(0,{"equipment":{"trigger":true}},&"policy",18),"jammed actor retains normal control")
	session.advance(DT)
	_check(session.drain_equipment_requests().is_empty() and session.observation(0).equipment.last_result=="impact_jam",
		"jam prevents unintended activation")
	for tick: int in 65: session.advance(DT)
	_check(session.observation(0).equipment.jam == 0.0,"jam clears after bounded active time")
	session.close()
	owner.free()


func _run() -> void:
	world = ClassDB.instantiate(&"CyberNativeCellWorld")
	_schema()
	_display()
	_all_catalogue_native()
	_payload_lifecycle()
	_tools()
	_payloads()
	_hit_capacity()
	_processors()
	_owner_protocol()
	print("INDUSTRY HEADS checks=",checks," failures=",failures)
	quit(1 if failures else 0)
