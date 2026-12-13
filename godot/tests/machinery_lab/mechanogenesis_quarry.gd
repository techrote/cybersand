extends SceneTree

# Ordinary authored Quarry Works, actual raycast vehicle, native cargo and one
# coupled World. The operation never paints cells or edits a body's transform.
const Runtime = preload("res://scripts/machinery_lab/machinery_runtime.gd")
const Equipment = preload("res://scripts/pixeltanks/pixeltanks_equipment.gd")
const Definitions = preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
const Expedition = preload("res://scripts/pixeltanks/pixeltanks_expedition.gd")
const Persistence = preload("res://scripts/pixeltanks/pixeltanks_persistence.gd")
const EXTENT := Vector2i(4096,1024)
const CARRY := Vector3(-1.50,-0.05,-1.20)
const CUT := Vector3(-0.10,1.30,-0.45)
var runtime: Node
var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []
var actual_ticks: int = 0
var terrain_moves: int = 0
var maximum_examined: int = 0
var timings: Array[float] = []
var maximum_work_ratio: float = 0.0
var cargo_slot: int = 2
var saved_stages: Dictionary = {}
var recovery: Dictionary = {}
var requested_cargo: int = 48
var support_speed: float = 14.0
var grade_case: bool = false
var material_witness: Dictionary = {}
var tool_collected: int = 0
var tool_deposited: int = 0
var maximum_tool_scan: int = 0
var last_tool_request: int = -1
var counterweight_mass: float = 0.0
var assisted_grade: bool = false
var grade_recovery: Array[Dictionary] = []

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		printerr("MECHANOGENESIS_QUARRY_FAIL: "+label)

func pose() -> Vector2:
	return Equipment._pose(runtime.vehicle.chassis_body()).origin

func mouth() -> Vector2:
	return Equipment._pose(runtime.equipment.bodies()[runtime.equipment._bucket_index])*Vector2(3.0,5.0)

func cargo() -> int:
	for bank: Dictionary in runtime.world.mechanical_cargo_state().get("buckets",[]):
		if int(bank.bucket_id)==cargo_slot: return int(bank.remaining)
	return -1

func sand() -> int:
	var total: int = 0
	# An occasional qualification census uses bounded native crops. The normal
	# physical turn still performs only its admitted local work.
	for y: int in range(0,EXTENT.y,512):
		for x: int in range(0,EXTENT.x,1024):
			var snapshot: Dictionary = runtime.world.mechanical_terrain_snapshot(Vector2i(x,y),Vector2i(1024,512))
			if not bool(snapshot.get("ok",false)): return -1
			total += PackedByteArray(snapshot.get("cells",PackedByteArray())).count(2)
	return total

func local_sand(origin: Vector2i, size: Vector2i) -> int:
	var area := Rect2i(origin,size).intersection(Rect2i(Vector2i.ZERO,EXTENT))
	var snapshot: Dictionary = runtime.world.mechanical_terrain_snapshot(area.position,area.size)
	return PackedByteArray(snapshot.get("cells",PackedByteArray())).count(2)

func command(target: Vector3) -> Vector3:
	var observation: Dictionary = runtime.equipment.refresh_observation()
	var result := Vector3.ZERO
	for index: int in range(mini(3,observation.actuators.size())):
		result[index] = clampf((target[index]-float(observation.actuators[index].target))/(1.2/60.0),-0.4,0.4)
	return result

