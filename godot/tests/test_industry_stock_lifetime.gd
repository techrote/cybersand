extends "res://tests/test_industry_stock.gd"


func _enrolment() -> void:
	var config := _finite()
	config.stock.start = {"27":2,"3":1}
	_start(1,config)
	var enrolled: Dictionary = frame.actors[0].industry.duplicate(true)
	var command := _request("refill")
	var result := _turn([command])
	_check(result.actors[0].charge == 65 and result.actors[0].stock.amounts[27] == 1,"initial Coal withdrawal")
	frame.actors[0].industry = enrolled
	result = _turn([command])
	_check(result.receipts[0].reason=="sequence" and result.actors[0].charge==65 and result.actors[0].stock.amounts[27]==1,
		"late bootstrap and duplicate token cannot refill a second time")
	var rejected := frame.duplicate(true)
	rejected.actors[0].erase("machine_kind")
	_check(runtime.advance(DT,world,rejected,[],EXTENT,null,true)=="industry_missing","runner cannot lose enrollment in flight")
	rejected = frame.duplicate(true)
	rejected.actors[0].usable_index = 2
	_check(runtime.advance(DT,world,rejected,[],EXTENT,null,true)=="stale_selection","changing heads needs a new equipment epoch")
	frame.actors[0].generation = 2
	frame.actors[0].equipment_epoch = 3
	frame.actors[0].usable_index = 2
	result = _turn()
	_check(result.actors[0].charge == 65 and result.actors[0].stock.amounts[27] == 1,"new pilot and head preserve the account")
	var idle := frame.duplicate(true)
	idle.suspended = true
	idle.actors = []
	_check(runtime.advance(DT,world,idle,[],EXTENT,null,true).is_empty(),"inactive frame without any mounted actors")
	for issue: String in ["instance_id","industry_mount","stale_generation","stale_selection"]:
		rejected = frame.duplicate(true)
		var row: Dictionary = rejected.actors[0]
		match issue:
			"instance_id": row.instance_id = "another-owner"
			"industry_mount":
				row.body_id += 1
				row.parts[0].body_id = row.body_id
			"stale_generation": row.generation = 1
			"stale_selection": row.usable_index = 5
		_check(runtime.advance(DT,world,rejected,[],EXTENT,null,true)==issue,"suspension retains binding " + issue)
	result = _turn()
	_check(result.actors[0].stock.amounts[27]==1 and result.actors[0].charge==65,"refusal does not spend another resource")


func _reservoir() -> void:
	var config := _finite()
	config.stock.hold = 1
	config.stock.start = {"27":1}
	_start(-1,config)
	frame.actors[0].state = "none"
	var pipe := Liquids.new()
	var nozzle := Liquids.empty_config()
	nozzle.nozzle = [88,100,0.0,1.0,1]
	nozzle.supply = 2
	nozzle.pipe_capacity = 2
	pipe.command(world,{"command":"configure","serial":1,"config":nozzle},EXTENT)
	pipe.command(world,{"command":"nozzle","serial":1,"on":true},EXTENT)
	var raw: int = pipe.receipt().water_unit
	frame.suspended = true
	_turn([],pipe)
	_check(pipe.receipt().ticks == 0 and pipe.receipt().pipe.stock == 2*raw,"suspended joined frame cannot run the nozzle")
	pipe.command(world,{"command":"nozzle","serial":1,"on":false},EXTENT)
	frame.suspended = false
	_emit(Vector2i(88,100),13)
	var result := _turn([_request("refill")],pipe)
	_check(result.receipts[0].reason == "blocked_nozzle" and result.actors[0].stock.amounts[27]==1 and pipe.receipt().pipe.stock==2*raw,
		"buried outlet refuses transfer without silently burning Coal")
	_emit(Vector2i(88,100),0)
	result = _turn([_request("refill")],pipe)
	_check(result.actors[0].stock.amounts[3] == raw and pipe.receipt().pipe.actor_out == raw and pipe.receipt().pipe.stock == raw,
		"bare mount draws only what fits")
	result = _turn([_request("refill")],pipe)
	_check(not result.receipts[0].accepted and result.actors[0].stock.amounts[27]==1 and pipe.receipt().pipe.stock==raw,
		"full Water bin preserves both Coal and reservoir")
	result = _turn([_request("deposit")],pipe)
	_check(result.actors[0].stock.amounts[3]==0 and pipe.receipt().pipe.stock==2*raw and pipe.receipt().pipe.actor_in==raw,
		"transfer back preserves exact native reservoir balance")


