extends SceneTree
# Constructor-only worksite authoring. No painting, teleporting, direct cargo
# requests or manual physics steps during any work cycle.
const Runtime = preload("res://scripts/machinery_lab/machinery_runtime.gd")
const Definitions = preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
const Equipment = preload("res://scripts/pixeltanks/pixeltanks_equipment.gd")
const EXTENT := Vector2i(1024,512)
const FLOOR: int = 368
const CARRY := Vector3(-1.5,-0.05,-1.2)
const CUT := Vector3(0.0,0.90,-0.8)
var checks: int=0
var failures: Array[String]=[]
var cases: Array[Dictionary]=[]
var steps: int=0
var case_steps: int=0
var max_queries: int=0
var max_examined: int=0
var max_moves: int=0
var max_work_ratio: float=0.0
var native_moves: int=0
var max_force_ratio: float=0.0
var max_drive_power_ratio: float=0.0
var max_brake_power_ratio: float=0.0
func _initialize()->void: call_deferred("_run")
func check(ok: bool,label: String)->void:
	checks+=1
	if not ok:
		failures.append(label)
		printerr("ENGINEERING_WORK_FAIL: "+label)
func _run()->void:
	var selected: String=OS.get_environment("CYBERSAND_ENGINEERING_CASE")
	var root_children: int=root.get_child_count()
	for id: String in ["grading_dozer","front_loader","precision_excavator","recovery_crawler"]:
		if not selected.is_empty() and selected!=id:continue
		case_steps=0;max_queries=0;max_examined=0;max_moves=0;max_work_ratio=0.0;native_moves=0;max_force_ratio=0.0;max_drive_power_ratio=0.0;max_brake_power_ratio=0.0
		if id=="grading_dozer":await _grade()
		elif id=="recovery_crawler":await _recover()
		else:await _bucket(id)
	check(cases.size()==(4 if selected.is_empty() else 1),"complete expected work-cycle population")
	check(root.get_child_count()==root_children,"all work-cycle scene owners retired")
	var case_sum: int=0
	for result: Dictionary in cases:case_sum+=int(result.steps)
	check(case_sum==steps and steps>0,"work-cycle ledger matches completed stages")
	print("ENGINEERING_WORK_CYCLES "+JSON.stringify({"checks":checks,"failures":failures,"cases":cases,"semantic_steps":steps,"source":OS.get_environment("MECHANOGENESIS_SOURCE_SHA"),"scope":"actual native material, selected backend and operator controls; constructor-only authored proving site","owner_physically_qualified":false}))
	quit(0 if failures.is_empty() else 1)

