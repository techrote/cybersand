extends SceneTree
# EL018 — ordinary fictional construction tools, no combat or host inputs.
const Runtime=preload("res://scripts/usable_runtime.gd")
const Catalog=preload("res://scripts/usable_catalog.gd")
const SIZE:=Vector2i(256,256)
const CENTRE:=Vector2(80,100)
const BRICK:=57
const CEMENT:=30
const WALL:=58
const DT:=1.0/60.0
var world:Object
var runtime:RefCounted
var checks:=0
var fail:=0
var turns:=0
var arm:=""
func _initialize()->void:run.call_deferred()
func check(ok:bool,reason:String)->void:
 checks+=1
 if not ok:
  fail+=1
  push_error("EL018 "+arm+" "+reason)
func mat(p:Vector2i)->int:return world.stored_material_at(p.x,p.y)
func paint(p:Vector2i,m:int)->void:world.emit_disc(p.x,p.y,0,m)
func census(m:int)->Array:
 var result:Array=[]
 for y:int in range(60,141):
  for x:int in range(50,131):
   if mat(Vector2i(x,y))==m:result.append(Vector2i(x,y))
 return result
func native_tick()->void:
 check(world.simulation_tick(),"actual native step")
 turns+=1
func setup()->void:
 check(world.diagnostic_reset({"workers":1,"extent":SIZE}),"native reset")
 world.set_simulation_window_enabled(true)
 world.set_simulation_window(Vector2i.ZERO,SIZE,0,0)
 runtime=Runtime.new()
 check(runtime.configure(1),"ordinary one-actor owner configuration")
func invoke(id:int,action:Dictionary)->Dictionary:
 var request:=action.duplicate()
 request.usable_index=id
 runtime.step(DT,world,PackedVector2Array([CENTRE]),[Rect2(76,96,8,8)],[request])
 return runtime.snapshot()
func near(a:float,b:float)->bool:return absf(a-b)<0.0002
func footprint(s:Dictionary,expected:Array,material:int,precharge:float,cost:float,cooldown:float)->void:
 var observed:=census(material)
 check(observed.size()==expected.size() and expected.all(func(p:Vector2i)->bool:return observed.has(p)),"exact native deposited footprint")
 check(int(s.source_slots_last)==expected.size() and int(s.write_count_last)==expected.size() and int(s.sink_slots_last)==0,"native slots reported exactly, no sink")
 check(near(float(s.actors[0].charge),minf(100.0,precharge+6.0*DT)-cost),"charge paid only for successful action")
 check(near(float(s.actors[0].cooldown),cooldown),"exact cooldown")
func expected_stamp(x:int)->Array:
 return [Vector2i(x,100),Vector2i(x-1,99),Vector2i(x+1,99),Vector2i(x-1,101),Vector2i(x+1,101)]
func exercise(k:String)->void:
 arm=k;setup()
 var brick:=Catalog.index_for(&"brick_stamper")
 var cement:=Catalog.index_for(&"cement_extruder")
 var expected:=expected_stamp(110)
 var keep:Array=[]
 var action:Dictionary={"trigger_pressed":true,"aim":Vector2.RIGHT,"power":1.0}
 if k=="partial":
  keep=[Vector2i(109,99),Vector2i(111,101)]
  for p:Vector2i in keep:paint(p,WALL);expected.erase(p)
 elif k=="blocked":
  keep=[Vector2i(82,100)];paint(keep[0],WALL);expected=[]
 elif k=="precision":
  expected=expected_stamp(97)
  action={"alternate_pressed":true,"aim":Vector2.RIGHT,"power":1.0}
 elif k=="cancel":
  expected=[];action.cancel=true
 var r:=invoke(brick,action)
 var paid:=0.0 if expected.is_empty() else 2.2
 footprint(r,expected,BRICK,100.0,paid,0.0 if expected.is_empty() else 0.2)
 check(census(CEMENT).is_empty(),"no unrelated product")
 check(keep.all(func(p:Vector2i)->bool:return mat(p)==WALL),"authored support preserved")
 check((r.actors[0].last_result=="applied")==not expected.is_empty(),"result matches actual deposition")
 native_tick()
 check(census(BRICK).size()==expected.size(),"native turn preserves placed brick count")
 if k=="switch":
  var switched:=invoke(cement,{"trigger_pressed":true,"aim":Vector2.UP,"power":1.0})
  check(switched.actors[0].usable_index==cement and switched.source_slots_last==0 and census(CEMENT).is_empty(),"tool switch does not bypass outstanding cooldown")
  check(near(float(switched.actors[0].charge),97.9),"switch recovers ordinary charge without paying")
  native_tick()
  for i:int in 13:
   var idle:=invoke(cement,{"aim":Vector2.UP})
   check(idle.source_slots_last==0,"idle turns deposit nothing")
   native_tick()
  var before:Dictionary=runtime.snapshot()
  check(float(before.actors[0].cooldown)==0.0,"cooldown elapsed naturally")
  var bead:=invoke(cement,{"trigger_pressed":true,"aim":Vector2.UP,"power":1.0})
  var expected_bead:Array=[]
  for x:int in range(78,83):expected_bead.append(Vector2i(x,69))
  footprint(bead,expected_bead,CEMENT,float(before.actors[0].charge),1.2,0.12)
  check(census(BRICK).size()==5,"new tool doesn't change old brick")
  native_tick()
  check(census(CEMENT).size()==5,"next native tick retains actual cement count")
  print(JSON.stringify({"arm":"switch","brick_count":census(BRICK).size(),"cement_count":census(CEMENT).size(),"charge":bead.actors[0].charge,"cooldown":bead.actors[0].cooldown,"receipt":bead.actors[0].last_result}))
 else:
  print(JSON.stringify({"arm":k,"brick_count":census(BRICK).size(),"charge":r.actors[0].charge,"cooldown":r.actors[0].cooldown,"receipt":r.actors[0].last_result,"source_slots":r.source_slots_last,"preserved_wall":keep.size()}))
func run()->void:
 if not ClassDB.class_exists(&"CyberNativeCellWorld"):
  push_error("native World missing");quit(1);return
 world=ClassDB.instantiate(&"CyberNativeCellWorld")
 for k:String in ["open","partial","precision","blocked","cancel","switch"]:exercise(k)
 print("EL018 checks=%d failures=%d actual_native_turns=%d"%[checks,fail,turns])
 quit(0 if fail==0 else 1)
