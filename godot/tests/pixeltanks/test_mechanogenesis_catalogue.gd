extends "res://tests/pixeltanks/test_mechanogenesis_locomotion.gd"
const Runtime=preload("res://scripts/machinery_lab/machinery_runtime.gd")
var cases:Array=[]
var steps:int=0
func _initialize()->void: call_deferred("_run")
func _source()->Dictionary:
	var rows:Dictionary={}
	var paths:Array[String]=["scripts/pixeltanks/pixeltanks_vehicle.gd","scripts/pixeltanks/pixeltanks_vehicle_definition.gd","scripts/pixeltanks/pixeltanks_articulated_vehicle.gd","scripts/pixeltanks/pixeltanks_runtime.gd","scripts/pixeltanks/pixeltanks_terrain.gd","scripts/pixeltanks/pixeltanks_equipment.gd","scripts/machinery_lab/equipment.gd","scripts/machinery_lab/machinery_runtime.gd","track_lab/models/raycast_track.gd","tests/pixeltanks/test_mechanogenesis_catalogue.gd"]
	if OS.get_name()=="Windows":
		paths.append_array(["addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll","addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"])
	elif OS.get_name()=="Linux":
		paths.append_array(["addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so","addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so"])
	for path:String in paths:
		rows[path]=FileAccess.get_sha256("res://"+path)
	return rows
func _pose_axis(runtime:Node)->Vector3:
	if str(runtime.config.definition.equipment.kind)!="excavator": return Vector3.ZERO
	var rows:Array=runtime.equipment.refresh_observation().actuators
	var targets:=Vector3(-1.50,-.05,-1.20)
	var command:=Vector3.ZERO
	for i:int in range(mini(3,rows.size())): command[i]=clampf((targets[i]-float(rows[i].target))/(1.2*DT),-.4,.4)
	return command
func _catalogue_phase(runtime:Node,drive:float,brake:bool,count:int)->Dictionary:
	var origin:Vector2=runtime.observation().position
	var previous:Vector2=origin
	var valid:bool=true
	var peak_pitch:float=0
	var tail_speed:float=0
	var maximum_queries:int=0
	var supported:int=0
	var peak_load:float=0
	var pose_speeds:Array=[]
	for i:int in range(count):
		var before:int=runtime.tick
		var physics_before:int=runtime.bridge.manual_step_count()
		var state:Dictionary=runtime.step({"drive":drive,"brake":brake,"equipment_axis":_pose_axis(runtime)},true)
		steps+=runtime.tick-before
		var soil:Dictionary=state.material.get("terramechanics",{})
		valid=valid and runtime.tick==before+1 and int(state.native_tick)==runtime.tick and runtime.bridge.manual_step_count()==physics_before+1 and not runtime.failed and bool(soil.get("ok",false)) and int(soil.get("lost_cells",-1))==0 and int(soil.get("removed_cells",-1))==int(soil.get("deposited_cells",-2))
		valid=valid and int(soil.get("removed_cells",99))<=48 and int(soil.get("examined_cells",99999))<=24576
		for row:Dictionary in runtime.vehicle.raycast_contact_rows():
			valid=valid and absf(float(row.traction_applied))<=float(row.terrain_mu)*float(row.normal_load)+.0001
			if not bool(row.contact): valid=valid and is_zero_approx(row.normal_load) and is_zero_approx(row.traction_applied)
		if not valid: break
		var movement:Vector2=(Vector2(state.position)-previous)/DT
		if i>=count-60: tail_speed+=movement.length()
		if i%30==0: pose_speeds.append(movement.x)
		previous=state.position
		peak_pitch=maxf(peak_pitch,absf(state.vehicle.rotation))
		peak_load=maxf(peak_load,float(state.vehicle.normal_load_estimate))
		maximum_queries=maxi(maximum_queries,int(state.vehicle.native_contact_queries))
		supported+=int(int(state.vehicle.contact_count)>0)
	return {"valid":valid,"distance":previous.x-origin.x,"mean_tail_abs_speed":tail_speed/mini(count,60),"peak_pitch":peak_pitch,"maximum_queries":maximum_queries,"supported_turns":supported,"peak_normal_load":peak_load,"pose_speeds":pose_speeds,"steps":count}
