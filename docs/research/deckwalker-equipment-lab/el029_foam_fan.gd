extends SceneTree
# EL029 fictional in-game authoring only; native slot footprints, not real spray.
const Runtime=preload("res://scripts/usable_runtime.gd")
const Catalog=preload("res://scripts/usable_catalog.gd")
const SIZE:=Vector2i(256,256)
const FOAM:=37
const WALL:=1
const DT:=1.0/15.0
var w:Object
var checks:=0
var failures:=0
var turns:=0
var idx:int
var arm:=""
var open_set:Array[Vector2i]=[]
var centres:=PackedVector2Array([Vector2(80,100),Vector2(180,100)])
var own:=Rect2(76,96,8,8)
var far:=Rect2(176,96,8,8)
var masked:=Rect2(91,75,12,50)
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:
  failures+=1;push_error("EL029 "+arm+" "+msg)
func mat(p:Vector2i)->int:return w.stored_material_at(p.x,p.y)
func points(m:int)->Array[Vector2i]:
 var out:Array[Vector2i]=[]
 for y in range(68,133):
  for x in range(75,123):
   var p:=Vector2i(x,y)
   if mat(p)==m:out.append(p)
 return out
func do_arm(name:String,wall_x:int,actor_mask:bool,power:float,cancel:bool=false)->Array[Vector2i]:
 arm=name
 check(w.diagnostic_reset({"workers":1,"extent":SIZE}),"native reset")
 w.set_simulation_window_enabled(true);w.set_simulation_window(Vector2i.ZERO,SIZE,0,0)
 var rt=Runtime.new();check(rt.configure(2),"ordinary owner actors")
 if wall_x>0:
  for y in range(68,133):w.emit_disc(wall_x,y,0,WALL)
 var barriers:=points(WALL)
 check(barriers.size()==(65 if wall_x>0 else 0),"exact authored obstacle")
 check(points(FOAM).is_empty(),"no initial Foam")
 var bounds:Array=[own,masked if actor_mask else far]
 rt.step(DT,w,centres,bounds,[{"usable_index":idx,"trigger_pressed":true,"aim":Vector2.RIGHT,"power":power,"cancel":cancel},{}])
 var s:Dictionary=rt.snapshot()
 var deposited:=points(FOAM)
 var writes:=int(s.write_count_last)
 var applied:=not deposited.is_empty()
 check(writes==deposited.size() and int(s.source_slots_last)==writes and int(s.sink_slots_last)==0,"receipt equals immediate real native foam slots")
 check(writes<=28 and int(s.refused_reads_last)==0 and int(s.refused_writes_last)==0,"bounded catalogue pulse without refusals")
 check(is_equal_approx(float(s.actors[0].charge),99.15 if applied else 100.0),"ordinary full pulse charge or zero-change refusal")
 check(is_equal_approx(float(s.actors[1].charge),100.0),"foreign actor unchanged")
 check(s.objects.is_empty() and s.projectiles.is_empty() and s.hits_last.is_empty(),"tool only")
 check(points(WALL)==barriers,"authored wall untouched immediately")
 check(str(s.actors[0].last_result)==("applied" if applied else ("equipped" if cancel else "blocked")),"ordinary result")
 var far_count:=0
 var mask_count:=0
 var max_x:=0
 for p in deposited:
  if p.x>=103:far_count+=1
  if masked.has_point(Vector2(p)+Vector2(0.5,0.5)):mask_count+=1
  max_x=maxi(max_x,p.x)
  check(not own.has_point(Vector2(p)+Vector2(.5,.5)),"no own actor deposition")
  if actor_mask:check(not masked.has_point(Vector2(p)+Vector2(.5,.5)),"no protected target")
  if wall_x>0:check(p.x<wall_x,"no deposition beyond opaque native wall")
 if wall_x>0:check(points(WALL).size()==65,"wall persisted")
 check(w.simulation_tick(),"ordinary world tick");turns+=1
 check(points(WALL)==barriers,"wall unchanged after actual tick")
 print(JSON.stringify({"arm":arm,"deposited":deposited.size(),"writes":writes,"far_count":far_count,"mask_count":mask_count,"max_x":max_x,"charge":s.actors[0].charge,"result":s.actors[0].last_result,"after_native_tick":points(FOAM).size()}))
 return deposited
func run()->void:
 if not ClassDB.class_exists(&"CyberNativeCellWorld"):
  push_error("native World missing");quit(1);return
 w=ClassDB.instantiate(&"CyberNativeCellWorld");idx=Catalog.index_for(&"foam_sprayer")
 open_set=do_arm("open",0,false,1.0)
 check(open_set.size()>0,"open positive")
 var repeat:=do_arm("open-exact-repeat",0,false,1.0)
 check(repeat==open_set,"exact deterministic immediate cell set")
 var partial:=do_arm("mid-wall",100,false,1.0)
 check(partial.size()>0 and partial.size()<open_set.size(),"partial permitted and truncated")
 var stopped:=do_arm("muzzle-wall",81,false,1.0)
 check(stopped.is_empty(),"complete wall refuses")
 var protected:=do_arm("actor-mask",0,true,1.0)
 check(protected.size()>0,"actor mask not blanket refusal")
 var open_in_mask:=0
 var beyond:=0
 for p in open_set:
  if masked.has_point(Vector2(p)+Vector2(.5,.5)):open_in_mask+=1
 for p in protected:
  if p.x>=103:beyond+=1
 check(open_in_mask>0 and beyond>0,"mask overlaps open targets, but beyond remains eligible")
 var cancel:=do_arm("cancelled",0,false,1.0,true)
 check(cancel.is_empty(),"cancelled no native write")
 print("EL029 checks=%d failures=%d actual_native_turns=%d"%[checks,failures,turns])
 quit(0 if failures==0 else 1)
