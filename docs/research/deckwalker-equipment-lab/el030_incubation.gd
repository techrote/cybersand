extends SceneTree
# EL030 fictional in-game incubation, not real plant science.
const Runtime=preload("res://scripts/usable_runtime.gd")
const Catalog=preload("res://scripts/usable_catalog.gd")
const SIZE:=Vector2i(256,256)
const DT:=1.0/15.0
const C:=Vector2i(100,100)
const A:=Vector2i(98,99)
const B:=Vector2i(98,101)
const OUT:=Vector2i(102,99)
const EMPTY:=0
const WALL:=1
const SAND:=2
const WATER:=3
const PLANT:=11
const SEED:=19
var w:Object
var checks:=0
var fails:=0
var turns:=0
var arm:=""
var idx:int
var centres:=PackedVector2Array([Vector2(80,100)])
var bounds:Array=[Rect2(76,96,8,8)]
func _initialize()->void:run.call_deferred()
func ck(ok:bool,msg:String)->void:
 checks+=1
 if not ok:
  fails+=1;push_error("EL030 "+arm+" "+msg)
func mat(p:Vector2i)->int:return w.stored_material_at(p.x,p.y)
func paint(p:Vector2i,m:int)->void:w.emit_disc(p.x,p.y,0,m)
func tick()->void:
 ck(w.simulation_tick(),"native tick");turns+=1
func pocket(p:Vector2i)->void:
 for y in range(-1,2):
  for x in range(-1,2):
   if x or y:paint(p+Vector2i(x,y),WALL)
func region_count(rect:Rect2i,m:int)->int:
 var total:=0
 for y in range(rect.position.y,rect.end.y):
  for x in range(rect.position.x,rect.end.x):
   if mat(Vector2i(x,y))==m:total+=1
 return total
func garden()->void:
 for y in range(84,117):
  for x in range(144,177):
   if x in [144,176] or y in [84,116]:paint(Vector2i(x,y),WALL)
 # Seed on stationary contained Sand, plus one independent ordinary Plant.
 for x in range(149,172):
  paint(Vector2i(x,106),WALL)
  paint(Vector2i(x,105),SAND)
 paint(Vector2i(159,104),SEED)
 paint(Vector2i(163,101),PLANT)
func test(name:String,machine:bool,dry:bool,blocked:bool)->void:
 arm=name
 ck(w.diagnostic_reset({"workers":1,"extent":SIZE}),"reset")
 w.set_simulation_window_enabled(true);w.set_simulation_window(Vector2i.ZERO,SIZE,0,0)
 var rt=Runtime.new();ck(rt.configure(1),"ordinary owner")
 if machine:
  rt.step(DT,w,centres,bounds,[{"usable_index":idx,"trigger_pressed":true,"aim":Vector2.RIGHT,"power":1.0}])
  var s:Dictionary=rt.snapshot()
  ck(s.objects.size()==1 and s.actors[0].last_result=="deployed","ordinary deployed")
  if s.objects.size()!=1:return
  ck(s.objects[0].position==Vector2(C) and int(s.objects[0].stock)==16 and int(s.objects[0].cycles)==0,"finite allowance")
 pocket(A);pocket(B)
 paint(A,SEED);paint(B,EMPTY if dry else WATER)
 if blocked:paint(OUT,WALL)
 garden()
 var rg:=Rect2i(145,85,31,31)
 var mg:=Rect2i(100,85,31,31)
 ck(region_count(rg,PLANT)==1 and region_count(rg,SEED)==1,"authored direct starter exact")
 ck(region_count(mg,PLANT)==0,"no machine-side initial Plant")
 rt.step(DT,w,centres,bounds,[{}])
 var s:Dictionary=rt.snapshot()
 var accepted:=machine and not dry and not blocked
 var cycles:=1 if accepted else 0
 ck(int(s.source_slots_last)==cycles and int(s.sink_slots_last)==cycles*2 and int(s.write_count_last)==cycles*3,"explicit recipe slot receipt")
 ck(mat(A)==(EMPTY if accepted else SEED) and mat(B)==(EMPTY if accepted or dry else WATER),"feed custody immediate")
 ck(mat(OUT)==(PLANT if accepted else (WALL if blocked else EMPTY)),"ordinary output")
 if machine:
  ck(int(s.objects[0].cycles)==cycles and int(s.objects[0].stock)==16-cycles,"exact machine batch and stock")
  ck(str(s.objects[0].status)==("processed" if accepted else ("waiting-input" if dry else "blocked-output")),"machine result")
 var early:=region_count(mg,PLANT)
 var src:=int(s.source_slots_last)
 var sink:=int(s.sink_slots_last)
 var history:Array=[]
 for t in range(120):
  tick()
  rt.step(DT,w,centres,bounds,[{}])
  s=rt.snapshot()
  ck(int(s.source_slots_last)==0 and int(s.sink_slots_last)==0,"native spread does not create equipment receipt")
  if machine:
   ck(s.objects.size()==1 and int(s.objects[0].cycles)==cycles and int(s.objects[0].stock)==16-cycles,"batch ledger stays exact")
  if t in [0,9,29,59,119]:
   history.append({"tick":t+1,"direct_plant":region_count(rg,PLANT),"direct_seed":region_count(rg,SEED),"machine_plant":region_count(mg,PLANT),"cycles":cycles})
 var direct:=region_count(rg,PLANT)
 var pcount:=region_count(mg,PLANT)
 ck(direct>1,"real native garden changed independently")
 if accepted:ck(pcount>early and pcount>1,"actual emitted Plant spread with no second batch")
 else:ck(pcount==0,"negative no machine-side Plant")
 if blocked:ck(mat(OUT)==WALL,"blocked outlet retained")
 print(JSON.stringify({"arm":arm,"source_slots":src,"sink_slots":sink,"history":history,"direct_final":direct,"machine_final":pcount,"stock":16-cycles if machine else -1}))
func run()->void:
 if not ClassDB.class_exists(&"CyberNativeCellWorld"):
  quit(1);return
 w=ClassDB.instantiate(&"CyberNativeCellWorld");idx=Catalog.index_for(&"seed_incubator")
 test("no-machine-control",false,true,true)
 test("dry-machine",true,true,false)
 test("blocked-machine",true,false,true)
 test("one-batch-open",true,false,false)
 print("EL030 checks=%d failures=%d actual_native_turns=%d"%[checks,fails,turns])
 quit(0 if fails==0 else 1)

