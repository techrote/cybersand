extends "res://tests/pixeltanks/test_mechanogenesis_workshop.gd"
var job:Dictionary={}
var coupled_turns:int=0
func _initialize()->void:call_deferred("_run")
func turns(workshop:Node,count:int)->void:
 for i:int in range(count):
  workshop._rearm=false
  var before:int=workshop.runtime.tick
  var action:Dictionary=workshop._input_state()
  var state:Dictionary=workshop.runtime.step(action,true)
  coupled_turns+=workshop.runtime.tick-before
  if workshop.runtime.failed or workshop.runtime.tick!=before+1:
   check(false,"ordinary job completes actual coupled turn: "+workshop.runtime.last_error)
   return
  var receipt:Dictionary=state.material.get("terramechanics",{})
  if not bool(receipt.get("ok",false)) or int(receipt.get("lost_cells",1))!=0 or int(receipt.get("removed_cells",-1))!=int(receipt.get("deposited_cells",-2)) or int(receipt.get("examined_cells",99999))>24576:
   check(false,"ordinary job preserves native material and bounded work")
   return
  if coupled_turns%12==0:await process_frame
func pulse(workshop:Node,code:Key)->void:
 key(code,true);await turns(workshop,1);key(code,false)
func sand_count(runtime:Node)->int:
 var total:int=0
 var extent:Vector2i=runtime.config.extent
 for y:int in range(0,extent.y,512):
  for x:int in range(0,extent.x,1024):
   var crop:Dictionary=runtime.world.mechanical_terrain_snapshot(Vector2i(x,y),Vector2i(mini(1024,extent.x-x),mini(512,extent.y-y)))
   if not bool(crop.get("ok",false)):
    check(false,"bounded whole-landscape material census admits");return -1
   var cells:PackedByteArray=crop.cells
   total+=cells.count(2)
 return total
