extends SceneTree
# Fixed actual controls; every case is constructor-only terrain authoring.
# Outcomes report real traversal and repeated passes, including stalls.
const Runtime=preload("res://scripts/machinery_lab/machinery_runtime.gd")
const EXTENT:=Vector2i(1024,512)
const TOP:int=368
var failures:Array[String]=[]
var results:Array[Dictionary]=[]
var checks:int=0
func _initialize()->void:call_deferred("_run")
func check(value:bool,label:String)->void:
 checks+=1
 if not value:failures.append(label);printerr("LOADED_TRAFFIC_FAIL "+label)
func _run()->void:
 var experimental:bool=OS.get_environment("CYBERSAND_TRAFFIC_CONSOLIDATED")=="1"
 var selected:String=OS.get_environment("CYBERSAND_TRAFFIC_CASE")
 for case:String in ["packed_earth","dry_sand","wet_sand","loaded_grade"]:
  if not selected.is_empty() and selected!=case:continue
  await _trial(case,experimental)
 check(results.size()==(4 if selected.is_empty() else 1),"complete population")
 print("LOADED_TRAFFIC "+JSON.stringify({"checks":checks,"failures":failures,"profile":OS.get_environment("CYBERSAND_TRAFFIC_PROFILE"),"source":OS.get_environment("MECHANOGENESIS_SOURCE_SHA"),"cases":results,"owner_physically_qualified":false}))
 quit(0 if failures.is_empty() else 1)
