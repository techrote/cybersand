extends SceneTree
# Reconstructed supplementary harness from the prior independent evidence.
# Original unpublished historical traffic fixture remains unqualified.
const Runtime=preload("res://scripts/machinery_lab/machinery_runtime.gd")
const EXTENT=Vector2i(1024,512)
var failed: bool=false
func _initialize()->void: call_deferred("_run")
func _run()->void:
	var variants: Array=[["legacy",false,false,false,false,false],["shear",true,false,false,false,false],["berm",false,false,false,true,false],["pressure_berm",false,true,false,true,false],["all",true,true,true,true,false],["bearing",false,true,false,true,true],["bearing_all",true,true,true,true,true]]
	var selected: String=OS.get_environment("CYBERSAND_BEARING_MODE")
	var selected_fixture: String=OS.get_environment("CYBERSAND_BEARING_FIXTURE")
	for mode: Array in variants:
		if not selected.is_empty() and str(mode[0])!=selected: continue
		if selected_fixture.is_empty() or selected_fixture=="grade": await _trial(mode,"grade",56)
		if selected_fixture.is_empty() or selected_fixture=="traffic_earth": await _trial(mode,"traffic_earth",56)
		if selected_fixture.is_empty() or selected_fixture=="traffic_sand": await _trial(mode,"traffic_sand",2)
	quit(1 if failed else 0)
