extends "res://tests/test_workbench_session_lifetime.gd"

# One ordinary paused authored start. Input uses the human pilot lease and
# native transfer receipts are reconciled with fresh worker readbacks.
const EXTENT := Vector2i(512,512)
const BANK := Rect2i(200,205,112,27)
const MODEL := "pixeltank_excavator_virtual"
var transfers: Array[Dictionary] = []
var collected := 0
var released := 0
var pause_transfer := "--pause-transfer" in OS.get_cmdline_user_args()
const MASS_SCALE := 1.125
const INERTIA_SCALE := 1.5

# The receipt can be consumed during the next process or physics callback.
# Inspect just after Main has offered its real pose sample, while the same
# physics frame is still open. The worker is free to win or lose that race.
class AfterStep extends Node:
	var observe: Callable
	func _physics_process(_delta: float) -> void:
		observe.call()


func observe_transfer() -> void:
	if not is_instance_valid(host) or host.physical_actor_session == null: return
	var packet: Dictionary = host.physical_actor_session.last_track_result
	for row: Dictionary in packet.get("receipts",[]):
		if not transfers.is_empty() and row.equipment_request_id==transfers.back().equipment_request_id: continue
		check(row.equipment_request_id==transfers.size()+1,"each material command acknowledged exactly once")
		transfers.append(row.duplicate(true))
		collected += int(row.collected)
		released += int(row.released)
		if pause_transfer and not row.ok:
			check(row.reason=="tracked_operation_paused" and row.collected==0 and row.released==0 and row.moved==0,
				"paused request explicitly declined before mutation")
			continue
		check(row.ok and row.remaining==collected-released and row.remaining>=0,
			"native inventory balances through request "+str(row.equipment_request_id))


func release_keys() -> void:
	for code: Key in [KEY_M,KEY_N,KEY_H,KEY_I,KEY_K,KEY_J,KEY_L,KEY_O,KEY_Y]: key(code,false)
	super.release_keys()


func sand_count(label: String) -> int:
	# Batch source captures stored cells under actors, with no baseline
	# adoption. PAINT's user clipboard correctly refuses covered regions.
	var tick := native_tick()
	var result: Dictionary = await ui.capture_batch_source(Rect2i(Vector2i.ZERO,EXTENT))
	var cells: PackedByteArray = result.get("config",{}).get("source_cells",PackedByteArray())
	if not check(result.ok and cells.size()==EXTENT.x*EXTENT.y*2 and native_tick()==tick,
			label+" stored material readback "+str(result.get("reason",""))): return -1
	var count := 0
	for i: int in range(0,cells.size(),2):
		if cells.decode_u16(i)==Setup.SAND: count += 1
	evidence.append({"phase":label,"sand":count,"tick":tick,"generation":host.last_uploaded_world_generation})
	return count


func record(label: String) -> Dictionary:
	var view: Dictionary = ui.actor_observation(1)
	var tracks: Dictionary = view.pixeltanks
	var gear: Dictionary = tracks.equipment
	var row := {"phase":label,"native":native_tick(),"physical":physical_tick(),
		"chassis":view.parts[0],"bucket":view.parts[3],"equipment":gear,
		"brake":tracks.brake_latched,"transfer":host.physical_actor_session.last_track_result.duplicate(true)}
	evidence.append(row)
	print("TRACK_TOOLS ",label," ",view.parts[3].position," cargo ",gear.bucket_cells,
		" mass ",view.parts[3].mass," last ",row.transfer)
	return row


func press(keys: Array, ticks: int, label: String) -> bool:
	for code: Key in keys: key(code,true)
	var success := await advance(label,ticks)
	var session: Node = host.physical_actor_session
	print("INPUT ",label," keys ",preload("res://scripts/pixeltanks/workbench_tracked_input.gd").sample(host._workbench_key)," sent ",session._commands[0].get("tracks",{})," seen ",session._rigs[0]._action.get("equipment_axis",Vector3.ZERO))
	for code: Key in keys: key(code,false)
	if not success: return false
	return await advance(label+" neutral",5)


