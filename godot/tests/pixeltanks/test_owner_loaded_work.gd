extends SceneTree
const Runtime=preload("res://scripts/machinery_lab/machinery_runtime.gd")
const Definitions=preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
const CARRY=Vector3(-1.5,-.05,-1.2)
const CUT=Vector3(0,.9,-.8)
const PLACE=Vector3(-.5,.65,-.65)
var runtime:Node
var failures:Array[String]=[]
var phases:Array=[]
var phase_name:String=""
var phase_peak:float=0
var all_peak:float=0
var first_problem:Dictionary={}
var initial_sand:int=0
var native_moves:int=0
var checks:int=0
var samples:Array=[]
var output:String=OS.get_environment("CYBERSAND_OWNER_TANKS_OUTPUT")
var target_load:int=128
var held_brake:bool=false
var picture:TextureRect
var images:Array[String]=[]
var max_work_ratio:float=0.0
var max_force_ratio:float=0.0
var first_native_refusal:Dictionary={}
var graphical:bool=false
var input_runs:Array=[]
var latch_events:Array=[]
# Actual ordinary Owner Workyard recipe and operator inputs. This case captures
# native cargo, lifts it, stows real feet, returns and deposits every stored cell.
# No post-start terrain edits, fixed chassis, pose assignment or direct cargo API.
func _initialize()->void:call_deferred("_run")
func _brake(value:bool)->void:
	latch_events.append({"before_tick":runtime.tick,"brake_latched":value})
	held_brake=value
	if runtime.vehicle.has_method("set_brake_latched"):
		runtime.vehicle.set_brake_latched(value)
		held_brake=false

func _check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures.append(label)
func _pose(target:Vector3)->Vector3:
	var actuators:Array=runtime.equipment.refresh_observation().actuators
	var result:=Vector3.ZERO
	for i:int in range(mini(3,actuators.size())):result[i]=clampf((target[i]-float(actuators[i].target))/(float(runtime.config.definition.equipment.get("actuator_speed",1.2))/60.0),-.7,.7)
	return result
func _sand()->int:
	var crop:Dictionary=runtime.world.mechanical_terrain_snapshot(Vector2i.ZERO,Vector2i(1024,512))
	return PackedByteArray(crop.get("cells",PackedByteArray())).count(2)