func step(input: Dictionary) -> bool:
	var before: int = runtime.tick
	var state: Dictionary = runtime.step(input,true)
	actual_ticks += runtime.tick-before
	if runtime.failed or runtime.tick!=before+1:
		check(false,"complete native/Rapier operation: "+runtime.last_error)
		return false
	var receipt: Dictionary = state.material.terramechanics
	if not bool(receipt.get("ok",false)) or int(receipt.get("tick",-1))!=before \
		or int(receipt.get("lost_cells",-1))!=0 or int(receipt.get("removed_cells",-1))!=int(receipt.get("deposited_cells",-2)) \
		or int(receipt.get("examined_cells",999999))>24576 or int(receipt.get("removed_cells",999))>48:
		check(false,"exact native terrain conservation and work admission")
		return false
	terrain_moves += int(receipt.removed_cells)
	maximum_examined = maxi(maximum_examined,int(receipt.examined_cells))
	timings.append(float(state.step_ms))
	var actuator_work: Dictionary = state.equipment.actuator_work
	maximum_work_ratio = maxf(maximum_work_ratio,float(actuator_work.get("positive_work_bound",0.0))/maxf(0.0001,float(actuator_work.get("energy_budget",1.0))))
	var tool: Dictionary = state.equipment.get("last_material_receipt",{})
	if int(tool.get("request_id",-1))>last_tool_request:
		last_tool_request = int(tool.request_id)
		tool_collected += int(tool.get("collected",0))
		tool_deposited += int(tool.get("released",0))
		maximum_tool_scan = maxi(maximum_tool_scan,int(tool.get("scanned",0)))
	return true

func snapshot(label: String) -> void:
	var view: Dictionary = runtime.equipment.refresh_observation()
	var masses: Array[Dictionary] = []
	var moment := Vector2.ZERO
	var total: float = 0.0
	for body: RigidBody2D in runtime.vehicle.assembly_bodies():
		var center: Vector2 = Equipment._pose(body).origin
		masses.append({"part":body.name,"position":center,"mass":body.mass})
		moment += center*body.mass
		total += body.mass
	rows.append({"phase":label,"tick":runtime.tick,"position":pose(),"mouth":mouth(),"cargo":cargo(),
		"bucket_mass":view.bucket_mass_estimate,"rotation":runtime.vehicle.refresh_observation().rotation,
		"actuators":view.actuators,"supports":view.outriggers,"support_deployed":view.outriggers_deployed,
		"vehicle":runtime.vehicle.refresh_observation(),"parts":masses,"assembly_center":moment/total})
	print("QUARRY_PHASE "+label+" tick="+str(runtime.tick)+" position="+str(pose())+" mouth="+str(mouth())+" cargo="+str(cargo()))
	var prefix: String = OS.get_environment("CYBERSAND_QUARRY_SAVE_PREFIX")
	if not prefix.is_empty() and label in ["lifted","deposited"]:
		var saved: Dictionary = Persistence.save(runtime,prefix+"-"+label+".pxt")
		check(bool(saved.get("ok",false)),"ordinary optional demonstration continuation writes and reads back")
		saved_stages[label] = saved

func hold(target: Vector3, count: int, toggle_supports: bool = false) -> bool:
	for index: int in range(count):
		if not step({"brake":true,"outriggers":toggle_supports and index==0,"equipment_axis":command(target)}): return false
	return true

func drive_to(x: float, target: Vector3, max_steps: int, demand: float = 0.75, brace: bool = false) -> bool:
	var sign_value: float = 1.0 if pose().x<x else -1.0
	for index: int in range(max_steps):
		if (pose().x-x)*sign_value>=0.0: return true
		if not step({"drive":sign_value*demand,"brace":brace,"equipment_axis":command(target)}): return false
	return false