func verify_pause(label: String) -> bool:
	if not check(ui.toggle_pause(),label+" pause"): return false
	if not await until(paused_publication,label+" acknowledged"): return false
	var session: Node = host.physical_actor_session
	var marker := [physical_tick(),native_tick(),session.bridge.manual_step_count(),session.last_track_result.duplicate(true)]
	for i: int in 6: await process_frame
	return check(marker==[physical_tick(),native_tick(),session.bridge.manual_step_count(),session.last_track_result] \
		and session.workbench_control(1).lease_remaining==0 and session._track_wait<0,
		label+" both owners stopped, no outstanding transfer or command")


func check_scaled_bucket(label: String) -> bool:
	var rig: Node = host.physical_actor_session._rigs[0]
	var bucket: RigidBody2D = rig.bodies()[3]
	var gear: Dictionary = rig._equipment.refresh_observation()
	var part: Dictionary = Tracked.definition(MODEL).parts[3]
	var dry: float = part.mass*MASS_SCALE
	var cargo: float = (collected-released)*0.025 # This fixture contains only Sand.
	var expected_inertia: float = (dry*INERTIA_SCALE+cargo)*part.size.length_squared()/12.0
	var mass: float = PhysicsServer2D.body_get_param(bucket.get_rid(),PhysicsServer2D.BODY_PARAM_MASS)
	var inertia: float = PhysicsServer2D.body_get_param(bucket.get_rid(),PhysicsServer2D.BODY_PARAM_INERTIA)
	evidence.append({"phase":label,"expected_mass":dry+cargo,"mass":mass,
		"expected_inertia":expected_inertia,"inertia":inertia,"carried":gear.bucket_cells})
	return check(gear.bucket_cells==collected-released and is_equal_approx(cargo,gear.bucket_mass_estimate) \
		and is_equal_approx(mass,dry+cargo) and is_equal_approx(inertia,expected_inertia) \
		and is_equal_approx(rig._inertias[3],inertia),label+" live dry scaling and native cargo each counted once")


func pause_at_dispatch(code: Key, operation: String) -> bool:
	var session: Node = host.physical_actor_session
	var marker := {}
	var first_id := transfers.size()+1
	var hook := AfterStep.new()
	hook.process_physics_priority = host.process_physics_priority+1
	hook.observe = func() -> void:
		if not marker.is_empty() or session._track_wait<0: return
		var frame := Engine.get_physics_frames()
		var pending: Dictionary = session._track_pending[0]
		marker.sample = session._track_wait
		marker.request = pending.requests[0].duplicate(true)
		marker.frame = frame
		marker.tick = physical_tick()
		marker.before = session.bridge.manual_step_count()
		key(code,false)
		marker.paused = ui.toggle_pause() and host.paused and session._suspended
		marker.fenced = session.has_tracked_cargo() and not ui.place(Tracked.ID,Vector2(414,165)) \
			and "bucket" in ui.message and host.pending_microscenario_apply.is_empty()
		marker.resumed = ui.toggle_pause() and not host.paused and not session._suspended
		marker.preserved = session._track_wait==marker.sample and session.bridge._serial==marker.sample \
			and session.bridge.manual_step_count()==marker.before and frame==Engine.get_physics_frames()
	host.add_child(hook)
	var deadline := Time.get_ticks_msec()+5000
	key(code,true)
	while Time.get_ticks_msec()<deadline and marker.is_empty(): await process_frame
	key(code,false)
	hook.free()
	evidence.append({"interrupted":operation,"witness":marker})
	if not check(not marker.is_empty() and marker.paused and marker.resumed and marker.fenced and marker.preserved \
		and marker.request.kind==operation and marker.request.request_id==first_id,
		operation+" new submission survives same-frame Pause, replacement refusal and Play "+str(marker)): return false
	deadline = Time.get_ticks_msec()+5000
	while Time.get_ticks_msec()<deadline and session._track_wait>=0: await process_frame
	var reply: Dictionary = session.last_track_result
	if not check(session._track_wait<0 and session._track_pending.is_empty() and reply.get("sample")==marker.sample \
		and reply.epoch==session.epoch and reply.session==session.bridge._session and reply.receipts.size()==1 \
		and reply.receipts[0].equipment_request_id==first_id and reply.receipts[0].kind==operation,
		operation+" exact acknowledgement retires the pending operation "+str(reply)): return false
	if not await advance(operation+" resumed neutral",10): return false
	observe_transfer()
	evidence.append({"interrupted":operation,"response":reply.duplicate(true)})
	return check(transfers.size()==first_id and not session._rigs[0]._equipment.refresh_observation().material_pending \
		and session.bridge.manual_step_count()-marker.before==physical_tick()-marker.tick,
		operation+" resumed once without replay or lost mechanical steps") and check_scaled_bucket(operation)


