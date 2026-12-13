extends SceneTree
# Ordinary Workshop buttons and physical keyboard events, with an offline fixed
# coupled clock. The production _input_state and pose buttons author every action.
var workshop:Node
var runtime:Node
var checks:int=0
var failures:Array[String]=[]
var events:Array=[]
var inputs:Array=[]
var phases:Array=[]
var images:Array=[]
var peak_pitch:float=0.0
var initial_sand:int=0
var captured:int=0
var phase:String="startup"
var terminal:Dictionary={}
var output:String=OS.get_environment("CYBERSAND_OWNER_TANKS_OUTPUT")
func _initialize()->void:call_deferred("_run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures.append(label);printerr("OWNER_UI_WORK_FAIL "+label)
func key(code:Key,pressed:bool)->void:
	var event:=InputEventKey.new();event.physical_keycode=code;event.keycode=code;event.pressed=pressed
	Input.parse_input_event(event);Input.flush_buffered_events()
	events.append({"before_tick":runtime.tick,"physical_keycode":code,"pressed":pressed})
func tap(code:Key)->void:key(code,true);key(code,false)
func click(caption:String)->void:
	await process_frame
	var selected:Button
	for button:Node in workshop.find_children("*","Button",true,false):
		if button.text==caption and button.is_visible_in_tree():selected=button;break
	if selected==null:check(false,"visible button "+caption);return
	var where:Vector2=selected.get_global_rect().get_center()
	var move:=InputEventMouseMotion.new();move.position=where;move.global_position=where;Input.parse_input_event(move)
	for pressed:bool in [true,false]:
		var event:=InputEventMouseButton.new();event.position=where;event.global_position=where;event.button_index=MOUSE_BUTTON_LEFT;event.pressed=pressed
		Input.parse_input_event(event);Input.flush_buffered_events()
	events.append({"before_tick":runtime.tick,"mouse_click":caption,"position":where})
	await process_frame
func sand()->int:
	return PackedByteArray(runtime.world.mechanical_terrain_snapshot(Vector2i.ZERO,Vector2i(1024,512)).cells).count(2)
func step()->bool:
	var before:int=runtime.tick;var physical:int=runtime.bridge.manual_step_count()
	var action:Dictionary=workshop._input_state()
	var recorded:Dictionary=action.duplicate(true)
	if recorded.has("equipment_axis"):
		var axis:Vector3=recorded.equipment_axis;recorded.equipment_axis=[axis.x,axis.y,axis.z]
	if recorded.has("aim"):recorded.erase("aim")
	if not inputs.is_empty() and inputs[-1].action==recorded:inputs[-1].count+=1
	else:inputs.append({"first_tick":before+1,"count":1,"action":recorded})
	var state:Dictionary=runtime.step(action,true)
	var soil:Dictionary=state.material.get("terramechanics",{})
	if runtime.failed or runtime.tick!=before+1 or state.native_tick!=runtime.tick or runtime.bridge.manual_step_count()!=physical+1 or not soil.get("ok",false) or int(soil.get("lost_cells",1))!=0 or int(soil.get("removed_cells",-1))!=int(soil.get("deposited_cells",-2)) or int(soil.get("removed_cells",99))>48 or int(soil.get("examined_cells",999999))>24576:
		terminal={"tick":before,"error":runtime.last_error,"state":state};return false
	peak_pitch=maxf(peak_pitch,absf(float(state.vehicle.rotation)))
	if runtime.tick%60==0:await process_frame
	return true
func hold(count:int)->void:
	for i:int in range(count):
		if not await step():break
func mark(name:String)->void:
	phase=name
	workshop._message="Recorded ordinary work cycle: "+name.replace("_"," ")
	workshop._refresh_clock=1.0
	await process_frame
	var state:Dictionary=runtime.observation()
	phases.append({"phase":phase,"tick":runtime.tick,"position":state.position,"pitch":state.vehicle.rotation,"cargo":state.equipment.bucket_cells,"mass":state.vehicle.mass,"assembly_com":state.vehicle.assembly_center_of_mass,"brake_latched":state.vehicle.brake_latched,"equipment_mode":workshop._equipment_mode,"pose_preset":workshop._equipment_pose,"actuators":state.equipment.actuators,"supports":state.equipment.outriggers})
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		var path:String=output.path_join("ui-work-"+phase+".png")
		var img:Image=root.get_texture().get_image()
		if not img.is_empty() and img.save_png(path)==OK:images.append(path)
		else:failures.append("real UI frame "+phase)
func choose(caption:String)->void:
	await click(caption)
	await step() # All keys are released; ordinary rearm finishes here.
func _run()->void:
	var launch:PackedStringArray=OS.get_cmdline_user_args()
	if "--pixeltanks-world=owner_workyard" not in launch or "--pixeltanks-canvas=1024x512" not in launch or "--pixeltanks-vehicle=excavator" not in launch:
		printerr("OWNER_UI_WORK requires -- --pixeltanks-world=owner_workyard --pixeltanks-canvas=1024x512 --pixeltanks-vehicle=excavator; this bounded case must not open the default expedition.");quit(1);return
	if output.is_empty():output="user://pixeltanks/owner-ui-work"
	DirAccess.make_dir_recursive_absolute(output)
	root.size=Vector2i(1920,1080)
	set_meta("cybersand_feature","pixeltanks");root.set_meta("cybersand_feature","pixeltanks")
	check(change_scene_to_file("res://pixeltanks.tscn")==OK,"ordinary Workshop scene opens")
	await process_frame;await process_frame
	workshop=current_scene;runtime=workshop.runtime
	workshop.set_physics_process(false)
	check(runtime.active() and runtime.config.architecture=="raycast_virtual" and runtime.config.environment=="owner_workyard" and runtime.config.extent==Vector2i(1024,512),"ordinary selected authored compact Workyard")
	if not runtime.active():quit(1);return
	runtime.set_paused(false)
	initial_sand=sand()
	tap(KEY_F3)
	await click("Precision drive")
	check(workshop._precision_drive,"actual Precision drive click")
	tap(KEY_H);await choose("Carry pose")
	check(runtime.vehicle.brake_latched and workshop._equipment_mode and workshop._equipment_pose=="carry","ordinary H latch and Carry pose")
	await hold(480);await mark("carry_settled")
	tap(KEY_TAB);tap(KEY_H);await step()
	key(KEY_D,true)
	for i:int in range(1800):
		if runtime.observation().position.x>=200.0:break
		if not await step():break
	key(KEY_D,false);tap(KEY_H);await step()
	check(runtime.observation().position.x>=200.0,"ordinary precision approach reaches working face")
	key(KEY_O,true);await step();key(KEY_O,false);await hold(240)
	await mark("supports_deployed")
	await choose("Cut pose")
	key(KEY_M,true)
	for i:int in range(1800):
		if runtime.observation().equipment.bucket_cells>=128:break
		if not await step():break
	key(KEY_M,false);captured=runtime.observation().equipment.bucket_cells
	check(captured>=128,"ordinary Cut and M collect real native cargo")
	check(sand()+captured==initial_sand,"actual UI collection conserves native inventory")
	await mark("real_load_collected")
	await choose("Carry pose");await hold(600)
	await mark("loaded_carry")
	key(KEY_O,true);await step();key(KEY_O,false);await hold(240)
	tap(KEY_TAB);tap(KEY_H);await step()
	key(KEY_A,true)
	for i:int in range(1800):
		if runtime.observation().position.x<=100.0:break
		if not await step():break
	key(KEY_A,false);tap(KEY_H);await step()
	check(runtime.observation().position.x<=100.0,"ordinary precision reverse returns loaded machine")
	await mark("loaded_return")
	key(KEY_O,true);await step();key(KEY_O,false)
	await choose("Place pose");await hold(600)
	key(KEY_N,true)
	for i:int in range(480):
		if runtime.observation().equipment.bucket_cells==0:break
		if not await step():break
	key(KEY_N,false);await hold(180)
	await mark("delivered_and_settled")
	var final_cargo:int=runtime.observation().equipment.bucket_cells
	check(final_cargo==0 and sand()==initial_sand,"ordinary Place and N deliver all collected cargo")
	check(sand()+final_cargo==initial_sand,"complete World plus cargo inventory")
	check(peak_pitch<0.35,"ordinary UI loaded cycle remains upright")
	check(terminal.is_empty(),"every ordinary-input coupled turn and native budget completes")
	var hashes:Dictionary={}
	for name:String in ["scripts/pixeltanks/pixeltanks_workshop.gd","scripts/pixeltanks/pixeltanks_vehicle.gd","scripts/pixeltanks/pixeltanks_vehicle_definition.gd","scripts/pixeltanks/pixeltanks_terrain.gd","track_lab/models/raycast_track.gd"]:hashes[name]=FileAccess.get_sha256("res://"+name)
	var report:Dictionary={"source":OS.get_environment("MECHANOGENESIS_SOURCE_SHA"),"sources_sha256":hashes,"fixture_sha256":FileAccess.get_sha256(get_script().resource_path),"checks":checks,"failures":failures,"turns":runtime.tick,"captured":captured,"final_cargo":final_cargo,"initial_sand":initial_sand,"final_sand":sand(),"peak_pitch":peak_pitch,"dt":runtime.DT,"events":events,"inputs":inputs,"phases":phases,"terminal_refusal":terminal,"screenshots":images,"execution":"Actual Workshop mouse/physical-key inputs; production input reader and pose presets; offline fixed coupled clock, no pose/cargo injection.","owner_physically_qualified":false}
	var file:=FileAccess.open(output.path_join("ui-work.json"),FileAccess.WRITE);file.store_string(JSON.stringify(report,"\t"));file.close()
	print("OWNER_UI_WORK "+JSON.stringify({"checks":checks,"failures":failures,"turns":runtime.tick,"captured":captured,"peak_pitch":peak_pitch,"report":output.path_join("ui-work.json")}))
	workshop.set_process(false);runtime.close();quit(0 if failures.is_empty() else 1)