func _fresh(id: String, wet: bool=false)->Node:
	var runtime: Node=Runtime.new();root.add_child(runtime)
	var settings: Dictionary={"vehicle":id,"architecture":"raycast_virtual","environment":"open_sandbox","extent":EXTENT,"workers":2}
	if OS.get_environment("CYBERSAND_ENGINEERING_CONSOLIDATED")=="1": settings["consolidated_shear"]=true
	if OS.get_environment("CYBERSAND_ENGINEERING_PRESSURE")=="1": settings["pressure_consolidation"]=true
	if OS.get_environment("CYBERSAND_ENGINEERING_BERMS")=="1": settings["gravity_bounded_berms"]=true
	if OS.get_environment("CYBERSAND_ENGINEERING_BEARING")=="1": settings["bearing_redistribution"]=true
	if OS.get_environment("CYBERSAND_ENGINEERING_DISTRIBUTED")=="1": settings["distributed_pressure"]=true
	check(runtime.configure(settings),id+" actual runtime admission")
	if not runtime.active():return runtime
	check(runtime.world.diagnostic_fill_rect(Vector2i.ZERO,EXTENT,0),"constructor clears default site")
	check(runtime.world.diagnostic_fill_rect(Vector2i(0,FLOOR),Vector2i(1024,512-FLOOR),58),"constructor structural foundation")
	if wet:
		# Wet sediment rests above firm subgrade in a broad, shallow depression.
		check(runtime.world.diagnostic_fill_rect(Vector2i(240,FLOOR-5),Vector2i(170,5),2),"native sand recovery bed")
		check(runtime.world.diagnostic_fill_rect(Vector2i(240,FLOOR-10),Vector2i(170,5),3),"native water at recovery bed")
		check(runtime.world.diagnostic_fill_rect(Vector2i(234,FLOOR-10),Vector2i(6,10),58),"west basin curb")
		check(runtime.world.diagnostic_fill_rect(Vector2i(410,FLOOR-10),Vector2i(6,10),58),"east basin curb")
	else:
		# A receiving bench 8 cells higher, with an actual 1:8 haul grade.
		check(runtime.world.diagnostic_fill_rect(Vector2i(0,FLOOR-8),Vector2i(90,8),58),"raised receiving bench")
		for i: int in range(8):
			check(runtime.world.diagnostic_fill_rect(Vector2i(90+i*8,FLOOR-8+i),Vector2i(8,8-i),58),"grade segment")
		for i: int in range(22):
			var h: int=mini(20,2+i*2) if i<11 else mini(20,2+(21-i)*2)
			check(runtime.world.diagnostic_fill_rect(Vector2i(208+i*4,FLOOR-h),Vector2i(4,h),2),"authored aggregate bank segment")
	check(runtime._sync_terrain(),"constructor geometry admitted")
	return runtime

func _position(runtime: Node)->Vector2:return runtime.observation().position
func _focus(runtime: Node)->Vector2:return runtime.equipment.tool_focus_point()
func _axis(runtime: Node,target: Vector3)->Vector3:
	var rows: Array=runtime.equipment.refresh_observation().actuators
	var rate: float=float(runtime.config.definition.equipment.get("actuator_speed",1.2))/60.0
	var result:=Vector3.ZERO
	for i: int in range(mini(3,rows.size())):result[i]=clampf((target[i]-float(rows[i].target))/rate,-0.7,0.7)
	return result
func _step(runtime: Node,input: Dictionary)->bool:
	var previous: int=runtime.tick
	var previous_physical: int=runtime.bridge.manual_step_count()
	var state: Dictionary=runtime.step(input,true)
	var r: Dictionary=state.material.get("terramechanics",{})
	if runtime.failed or runtime.tick!=previous+1 or int(state.native_tick)!=runtime.tick or runtime.bridge.manual_step_count()!=previous_physical+1 or not bool(r.get("ok",false)) or int(r.get("tick",-1))!=previous or int(r.get("lost_cells",1))!=0 or int(r.get("removed_cells",-1))!=int(r.get("deposited_cells",-2)) or int(r.get("removed_cells",999))>48 or int(r.get("examined_cells",99999))>24576:
		check(false,"invalid actual turn "+str(runtime.tick)+" "+runtime.last_error);return false
	var v: Dictionary=state.vehicle
	if int(v.native_contact_queries)>int(v.native_contact_query_limit) or int(state.collider_count)>32768:
		check(false,"contact or collider bound");return false
	var work: Dictionary=state.equipment.get("actuator_work",{})
	max_work_ratio=maxf(max_work_ratio,float(work.get("positive_work_bound",0.0))/maxf(.0001,float(work.get("energy_budget",1.0))))
	max_queries=maxi(max_queries,int(v.native_contact_queries));max_examined=maxi(max_examined,int(r.examined_cells));max_moves=maxi(max_moves,int(r.removed_cells));native_moves+=int(r.removed_cells)
	# Every active assembly retains its own unchanged finite controller ratings.
	for member: Dictionary in runtime.fleet:
		var crawler: Node=member.vehicle
		var observed: Dictionary=crawler.observation()
		var track: Dictionary=observed.track_lab
		var force: float=float(member.definition.drive_torque)/float(member.definition.wheel_radius)
		var drive_power: float=force*float(member.definition.target_speed)
		var braking: bool=bool(input.get("brake",false)) and crawler==runtime.vehicle
		var rated_force: float=float(track.get("maximum_brake_force",force*2.0)) if braking else force
		max_force_ratio=maxf(max_force_ratio,float(track.get("traction_absolute",0.0))/rated_force)
		max_drive_power_ratio=maxf(max_drive_power_ratio,float(track.get("drive_power_bound_used",0.0))/drive_power)
		max_brake_power_ratio=maxf(max_brake_power_ratio,float(track.get("brake_power_bound_used",0.0))/maxf(.001,float(track.get("maximum_brake_power",drive_power*2.0))))
		for row: Dictionary in crawler.raycast_contact_rows():
			if absf(float(row.traction_applied))>float(row.terrain_mu)*float(row.normal_load)+.0001:
				check(false,"finite traction bound");return false
	steps+=1;case_steps+=1
	return true