func _run() -> void:
	var started: int = Time.get_ticks_usec()
	grade_case = OS.get_environment("CYBERSAND_QUARRY_WORK_FACE")=="grade"
	assisted_grade = OS.get_environment("CYBERSAND_QUARRY_ASSISTED")=="1"
	if not OS.get_environment("CYBERSAND_QUARRY_COUNTERWEIGHT").is_empty():
		counterweight_mass = clampf(float(OS.get_environment("CYBERSAND_QUARRY_COUNTERWEIGHT")),0.0,10.0)
	if not OS.get_environment("CYBERSAND_QUARRY_TARGET_CARGO").is_empty():
		requested_cargo = clampi(int(OS.get_environment("CYBERSAND_QUARRY_TARGET_CARGO")),16,64)
	if not OS.get_environment("CYBERSAND_QUARRY_SUPPORT_SPEED").is_empty():
		support_speed = clampf(float(OS.get_environment("CYBERSAND_QUARRY_SUPPORT_SPEED")),1.0,14.0)
	runtime = Runtime.new()
	root.add_child(runtime)
	check(runtime.configure({"vehicle":"scout","architecture":"raycast_virtual","environment":"quarry_works",
		"extent":EXTENT,"workers":1}),"ordinary full Quarry Works construction: "+runtime.last_error)
	if not runtime.active():
		_finish(started)
		return
	# Clear the authored default machine through ordinary fleet admission and
	# retirement. This works whether the owner's default starts at the depot or
	# near the descent, without moving a live body or altering native matter.
	var staging_y: float = Expedition.height_at("quarry_works",1000.0/EXTENT.x)*EXTENT.y-48.0
	check(runtime.spawn_vehicle(Definitions.entry("scout","raycast_virtual"),Vector2(1000,staging_y))
		and runtime.retire_vehicle(0),"ordinary empty fleet staging clears the chosen worksite")
	var spawn_x: float = 500.0 if grade_case else 220.0
	var work_x: float = 620.0 if grade_case else 340.0
	# Leave the actual depot shed (including its roof and support clearance)
	# intact. The receiving pad is outside that structure, over200 cells away.
	var receiver_x: float = 400.0 if grade_case else 130.0
	var cut_target: Vector3 = CUT if grade_case else Vector3(0.0,0.90,-0.80)
	var spawn_y: float = Expedition.height_at("quarry_works",spawn_x/EXTENT.x)*EXTENT.y-30.0
	var machine: Dictionary = Definitions.entry("excavator","raycast_virtual")
	machine.equipment["support_speed"] = support_speed
	if counterweight_mass>0.0:
		machine.initial_ballast_mass = counterweight_mass
		machine.initial_ballast_offset_x = -18.0
		machine.equipment.carrier_dry_mass = machine.chassis_mass
	check(runtime.spawn_vehicle(machine,Vector2(spawn_x,spawn_y)),
		"owner places complete excavator above firm Quarry approach through ordinary fleet admission")
	if runtime.fleet.size()!=2:
		_finish(started)
		return
	check(runtime.retire_vehicle(0),"owner retires the empty depot Scout to clear the receiving lane")
	cargo_slot = int(runtime.fleet[runtime.selected_vehicle].id)
	check(is_equal_approx(float(runtime.equipment._half_width),24.0),"equipment mount width follows actual beveled48-cell chassis")
	check(is_equal_approx(absf(Vector2(runtime.equipment._legs[0].mount).x),32.0),"outrigger support mounts retain intended physical spread")
	var initial_sand: int = sand()
	material_witness.initial_native_sand = initial_sand
	check(initial_sand>10000,"substantial native Quarry material inventory")
	if not hold(CARRY,240,true) or not hold(CARRY,180,true):
		_finish(started)
		return
	var departure: Vector2 = pose()
	snapshot("depot_ready")
	var approached: bool = drive_to(work_x,CARRY,1800)
	check(approached and pose().x-departure.x>100.0,"actual powered approach reaches the original native working face")
	snapshot("approach")
	if not approached or not hold(CARRY,180,true):
		_finish(started)
		return
	check(bool(runtime.equipment.refresh_observation().outriggers_deployed),"operator deploys actual supports before cutting")
	var empty_mass: float = float(runtime.vehicle.refresh_observation().mass)
	for index: int in range(480):
		if not step({"brake":true,"tool":true,"equipment_axis":command(cut_target)}): break
		if cargo()>=requested_cargo: break
	var collected: int = cargo()
	var captured_parcels: PackedInt32Array = runtime.world.mechanical_cargo_state().parcels.duplicate()
	var cut_mouth: Vector2 = mouth()
	material_witness.captured = collected
	material_witness.after_cut_native_sand = sand()
	material_witness.cargo_tuples = runtime.equipment.excavation.manifest().tuples.duplicate(true)
	check(collected>=16,"actual bucket excavates original authored Quarry cells")
	check(int(material_witness.after_cut_native_sand)+collected==initial_sand,"Quarry terrain plus carried native cargo conserves every Sand cell")
	check(is_equal_approx(float(runtime.equipment.refresh_observation().bucket_mass_estimate),float(collected)*0.025),"native custody determines actual bucket model mass")
	snapshot("captured")
	if collected<=0 or not hold(CARRY,300):
		_finish(started)
		return
	check(mouth().y<cut_mouth.y-10.0,"supported finite powered joints lift Quarry cargo into clear air")
	check(float(runtime.vehicle.refresh_observation().mass)>empty_mass+0.1,"real carried load contributes to operating assembly mass")
	snapshot("lifted")
	# Compact the load above the chassis before retracting the physical feet.
	for index: int in range(maxi(180,int(22.0/support_speed*60.0)+60)):
		if not step({"brake":true,"brace":true,"outriggers":index==0,"equipment_axis":command(CARRY)}):
			_finish(started)
			return
	check(not bool(runtime.equipment.refresh_observation().outriggers_deployed),"physical supports retract before hauling")
	snapshot("transport_ready")
	var haul_start: Vector2 = pose()
	var hauled: bool = drive_to(receiver_x,CARRY,180 if grade_case and assisted_grade else 8000,0.25,true)
	if grade_case and assisted_grade and not hauled:
		snapshot("unassisted_attempt")
		hauled = _assist_uphill(receiver_x)
	check(hauled and haul_start.x-pose().x>200.0,"loaded tracks transport native material to the distinct Quarry receiving area")
	if grade_case:
		check(haul_start.y-pose().y>18.0,"loaded tracks climb the actual Quarry grade")
	check(cargo()==collected,"hauling preserves exact native material custody")
	check(runtime.world.mechanical_cargo_state().parcels==captured_parcels,
		"hauling preserves material, state and temperature tuples in native custody")
	snapshot("hauled")
	if not hauled or not hold(CARRY,180,true):
		_finish(started)
		return
	var saved: Dictionary = runtime.capture_state()
	check(bool(saved.get("ok",false)) and runtime.restore_state(saved),"loaded long-world operation reconstructs native cargo, soil and mechanics: "+runtime.last_error)
	check(cargo()==collected and sand()+cargo()==initial_sand,"loaded continuation preserves complete Quarry material inventory")
	check(runtime.world.mechanical_cargo_state().parcels==captured_parcels,"loaded reconstruction preserves every native cargo tuple")
	var destination: Vector2 = mouth()
	var patch := Rect2i(Vector2i(destination)-Vector2i(28,8),Vector2i(56,100))
	var before: int = local_sand(patch.position,patch.size)
	for index: int in range(420):
		if not step({"brake":true,"dump":true,"equipment_axis":command(CARRY)}): break
		if cargo()==0: break
	check(cargo()==0 and int(runtime.equipment.refresh_observation().bucket_cells)==0,"every transported grain deposits into the new native location")
	material_witness.after_deposit_native_sand = sand()
	check(int(material_witness.after_deposit_native_sand)==initial_sand,"complete excavation, haul and deposition conserves native Sand")
	check(tool_collected==collected and tool_deposited==collected,"unique native receipts witness every captured and deposited cell")
	check(local_sand(patch.position,patch.size)>before,"the receiving area gains actual deposited matter")
	check(runtime.tick==int(runtime.world.get_tick_index()),"complete Quarry job retains the exact coupled clock")
	check(maximum_work_ratio<=1.00001,"all actual rotary positive-work bounds respect the configured finite power")
	snapshot("deposited")
	_recover_peer()
	material_witness.after_recovery_native_sand = sand()
	check(int(material_witness.after_recovery_native_sand)==initial_sand and cargo()==0,"subsequent fleet recovery preserves completed material work")
	_finish(started)