func _run()->void:
	check(ClassDB.class_exists("RapierPhysicsServer2D") and ClassDB.class_exists("CyberNativeCellWorld"),"catalogue requires actual selected native/Rapier owners")
	var source_before:Dictionary=_source()
	var original_children:int=root.get_child_count()
	for id:String in Definitions.IDS:
		var runtime:Node=Runtime.new()
		root.add_child(runtime)
		var definition:Dictionary=Definitions.entry(id,"raycast_virtual")
		if not runtime.configure({"definition":definition,"environment":"proving_ground","extent":Vector2i(1024,512),"workers":1}):
			print("CATALOGUE_CONFIG_FAIL "+id+" "+runtime.last_error)
			quit(1)
			return
		await process_frame
		var phases:Dictionary={}
		phases.prepare=_catalogue_phase(runtime,0,true,360)
		var prepared:Dictionary=runtime.observation()
		phases.forward=_catalogue_phase(runtime,.5,false,180)
		phases.stop=_catalogue_phase(runtime,0,true,180)
		phases.reverse=_catalogue_phase(runtime,-.5,false,180)
		phases.final_stop=_catalogue_phase(runtime,0,true,180)
		var finish:Dictionary=runtime.observation()
		var ideal:float=float(definition.target_speed)*.5*3.0
		var bound:int=int(definition.wheel_count)*int(definition.section_count)*5
		for phase:Dictionary in phases.values(): check(bool(phase.valid) and int(phase.maximum_queries)<=bound,id+" completes every bounded conservative coupled turn")
		check(float(phases.forward.distance)>ideal*.6 and float(phases.forward.distance)<ideal*1.1,id+" actual forward progress follows finite rated profile")
		check(-float(phases.reverse.distance)>ideal*.5 and -float(phases.reverse.distance)<ideal*1.1,id+" actual reverse transition follows finite rated profile")
		check(absf(phases.stop.distance)<6.0 and absf(phases.final_stop.distance)<6.0 and float(phases.stop.mean_tail_abs_speed)<1.0 and float(phases.final_stop.mean_tail_abs_speed)<1.0,id+" bounded real stopping response")
		check(is_equal_approx(float(prepared.vehicle.mass),float(finish.vehicle.mass)),id+" controls preserve actual fitted/equipment mass")
		var bodies:Array[int]=[]
		_collect_mechanics(runtime,bodies)
		var native_identity:int=runtime.world.get_instance_id()
		runtime.close()
		runtime.free()
		var retired:bool=true
		for identity:int in bodies: retired=retired and not is_instance_id_valid(identity)
		check(retired and not is_instance_id_valid(native_identity),id+" retires actual bodies joints and native World")
		cases.append({"vehicle":id,"definition":Definitions.portable(definition),"phases":phases,"prepared":prepared.vehicle,"equipment":prepared.equipment,"final":finish.vehicle,"all_bodies_retired":retired,"fully_settled_stop":float(phases.stop.mean_tail_abs_speed)<.15,"fully_settled_final_stop":float(phases.final_stop.mean_tail_abs_speed)<.15})
		print("CATALOGUE_PROGRESS "+JSON.stringify({"vehicle":id,"mass":prepared.vehicle.mass,"bodies":prepared.vehicle.body_count,"forward":phases.forward.distance,"stop":phases.stop.mean_tail_abs_speed,"reverse":phases.reverse.distance,"final_stop":phases.final_stop.mean_tail_abs_speed,"pitch":phases.prepare.peak_pitch,"valid":not finish.failed,"retired":retired}))
		await process_frame
	var source_after:Dictionary=_source()
	check(source_before==source_after,"runtime source remains frozen during catalogue qualification")
	check(root.get_child_count()==original_children and cases.size()==Definitions.IDS.size(),"all ordinary catalogue specimens complete and retire")
	var progress:Dictionary={}
	for trial:Dictionary in cases: progress[trial.vehicle]=trial.phases.forward.distance
	check(float(progress.scout)>float(progress.mammoth)*1.3 and float(progress.proteus)>float(progress.terraformer)*1.3,"measured catalogue mobility retains real differentiated operating profiles")
	var report:Dictionary={"schema_version":1,"checks":checks,"failures":failures,"godot":Engine.get_version_info(),"platform":OS.get_name(),"source_files_sha256":source_before,"source_stable":source_before==source_after,"probe_sha256":FileAccess.get_sha256("res://tests/pixeltanks/test_mechanogenesis_catalogue.gd"),"coupled_steps":steps,"cases":cases,"all_scene_owners_retired":root.get_child_count()==original_children,"physical_owner_acceptance":false,"scope":"Actual ordinary factory equipment, fitted stock, finite Carry target for Excavator, shared native/Rapier steps on original Proving Ground apron; no cargo or teleport."}
	var output:String=OS.get_environment("CYBERSAND_MECHANOGENESIS_CATALOGUE_REPORT")
	if not output.is_empty():
		var file:FileAccess=FileAccess.open(output,FileAccess.WRITE)
		check(file!=null,"catalogue receipt opens")
		if file!=null:
			report.checks=checks
			file.store_string(JSON.stringify(report,"\t")+"\n")
			file.close()
	print("MECHANOGENESIS_CATALOGUE "+JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)

func _collect_mechanics(node:Node,identities:Array[int])->void:
	if node is RigidBody2D or node is Joint2D: identities.append(node.get_instance_id())
	for child:Node in node.get_children(): _collect_mechanics(child,identities)