func _trial(mode: Array, kind: String, material: int)->void:
	var runtime: Node=Runtime.new();root.add_child(runtime)
	if not runtime.configure({"vehicle":"mammoth","architecture":"raycast_virtual","environment":"open_sandbox","extent":EXTENT,"workers":4,"consolidated_shear":mode[1],"pressure_consolidation":mode[2],"distributed_pressure":mode[3],"gravity_bounded_berms":mode[4],"bearing_redistribution":mode[5]}):
		printerr("ADMISSION "+runtime.last_error);failed=true;runtime.free();return
	var start: Vector2=runtime.observation().position
	var top: int=roundi(start.y+30)
	var depth: int=24
	var ok: bool=runtime.world.diagnostic_fill_rect(Vector2i.ZERO,EXTENT,0)
	for x: int in range(0,EXTENT.x,8):
		var y: int=top-clampi(int((x-160)/8.0),0,40) if kind=="grade" else top
		ok=ok and runtime.world.diagnostic_fill_rect(Vector2i(x,y),Vector2i(8,depth),material)
		ok=ok and runtime.world.diagnostic_fill_rect(Vector2i(x,y+depth),Vector2i(8,EXTENT.y-y-depth),58)
	if kind=="traffic_sand":
		# The independently corrected Sand fixture retains these exact walls.
		ok=ok and runtime.world.diagnostic_fill_rect(Vector2i(0,0),Vector2i(4,EXTENT.y),58)
		ok=ok and runtime.world.diagnostic_fill_rect(Vector2i(EXTENT.x-4,0),Vector2i(4,EXTENT.y),58)
	ok=ok and runtime._sync_terrain()
	if not ok:
		printerr("TERRAIN "+runtime.last_error);failed=true;runtime.free();return
	var initial_count: int=_count(runtime,material)
	var initial_tops: PackedInt32Array=_tops(runtime,top)
	var moves: int=0
	var redistributed: int=0
	var peak_queries: int=0
	var peak_exam: int=0
	var phases: Array=[]
	var samples: Array=[]
	var valid: bool=initial_count>=0 and initial_tops.size()==1016
	var sequence: Array=[[0.0,true,180]]
	if kind=="grade": sequence.append([.8,false,2400])
	else:
		for pass_i: int in range(6):
			sequence.append([.65 if pass_i%2==0 else -.65,false,450])
			sequence.append([0.0,true,120])
	for phase: Array in sequence:
		var p: Vector2=runtime.observation().position
		var max_hull: int=0
		var slip: float=0.0
		var phase_moves: int=0
		var phase_redistributed: int=0
		var hull_ticks: int=0
		var phase_turns: int=0
		var started: int=Time.get_ticks_usec()
		for turn: int in range(int(phase[2])):
			var before: int=runtime.tick
			var physics_before: int=runtime.bridge.manual_step_count()
			var state: Dictionary=runtime.step({"drive":phase[0],"brake":phase[1],"terrain_assist":true},true)
			var soil: Dictionary=state.material.get("terramechanics",{})
			var v: Dictionary=state.vehicle
			var track: Dictionary=v.get("track_lab",{})
			var force: float=float(runtime.config.definition.drive_torque)/float(runtime.config.definition.wheel_radius)
			valid=valid and not bool(state.failed) and runtime.tick==before+1 and int(state.native_tick)==runtime.tick and runtime.bridge.manual_step_count()==physics_before+1 and bool(soil.get("ok",false))
			valid=valid and int(soil.get("lost_cells",1))==0 and int(soil.get("removed_cells",-1))==int(soil.get("deposited_cells",-2)) and int(soil.get("removed_cells",99))<=48 and int(soil.get("examined_cells",99999))<=24576 and int(soil.get("history_count",99999))<=16384 and int(state.collider_count)<=32768
			valid=valid and int(soil.get("recovery_protection_violations",1))==0
			valid=valid and (str(soil.get("bearing_redistribution_profile",""))=="bearing_redistribution_v2")==bool(mode[5])
			var filled: int=int(soil.get("bearing_redistribution_moves",0))
			valid=valid and filled>=0 and filled<=int(soil.get("removed_cells",0))
			valid=valid and int(v.get("native_contact_queries",999))<=int(v.get("native_contact_query_limit",20)) and float(track.get("traction_absolute",0.0))<=(float(track.get("maximum_brake_force",force*2.0)) if phase[1] else force)+.0001
			valid=valid and float(track.get("drive_power_bound_used",0.0))<=force*float(runtime.config.definition.target_speed)+.0001
			for contact: Dictionary in runtime.vehicle.raycast_contact_rows():
				valid=valid and absf(float(contact.traction_applied))<=float(contact.terrain_mu)*float(contact.normal_load)+.0001 and absf(float(contact.support_distance_offset))<=.75
			if not valid: break
			phase_turns+=1
			var body: PhysicsDirectBodyState2D=PhysicsServer2D.body_get_direct_state(runtime.vehicle.chassis_body().get_rid())
			var hull: int=body.get_contact_count() if body!=null else 0
			max_hull=maxi(max_hull,hull);hull_ticks+=int(hull>0);slip+=float(v.slip_ratio)
			phase_moves+=int(soil.removed_cells)
			phase_redistributed+=filled
			peak_queries=maxi(peak_queries,int(v.native_contact_queries));peak_exam=maxi(peak_exam,int(soil.examined_cells))
			if turn%120==0:
				samples.append({"tick":runtime.tick,"position":v.position,"hull":hull,"slip":v.slip_ratio,"loads":runtime.vehicle.raycast_contact_rows(),"soil":soil.get("contacts",[])})
				await process_frame
			if kind=="grade" and not phase[1] and Vector2(state.position).x>=480 and start.y-Vector2(state.position).y>=28: break
		var final: Vector2=runtime.observation().position
		moves+=phase_moves
		redistributed+=phase_redistributed
		var tops: PackedInt32Array=_tops(runtime,top)
		valid=valid and tops.size()==initial_tops.size()
		var berm: int=0
		var rut: int=0
		var relief: int=0
		for i: int in range(mini(tops.size(),initial_tops.size())):
			var d: int=tops[i]-initial_tops[i]
			berm=maxi(berm,-d);rut=maxi(rut,d);relief+=absi(d)
		var elapsed_ms: float=(Time.get_ticks_usec()-started)/1000.0
		phases.append({"command":phase,"turns":phase_turns,"delta":final-p,"final":final,"directional_travel":(final.x-p.x)*signf(float(phase[0])),"max_hull":max_hull,"hull_ticks":hull_ticks,"mean_slip":slip/maxi(1,phase_turns),"moves":phase_moves,"redistributed":phase_redistributed,"peak_berm":berm,"peak_rut":rut,"integrated_relief":relief,"elapsed_ms":elapsed_ms,"metrics":runtime.observation().metrics})
		if not valid: break
	var final: Vector2=runtime.observation().position
	var final_count: int=_count(runtime,material)
	valid=valid and final_count==initial_count and is_equal_approx(float(runtime.observation().vehicle.ballast_mass),4.0)
	var report: Dictionary={"profile":mode[0],"fixture":kind,"source":OS.get_environment("MECHANOGENESIS_SOURCE_SHA"),"reconstructed":true,"start":start,"final":final,"travel":final.x-start.x,"rise":start.y-final.y,"crest":final.x>=480 and start.y-final.y>=28,"valid":valid,"material_count":initial_count,"final_count":final_count,"moves":moves,"redistributed":redistributed,"peak_queries":peak_queries,"peak_exam":peak_exam,"phases":phases,"metrics":runtime.observation().metrics}
	print("BEARING_TRAFFIC "+JSON.stringify(report))
	var out: String=OS.get_environment("CYBERSAND_BEARING_EVIDENCE")
	if not out.is_empty():
		DirAccess.make_dir_recursive_absolute(out)
		var f: FileAccess=FileAccess.open(out.path_join(str(mode[0])+"-"+kind+".json"),FileAccess.WRITE)
		if f==null: valid=false
		else: f.store_string(JSON.stringify({"result":report,"samples":samples}));f.close()
	failed=failed or not valid
	runtime.close();runtime.free();await process_frame
func _count(runtime: Node,material: int)->int:
	var crop: Dictionary=runtime.world.mechanical_terrain_snapshot(Vector2i.ZERO,EXTENT)
	return PackedByteArray(crop.get("cells",PackedByteArray())).count(material) if bool(crop.get("ok",false)) else -1
func _tops(runtime: Node,top: int)->PackedInt32Array:
	var crop: Dictionary=runtime.world.mechanical_terrain_snapshot(Vector2i(4,top-48),Vector2i(1016,96))
	var cells: PackedByteArray=crop.get("cells",PackedByteArray())
	var tops: PackedInt32Array=PackedInt32Array()
	if not bool(crop.get("ok",false)) or cells.size()!=1016*96: return tops
	tops.resize(1016);tops.fill(top+48)
	for x: int in range(1016):
		for y: int in range(96):
			if cells[y*1016+x]!=0: tops[x]=top-48+y;break
	return tops