func _assist_uphill(destination_x: float) -> bool:
	for attempt: int in range(4):
		if pose().x<=destination_x: return true
		# Release the physical button edge before choosing another attachment.
		if not step({"brake":true,"equipment_axis":command(CARRY)}): return false
		var before: Vector2 = pose()
		# Keep a useful pulling direction even near the receiving point. A short
		# line to ground immediately below a bank pulls the chassis into the bank.
		var anchor_x: float = maxf(16.0,before.x-160.0)
		var anchor_y: float = Expedition.height_at("quarry_works",anchor_x/EXTENT.x)*EXTENT.y+4.0
		var apparatus: Node2D = runtime.equipment
		var aim: Vector2 = Vector2(anchor_x,anchor_y)-apparatus._tether_origin()
		if not step({"winch":true,"aim":aim,"brake":true,"equipment_axis":command(CARRY)}): return false
		var attached: bool = not apparatus._tether.is_empty() and apparatus._tether.target_ref==null and str(apparatus._tether.mode)=="winch"
		check(attached,"grade recovery: ordinary anchor ray finds actual static terrain: "+str(apparatus.refresh_observation().tether.get("reason","attached")))
		if not attached: return false
		var actual_anchor: Vector2 = apparatus._tether.point
		var maximum_force: float = 0.0
		var maximum_power: float = 0.0
		var power_limited_steps: int = 0
		for index: int in range(720):
			if pose().x<=destination_x or apparatus._tether.is_empty(): break
			if not step({"drive":-0.25,"brace":true,"reel":1.0,"equipment_axis":command(CARRY)}): return false
			var work: Dictionary = apparatus.refresh_observation().recovery.step
			maximum_force = maxf(maximum_force,float(work.get("applied_tension",0.0)))
			maximum_power = maxf(maximum_power,float(work.get("motor_power",0.0)))
			if bool(work.get("power_limited",false)): power_limited_steps += 1
		var after: Vector2 = pose()
		grade_recovery.append({"stage":attempt,"position_before":before,"position_after":after,
			"anchor_point":actual_anchor,"peak_tension":maximum_force,"peak_motor_power":maximum_power,
			"power_limited_steps":power_limited_steps,"cargo":cargo()})
		check(maximum_force>0.0 and maximum_force<=12000.0001 and maximum_power<=60000.0001,"grade recovery: actual powered cable effort stays inside finite ratings")
		if not apparatus._tether.is_empty():
			if not step({"winch":true,"brake":true,"equipment_axis":command(CARRY)}): return false
		# Real loss of support, overload or an unreachable anchor remains a refusal.
		# No pose, velocity or material edits repair the operation.
		if before.x-after.x<5.0: return false
	return pose().x<=destination_x