func _hold(runtime: Node,target: Vector3,count: int,support: bool=false)->bool:
	for i: int in range(count):
		if not _step(runtime,{"brake":true,"equipment_axis":_axis(runtime,target),"outriggers":support and i==0}):return false
	return true
func _travel(runtime: Node,destination: float,target: Vector3,count: int,drive: float)->bool:
	var direction: float=signf(destination-_position(runtime).x)
	for i: int in range(count):
		if direction*(_position(runtime).x-destination)>=0:return true
		if not _step(runtime,{"drive":direction*drive,"equipment_axis":_axis(runtime,target),"brace":true,"terrain_assist":true}):return false
	return false
func _assist_grade(runtime: Node,destination: float,target: Vector3)->Array[Dictionary]:
	var results: Array[Dictionary]=[]
	for attempt: int in range(3):
		if _position(runtime).x<=destination:break
		if not _step(runtime,{"brake":true,"equipment_axis":_axis(runtime,target)}):break
		var before: Vector2=_position(runtime)
		var anchor_x: float=maxf(8.0,before.x-150.0)
		var aim: Vector2=Vector2(anchor_x,FLOOR-7.0)-runtime.equipment.tether_mount_point()
		if not _step(runtime,{"brake":true,"winch":true,"aim":aim,"equipment_axis":_axis(runtime,target)}):break
		var attached: bool=not runtime.equipment._tether.is_empty() and runtime.equipment._tether.target_ref==null
		check(attached,"ordinary grade winch attaches actual terrain")
		if not attached:break
		var anchor: Vector2=runtime.equipment._tether.point
		var force: float=0.0;var power: float=0.0
		for i: int in range(720):
			if _position(runtime).x<=destination or runtime.equipment._tether.is_empty():break
			if not _step(runtime,{"drive":-0.25,"brace":true,"reel":1.0,"equipment_axis":_axis(runtime,target)}):break
			var work: Dictionary=runtime.equipment.refresh_observation().recovery.step
			force=maxf(force,float(work.get("applied_tension",0.0)));power=maxf(power,float(work.get("motor_power",0.0)))
		var after: Vector2=_position(runtime)
		results.append({"before":before,"after":after,"anchor":anchor,"force":force,"power":power,"cargo":_cargo(runtime).get("count",-1)})
		check(force>0.0 and force<=12000.0001 and power<=60000.0001,"grade assistance retains rated force and power")
		if not runtime.equipment._tether.is_empty():
			if not _step(runtime,{"brake":true,"winch":true,"equipment_axis":_axis(runtime,target)}):break
		if before.x-after.x<5.0:break
	return results

func _sand(runtime: Node,rect: Rect2i=Rect2i(Vector2i.ZERO,EXTENT))->int:
	var snap: Dictionary=runtime.world.mechanical_terrain_snapshot(rect.position,rect.size)
	return PackedByteArray(snap.get("cells",PackedByteArray())).count(2) if bool(snap.get("ok",false)) else -1