func _trial(label:String,experimental:bool)->void:
 var runtime:Node=Runtime.new();root.add_child(runtime)
 var config:Dictionary={"vehicle":"mammoth","architecture":"raycast_virtual","environment":"open_sandbox","extent":EXTENT,"workers":2}
 if experimental:config["consolidated_shear"]=true
 if OS.get_environment("CYBERSAND_TRAFFIC_PRESSURE")=="1":config["pressure_consolidation"]=true
 if OS.get_environment("CYBERSAND_TRAFFIC_BERMS")=="1":config["gravity_bounded_berms"]=true
 if OS.get_environment("CYBERSAND_TRAFFIC_DISTRIBUTED")=="1":config["distributed_pressure"]=true
 if OS.get_environment("CYBERSAND_TRAFFIC_BEARING")=="1":config["bearing_redistribution"]=true
 var admitted:bool=runtime.configure(config)
 check(admitted,label+" real runtime admits")
 if not admitted:runtime.free();return
 var material:int=56 if label in ["packed_earth","loaded_grade"] else 2
 var wet:bool=label=="wet_sand"
 check(runtime.world.diagnostic_fill_rect(Vector2i.ZERO,EXTENT,0),"clear constructor site")
 if label=="loaded_grade":
  # 1:8 ascent, 32 cells elevation, eight-cell deformable cap. The
  # baseline and experimental profiles use exactly this same geometry.
  for x:int in range(4,1020,8):
   var y:int=TOP-clampi(int((x-224)/8),0,32)
   var cap:int=8 if x>=224 else 0
   check(runtime.world.diagnostic_fill_rect(Vector2i(x,y+cap),Vector2i(8,512-y-cap),58),"structural grade substrate")
   if cap>0:check(runtime.world.diagnostic_fill_rect(Vector2i(x,y),Vector2i(8,cap),material),"native deformable grade cap")
 else:
  check(runtime.world.diagnostic_fill_rect(Vector2i(0,TOP+16),Vector2i(1024,512-TOP-16),58),"structural base")
  check(runtime.world.diagnostic_fill_rect(Vector2i(4,TOP),Vector2i(1016,16),material),"native 16-cell bed")
  if wet:check(runtime.world.diagnostic_fill_rect(Vector2i(4,TOP-4),Vector2i(1016,4),3),"actual shallow native Water")
 check(runtime.world.diagnostic_fill_rect(Vector2i(0,0),Vector2i(4,512),58),"west wall")
 check(runtime.world.diagnostic_fill_rect(Vector2i(1020,0),Vector2i(4,512),58),"east wall")
 check(runtime._sync_terrain(),"actual terrain collider synchronization")
 var before:Dictionary=runtime.world.mechanical_terrain_snapshot(Vector2i.ZERO,EXTENT)
 var initial_count:int=PackedByteArray(before.cells).count(material)
 var initial_water:int=int(runtime.world.water_experiment_observation(Vector2i.ZERO,EXTENT).get("water_integer",-1))
 var phases:Array[Dictionary]=[]
 var sequence:Array[Dictionary]=[{"name":"settle","drive":0.0,"brake":true,"steps":180}]
 if label=="loaded_grade":
  sequence.append({"name":"unaided_ascent","drive":.65,"brake":false,"steps":2400})
 else:
  for i:int in range(3):
   sequence.append({"name":"forward_%d"%(i+1),"drive":.45,"brake":false,"steps":480})
   sequence.append({"name":"stop_forward_%d"%(i+1),"drive":0.0,"brake":true,"steps":90})
   sequence.append({"name":"reverse_%d"%(i+1),"drive":-.45,"brake":false,"steps":480})
   sequence.append({"name":"stop_reverse_%d"%(i+1),"drive":0.0,"brake":true,"steps":90})
 var moves:int=0;var pressure_moves:int=0;var shear_moves:int=0;var recovery_moves:int=0
 var redistributed:int=0
 var peak_queries:int=0;var peak_examined:int=0;var peak_sink:int=0;var peak_compaction:int=0
 var valid:bool=true;var expected_ticks:int=0
 var start_time:int=Time.get_ticks_usec()
 for phase:Dictionary in sequence:
  var initial:Vector2=runtime.observation().position
  var phase_moves:int=0;var slip_sum:float=0.0;var supported:int=0;var done:int=0
  var hull_ticks:int=0;var phase_redistributed:int=0
  var material_hits:Dictionary={};var native_applied:int=0;var native_projected:int=0
  var farthest_x:float=initial.x;var least_x:float=initial.x
  for i:int in range(int(phase.steps)):
   var previous:int=runtime.tick;var physics_before:int=runtime.bridge.manual_step_count()
   var state:Dictionary=runtime.step({"drive":phase.drive,"brake":phase.brake,"terrain_assist":true},true)
   var r:Dictionary=state.material.get("terramechanics",{});var v:Dictionary=state.vehicle
   valid=valid and not runtime.failed and runtime.tick==previous+1 and int(state.native_tick)==runtime.tick and runtime.bridge.manual_step_count()==physics_before+1 and bool(r.get("ok",false))
   valid=valid and int(r.get("examined_cells",99999))<=24576 and int(r.get("removed_cells",999))<=48 and int(r.get("removed_cells",-1))==int(r.get("deposited_cells",-2)) and int(r.get("lost_cells",1))==0 and int(r.get("recovery_protection_violations",1))==0
   valid=valid and (str(r.get("soil_profile",""))=="consolidated_shear_v1")==experimental
   valid=valid and int(v.native_contact_queries)<=int(v.native_contact_query_limit) and int(state.collider_count)<=32768 and is_equal_approx(float(v.ballast_mass),4.0)
   var track:Dictionary=v.track_lab;var def:Dictionary=runtime.config.definition
   var force:float=float(def.drive_torque)/float(def.wheel_radius);var power:float=force*float(def.target_speed)
   valid=valid and float(track.get("traction_absolute",0.0))<=(float(track.get("maximum_brake_force",force*2)) if bool(phase.brake) else force)+.0001 and float(track.get("drive_power_bound_used",0.0))<=power+.0001 and float(track.get("brake_power_bound_used",0.0))<=float(track.get("maximum_brake_power",power*2))+.0001
   for row:Dictionary in runtime.vehicle.raycast_contact_rows():
    if bool(row.contact):
     var key:String=str(row.material_id)+":"+str(row.source)
     material_hits[key]=int(material_hits.get(key,0))+1
    valid=valid and absf(float(row.traction_applied))<=float(row.terrain_mu)*float(row.normal_load)+.0001 and absf(float(row.support_distance_offset))<=.75
   valid=valid and int(r.get("history_count",99999))<=16384
   valid=valid and (str(r.get("pressure_profile",""))=="finite_rate_pressure_v1")==bool(config.get("pressure_consolidation",false))
   valid=valid and (str(r.get("berm_profile",""))=="gravity_bounded_berms_v1")==bool(config.get("gravity_bounded_berms",false))
   valid=valid and (str(r.get("distributed_pressure_profile",""))=="distributed_pressure_v1")==bool(config.get("distributed_pressure",false))
   valid=valid and (str(r.get("bearing_redistribution_profile",""))=="bearing_redistribution_v2")==bool(config.get("bearing_redistribution",false))
   var filled:int=int(r.get("bearing_redistribution_moves",0))
   valid=valid and filled>=0 and filled<=int(r.get("removed_cells",0))
   if not valid:break
   var body:PhysicsDirectBodyState2D=PhysicsServer2D.body_get_direct_state(runtime.vehicle.chassis_body().get_rid())
   hull_ticks+=int(body!=null and body.get_contact_count()>0)
   redistributed+=filled;phase_redistributed+=filled
   done+=1;expected_ticks+=1;var moved:int=int(r.removed_cells);phase_moves+=moved;moves+=moved
   peak_queries=maxi(peak_queries,int(v.native_contact_queries));peak_examined=maxi(peak_examined,int(r.examined_cells));recovery_moves+=int(r.get("recovery_moved_cells",0))
   supported+=int(int(v.contact_count)>0);slip_sum+=float(v.slip_ratio)
   native_projected+=int(r.get("projected_contacts",0))
   for contact:Dictionary in r.get("contacts",[]):
    if str(contact.get("outcome",""))=="applied":native_applied+=1
    peak_sink=maxi(peak_sink,int(contact.get("max_sinkage_q8",contact.get("sinkage_q8",0))));peak_compaction=maxi(peak_compaction,int(contact.get("compaction_q8",0)))
    pressure_moves+=int(contact.get("pressure_moves",0));shear_moves+=int(contact.get("shear_moves",0))
   var position:Vector2=state.position;farthest_x=maxf(farthest_x,position.x);least_x=minf(least_x,position.x)
   if i%120==0:await process_frame
  var final:Dictionary=runtime.observation()
  phases.append({"phase":phase.name,"initial":initial,"final":final.position,"distance":float(Vector2(final.position).x)-initial.x,"rise":initial.y-float(Vector2(final.position).y),"farthest_x":farthest_x,"least_x":least_x,"turns":done,"moves":phase_moves,"hull_ticks":hull_ticks,"redistributed":phase_redistributed,"mean_slip":slip_sum/maxi(1,done),"supported_turns":supported,"contact_material_sources":material_hits,"native_projected":native_projected,"native_applied":native_applied})
  print("LOADED_TRAFFIC_PHASE "+label+" "+JSON.stringify(phases[-1]))
  if not valid:break
 check(valid and runtime.tick==expected_ticks and int(runtime.observation().metrics.coupled_steps)==expected_ticks,label+" exact bounded coupling")
 var final_count:int=PackedByteArray(runtime.world.mechanical_terrain_snapshot(Vector2i.ZERO,EXTENT).get("cells",PackedByteArray())).count(material)
 var final_water:int=int(runtime.world.water_experiment_observation(Vector2i.ZERO,EXTENT).get("water_integer",-1))
 check(initial_count==final_count,label+" native material census")
 check(initial_water==final_water and (not wet or initial_water>0),label+" exact native Water inventory")
 var complete_passes:int=0
 for phase:Dictionary in phases:
  if (str(phase.phase).begins_with("forward_") and float(phase.distance)>=40.0) or (str(phase.phase).begins_with("reverse_") and float(phase.distance)<=-40.0):complete_passes+=1
 var full_grade:bool=label=="loaded_grade" and float(Vector2(runtime.observation().position).x)>=480.0 and phases.size()==2 and float(phases[-1].rise)>=28.0
 results.append({"completed_40_cell_passes":complete_passes,"full_crest_reached":full_grade,"case":label,"profile":OS.get_environment("CYBERSAND_TRAFFIC_PROFILE"),"phases":phases,"valid":valid,"turns":runtime.tick,"initial_material":initial_count,"final_material":final_count,"water_integer":initial_water,"final_water_integer":final_water,"moves":moves,"redistributed":redistributed,"pressure_moves":pressure_moves,"shear_moves":shear_moves,"recovery_moves":recovery_moves,"peak_native_queries":peak_queries,"peak_examined":peak_examined,"peak_sinkage_q8":peak_sink,"peak_compaction_q8":peak_compaction,"wall_ms":(Time.get_ticks_usec()-start_time)/1000.0,"metrics":runtime.observation().metrics})
 runtime.close();runtime.free();await process_frame
