extends "res://tests/test_physical_usables_runtime.gd"

# Reuse native ACT-005 fixtures (actual body masks, contact effects and ports).
const Kit = preload("res://scripts/deckwalker_kit.gd")
const KitPanel = preload("res://scripts/deckwalker_kit_panel.gd")
const Session = preload("res://scripts/physical_actor_session.gd")
const Liquids = preload("res://scripts/workbench_liquid_equipment.gd")
const DT := 1.0 / 60.0
var session: CyberPhysicalActorSession


func _catalogue_and_panel() -> void:
	var kit := Kit.defaults()
	var panel := KitPanel.new()
	panel.configure(kit)
	root.add_child(panel)
	panel.size = Vector2(390, 220)
	_check(panel.get_combined_minimum_size().x <= 390.0, "kit panel fits in author dock")
	_check(Kit.valid(JSON.parse_string(JSON.stringify(kit))), "stable rack survives JSON")
	_check(Kit.valid({"items":[], "power":1}), "bare mount can be authored")
	for items: Array in [["not_a_tool"],["acid_wash","acid_wash"],["firewarden",{}],
			["firewarden","acid_wash","seed_pod","borer_round","impact_slug","line_cutter","glass_kiln"]]:
		_check(not Kit.valid({"items":items,"power":0.6}), "unknown, repeated or excess head refused")
	for power: Variant in [-1,0,1.1,INF,NAN,"1"]:
		_check(not Kit.valid({"items":[],"power":power}), "invalid power refused")
	for index: int in Catalog.count():
		var id := str(Catalog.USABLE_IDS[index])
		panel.configure({"items":[], "power":0.45})
		panel._catalog.select(panel._catalog.get_item_index(index))
		panel._append()
		_check(Kit.first_index(panel._value) == index and panel._value.items == [id] and panel._add.disabled \
			and panel._catalog.get_item_text(panel._catalog.selected).contains(Catalog.name_for(index)) \
			and panel._info.text.contains(Catalog.entry(index).description), "every head selectable with identity & use")
	panel.configure(kit)
	panel._inspect(3)
	panel._pin()
	_check(Kit.first_index(panel._value) == 22 and Kit.first_index(kit) == 7, "first choice copied")
	panel._erase()
	_check(Kit.first_index(panel._value) == 7, "removing first restores next")
	panel.free()


func _edge(values: Dictionary) -> void:
	_check(session.submit_local(0, {"equipment":values}, &"policy", 18), "physical policy action")
	session.advance(DT)


func _identity() -> void:
	var owner := Node2D.new()
	root.add_child(owner)
	session = Session.new()
	owner.add_child(session)
	var kit := Kit.defaults()
	_check(session.configure([{"model": &"acrobat", "producer": &"policy",
		"position":Vector2(110,102), "usable_index":Kit.first_index(kit)}], owner.get_world_2d().space, 51),
		"Rapier Acrobat prepared")
	if not session.active():
		owner.free()
		return
	_check(Kit.configure(session, 0, kit), "rack applied to physical Acrobat")
	var old := session.observation(0)
	var item: Dictionary = old.equipment
	var body: RigidBody2D = session.bodies()[item.body_id - 1]
	var id := body.get_instance_id()
	_check(Kit.inspect(item,preload("res://scripts/deckwalker_handling.gd").stock()).contains("Water Lance"),
		"inspect whole rack and active bindings from copied HUD state")
	_check(not session.submit_local(0, {"equipment":{"usable_index":24}}, &"policy", 18),
		"policy cannot pull arbitrary head from catalogue")
	_edge({"cycle":true})
	_edge({"cycle":true})
	_check(session.observation(0).equipment.usable_id == "water_lance", "held cycle swaps only once")
	_check(not session.submit(Session.make_command(old, 90, {"equipment":{"trigger":true}}, 18), &"policy"),
		"pre-swap observation cannot spend charge")
	_edge({})
	_edge({"trigger":true})
	var requests := session.drain_equipment_requests()
	_check(requests.size() == 1 and is_equal_approx(requests[0].power, 0.85), "authored power enforced")
	_edge({"cycle":true})
	_check(session.observation(0).equipment.pending and session.observation(0).equipment.usable_id == "water_lance",
		"pending work survives cycle refusal")
	session.reject_equipment_requests(requests)
	_edge({})
	_edge({"drop":true})
	_edge({"cycle":true})
	var loose: Dictionary = session.observation(0).equipment
	_check(loose.released and loose.usable_id == "water_lance" and not Kit.summary(loose).is_empty(), "drop locks head")
	_edge({})
	_edge({"attach":true})
	var restored: Dictionary = session.observation(0).equipment
	_check(restored.attached and restored.instance_id == item.instance_id \
		and restored.equipment_epoch == item.equipment_epoch + 3 and body.get_instance_id() == id, "pickup preserves chassis")
	_check(Kit.configure(session,0,kit) and restored == session.observation(0).equipment,
		"reapplying unchanged kit does not reset the live mount")
	_edge({})
	_edge({"usable_index":22})
	_edge({})
	session._equipment[0].charge = 2.0
	_edge({"trigger":true})
	var empty: Dictionary = session.observation(0).equipment
	_check(empty.state == "held" and not empty.ready and empty.last_result == "resource",
		"insufficient deployment charge does not release the body")
	session.close()
	owner.free()