func _cargo(runtime: Node)->Dictionary:return runtime.equipment.excavation.manifest()
func _sample(runtime: Node,label: String)->Dictionary:
	var p: Dictionary={"phase":label,"tick":runtime.tick,"position":_position(runtime),"focus":_focus(runtime),"cargo":_cargo(runtime).get("count",-1),"mass":runtime.observation().vehicle.mass,"pitch":runtime.observation().vehicle.rotation,"sand":_sand(runtime)}
	print("ENGINEERING_WORK_PHASE "+JSON.stringify(p));return p
func _finish(runtime: Node,id: String,phases: Array,details: Dictionary)->void:
	check(max_work_ratio<=1.00001,id+" finite rotary power retained")
	check(max_force_ratio<=1.00001 and max_drive_power_ratio<=1.00001 and max_brake_power_ratio<=1.00001,id+" finite track force/drive/brake ratings retained")
	var metrics: Dictionary=runtime.observation().metrics
	check(int(metrics.native_ticks)==case_steps and int(metrics.rapier_steps)==case_steps and int(metrics.coupled_steps)==case_steps,id+" exact independent stage counts")
	var result: Dictionary={"case":id,"phases":phases,"steps":case_steps,"maximum_native_queries":max_queries,"maximum_examined":max_examined,"maximum_moves":max_moves,"native_relocations":native_moves,"maximum_work_ratio":max_work_ratio,"maximum_force_ratio":max_force_ratio,"maximum_drive_power_ratio":max_drive_power_ratio,"maximum_brake_power_ratio":max_brake_power_ratio,"metrics":runtime.observation().get("metrics",{})}
	result.merge(details,true);cases.append(result)
	runtime.close();check(not runtime.active() and runtime.fleet.is_empty(),id+" retires all owners")
	runtime.free();await process_frame