func interrupted_route(cast: Dictionary, total: int) -> bool:
	if not check_scaled_bucket("scaled dry"): return false
	if not await press([KEY_M],10,"ordinary scaled collect"): return false
	if not check(collected>0 and released==0,"loaded positive before racing the worker") \
			or not check_scaled_bucket("scaled loaded"): return false
	if not await pause_at_dispatch(KEY_M,"collect"): return false
	if not await press([KEY_K,KEY_J,KEY_Y],35,"raise loaded") or not await advance("hold raised",22): return false
	if not await pause_at_dispatch(KEY_N,"release"): return false
	if not await press([KEY_N],40,"ordinary scaled deposit"): return false
	if not await verify_pause("empty after interrupted transfers"): return false
	process_frame.disconnect(observe_transfer)
	evidence.append({"transfers":transfers,"collected":collected,"released":released})
	check(collected==released and not host.physical_actor_session.has_tracked_cargo() \
		and identity()==cast,"all interrupted custody settled in original roster")
	check_scaled_bucket("scaled empty")
	check((await sand_count("after interrupted transfers"))==total,"all Sand remains after interrupted transfers")
	if not check(ui.place(Tracked.ID,Vector2(414,165)),"replacement no longer fenced after deposit"): return false
	if not await until(paused_publication,"post-transfer replacement"): return false
	return check(identity().session!=cast.session and ui.applied.actors.size()==2 \
		and not host.physical_actor_session.has_tracked_cargo(),"successor has no stale cargo or transfer")