func _recover_peer() -> void:
	var owner_index: int = runtime.selected_vehicle
	var expected_population: int = runtime.fleet.size()+1
	var target_x: float = pose().x+125.0
	var target_y: float = Expedition.height_at("quarry_works",target_x/EXTENT.x)*EXTENT.y-32.0
	check(runtime.spawn_vehicle(Definitions.entry("scout","raycast_virtual"),Vector2(target_x,target_y)),
		"ordinary Quarry fleet admits a recoverable independent machine")
	if runtime.fleet.size()!=expected_population: return
	var peer_index: int = runtime.selected_vehicle
	var target: RigidBody2D = runtime.vehicle.chassis_body()
	check(runtime.select_vehicle(owner_index),"operator returns to supported recovery carrier")
	if not hold(CARRY,180): return
	var separation_before: float = pose().distance_to(Equipment._pose(target).origin)
	var aim: Vector2 = Equipment._pose(target).origin-runtime.equipment._tether_origin()
	if not step({"brake":true,"winch":true,"aim":aim,"equipment_axis":command(CARRY)}): return
	var apparatus: Node2D = runtime.equipment
	var attached: bool = not apparatus._tether.is_empty() and apparatus._tether.target_ref!=null \
		and apparatus._tether.target_ref.get_ref()==target
	check(attached,"ordinary winch ray attaches the actual admitted Quarry peer")
	if not attached: return
	check(not runtime.retire_vehicle(peer_index),"incoming loaded tether protects peer identity from retirement")
	var maximum_force: float = 0.0
	var maximum_power: float = 0.0
	for index: int in range(150):
		if not step({"brake":true,"reel":1.0,"equipment_axis":command(CARRY)}): break
		var work: Dictionary = apparatus.refresh_observation().recovery.step
		maximum_force = maxf(maximum_force,float(work.get("applied_tension",0.0)))
		maximum_power = maxf(maximum_power,float(work.get("motor_power",0.0)))
	var separation_after: float = pose().distance_to(Equipment._pose(target).origin)
	check(separation_before-separation_after>4.0 and maximum_force>0.0,"actual bounded winch pulls the independent Quarry machine closer")
	check(maximum_force<=12000.0001 and maximum_power<=60000.0001,"actual recovery respects finite cable force and motor power")
	if not step({"brake":true,"winch":true,"equipment_axis":command(CARRY)}): return
	check(apparatus._tether.is_empty() and runtime.retire_vehicle(peer_index),"explicit tether release permits complete empty-peer retirement")
	recovery={"separation_before":separation_before,"separation_after":separation_after,
		"peak_tension":maximum_force,"peak_motor_power":maximum_power}