func _bucket(id: String)->void:
	var runtime: Node=_fresh(id)
	if not runtime.active():runtime.free();return
	var phases: Array=[]
	var initial_sand: int=_sand(runtime)
	var support: bool=id=="precision_excavator"
	check(_hold(runtime,CARRY,240),id+" carry and settle")
	phases.append(_sample(runtime,"ready"))
	# Approach the actual bank with the carry pose. Shorter arms require a
	# distinct actual cutting approach, not an enlarged transfer radius.
	var destination: float=185.0 if id=="front_loader" else 190.0
	check(_travel(runtime,destination,CARRY,720,0.5),id+" approach bank")
	check(_hold(runtime,CARRY,120,support),id+" ready to cut")
	phases.append(_sample(runtime,"approach"))
	var empty_mass: float=float(runtime.observation().vehicle.mass)
	for i: int in range(720):
		if not _step(runtime,{"brake":true,"tool":true,"equipment_axis":_axis(runtime,CUT)}):break
		if int(_cargo(runtime).get("count",0))>=24:break
		if i%120==119:_sample(runtime,"cut_progress")
	var captured: Dictionary=_cargo(runtime)
	var collected: int=int(captured.get("count",0))
	var cut: Vector2=_focus(runtime)
	phases.append(_sample(runtime,"captured"))
	check(collected>=12,id+" excavates >=12 actual native cells")
	check(_sand(runtime)+collected==initial_sand,id+" native sand plus cargo conserved")
	check(_hold(runtime,CARRY,300),id+" powered lift")
	phases.append(_sample(runtime,"lifted"))
	check(_focus(runtime).y<cut.y-5.0,id+" actual bucket lifts cargo")
	check(float(runtime.observation().vehicle.mass)>empty_mass,id+" cargo adds actual assembly mass")
	if support:check(_hold(runtime,CARRY,240,true),id+" supports stowed")
	var haul_start: Vector2=_position(runtime)
	var unassisted: bool=_travel(runtime,72.0,CARRY,720,0.45)
	var assistance: Array[Dictionary]=[]
	if not unassisted:
		phases.append(_sample(runtime,"unassisted_grade_stall"))
		assistance=_assist_grade(runtime,72.0,CARRY)
	check(_position(runtime).x<=72.0,id+" loaded haul reaches receiving bench")
	check(_hold(runtime,CARRY,120,support),id+" stopped at receiver")
	phases.append(_sample(runtime,"hauled"))
	var haul_end: Vector2=_position(runtime)
	check(haul_start.x-haul_end.x>65.0 and haul_start.y-haul_end.y>5.0,id+" loaded travel across actual grade")
	check(_cargo(runtime).get("tuples",{})==captured.get("tuples",{}) and int(_cargo(runtime).get("count",-1))==collected,id+" exact tuples retained during haul")
	var receiving:=Rect2i(0,250,175,118)
	var before: int=_sand(runtime,receiving)
	for i: int in range(420):
		if not _step(runtime,{"brake":true,"dump":true,"equipment_axis":_axis(runtime,CARRY)}):break
		if int(_cargo(runtime).get("count",-1))==0:break
	check(_hold(runtime,CARRY,120),id+" deposition settles")
	phases.append(_sample(runtime,"deposited"))
	var placed: int=_sand(runtime,receiving)-before
	check(int(_cargo(runtime).get("count",-1))==0 and collected>0,id+" all captured cargo released")
	check(_sand(runtime)==initial_sand and placed>=collected,id+" real receiver gains conserved deposited sand")
	var ledger: Dictionary=runtime.equipment.excavation.telemetry()
	check(bool(ledger.accounting_verified) and int(ledger.removed)==collected and int(ledger.deposited)==collected and int(ledger.carried)==0,id+" unique acknowledged native material ledger")
	await _finish(runtime,id,phases,{"initial_sand":initial_sand,"collected":collected,"placed_in_receiver":placed,"haul_start":haul_start,"haul_end":haul_end,"unassisted":unassisted,"grade_assistance":assistance})

func _grade()->void:
	var id: String="grading_dozer"
	var runtime: Node=_fresh(id)
	if not runtime.active():runtime.free();return
	var phases: Array=[]
	var initial_sand: int=_sand(runtime)
	var raised:=Vector3(-.8,0,0);var lowered:=Vector3(.5,0,0)
	check(_hold(runtime,raised,180),"dozer raised and settles")
	phases.append(_sample(runtime,"dozer_ready"))
	check(_travel(runtime,184.0,raised,480,.5),"dozer approaches aggregate bank")
	check(_hold(runtime,lowered,180),"dozer lowers actual blade")
	phases.append(_sample(runtime,"dozer_lowered"))
	check(runtime.equipment.recenter_grade(128.0,1.0)==OK,"actual blade authors fixed grade")
	var grade: PackedVector2Array=runtime.equipment.excavation.grade_points()
	var before: int=int(runtime.equipment.excavation.telemetry().pushed)
	var start: Vector2=_position(runtime)
	for i: int in range(1800):
		if _position(runtime).x>=265.0:break
		if not _step(runtime,{"drive":.4,"tool":true,"equipment_axis":_axis(runtime,lowered)}):break
		if i%300==299:_sample(runtime,"grading_progress")
	var after: Dictionary=runtime.equipment.excavation.telemetry()
	phases.append(_sample(runtime,"graded"))
	var moved: int=int(after.pushed)-before
	check(moved>=32,"powered grading blade acknowledges >=32 actual moves")
	check(_position(runtime).x-start.x>25.0,"dozer advances during actual grading")
	check(runtime.equipment.excavation.grade_points()==grade and bool(after.accounting_verified),"fixed grade and native custody")
	check(_sand(runtime)==initial_sand and int(after.carried)==0,"dozer conserves all native Sand")
	await _finish(runtime,id,phases,{"initial_sand":initial_sand,"acknowledged_pushes":moved,"work_distance":_position(runtime).x-start.x})

