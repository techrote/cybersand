extends SceneTree
const Runtime=preload("res://scripts/machinery_lab/machinery_runtime.gd")
const Definitions=preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
const Worlds=preload("res://scripts/pixeltanks/pixeltanks_worlds.gd")
var checks:int=0
var failures:Array[String]=[]
var observations:Array[Dictionary]=[]
var ticks:int=0
func _initialize()->void: call_deferred("_run")
func check(value:bool,label:String)->void:
 checks+=1
 if not value:
  failures.append(label)
  printerr("MECHANOGENESIS_LANDSCAPES_FAIL: "+label)
func valid_turn(state:Dictionary,previous:int)->bool:
 var receipt:Dictionary=state.material.get("terramechanics",{})
 return not bool(state.failed) and int(state.tick)==previous+1 and bool(receipt.get("ok",false)) and int(receipt.get("tick",-1))==previous and int(receipt.get("examined_cells",99999))<=24576 and int(receipt.get("removed_cells",999))<=48 and int(receipt.get("lost_cells",1))==0 and int(receipt.get("removed_cells",-1))==int(receipt.get("deposited_cells",-2))
func inventory(runtime:Node)->Dictionary:
 # Full census uses admitted bounded crops, only at qualification boundaries.
 var result:Dictionary={2:0,13:0,56:0,105:0}
 var visited:int=0
 var extent:Vector2i=runtime.config.extent
 for y:int in range(0,extent.y,512):
  for x:int in range(0,extent.x,1024):
   var size:Vector2i=Vector2i(mini(1024,extent.x-x),mini(512,extent.y-y))
   var crop:Dictionary=runtime.world.mechanical_terrain_snapshot(Vector2i(x,y),size)
   var cells:PackedByteArray=crop.get("cells",PackedByteArray())
   if not bool(crop.get("ok",false)) or cells.size()!=size.x*size.y:
    check(false,"bounded native census tile admitted")
    return {}
   visited+=cells.size()
   for material:int in result:result[material]=int(result[material])+cells.count(material)
 check(visited==extent.x*extent.y,"independent census covers complete finite landscape")
 return result

func _run()->void:
 var started:int=Time.get_ticks_usec()
 var initial_children:int=root.get_child_count()
 for spec:Array in [["quarry_works","excavator"],["floodplain","amphibian"],["vertical_frontier","atlas"],["proving_ground","terraformer"],["open_sandbox","proteus"]]:await _landscape(spec)
 await _distant_fleet()
 check(observations.size()==6,"all six landscape and fleet witnesses complete")
 check(root.get_child_count()==initial_children,"all landscape owners retire")
 print("MECHANOGENESIS_LANDSCAPES "+JSON.stringify({"checks":checks,"failures":failures,"semantic_steps":ticks,"observations":observations,"wall_ms":(Time.get_ticks_usec()-started)/1000.0,"scope":"actual construction, movement, distant fleet and semantic continuity; not complete map traversal or amphibious acceptance","owner_physically_qualified":false}))
 quit(0 if failures.is_empty() else 1)
func _landscape(spec:Array)->void:
 var runtime:Node=Runtime.new();root.add_child(runtime)
 var index:int=Worlds.Expedition.IDS.find(spec[0])
 var start:int=Time.get_ticks_usec()
 var admitted:bool=runtime.configure({"vehicle":spec[1],"architecture":"raycast_virtual","environment":spec[0],"extent":Worlds.Expedition.RECOMMENDED[index]})
 var activation:float=(Time.get_ticks_usec()-start)/1000.0
 check(admitted,"actual landscape admits "+str(spec[0]))
 if not admitted:runtime.free();return
 var from:Vector2=runtime.observation().position
 var supported:int=0;var moved:int=0;var materials:Dictionary={};var complete:bool=true
 for i:int in range(480):
  var previous:int=runtime.tick
  var state:Dictionary=runtime.step({"brake":i<90,"drive":.4 if i>=90 else 0.0},true)
  ticks+=runtime.tick-previous
  complete=complete and valid_turn(state,previous)
  if not complete:break
  supported+=int(state.vehicle.contact_count>0)
  moved+=int(state.material.terramechanics.removed_cells)
  for wheel:Dictionary in state.vehicle.wheels:
   if bool(wheel.contact):materials[int(wheel.material_id)]=true
  if i%120==0:await process_frame
 var state:Dictionary=runtime.observation()
 check(complete and runtime.tick==480,"480 complete conserved native/Rapier turns "+str(spec[0]))
 check(state.position.x>from.x+20 and supported>400,"real supported forward operation "+str(spec[0]))
 check(state.collider_count<=32768,"retained rendering/collision rectangle cap "+str(spec[0]))
 var measured:Dictionary=state.metrics
 check(int(measured.native_ticks)==480 and int(measured.rapier_steps)==480 and int(measured.coupled_steps)==480,"independent actual stage counts "+str(spec[0]))
 observations.append({"case":spec[0],"vehicle":spec[1],"extent":runtime.config.extent,"activation_ms":activation,"from":from,"to":state.position,"contact_turns":supported,"relocations":moved,"materials":materials.keys(),"metrics":measured})
 runtime.close();check(not runtime.active(),"native/physical scene retires "+str(spec[0]));runtime.free();await process_frame