func _hopper() -> void:
	var config := _finite()
	config.stock.start = {"2":2,"28":1}
	var plan := Layout.fresh()
	plan.units.append(Layout.unit(1,"hopper",Vector2i(83,101),{"flow":"in","enabled":false,"capacity":1}))
	plan.next_id = 2
	_start(-1,config,plan)
	frame.actors[0].state = "none"
	frame.actors[0].machine_kind = "hopper"
	frame.actors[0].direction = Vector2.LEFT
	world.diagnostic_fill_rect(Vector2i(68,103),Vector2i(26,1),58)
	var result := _turn([_request("machine_load")])
	_check(result.receipts[0].accepted and result.actors[0].stock.amounts[2]==1 and result.machines.units[0].stored==1,
		"load from empty rack with real stock")
	result = _turn([_request("machine_load")])
	_check(result.receipts[0].reason=="full" and result.actors[0].stock.amounts[2]==1,"full hopper cannot consume another slot")
	_emit(Vector2i(83,101),0)
	for operation: String in ["machine_unload","machine_recover","interact"]:
		result = _turn([_request(operation)])
		_check(not result.receipts[0].accepted and result.machines.units[0].stored==1 and result.actors[0].stock.amounts[2]==1,
			"damaged frame keeps its contents and refuses "+operation)
	result = _turn([_request("machine_repair")])
	_check(result.receipts[0].accepted and result.actors[0].stock.amounts[28]==0 and world.material_at(83,101)==28,
		"one Metal repairs one lost cell")
	result = _turn([_request("machine_recover")])
	_check(result.receipts[0].accepted and result.machines.units[0].packed_by==0,"recover the same loaded hopper")
	result = _turn([_request("machine_place")])
	_check(result.receipts[0].accepted and result.machines.units.size()==1 and result.machines.units[0].id==1
		and result.machines.units[0].stored==1 and result.actors[0].stock.amounts[28]==0,"reuse the same hopper with no Metal available")
	result = _turn([_request("machine_unload")])
	_check(result.receipts[0].accepted and result.machines.units[0].stored==0 and result.actors[0].stock.amounts[2]==2,
		"one batch available after unpacking")
	result = _turn([_request("machine_unload")])
	_check(not result.receipts[0].accepted and result.actors[0].stock.amounts[2]==2,"empty hopper cannot mint new stock")


func _bare_mount() -> void:
	_reset(-1)
	var owner := Node2D.new()
	root.add_child(owner)
	var session := Session.new()
	owner.add_child(session)
	var config := _finite()
	config.stock.start = {"27":1}
	var industry := {"tools":config,"machines":Layout.fresh()}
	var rack := {"items":[],"power":0.7}
	_check(session.configure([{"model":&"acrobat","producer":&"policy","position":Vector2(110,102),
		"usable_index":-1}],owner.get_world_2d().space,1),"real rig with no selected head")
	if not session.active():
		owner.free()
		return
	_check(Kit.configure(session,0,rack,industry),"allow an empty rack to use machine controls")
	_check(session.submit_local(0,{"equipment":{"refill":true,"machine_kind":"hopper"}},&"policy",18),
		"Coal refill via legitimate empty mount")
	session.advance(DT)
	var requests := session.drain_equipment_requests()
	_check(requests.size()==1 and requests[0].usable_index==-1,"one hand action with no selected head")
	_check(session.submit_local(0,{"equipment":{"machine_kind":"stone_grinder"}},&"policy",18),"change build intent while request pending")
	session.advance(DT)
	frame = session.equipment_frame()
	_check(frame.actors[0].machine_kind=="hopper","a pending local operation holds its selected machine kind")
	_masks()
	var result := _turn(requests)
	_check(session.accept_equipment_feedback(result)==1,"fresh owner applies the local receipt once")
	var observed: Dictionary = session.observation(0).equipment
	_check(observed.charge==65 and observed.stock.amounts[27]==0 and observed.state=="none" and not observed.pending,
		"empty rack receives stock readback without creating a head")
	_check(Kit.configure(session,0,rack,industry) and session.observation(0).equipment.stock.amounts[27]==0,
		"applying the same rack to a running session preserves depletion")
	_check(session.submit_local(0,{"equipment":{"trigger":true}},&"policy",18),"empty trigger edge")
	session.advance(DT)
	_check(session.drain_equipment_requests().is_empty() and session.observation(0).equipment.last_result=="empty_rack",
		"empty rack refuses firing")
	session.close()
	owner.free()


func _damp() -> void:
	var config := _finite()
	config.heads.powder_vacuum = {"filter":2}
	_start(8,config)
	_check(world.set_sand_wetting_enabled(true),"native wetting enabled")
	world.set_simulation_window_enabled(false)
	world.diagnostic_fill_rect(Vector2i(107,101),Vector2i(7,1),1)
	_emit(Vector2i(109,100),2)
	_emit(Vector2i(110,100),3)
	_emit(Vector2i(111,100),1)
	for i: int in 12:
		if not world.simulation_tick():
			_check(false,"native powder wetting turn")
			return
	var wet: int = world.inspect_pressure_cell(Vector2i(109,100)).state_a
	var result := _turn([_request()])
	_check((wet & 255)>0 and result.receipts[0].reason=="damp_powder" and result.actors[0].stock.amounts.is_empty()
		and world.material_at(109,100)==2 and world.inspect_pressure_cell(Vector2i(109,100)).state_a==wet,
		"collection cannot silently dry damp Sand")