func _run()->void:
 var start:int=Time.get_ticks_usec()
 check(DisplayServer.get_name()!="headless","actual graphical owner job")
 if DisplayServer.get_name()=="headless":_finish(start);return
 root.size=Vector2i(1920,1080)
 check(change_scene_to_file("res://pixeltanks.tscn")==OK,"ordinary Workshop opens for environmental work")
 await process_frame;await process_frame
 var workshop:Node=current_scene
 var runtime:Node=workshop.runtime
 check(workshop._mechanogenesis and runtime.active() and runtime.config.environment=="quarry_works","ordinary Quarry entry selects integrated runtime")
 if not runtime.active():_finish(start);return
 var original:int=sand_count(runtime)
 check(original>0,"actual authored native material available")
 job["native_sand_before"]=original
 job["native_workers"]=runtime.world.get_worker_threads()
 workshop._zoom=0;workshop._camera_mode.select(1)
 var untouched:Vector2=runtime.observation().position
 workshop._choose_equipment_pose("carry")
 check(runtime.observation().position==untouched and runtime.tick==0,"pose button requests control without moving a physical transform")
 key(KEY_DOWN,true)
 await pulse(workshop,KEY_O);await turns(workshop,239)
 await pulse(workshop,KEY_O);await turns(workshop,179)
 check(not runtime.equipment.refresh_observation().outriggers_deployed,"actual supports stow before travel")
 await screenshot("quarry-approach")
 workshop._toggle_equipment();key(KEY_DOWN,false);key(KEY_D,true)
 var approached:bool=false
 for i:int in range(2400):
  if runtime.observation().position.x>=320:
   workshop._precision_drive=true;workshop._precision_button.button_pressed=true
  if runtime.observation().position.x>=340:approached=true;break
  await turns(workshop,1)
  if runtime.failed:break
 key(KEY_D,false);key(KEY_DOWN,true)
 check(approached,"ordinary drive controls approach original working face")
 await pulse(workshop,KEY_O);await turns(workshop,179)
 workshop._choose_equipment_pose("cut");key(KEY_M,true)
 var captured:int=0
 for i:int in range(1200):
  await turns(workshop,1)
  captured=int(runtime.equipment.refresh_observation().bucket_cells)
  if captured>=48 or runtime.failed:break
 key(KEY_M,false)
 var cut:Vector2=runtime.equipment.tool_focus_point()
 check(captured>=48,"ordinary cut control collects original native matter")
 check(sand_count(runtime)+captured==original,"cut transfers actual material from terrain into native custody")
 job["captured"]=captured;job["cut_mouth"]=cut;job["cut_chassis"]=runtime.observation().position
 await screenshot("quarry-native-excavation")
 workshop._choose_equipment_pose("carry");await turns(workshop,360)
 var lifted:Vector2=runtime.equipment.tool_focus_point()
 check(cut.y-lifted.y>15 and int(runtime.equipment.refresh_observation().bucket_cells)==captured,"finite powered mechanism lifts and retains the payload")
 job["lifted_mouth"]=lifted;job["lift_cells"]=cut.y-lifted.y
 await screenshot("quarry-powered-lift")
 await pulse(workshop,KEY_O);await turns(workshop,179)
 var transport_start:Vector2=runtime.observation().position
 workshop._toggle_equipment();key(KEY_DOWN,false);key(KEY_A,true);key(KEY_SHIFT,true)
 var hauled:bool=false
 for i:int in range(8000):
  await turns(workshop,1)
  if int(runtime.equipment.refresh_observation().bucket_cells)!=captured:
   check(false,"loaded travel preserves native cargo custody");break
  if runtime.observation().position.x<=130:hauled=true;break
  if runtime.failed:break
 key(KEY_A,false);key(KEY_SHIFT,false);key(KEY_DOWN,true)
 await pulse(workshop,KEY_O);await turns(workshop,179)
 var transported:float=transport_start.x-runtime.observation().position.x
 job["transport_cells"]=transported
 check(hauled and transported>200,"ordinary precision driving transports the actual payload")
 check(sand_count(runtime)+int(runtime.equipment.refresh_observation().bucket_cells)==original,"loaded travel retains whole native material quantity")
 workshop._choose_equipment_pose("place");await turns(workshop,300)
 var deposit_mouth:Vector2=runtime.equipment.tool_focus_point()
 check(deposit_mouth.x-runtime.observation().position.x>float(runtime.config.definition.chassis_size.x)*.5+8,"powered placement clears the receiving side of the chassis")
 job["deposit_mouth"]=deposit_mouth
 key(KEY_N,true)
 for i:int in range(120):
  await turns(workshop,1)
  if int(runtime.equipment.refresh_observation().bucket_cells)==0:break
 key(KEY_N,false);await turns(workshop,240)
 check(int(runtime.equipment.refresh_observation().bucket_cells)==0,"ordinary release deposits entire native payload")
 check(sand_count(runtime)==original,"delivery restores exact native terrain quantity without a material sink")
 await screenshot("quarry-native-delivery")
 # Aim from the actual socket, then use the same C/V edges as the owner.
 var anchor_target:Vector2=runtime.observation().position+Vector2(140,20)
 var content:Rect2=workshop._content_rect()
 var mouse:Vector2=workshop._canvas.global_position+content.position+(anchor_target-Vector2(runtime.view.position))/Vector2(runtime.view.size)*content.size
 pointer(mouse);await process_frame
 workshop._rearm=false
 var aimed:Dictionary=workshop._input_state()
 job["ordinary_aim"]={"world_target":anchor_target,"viewport_pointer":mouse,"observed_canvas_pointer":workshop._canvas_pointer_position(),"desktop_canvas_pointer":workshop._canvas.get_local_mouse_position(),"view":runtime.view,"aim":aimed.get("aim",Vector2.ZERO),"expected":anchor_target-runtime.equipment.tether_mount_point()}
 check(Vector2(aimed.get("aim",Vector2.ZERO)).distance_to(anchor_target-runtime.equipment.tether_mount_point())<1,"ordinary mouse aim originates at the actual recovery socket")
 await pulse(workshop,KEY_C)
 var tether:Dictionary=runtime.equipment.refresh_observation().tether
 check(bool(tether.get("active",false)) and str(tether.get("mode",""))=="winch","ordinary C attaches a powered winch to actual terrain")
 var initial_length:float=float(tether.get("length",0))
 var maximum_tension:float=0;var maximum_power:float=0
 key(KEY_V,true)
 for i:int in range(90):
  await turns(workshop,1)
  var recovery:Dictionary=runtime.equipment.refresh_observation().recovery.step
  maximum_tension=maxf(maximum_tension,float(recovery.get("applied_tension",0)))
  maximum_power=maxf(maximum_power,float(recovery.get("motor_power",0)))
 key(KEY_V,false)
 var reeled:Dictionary=runtime.equipment.refresh_observation().tether
 check(float(reeled.get("length",initial_length))<initial_length-1 and maximum_tension>0,"ordinary V performs actual powered cable work")
 check(maximum_tension<=12000.0001 and maximum_power<=60000.0001,"ordinary recovery retains finite force and power")
 job["ordinary_winch"]={"initial_length":initial_length,"final_length":reeled.get("length",0),"maximum_tension":maximum_tension,"maximum_motor_power":maximum_power}
 await screenshot("quarry-powered-winch")
 await pulse(workshop,KEY_C)
 check(not bool(runtime.equipment.refresh_observation().tether.get("active",false)),"ordinary C releases the actual attachment")
 key(KEY_DOWN,false)
 job["metrics"]=runtime.observation().metrics
 var before_save:Dictionary=runtime.capture_state()
 workshop._save()
 check(workshop._message.begins_with("Saved:"),"ordinary Save continuation completes")
 workshop._load()
 check(workshop._message.begins_with("Reopened paused."),"ordinary Reopen reconstructs the completed job")
 var persistence:Object=ClassDB.instantiate(&"CyberDemoBridge")
 check(persistence.export_physical_state(runtime.world)==before_save.native,"job terrain material/state/temperature bytes survive ordinary reopen")
 check(runtime.world.mechanical_terramechanics_save()==before_save.terramechanics,"job soil history survives ordinary reopen")
 var restored_pose:Vector2=runtime.observation().position
 var restored_tick:int=runtime.tick
 await process_frame;await physics_frame;await process_frame
 check(runtime.observation().position.distance_to(restored_pose)<.001 and runtime.tick==restored_tick,"real scene frames retain restored pose without extra simulation")
 job["native_sand_after"]=sand_count(runtime)
 workshop._canvas.texture=null
 runtime.close();check(not runtime.active(),"complete ordinary work-job retirement")
 workshop.queue_free();await process_frame;await process_frame
 _finish(start)
func _finish(start:int)->void:
 print("MECHANOGENESIS_WORKSHOP_JOB "+JSON.stringify({"checks":checks,"failures":failures,"screenshots":frames,"job":job,"semantic_steps":coupled_turns,"headless":DisplayServer.get_name()=="headless","wall_ms":(Time.get_ticks_usec()-start)/1000.0,"owner_physically_qualified":false}))
 quit(0 if failures.is_empty() else 1)