func _recover()->void:
	var id: String="recovery_crawler"
	var runtime: Node=_fresh(id,true)
	if not runtime.active():runtime.free();return
	var phases: Array=[]
	var initial_sand: int=_sand(runtime)
	check(_hold(runtime,Vector3.ZERO,240,true),"recovery crawler deploys supports")
	var peer_def: Dictionary=Definitions.entry("mammoth","raycast_virtual")
	check(runtime.spawn_vehicle(peer_def,Vector2(305,FLOOR-42)),"actual loaded peer staged in wet basin")
	if runtime.fleet.size()!=2:await _finish(runtime,id,phases,{});return
	var peer: Node=runtime.vehicle
	var peer_body: RigidBody2D=peer.chassis_body()
	var peer_index: int=runtime.selected_vehicle
	check(runtime.select_vehicle(0),"select recovery crawler")
	check(_hold(runtime,Vector3.ZERO,180),"wet peer settles under actual ballast")
	var before: Vector2=Equipment._pose(peer_body).origin
	var wet_contacts: int=0
	for row: Dictionary in peer.raycast_contact_rows():
		if bool(row.contact) and int(row.material_id)==2:wet_contacts+=1
	check(wet_contacts>0,"loaded peer has actual native Sand support in wet basin")
	var wet: Dictionary=runtime.world.mechanical_terrain_snapshot(Vector2i(240,FLOOR-20),Vector2i(170,20))
	check(PackedByteArray(wet.get("cells",PackedByteArray())).count(3)>0,"actual native water remains in the recovery basin")
	check(is_equal_approx(peer_body.mass,16.0),"peer retains full stock ballast")
	phases.append(_sample(runtime,"recovery_ready"))
	var apparatus: Node=runtime.equipment
	var aim: Vector2=before-apparatus.tether_mount_point()
	check(_step(runtime,{"brake":true,"winch":true,"aim":aim}),"operator casts rated recovery line")
	var tether: Dictionary=apparatus._tether
	check(not tether.is_empty() and tether.target_ref!=null and tether.target_ref.get_ref()==peer_body,"line attaches actual loaded peer")
	var peak_force: float=0.0;var peak_power: float=0.0
	if not tether.is_empty():
		check(not runtime.retire_vehicle(peer_index),"incoming tether retains peer custody")
		for i: int in range(600):
			if apparatus._tether.is_empty():break
			if not _step(runtime,{"brake":true,"reel":1.0}):break
			var work: Dictionary=apparatus.refresh_observation().recovery.step
			peak_force=maxf(peak_force,float(work.get("applied_tension",0.0)));peak_power=maxf(peak_power,float(work.get("motor_power",0.0)))
			if Equipment._pose(peer_body).origin.x<before.x-30.0:break
	var after: Vector2=Equipment._pose(peer_body).origin
	check(before.x-after.x>10.0 and peak_force>0.0,"actual loaded peer pulled over wet substrate")
	check(peak_force<=20000.0001 and peak_power<=60000.0001,"finite winch force and motor power")
	check(is_equal_approx(peer_body.mass,16.0),"loaded peer retains ballast after recovery")
	if not apparatus._tether.is_empty():check(_step(runtime,{"brake":true,"winch":true}),"operator releases line")
	check(apparatus._tether.is_empty(),"tether released")
	check(_sand(runtime)==initial_sand,"wet recovery retains native Sand")
	phases.append(_sample(runtime,"recovery_complete"))
	await _finish(runtime,id,phases,{"peer_before":before,"peer_after":after,"peer_travel":before.x-after.x,"wet_contact_rows":wet_contacts,"peak_force":peak_force,"peak_motor_power":peak_power,"initial_sand":initial_sand})
