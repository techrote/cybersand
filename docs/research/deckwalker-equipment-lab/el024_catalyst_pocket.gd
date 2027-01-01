extends SceneTree
# EL024 game-only virtual catalyst sensing and ordinary finite stock.
const Runtime=preload("res://scripts/usable_runtime.gd")
const Catalog=preload("res://scripts/usable_catalog.gd")
const SIZE:=Vector2i(256,256)
const DT:=1.0/15.0
const C:=Vector2i(100,100)
const INLET:=Vector2i(98,99)
const OUTLET:=Vector2i(102,99)
const CORNER:=Vector2i(103,103)
const OUTSIDE:=Vector2i(104,100)
const WRONG:=Vector2i(103,103)
const SUPPORT:=58
const WATER:=3
const CEMENT:=30
const CONCRETE:=31
var world:Object
var runtime:RefCounted
var checks:=0
var failures:=0
var turns:=0
var arm:=""
var owner:int
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:
  failures+=1
  push_error("EL024 "+arm+" "+msg)
func mat(p:Vector2i)->int:return world.stored_material_at(p.x,p.y)
func paint(p:Vector2i,m:int)->void:world.emit_disc(p.x,p.y,0,m)
func tick()->void:
 check(world.simulation_tick(),"actual native World tick")
 turns+=1
func advance(a:Dictionary={})->Dictionary:
 runtime.step(DT,world,PackedVector2Array([Vector2(80,100)]),[Rect2(76,96,8,8)],[a])
 return runtime.snapshot()
func setup(k:String)->void:
 arm=k
 check(world.diagnostic_reset({"workers":1,"extent":SIZE}),"reset")
 world.set_simulation_window_enabled(true)
 world.set_simulation_window(Vector2i.ZERO,SIZE,0,0)
 runtime=Runtime.new()
 check(runtime.configure(1),"owner configure")
 var d:=advance({"usable_index":owner,"trigger_pressed":true,"aim":Vector2.RIGHT,"power":1.0})
 check(d.objects.size()==1 and d.actors[0].last_result=="deployed" and int(d.objects[0].stock)==16,"ordinary paid deployment")
 check(Vector2(d.objects[0].position)==Vector2(C),"station center")
 tick()
func pocket(p:Vector2i,m:int)->void:
 for y:int in range(-1,2):
  for x:int in range(-1,2):
   if x!=0 or y!=0:paint(p+Vector2i(x,y),SUPPORT)
 if m!=0:paint(p,m)
func authored(cat:Vector2i,material:int,blocked:bool=false)->void:
 pocket(INLET,CEMENT)
 pocket(OUTLET,SUPPORT if blocked else 0)
 pocket(cat,material)
 check(mat(INLET)==CEMENT and mat(OUTLET)==(SUPPORT if blocked else 0) and mat(cat)==material,"authored contained feed/output/condition")
func witness(expected:String,catalyst:Vector2i,m:int,stock:int,cycles:int,src:int,description:String)->Dictionary:
 var s:=advance()
 check(s.objects.size()==1,"same station")
 var o:Dictionary=s.objects[0]
 check(str(o.status)==expected,description+" status "+str(o.status))
 check(int(o.stock)==stock and int(o.cycles)==cycles,description+" finite cycles")
 check(int(s.source_slots_last)==src and int(s.sink_slots_last)==src and int(s.write_count_last)==2*src,description+" explicit source/sink counters")
 check(mat(catalyst)==m,description+" actual condition cell retained")
 print(JSON.stringify({"arm":arm,"stage":description,"condition":[catalyst.x,catalyst.y,m],"status":o.status,"stock":o.stock,"cycles":o.cycles,"inlet":mat(INLET),"outlet":mat(OUTLET),"writes":s.write_count_last}))
 return s
func run_case(k:String,cat:Vector2i,m:int,expected:String)->void:
 setup(k)
 authored(cat,m)
 var src:=1 if expected=="processed" else 0
 witness(expected,cat,m,16-src,src,src,"first")
 check(mat(OUTLET)==(CONCRETE if src else 0) and mat(INLET)==(0 if src else CEMENT),"native material identity")
 tick()
 check(mat(cat)==m and mat(OUTLET)==(CONCRETE if src else 0) and mat(INLET)==(0 if src else CEMENT),"native one-step contained retention")
func recovery()->void:
 setup("blocked_then_condition_cut")
 authored(CORNER,WATER,true)
 witness("blocked-output",CORNER,WATER,16,0,0,"jam")
 check(mat(INLET)==CEMENT and mat(OUTLET)==SUPPORT,"blocked preserves feed and outlet")
 tick()
 paint(OUTLET,0)
 paint(CORNER,0)
 check(mat(OUTLET)==0 and mat(CORNER)==0,"explicit author removal")
 witness("waiting-condition",CORNER,0,16,0,0,"no_condition_after_unblock")
 check(mat(INLET)==CEMENT and mat(OUTLET)==0,"no mint")
 tick()
 paint(CORNER,WATER)
 witness("processed",CORNER,WATER,15,1,1,"restore_same_condition")
 check(mat(INLET)==0 and mat(OUTLET)==CONCRETE,"actual resumed conversion")
 tick()
 # Clear output and author a second isolated input. Observe installed cooldown.
 paint(OUTLET,0)
 paint(INLET,CEMENT)
 check(mat(OUTLET)==0 and mat(INLET)==CEMENT,"fresh authored material")
 for j:int in range(5):
  var s:=advance()
  check(s.objects[0].cycles==1 and s.objects[0].stock==15 and s.write_count_last==0,"cooldown retains second feed")
  check(mat(INLET)==CEMENT and mat(OUTLET)==0 and mat(CORNER)==WATER,"no during cooldown")
  tick()
 witness("processed",CORNER,WATER,14,2,1,"second_batch_same_condition")
 check(mat(INLET)==0 and mat(OUTLET)==CONCRETE,"second actual conversion")
 tick()
func run()->void:
 if not ClassDB.class_exists(&"CyberNativeCellWorld"):
  push_error("native World missing");quit(1);return
 world=ClassDB.instantiate(&"CyberNativeCellWorld")
 owner=Catalog.index_for(&"cement_finisher")
 run_case("diagonal_sealed",CORNER,WATER,"processed")
 run_case("axis_outside",OUTSIDE,WATER,"waiting-condition")
 run_case("wrong_condition",WRONG,SUPPORT,"waiting-condition")
 recovery()
 print("EL024 checks=%d failures=%d actual_native_turns=%d"%[checks,failures,turns])
 quit(0 if failures==0 else 1)