func _operate(devices, requests: Array) -> Dictionary:
	frame.tick += 1
	runtime.advance(DT, world, frame, requests, Vector2i(1024,1024), devices)
	return runtime.snapshot()


func _interactions() -> void:
	_reset(-1)
	var devices := Liquids.new()
	var config := Liquids.empty_config()
	config.valves = [[85,99,1,3]]
	devices.command(world, {"command":"configure", "serial":1, "config":config}, Vector2i(1024,1024))
	devices.before_tick(world)
	_check(world.material_at(85,100) == Liquids.GATE, "closed native gate")
	var request := _request("interact")
	_check(not Runtime.request_error(request,frame).is_empty(), "legacy actor cannot actuate controls")
	frame.actors[0].rack = true
	var observed := _operate(devices, [])
	_check(observed.actors[0].interaction.get("kind") == "valve", "local device visible to bare mount")
	_emit(Vector2i(88,100),1)
	var blocked := _operate(devices, [request])
	_check(not blocked.receipts[0].accepted and not devices.receipt().valves[0].open, "cannot operate through wall")
	_emit(Vector2i(88,100),0)
	request = _request("interact")
	var result := _operate(devices, [request])
	devices.before_tick(world)
	_check(result.receipts[0].accepted and result.receipts[0].target.kind == "valve" and world.material_at(85,100) == 0,
		"worker accepted gate command opens real native cells")
	result = _operate(devices, [request])
	_check(not result.receipts[0].accepted and devices.receipt().valves[0].open, "replayed toggle refused")
	frame.actors[0].owner_origin.x += 42
	result = _operate(devices, [_request("interact")])
	_check(not result.receipts[0].accepted and devices.receipt().valves[0].open, "out-of-reach refused")
	_reset(-1)
	frame.actors[0].rack = true
	config = Liquids.empty_config()
	config.nozzle = [84,100,-45.0,1.5,1]
	config.supply = 2
	config.pump = true
	config.drain = [94,107,2,2,1]
	devices.command(world,{"command":"configure","serial":2,"config":config},Vector2i(1024,1024))
	result = _operate(devices, [_request("interact")])
	_check(result.receipts[0].accepted and result.receipts[0].target.kind == "drain", "nearest device wins")
	_emit(Vector2i(94,107),3)
	devices.before_tick(world)
	_check(world.material_at(94,107) == 0 and devices.receipt().drain.drained_water > 0,
		"actual Water transferred to pipe")
	frame.actors[0].owner_origin = Vector2(90,100)
	result = _operate(devices, [_request("interact")])
	devices.before_tick(world)
	_check(result.receipts[0].accepted and result.receipts[0].target.kind == "nozzle" \
		and devices.receipt().nozzle.emitted > 0, "pumped outlet transfers water")
	_reset(7)
	frame.actors[0].rack = true
	_emit(Vector2i(111,100),28)
	result = _step([_request("interact")])
	_check(result.receipts[0].accepted and result.receipts[0].charge == 97 and world.material_at(110,100) == 34 \
		and world.material_at(111,100) == 28, "real native Spark beside intact Metal")
	result = _step([_request("interact")])
	_check(not result.receipts[0].accepted, "occupied output refuses")
	_reset(22)
	frame.actors[0].rack = true
	_device_frame()
	_emit(_ports(false)[0], 13)
	_emit(_ports(true)[0], 1)
	_step([_request("deploy")])
	result = _step()
	_check(result.objects[0].stock == 16 and result.objects[0].status == "blocked-output" \
		and world.material_at(_ports(false)[0].x,_ports(false)[0].y) == 13, "blocked output preserves intake and stock")
	_emit(_ports(true)[0],0)
	result = _step()
	_check(result.actors[0].storage.stock == 15 and result.actors[0].storage.cycles == 1 \
		and world.material_at(_ports(true)[0].x,_ports(true)[0].y) == 2, "one real Sand receipt")
	frame.devices.clear()
	frame.actors[0].state = "held"
	for index: int in [7,22]:
		frame.actors[0].equipment_epoch += 1
		frame.actors[0].usable_index = index
		result = _step()
	_check(result.actors[0].storage.stock == 15 and result.actors[0].charge < 83, "head selection preserves finite storage and charge")