func exercise() -> bool:
	var doc: Dictionary = Setup.fresh(ui.applied.liquid_policy,EXTENT)
	doc.edits.append([0,232,512,16,Setup.WALL])
	doc.edits.append([196,220,4,12,Setup.WALL])
	doc.edits.append([312,205,4,27,Setup.WALL])
	doc.edits.append([BANK.position.x,BANK.position.y,BANK.size.x,BANK.size.y,Setup.SAND])
	doc.actors.append(Setup.instance(MODEL,1,Vector2(160,175)))
	if pause_transfer:
		doc.actors[0].options.mass_multiplier = MASS_SCALE
		doc.actors[0].options.inertia_multiplier = INERTIA_SCALE
	doc.next_id = 2
	doc.selected = 1
	if not check(ui.apply(doc),"install excavator and sand bank "+str(ui.message)): return false
	if not await until(paused_publication,"excavator installed"): return false
	if not check(ui.applied.actors[0].model==MODEL and ui.pilot_instance(1),"pilot ordinary excavator"): return false
	var cast := identity()
	var total := await sand_count("authored")
	if not check(total==BANK.get_area(),"known initial sand inventory"): return false
	process_frame.connect(observe_transfer)
	if not check(ui.toggle_pause(),"play") or not await advance("settle",95): return false
	var initial := record("empty")
	if not check(initial.equipment.material_enabled and initial.equipment.bucket_cells==0 \
			and initial.equipment.bucket_id==1 and initial.bucket.id=="bucket","actual empty bucket admitted"): return false
	if not await press([KEY_H],8,"latch"): return false
	if not await press([KEY_G],70,"deploy stabilisers"): return false
	var supported := record("feet")
	check(supported.brake and supported.equipment.outriggers_deployed and supported.equipment.outriggers.size()==2,
		"held toggles actuate once and survive neutral input")
	for foot: Dictionary in supported.equipment.outriggers:
		check(foot.target>0.0 and foot.extension>1.0,"support target produced real extension")
	if not await press([KEY_I,KEY_L,KEY_O],12,"lower and curl"): return false
	var lowered := record("lowered")
	for index: int in 3:
		check(lowered.equipment.actuators[index].target>supported.equipment.actuators[index].target,
			"positive actuator "+str(index))
	if pause_transfer: return await interrupted_route(cast,total)
	if not await press([KEY_M],12,"collect"): return false
	if not await verify_pause("loaded"): return false
	var loaded := record("loaded")
	var carried: int = loaded.equipment.bucket_cells
	if not check(carried>0 and loaded.equipment.bucket_mass_estimate>0.0 and host.physical_actor_session.has_tracked_cargo(),
			"native bucket takes powder"): return false
	var receipt: Dictionary = loaded.transfer.receipts[0]
	check(receipt.ok and receipt.kind=="collect" and receipt.remaining==carried and receipt.bucket_id==1 \
		and receipt.assembly_generation==cast.epoch and receipt.body_index==3 and receipt.instance_id==1,
		"receipt identifies actual bucket and assembly generation")
	check(is_equal_approx(loaded.bucket.mass,initial.bucket.mass+receipt.carried_mass) \
		and is_equal_approx(loaded.chassis.mass,initial.chassis.mass),"cargo mass applied to tool exactly once")
	check(collected==carried and released==0,"worker inventory agrees with loaded bucket")
	# A native-only capture would omit held grains. It must refuse while
	# loaded, then the exact census is available again after deposit.
	var blocked: Dictionary = await ui.capture_batch_source(Rect2i(Vector2i.ZERO,EXTENT))
	check(not blocked.ok and "cargo" in str(blocked.get("reason","")).to_lower(),
		"loaded capture refuses to omit owned material "+str(blocked.get("reason","")))
	var start: Dictionary = ui.applied.duplicate(true)
	var pos := Vector2(414,165)
	check(not ui.place(Tracked.ID,pos) and "bucket" in ui.message and identity()==cast and ui.applied==start \
		and host.pending_microscenario_apply.is_empty(),"loaded retained replacement refused before ownership changes")
	var retained := record("refused")
	check(retained.transfer==loaded.transfer and retained.equipment.bucket_cells==carried \
			and retained.bucket.mass==loaded.bucket.mass,"failed replacement preserves custody and loaded mass")
	await capture("tracked-bucket-loaded")
	if not check(ui.toggle_pause(),"resume loaded") or not await advance("neutral rearm",5): return false
	if not await press([KEY_K,KEY_J,KEY_Y],35,"lift loaded"): return false
	if not await advance("hold raised",22): return false
	var lifted := record("raised")
	for index: int in 3:
		check(lifted.equipment.actuators[index].target<lowered.equipment.actuators[index].target,
			"negative actuator "+str(index))
	check(lifted.bucket.position.y<loaded.bucket.position.y-2.0 and lifted.equipment.bucket_cells==carried,
		"loaded bucket actually rises without losing grains")
	await capture("tracked-bucket-raised")
	if not await press([KEY_N],30,"release"): return false
	if not await verify_pause("empty"): return false
	process_frame.disconnect(observe_transfer)
	evidence.append({"transfers":transfers,"collected":collected,"released":released})
	check(collected>0 and collected==released,"returned the exact number of collected cells")
	var empty := record("returned")
	check(empty.transfer.receipts[0].kind=="release" and empty.equipment.bucket_cells==0 \
		and empty.equipment.bucket_mass_estimate==0.0 and is_equal_approx(empty.bucket.mass,initial.bucket.mass) \
		and not host.physical_actor_session.has_tracked_cargo(),"native release empties bucket and restores dry mass")
	check((await sand_count("returned"))==total,"every grain returned to native World")
	if not check(ui.toggle_pause(),"resume empty") or not await advance("release rearm",5): return false
	if not await press([KEY_H,KEY_G],70,"release brake and retract"): return false
	var retracted := record("retracted")
	check(not retracted.brake and not retracted.equipment.outriggers_deployed and identity()==cast,
		"second edge releases both latches on same owner")
	if not await verify_pause("replace"): return false
	if not check(ui.place(Tracked.ID,pos),"identical retained placement admitted after deposit "+str(ui.message)): return false
	if not await until(paused_publication,"empty retained roster acknowledged"): return false
	check(identity().session!=cast.session and ui.applied.actors.size()==2 and not host.physical_actor_session.has_tracked_cargo(),
		"fresh owner has no orphaned inventory")
	check((await sand_count("retained"))==total,"retained replacement keeps all returned grains")
	return true