func _com()->Vector2:
	var weighted:=Vector2.ZERO;var mass:float=0
	for b:RigidBody2D in runtime.vehicle.assembly_bodies():
		var direct:PhysicsDirectBodyState2D=PhysicsServer2D.body_get_direct_state(b.get_rid())
		var p:Transform2D=PhysicsServer2D.body_get_state(b.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
		weighted+=(p*(direct.center_of_mass_local if direct!=null else b.center_of_mass))*b.mass;mass+=b.mass
	return weighted/maxf(mass,.001)
func _sample()->Dictionary:
	var s:Dictionary=runtime.observation();var v:Dictionary=s.vehicle;var e:Dictionary=s.equipment
	return {"phase":phase_name,"tick":runtime.tick,"position":s.position,"pitch":v.rotation,"peak_pitch":phase_peak,"assembly_com":_com(),"mass":v.mass,"cargo":e.bucket_cells,"cargo_mass":e.bucket_mass_estimate,"mouth":runtime.equipment.tool_focus_point(),"feet":e.outriggers,"friction":e.get("support_friction",0.85),"brake_latched":v.get("brake_latched",false),"held_brake":held_brake,"contacts":v.wheels,"actuators":e.actuators}
func _capture(name:String)->void:
	if not graphical:return
	runtime.set_view(Rect2i(0,200,400,225))
	runtime.refresh_render(true)
	await process_frame
	await RenderingServer.frame_post_draw
	var path:String=output.path_join("workyard-"+name+".png")
	var captured:Image=root.get_texture().get_image()
	_check(not captured.is_empty() and captured.save_png(path)==OK,"real frame "+name)
	images.append(path)
func _phase(name:String)->void:
	if not phase_name.is_empty():
		phases.append(_sample())
		await _capture(phase_name)
	phase_name=name;phase_peak=0
func _step(action:Dictionary)->bool:
	var previous:int=runtime.tick;var physical:int=runtime.bridge.manual_step_count()
	action["brake"]=held_brake
	var recorded:Dictionary=action.duplicate(true)
	if recorded.has("equipment_axis"):
		var axis:Vector3=recorded.equipment_axis
		recorded.equipment_axis=[axis.x,axis.y,axis.z]
	if not input_runs.is_empty() and input_runs[-1].action==recorded:
		input_runs[-1].count+=1
	else:
		input_runs.append({"first_tick":previous+1,"count":1,"action":recorded})
	var s:Dictionary=runtime.step(action,true)
	var soil:Dictionary=s.material.get("terramechanics",{})
	if runtime.failed or runtime.tick!=previous+1 or s.native_tick!=runtime.tick or runtime.bridge.manual_step_count()!=physical+1 or not soil.get("ok",false) or soil.get("lost_cells",1)!=0 or soil.get("removed_cells",-1)!=soil.get("deposited_cells",-2) or soil.get("examined_cells",999999)>24576 or soil.get("removed_cells",99)>48:
		first_native_refusal={"tick":previous,"error":runtime.last_error,"material":s.material,"vehicle":s.vehicle}
		_check(false,"actual turn refused "+str(previous)+" "+runtime.last_error);return false
	native_moves+=int(soil.removed_cells)
	var v:Dictionary=s.vehicle;phase_peak=maxf(phase_peak,absf(v.rotation));all_peak=maxf(all_peak,absf(v.rotation))
	if first_problem.is_empty() and absf(v.rotation)>.85:first_problem=_sample()
	if runtime.tick%60==0:samples.append({"phase":phase_name,"tick":runtime.tick,"position":s.position,"pitch":v.rotation,"com":_com(),"cargo":s.equipment.bucket_cells,"speed":v.travel_speed})
	for key:String in ["actuator_work","support_work"]:
		var w:Dictionary=s.equipment.get(key,{})
		max_work_ratio=maxf(max_work_ratio,float(w.get("positive_work_bound",0))/maxf(.0001,float(w.get("energy_budget",1))))
		if float(w.get("positive_work_bound",0))>float(w.get("energy_budget",1))+.0001:_check(false,"finite "+key);return false
	var track:Dictionary=v.track_lab
	var rating:float=float(runtime.config.definition.drive_torque)/float(runtime.config.definition.wheel_radius)
	var braking:bool=held_brake or bool(v.get("brake_latched",false))
	max_force_ratio=maxf(max_force_ratio,float(track.get("traction_absolute",0.0))/(float(track.get("maximum_brake_force",rating*2)) if braking else rating))
	if max_force_ratio>1.00001:_check(false,"unchanged finite track motor");return false
	if not bool(s.equipment.excavation.get("accounting_verified",false)):_check(false,"native cargo accounting");return false
	return true
func _hold(target:Vector3,count:int,toggle:bool=false)->void:
	for i:int in range(count):
		if not _step({"equipment_axis":_pose(target),"outriggers":toggle and i==0}):break
func _run()->void:
	if output.is_empty():output="user://pixeltanks/owner-loaded-work"
	DirAccess.make_dir_recursive_absolute(output)
	graphical=DisplayServer.get_name()!="headless"
	if graphical:
		root.size=Vector2i(1280,720)
		picture=TextureRect.new()
		picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		picture.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
		picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		root.add_child(picture)
	var d:Dictionary=Definitions.entry("excavator","raycast_virtual")
	runtime=Runtime.new();root.add_child(runtime)
	_check(runtime.configure({"definition":d,"environment":"owner_workyard","extent":Vector2i(1024,512),"workers":1}),"ordinary authored workyard admission")
	if not runtime.active():quit(1);return
	if graphical:picture.texture=runtime.viewport.get_texture()
	runtime.vehicle.show_overlay=true
	await process_frame
	initial_sand=_sand()
	_brake(true)
	await _phase("carry_settle");_hold(CARRY,240)
	_brake(false)
	await _phase("approach")
	for i:int in range(1200):
		if runtime.observation().position.x>=200:break
		if not _step({"drive":.45,"equipment_axis":_pose(CARRY)}):break
	_check(runtime.observation().position.x>=200,"approaches working face")
	_brake(true)
	await _phase("deploy_supports");_hold(CARRY,240,true)
	await _phase("collect")
	for i:int in range(1600):
		if int(runtime.equipment.refresh_observation().bucket_cells)>=target_load:break
		if not _step({"tool":true,"equipment_axis":_pose(CUT)}):break
	var captured:int=int(runtime.equipment.refresh_observation().bucket_cells)
	_check(captured>=target_load,"captures requested real load")
	_check(_sand()+captured==initial_sand,"capture conserves World and native cargo")
	await _phase("loaded_lift");_hold(CARRY,480)
	await _phase("loaded_hold");_hold(CARRY,240)
	await _phase("stow_supports");_hold(CARRY,240,true)
	_brake(false)
	await _phase("loaded_return")
	for i:int in range(1800):
		if runtime.observation().position.x<=100:break
		if not _step({"drive":-.35,"equipment_axis":_pose(CARRY)}):break
	_check(runtime.observation().position.x<=100,"loaded return reaches receiver")
	_brake(true)
	await _phase("place_pose");_hold(PLACE,480,true)
	await _phase("deposit")
	for i:int in range(420):
		if int(runtime.equipment.refresh_observation().bucket_cells)==0:break
		if not _step({"dump":true,"equipment_axis":_pose(PLACE)}):break
	await _phase("settled_delivery");_hold(PLACE,180)
	var final_cargo:int=int(runtime.equipment.refresh_observation().bucket_cells)
	_check(final_cargo==0,"deposits all actual cargo")
	_check(_sand()==initial_sand,"delivery returns all captured material to World")
	_check(_sand()+final_cargo==initial_sand,"complete World plus cargo conservation")
	phases.append(_sample())
	await _capture(phase_name)
	_check(all_peak<0.35,"actual loaded route stays below twenty degrees pitch")
	_check(max_work_ratio<=1.00001 and max_force_ratio<=1.00001,"finite physical power and motor bounds")
	var cut_y:float=0.0;var lift_y:float=0.0
	for phase:Dictionary in phases:
		if phase.phase=="collect":cut_y=Vector2(phase.mouth).y
		if phase.phase=="loaded_lift":lift_y=Vector2(phase.mouth).y
	_check(cut_y-lift_y>15.0,"actual collected load lifts clear of the cutting face")
	var sources:Dictionary={}
	for path:String in ["scripts/pixeltanks/pixeltanks_vehicle.gd","scripts/pixeltanks/pixeltanks_vehicle_definition.gd","scripts/pixeltanks/pixeltanks_worlds.gd","scripts/pixeltanks/pixeltanks_terrain.gd","scripts/pixeltanks/pixeltanks_runtime.gd","scripts/machinery_lab/machinery_runtime.gd","scripts/pixeltanks/pixeltanks_equipment.gd","scripts/machinery_lab/equipment.gd","track_lab/models/raycast_track.gd","tests/pixeltanks/test_owner_loaded_work.gd"]:
		sources[path]=FileAccess.get_sha256("res://"+path)
	var native_library:String="cybersand_native.windows.x86_64.dll" if OS.get_name()=="Windows" else "libcybersand_native.linux.x86_64.so"
	var rapier_library:String="libgodot_rapier.windows.x86_64-pc-windows-msvc.dll" if OS.get_name()=="Windows" else "libgodot_rapier.linux.x86_64-unknown-linux-gnu.so"
	var report:Dictionary={"schema":1,"input_runs":input_runs,"latch_events":latch_events,"final_cargo":final_cargo,"conserved_inventory":_sand()+final_cargo,"native_sha256":FileAccess.get_sha256("res://addons/cybersand_native/bin/"+native_library),"rapier_sha256":FileAccess.get_sha256("res://addons/godot-rapier2d/bin/"+rapier_library),"godot":Engine.get_version_info(),"renderer":DisplayServer.get_name(),"platform":OS.get_name(),"sources_sha256":sources,"screenshots":images,"dt":Runtime.DT,"maximum_work_ratio":max_work_ratio,"maximum_track_force_ratio":max_force_ratio,"first_native_refusal":first_native_refusal,"target_load":target_load,"definition":Definitions.portable(d),"checks":checks,"failures":failures,"turns":runtime.tick,"peak_pitch":all_peak,"captured":captured,"initial_sand":initial_sand,"final_sand":_sand(),"native_moves":native_moves,"first_problem":first_problem,"phases":phases,"samples":samples,"source":OS.get_environment("MECHANOGENESIS_SOURCE_SHA"),"owner_physically_qualified":false}
	var f:=FileAccess.open(output.path_join("loaded.json"),FileAccess.WRITE);f.store_string(JSON.stringify(report,"\t"));f.close()
	print("OWNER_LOADED_WORK "+JSON.stringify({"checks":checks,"report":output.path_join("loaded.json"),"target":target_load,"captured":captured,"turns":runtime.tick,"peak":all_peak,"failures":failures}))
	if graphical:picture.texture=null
	runtime.close();runtime.free();quit(0 if failures.is_empty() else 1)