func _joined_admission() -> void:
	_reset(1)
	var devices := Liquids.new()
	var extent := Vector2i(1024,1024)
	var config := Liquids.empty_config()
	config.valves = [[85,99,1,3]]
	devices.command(world, {"command":"configure","serial":1,"config":config}, extent)
	frame.actors[0].rack = true
	var request := _request("interact")
	var oversized := []
	oversized.resize(Runtime.MAX_REQUESTS + 1)
	var stale := request.duplicate()
	stale.generation -= 1
	for sample: Array in [[oversized,"batch_capacity"],[[request,request],"actor_inflight"],
			[[request,null],"request_type"], [[request,stale],"generation"]]:
		var error: String = runtime.advance(DT,world,frame,sample[0],extent,devices,true)
		_check(error == sample[1] and world.material_at(85,100) == 0 and not devices.receipt().valves[0].open,
			"joined batch refused before any operation or gate step: " + str(sample[1]))
	frame.tick = 2
	var error: String = runtime.advance(DT,world,frame,[request],extent,devices,true)
	_check(error.is_empty() and world.material_at(85,100) == Liquids.GATE and devices.receipt().valves[0].open,
		"joined owner steps once and accepts the command")
	frame.tick = 1
	error = runtime.advance(DT,world,frame,[],extent,devices,true)
	_check(error == "frame_tick" and world.material_at(85,100) == Liquids.GATE,
		"stale joined frame reports transition failure before stepping the gate")
	frame.tick = 3
	error = runtime.advance(DT,world,frame,[],extent,devices,true)
	_check(error.is_empty() and world.material_at(85,100) == 0, "next accepted turn opens the gate")