func _finish(started: int) -> void:
	var final_state: Dictionary = runtime.observation() if is_instance_valid(runtime) and runtime.active() else {}
	if is_instance_valid(runtime):
		var ids: Array[int] = []
		for body: RigidBody2D in runtime._bodies: ids.append(body.get_instance_id())
		runtime.close()
		check(not runtime.active() and runtime.fleet.is_empty(),"Quarry machinery and World retire completely")
		for id: int in ids: check(not is_instance_id_valid(id),"actual Quarry rigid body retires")
		runtime.free()
	timings.sort()
	var time_summary: Dictionary = {}
	if not timings.is_empty():
		time_summary={"median":timings[timings.size()/2],"p95":timings[mini(timings.size()-1,int(timings.size()*.95))],"p99":timings[mini(timings.size()-1,int(timings.size()*.99))]}
	print("MECHANOGENESIS_QUARRY_RESULT "+JSON.stringify({"checks":checks,"failures":failures,"rows":rows,
		"actual_native_rapier_ticks":actual_ticks,"terrain_relocations":terrain_moves,"maximum_examined":maximum_examined,
		"maximum_rotary_work_ratio":maximum_work_ratio,"step_ms":time_summary,"final_state":final_state,
		"saved_stages":saved_stages,"recovery":recovery,"requested_cargo":requested_cargo,"support_speed":support_speed,"grade_case":grade_case,
		"material_witness":material_witness,"tool_collected":tool_collected,"tool_deposited":tool_deposited,"maximum_tool_scan":maximum_tool_scan,
		"counterweight_mass":counterweight_mass,"assisted_grade":assisted_grade,"grade_recovery":grade_recovery,
		"wall_ms":float(Time.get_ticks_usec()-started)/1000.0,"extent":EXTENT,"environment":"quarry_works",
		"scope":"actual authored landscape with no painted sources, body pose edits or alternate physics steps",
		"owner_physical_acceptance":false}))
	quit(0 if failures.is_empty() else 1)