func _water_recipe() -> void:
	var config := _finite()
	_start(28,config)
	_device_frame()
	var inlet := _ports(false)
	var outlet := _ports(true)
	_emit(inlet[0],32)
	world.water_experiment_fill_rect(inlet[1],Vector2i.ONE,127,0)
	var result := _turn([_request("deploy")])
	result = _turn()
	_check(result.objects[0].status=="partial_water" and result.objects[0].cycles==0 and world.material_at(inlet[0].x,inlet[0].y)==32
		and world.inspect_pressure_cell(inlet[1]).state_a==127 and world.material_at(outlet[0].x,outlet[0].y)==0,
		"a partial Water slot cannot multiply or consume its paired Sludge")
	_emit(inlet[1],0)
	_emit(inlet[1],3)
	result = _turn()
	_check(result.objects[0].cycles==1 and world.material_at(outlet[0].x,outlet[0].y)==3
		and world.material_at(outlet[1].x,outlet[1].y)==14, "whole Water permits the real Sludge Scrubber recipe")


func _sealed() -> void:
	var config := _finite()
	config.stock.devices = false
	config.heads.firewarden = {"stock":1,"period":0.05,"lifetime":1}
	_start(31,config)
	_device_frame()
	_turn([_request("deploy")])
	var result := {}
	var paused := frame.duplicate(true)
	paused.actors.clear()
	paused.devices.clear()
	paused.suspended = true
	_check(runtime.advance(DT,world,paused,[],EXTENT,null,true).is_empty() and runtime.snapshot().objects.size()==1,
		"suspension without actor rows cannot retire a mounted processor")
	for i: int in 65: result = _turn()
	_check(result.objects[0].stock==1 and result.objects[0].status=="waiting-condition","unlimited lifetime does not spend sealed Water")
	_emit(Vector2i(104,101),6)
	result = _turn()
	var out := _ports(true)[0]
	_check(world.material_at(out.x,out.y)==3 and result.objects[0].cycles==1,"one sealed pulse")
	_emit(out,0)
	for i: int in 22: result = _turn()
	_check(result.objects[0].status=="exhausted" and result.objects[0].stock==0 and world.material_at(out.x,out.y)==0,
		"disabling processor wear does not create unlimited Water")
	frame.actors[0].equipment_epoch += 1
	frame.actors[0].state = "held"
	frame.devices.clear()
	_turn()
	frame.actors[0].equipment_epoch += 1
	_device_frame()
	result = _turn([_request("deploy")])
	_check(result.receipts[0].reason=="exhausted_device" and result.objects.is_empty(),"pickup cannot restock a sealed pulse")
	_rapid_requip(config,result.actors[0])


func _rapid_requip(config: Dictionary, exhausted: Dictionary) -> void:
	var owner := Node2D.new()
	root.add_child(owner)
	var session := Session.new()
	owner.add_child(session)
	_check(session.configure([{"model":&"acrobat","producer":&"policy","position":Vector2(110,102),
		"usable_index":31}],owner.get_world_2d().space,1),"real two-head Acrobat")
	if not session.active():
		owner.free()
		return
	var kit := {"items":["firewarden","water_lance"],"power":0.6}
	_check(Kit.configure(session,0,kit,{"tools":config,"machines":Layout.fresh()}),"bind two real heads")
	# Apply the exhausted device counts from the native fixture, then let
	# two real selection edges arrive before any new worker readback.
	var packet := session.equipment_frame()
	var row: Dictionary = packet.actors[0]
	row.run_id = packet.run_id
	row.epoch = packet.epoch
	row.charge = 40.0
	row.cooldown = 0.0
	row.storage = exhausted.storage
	row.stock = exhausted.stock
	_check(session._equipment[0].accept_readback(row,{"tick":1},row.generation),"confirmed exhausted counter")
	for head: int in [1,31]:
		_check(session.submit_local(0,{"equipment":{"usable_index":head}},&"policy",18),"quick selection")
		session.advance(DT)
	_check(session.submit_local(0,{"equipment":{"trigger":true}},&"policy",18),"attempt immediate redeployment")
	session.advance(DT)
	var gear: Dictionary = session.observation(0).equipment
	_check(gear.state=="held" and gear.usable_index==31 and gear.processor_state.get("stock")==0
		and not gear.ready and gear.last_result=="exhausted_device" and session.drain_equipment_requests().is_empty(),
		"switching back cannot make a known spent head appear ready or release the chassis")
	session.close()
	owner.free()


func _run() -> void:
	world = ClassDB.instantiate(&"CyberNativeCellWorld")
	_enrolment()
	_reservoir()
	_hopper()
	_bare_mount()
	_damp()
	_water_recipe()
	_sealed()
	print("INDUSTRY LIFETIME checks=",checks," failures=",failures)
	quit(1 if failures else 0)