func _long_canvas() -> void:
	var extent := Vector2i(3072,512)
	if not world.diagnostic_reset({"workers":1, "extent":extent}):
		_check(false, "long native canvas required")
		return
	runtime.reset()
	sequence = 0
	frame = {"version":1, "run_id":"long-canvas", "epoch":1, "tick":0, "suspended":false,
		"actors":[_actor(2, 0, Vector2(2600.5,100.5))], "devices":[]}
	frame.actors[0].rack = true
	_masks()
	var packet := _request()
	var revision: int = world.get_revision()
	for invalid: Vector2i in [Vector2i(3073,512), Vector2i(8192,1088), Vector2i(8256,512)]:
		_check(runtime.advance(DT,world,frame,[packet],invalid) == "world_extent" \
			and world.get_revision() == revision, "refuse invalid long canvas before spending")
	var result: Dictionary = runtime.step(DT,world,frame,[packet],extent)
	_check(result.last_error.is_empty() and result.receipts[0].accepted and result.write_count_last > 0 \
		and world.rigid_body_id_at(2600,100) == 1 and world.stored_material_at(2600,100) == 0,
		"ordinary owner uses a physical tool beyond x2048 without editing its body mask")
	_check(result.capacities.reads_per_tick == 2048 and result.capacities.writes_per_tick == 128,
		"canvas area does not enlarge per-turn usable budgets")
	var devices := Liquids.new()
	var config := Liquids.empty_config()
	config.nozzle = [2592,95,-90.0,1.0,1]
	config.supply = 1
	devices.command(world, {"command":"configure","serial":1,"config":config},extent)
	frame.tick += 1
	var error: String = runtime.advance(DT,world,frame,[_request("interact")],extent,devices,true)
	_check(error.is_empty() and devices.receipt().nozzle.on, "joined actor operates far nozzle")
	frame.tick += 1
	error = runtime.advance(DT,world,frame,[],extent,devices,true)
	_check(error.is_empty() and devices.receipt().nozzle.emitted == 1 and devices.receipt().pipe.stock == 0,
		"long-canvas outlet spends its one supplied cell")
	config = Liquids.empty_config()
	config.valves = [[2584,99,1,3]]
	config.drain = [2593,108,1,1,1]
	config.links = [{"when":"wet", "at":[2586,120,2,2], "do":"drain"}]
	for change: Dictionary in [{"valves":[[3071,99,1,3]]},{"drain":[3071,108,2,1,1]},
			{"drain":[2593,108,97,1,1]},{"links":[{"when":"dry","at":[3072,50,1,1],"do":"drain"}]}]:
		var invalid := config.duplicate(true)
		invalid.merge(change,true)
		_check(not Liquids.validate(invalid,extent).is_empty(), "bounds and device area limits still apply")
	devices.command(world, {"command":"configure","serial":2,"config":config},extent)
	frame.tick += 1
	error = runtime.advance(DT,world,frame,[_request("interact")],extent,devices,true)
	_check(error.is_empty() and world.material_at(2584,100) == Liquids.GATE \
		and devices.receipt().valves[0].open, "joined actor operates far valve")
	_emit(Vector2i(2593,108),3)
	devices.command(world, {"command":"observe","observation":1,"regions":{"far":[2593,108,1,1]}},extent)
	var report: Dictionary = devices.receipt()
	_check(report.observations.get("far",{}).get("water_cells") == 1, "inspect real far native Water")
	for area: Array in [[3071,108,2,1],[2593,108,257,1]]:
		devices.command(world, {"command":"observe","observation":2,"regions":{"far":area}},extent)
		_check(devices.receipt().observation_serial == 1 and devices.receipt().refused > report.refused,
			"outside or oversized observation refused")
		report = devices.receipt()
	frame.tick += 1
	frame.actors[0] = _actor(2, 0, Vector2(2600.5,103.5))
	frame.actors[0].rack = true
	_masks()
	error = runtime.advance(DT,world,frame,[_request("interact")],extent,devices,true)
	_check(error.is_empty() and world.material_at(2584,100) == 0 and devices.receipt().drain.open,
		"far valve opens in World and joined actor operates far drain")
	frame.tick += 1
	error = runtime.advance(DT,world,frame,[],extent,devices,true)
	_check(error.is_empty() and devices.receipt().drain.drained_water > 0 and world.material_at(2593,108) == 0,
		"far drain books native Water removal")


func _run() -> void:
	world = ClassDB.instantiate(&"CyberNativeCellWorld")
	_catalogue_and_panel()
	_identity()
	_interactions()
	_joined_admission()
	_long_canvas()
	print("DECKWALKER KIT checks=", checks, " failures=", failures)
	quit(1 if failures else 0)
