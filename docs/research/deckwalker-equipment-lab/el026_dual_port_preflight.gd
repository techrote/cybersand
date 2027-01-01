extends SceneTree
# EL026: native fictional U25 virtual two-port equipment preflight and live recovery.
const Runtime=preload("res://scripts/usable_runtime.gd")
const Catalog=preload("res://scripts/usable_catalog.gd")
const SIZE:=Vector2i(256,256)
const C:=Vector2i(100,100)
const PORTS: Array[Vector2i]=[C+Vector2i(-2,-1),C+Vector2i(-2,1),C+Vector2i(2,-1),C+Vector2i(2,1)]
const BRINE:=24
const WATER:=3
const SALT:=23
const STONE:=13
const SUPPORT:=58
const DT:=1.0/15.0
var w:Object
var rt:RefCounted
var checks:=0
var failures:=0
var turns:=0
var arm:=""
var idx:int
var identity:int
var centres:=PackedVector2Array([Vector2(80,100)])
var bounds: Array=[Rect2(Vector2(76,96),Vector2(8,8))]
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:
  failures+=1
  push_error("EL026 "+arm+" "+msg)
func mat(i:int)->int:
 var p:=PORTS[i]
 return w.stored_material_at(p.x,p.y)
func paint_point(p:Vector2i,m:int)->void:w.emit_disc(p.x,p.y,0,m)
func paint(i:int,m:int)->void:paint_point(PORTS[i],m)
func native_turn()->void:
 check(w.simulation_tick(),"actual native World tick")
 turns+=1
func advance(action:Dictionary={})->Dictionary:
 rt.step(DT,w,centres,bounds,[action])
 return rt.snapshot()
func sample(s:Dictionary,expected:Array,stock:int,cycles:int,counter:int,status:String)->void:
 check(s.objects.size()==1,"same installed virtual owner")
 if s.objects.size()!=1:return
 var obj:Dictionary=s.objects[0]
 check(int(obj.entity_id)==identity and int(obj.owner)==0 and obj.position==Vector2(C),"unchanged identity, owner, location")
 check(int(obj.stock)==stock and int(obj.cycles)==cycles,"exact finite allowance and cycles")
 if not status.is_empty():check(str(obj.status)==status,"expected status "+status+" actual "+str(obj.status))
 check(int(s.write_count_last)==counter*2 and int(s.source_slots_last)==counter and int(s.sink_slots_last)==counter,"exact per-turn source/sink and write receipt")
 for i:int in range(4):check(mat(i)==expected[i],"before World identity "+str(i)+" got "+str(mat(i)))
 native_turn()
 for i:int in range(4):check(mat(i)==expected[i],"after World identity "+str(i)+" got "+str(mat(i)))
func witness(missing:int,blocked:int,wrong:bool)->void:
 arm="feed"+str(missing)+"-output"+str(blocked)+"-wrong"+str(wrong)
 check(w.diagnostic_reset({"workers":1,"extent":SIZE}),"native reset")
 w.set_simulation_window_enabled(true)
 w.set_simulation_window(Vector2i.ZERO,SIZE,0,0)
 rt=Runtime.new()
 check(rt.configure(1),"ordinary owner")
 var admitted:=advance({"usable_index":idx,"trigger_pressed":true,"aim":Vector2.RIGHT,"power":1.0})
 check(admitted.objects.size()==1,"deploy actual U25")
 if admitted.objects.size()!=1:return
 identity=int(admitted.objects[0].entity_id)
 check(admitted.actors[0].last_result=="deployed" and is_equal_approx(float(admitted.actors[0].charge),82.0),"ordinary paid energy")
 check(admitted.objects[0].position==Vector2(C) and mat(0)==0 and mat(1)==0 and mat(2)==0 and mat(3)==0,"native ports empty at deployment")
 native_turn()
 for p:Vector2i in PORTS:
  for y:int in range(-1,2):
   for x:int in range(-1,2):
    if x!=0 or y!=0:paint_point(p+Vector2i(x,y),SUPPORT)
 var cells:Array=[BRINE,BRINE,0,0]
 cells[missing]=STONE if wrong else 0
 cells[blocked]=STONE
 for i:int in range(4):paint(i,cells[i])
 for _i:int in range(3):sample(advance(),cells,16,0,0,"waiting-input")
 paint(missing,BRINE)
 cells[missing]=BRINE
 for _i:int in range(3):sample(advance(),cells,16,0,0,"blocked-output")
 paint(blocked,0)
 sample(advance(),[0,0,WATER,SALT],15,1,2,"processed")
 # New audited test feed: clear only one prior product, intentionally leave
 # the other product until normal cooldown expires. No product credited back.
 var retained:int=5-blocked
 paint(blocked,0)
 paint(0,BRINE);paint(1,BRINE)
 cells=[BRINE,BRINE,WATER,SALT]
 cells[blocked]=0
 for i:int in range(6):
  sample(advance(),cells,15,1,0,"blocked-output" if i==5 else "")
 for _i:int in range(3):sample(advance(),cells,15,1,0,"blocked-output")
 paint(retained,0)
 sample(advance(),[0,0,WATER,SALT],14,2,2,"processed")
 print(JSON.stringify({"arm":arm,"identity":identity,"cycles":2,"remaining":14,"source_slots":4,"sink_slots":4,"second_retained_port":retained,"native_products":[mat(2),mat(3)]}))
func run()->void:
 if not ClassDB.class_exists(&"CyberNativeCellWorld"):
  push_error("native World missing");quit(1);return
 w=ClassDB.instantiate(&"CyberNativeCellWorld")
 idx=Catalog.index_for(&"brine_splitter")
 witness(0,2,false)
 witness(1,3,false)
 witness(0,3,true)
 witness(1,2,true)
 print("EL026 checks=%d failures=%d actual_native_turns=%d"%[checks,failures,turns])
 quit(0 if failures==0 else 1)

