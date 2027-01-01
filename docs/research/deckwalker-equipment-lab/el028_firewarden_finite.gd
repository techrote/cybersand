extends SceneTree
# EL028 research only: fictional game equipment, actual native discrete slots.
const Runtime=preload("res://scripts/usable_runtime.gd")
const Catalog=preload("res://scripts/usable_catalog.gd")
const SIZE:=Vector2i(256,256)
const C:=Vector2i(100,100)
const INSIDE:=Vector2i(97,97)
const OUTSIDE:=Vector2i(96,101)
const OUTPUT:=Vector2i(102,99)
const OTHER:=Vector2i(102,101)
const FIRE:=6
const WATER:=3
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
var sources:=0
var cleared:=0
var centres:=PackedVector2Array([Vector2(80,100)])
var bounds:Array=[Rect2(Vector2(76,96),Vector2(8,8))]
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:
  failures+=1;push_error("EL028 "+arm+" "+msg)
func mat(p:Vector2i)->int:return w.stored_material_at(p.x,p.y)
func paint(p:Vector2i,m:int)->void:w.emit_disc(p.x,p.y,0,m)
func pocket(p:Vector2i)->void:
 for y in range(-1,2):
  for x in range(-1,2):
   if x or y:paint(p+Vector2i(x,y),SUPPORT)
func native_turn()->void:
 check(w.simulation_tick(),"native World tick");turns+=1
func advance(action:Dictionary={})->Dictionary:
 rt.step(DT,w,centres,bounds,[action]);return rt.snapshot()
func signal_at(p:Vector2i,m:int)->void:
 # Explicit authored test signal, not processor stock or conserved feed.
 paint(p,m)
 check(mat(p)==m,"author actual native sensor cell "+str(p))
func begin(name:String)->bool:
 arm=name;sources=0;cleared=0
 check(w.diagnostic_reset({"workers":1,"extent":SIZE}),"native reset")
 w.set_simulation_window_enabled(true);w.set_simulation_window(Vector2i.ZERO,SIZE,0,0)
 rt=Runtime.new();check(rt.configure(1),"ordinary owner")
 var s:=advance({"usable_index":idx,"trigger_pressed":true,"aim":Vector2.RIGHT,"power":1.0})
 check(s.objects.size()==1,"deployed one ordinary virtual caretaker")
 if s.objects.size()!=1:return false
 identity=int(s.objects[0].entity_id)
 check(s.actors[0].last_result=="deployed" and is_equal_approx(float(s.actors[0].charge),82.0),"exact paid deployment")
 check(s.objects[0].position==Vector2(C) and int(s.objects[0].stock)==12 and int(s.objects[0].cycles)==0,"finite fresh allowance")
 native_turn()
 for p in [INSIDE,OUTSIDE,OUTPUT,OTHER]:pocket(p)
 paint(OTHER,STONE)
 return true
func verify(s:Dictionary,stock:int,cycles:int,n:int,product:int,status:String="",retired:bool=false)->void:
 check(s.objects.size()==(0 if retired else 1),"expected lifecycle")
 if not retired and s.objects.size()==1:
  var o:Dictionary=s.objects[0]
  check(int(o.entity_id)==identity and int(o.owner)==0 and o.position==Vector2(C),"same installed identity")
  check(int(o.stock)==stock and int(o.cycles)==cycles,"finite allowance/cycles")
  if not status.is_empty():check(str(o.status)==status,"status "+status+" got "+str(o.status))
 check(int(s.write_count_last)==n and int(s.source_slots_last)==n and int(s.sink_slots_last)==0,"explicit source slots; no sink or inventory credit")
 check(mat(OUTPUT)==product and mat(OTHER)==STONE,"native single output and protected second slot")
 sources+=int(s.source_slots_last)
 native_turn()
 check(mat(OUTPUT)==product and mat(OTHER)==STONE,"actual World retains enclosed output and second slot")
func idle_control(name:String,inside:int,outside:int)->void:
 if not begin(name):return
 for _i in range(12):
  signal_at(INSIDE,inside);signal_at(OUTSIDE,outside)
  verify(advance(),12,0,0,0,"waiting-condition")
 check(sources==0,"negative cannot spend allowance or mint slots")
 print(JSON.stringify({"arm":arm,"identity":identity,"cycles":0,"remaining":12,"source_slots":sources,"output":mat(OUTPUT),"other":mat(OTHER)}))
func positive()->void:
 if not begin("inside-live-recovery-exhaust"):return
 # Same as outside-only negative until the signal is moved into the square.
 for _i in range(3):
  signal_at(INSIDE,0);signal_at(OUTSIDE,FIRE)
  verify(advance(),12,0,0,0,"waiting-condition")
 paint(OUTPUT,STONE)
 for _i in range(3):
  signal_at(INSIDE,FIRE);signal_at(OUTSIDE,0)
  verify(advance(),12,0,0,STONE,"blocked-output")
 paint(OUTPUT,0);signal_at(INSIDE,FIRE)
 verify(advance(),11,1,1,WATER,"processed")
 # Native output is left in the pocket beyond cooldown; the blocked
 # observation must not emit another Water cell or debit another pulse.
 for i in range(8):
  signal_at(INSIDE,FIRE)
  verify(advance(),11,1,0,WATER,"blocked-output" if i>=4 else "")
 # Explicit test removal only after the first native product was observed.
 paint(OUTPUT,0);cleared+=1
 for _i in range(3):
  signal_at(INSIDE,0)
  verify(advance(),11,1,0,0,"waiting-condition")
 signal_at(INSIDE,FIRE)
 verify(advance(),10,2,1,WATER,"processed")
 for cycle in range(3,13):
  paint(OUTPUT,0);cleared+=1
  var emitted:=false
  for _i in range(8):
   signal_at(INSIDE,FIRE)
   var s:=advance()
   var n:=int(s.source_slots_last)
   if n==1:
    verify(s,12-cycle,cycle,1,WATER,"processed")
    emitted=true;break
   verify(s,13-cycle,cycle-1,0,0)
  check(emitted,"next finite source after ordinary cooldown")
  if not emitted:return
 # Last product is retained; depletion retires virtual object on next tick,
 # regardless of continuing demand. No thirteenth source or hidden refill.
 for _i in range(10):
  signal_at(INSIDE,FIRE)
  verify(advance(),0,12,0,WATER,"",true)
 check(sources==12 and cleared==11 and mat(OUTPUT)==WATER,"exact twelve generated discrete slots, eleven explicitly removed and last retained")
 print(JSON.stringify({"arm":arm,"identity":identity,"cycles":12,"source_slots":sources,"explicitly_removed_outputs":cleared,"remaining_final_output":mat(OUTPUT),"other":mat(OTHER),"retired":true}))
func run()->void:
 if not ClassDB.class_exists(&"CyberNativeCellWorld"):
  push_error("native World missing");quit(1);return
 w=ClassDB.instantiate(&"CyberNativeCellWorld");idx=Catalog.index_for(&"firewarden")
 idle_control("no-demand",0,0)
 idle_control("outside-square-only",0,FIRE)
 idle_control("wrong-inside-material",STONE,0)
 positive()
 print("EL028 checks=%d failures=%d actual_native_turns=%d"%[checks,failures,turns])
 quit(0 if failures==0 else 1)