func _distant_fleet()->void:
 var runtime:Node=Runtime.new();root.add_child(runtime)
 check(runtime.configure({"vehicle":"scout","architecture":"raycast_virtual","environment":"expedition","extent":Vector2i(8192,1024)}),"full distant-fleet World admits")
 if not runtime.active():runtime.free();return
 for spec:Array in [["mammoth",1900.0],["excavator",3300.0],["proteus",5400.0]]:
  var y:float=Worlds.Expedition.height_at("expedition",float(spec[1])/8192)*1024-80
  check(runtime.spawn_vehicle(Definitions.entry(spec[0],"raycast_virtual"),Vector2(spec[1],y)),"clear distant machine placement "+str(spec[0]))
 if runtime.fleet.size()!=4:runtime.close();runtime.free();return
 var before:Dictionary=inventory(runtime)
 check(before.size()==4 and int(before.get(2,0))>0 and int(before.get(105,0))>0,"nonempty independent full native inventory")
 var materials:Dictionary={};var supported:Dictionary={};var maximum_projected:int=0;var complete:bool=true;var moved:int=0
 # The camera stays at departure while three distant assemblies remain physical.
 runtime.set_view(Rect2i(0,600,512,288))
 for i:int in range(360):
  var previous:int=runtime.tick
  var state:Dictionary=runtime.step({"brake":true},true)
  ticks+=runtime.tick-previous
  complete=complete and valid_turn(state,previous) and int(state.material.terramechanics.assemblies)==4
  if not complete:break
  maximum_projected=maxi(maximum_projected,int(state.material.terramechanics.projected_contacts))
  moved+=int(state.material.terramechanics.removed_cells)
  for member:Dictionary in runtime.fleet:
   var vehicle:Dictionary=member.vehicle.refresh_observation()
   supported[member.id]=int(supported.get(member.id,0))+int(vehicle.contact_count>0)
   for wheel:Dictionary in vehicle.wheels:
    if bool(wheel.contact):materials[int(wheel.material_id)]=true
  if i%120==0:await process_frame
 check(complete and runtime.tick==360,"four distant assemblies complete shared bounded native turns")
 for id:int in range(1,5):check(int(supported.get(id,0))>260,"distant actual support retained for assembly "+str(id))
 for id:int in [2,13,56,105]:check(materials.has(id),"actual native contact material "+str(id))
 check(maximum_projected>=12 and maximum_projected<=24,"qualified hard and loose native footprints reach the common owner")
 check(moved>0 and inventory(runtime)==before,"full native Sand Stone Earth Snow quantities conserved across coupled fleet")
 var checkpoint:Dictionary={"case":"distant_four_machine_expedition","steps":runtime.tick,"supported_turns":supported,"contact_materials":materials.keys(),"maximum_projected":maximum_projected,"relocations":moved,"inventory":before,"fleet":runtime.fleet_observation(),"metrics":runtime.observation().metrics}
 var captured:Dictionary=runtime.capture_state()
 check(bool(captured.get("ok",false)),"four-machine semantic continuation captures")
 var original_bodies:Array[int]=[]
 for member:Dictionary in runtime.fleet:
  for body:RigidBody2D in member.vehicle.bodies():original_bodies.append(body.get_instance_id())
  for body:RigidBody2D in member.equipment.bodies():original_bodies.append(body.get_instance_id())
 if bool(captured.get("ok",false)):
  var restored:bool=runtime.restore_state(captured)
  check(restored,"distant four-machine native/mechanical continuation reconstructs")
  if restored:
   var persistence:Object=ClassDB.instantiate(&"CyberDemoBridge")
   check(persistence.export_physical_state(runtime.world)==captured.native,"entire canonical native material state remains exact")
   check(runtime.world.mechanical_terramechanics_save()==captured.terramechanics,"complete sparse soil history remains exact")
   check(runtime.fleet.size()==4 and inventory(runtime)==before,"reconstruction preserves fleet and native quantities")
   for identity:int in original_bodies:check(not is_instance_id_valid(identity),"replaced physical body retires")
   check(runtime.retire_vehicle(2),"empty distant excavator can retire without losing terrain")
   var x:float=6100.0
   var y:float=Worlds.Expedition.height_at("expedition",x/8192)*1024-90
   check(runtime.spawn_vehicle(Definitions.entry("centipede","raycast_virtual"),Vector2(x,y)),"reused slot admits actual articulated crawler")
   check(int(runtime.fleet[-1].id)==3 and int(runtime.fleet[-1].generation)==2,"slot identity has a fresh custody generation")
   var continuation_valid:bool=true
   for i:int in range(240):
    var previous:int=runtime.tick
    var state:Dictionary=runtime.step({"brake":true},true)
    ticks+=runtime.tick-previous
    continuation_valid=continuation_valid and valid_turn(state,previous) and int(state.material.terramechanics.assemblies)==4
    if not continuation_valid:break
    if i%120==0:await process_frame
   check(continuation_valid and runtime.tick==600,"articulated replacement and all distant machines continue together")
   check(inventory(runtime)==before,"retirement replacement and native continuation preserve material quantities")
   checkpoint["continued_fleet"]=runtime.fleet_observation()
 observations.append(checkpoint)
 runtime.close();check(not runtime.active() and runtime.fleet.is_empty(),"complete distant-fleet retirement");runtime.free();await process_frame
