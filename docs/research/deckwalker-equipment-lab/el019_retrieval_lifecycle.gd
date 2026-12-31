extends SceneTree
# EL019 — fictional ordinary maintenance-station custody; no combat or host input.
const Runtime=preload("res://scripts/usable_runtime.gd")
const Catalog=preload("res://scripts/usable_catalog.gd")
const SIZE:=Vector2i(256,256)
const DT:=1.0/15.0
const STONE:=13
const SAND:=2
const SUPPORT:=58
var world:Object
var runtime:RefCounted
var checks:=0
var failures:=0
var turns:=0
var arm:=""
var poses:=PackedVector2Array([Vector2(80,100),Vector2(80,180)])
var grinder:int
var glass:int
func _initialize()->void:run.call_deferred()
func check(ok:bool,reason:String)->void:
 checks+=1
 if not ok:
  failures+=1
  push_error("EL019 "+arm+" "+reason)
func mat(p:Vector2i)->int:return world.stored_material_at(p.x,p.y)
func paint(p:Vector2i,m:int)->void:world.emit_disc(p.x,p.y,0,m)
func near(a:float,b:float)->bool:return absf(a-b)<0.0003
func tick()->void:
 check(world.simulation_tick(),"actual native World step")
 turns+=1
func setup(k:String)->void:
 arm=k
 check(world.diagnostic_reset({"workers":1,"extent":SIZE}),"native reset")
 world.set_simulation_window_enabled(true)
 world.set_simulation_window(Vector2i.ZERO,SIZE,0,0)
 runtime=Runtime.new()
 check(runtime.configure(2),"ordinary two-owner runtime")
 poses=PackedVector2Array([Vector2(80,100),Vector2(80,180)])
func advance(a:Dictionary={},b:Dictionary={})->Dictionary:
 var bounds:Array=[]
 for p:Vector2 in poses:bounds.append(Rect2(p-Vector2(4,4),Vector2(8,8)))
 runtime.step(DT,world,poses,bounds,[a,b])
 return runtime.snapshot()
func press(id:int)->Dictionary:return {"usable_index":id,"trigger_pressed":true,"aim":Vector2.RIGHT,"power":1.0}
func alternate(id:int)->Dictionary:return {"usable_index":id,"alternate_pressed":true,"aim":Vector2.RIGHT,"power":1.0}
func idle(n:int)->void:
 for i:int in n:
  var s:=advance()
  check(s.source_slots_last==0 and s.sink_slots_last==0,"idle owner turn does not create stock")
  tick()
func ids(s:Dictionary)->Array:
 var result:Array=[]
 for o:Dictionary in s.objects:result.append(int(o.entity_id))
 return result
func device(s:Dictionary,id:int)->Dictionary:
 for o:Dictionary in s.objects:
  if int(o.entity_id)==id:return o
 return {}
func frame_empty(c:Vector2i)->bool:
 for y:int in range(c.y-2,c.y+3):
  for x:int in range(c.x-2,c.x+3):
   if mat(Vector2i(x,y))!=0:return false
 return true
func pocket(c:Vector2i,feed:bool)->Array:
 # Authored local fixture *after* ordinary virtual deployment.
 var inlet:=c+Vector2i(-2,-1)
 var outlet:=c+Vector2i(2,-1)
 for p:Vector2i in [inlet,outlet]:
  for dy:int in range(-1,2):
   for dx:int in range(-1,2):
    if dx!=0 or dy!=0:paint(p+Vector2i(dx,dy),SUPPORT)
 if feed:paint(inlet,STONE)
 return [inlet,outlet]
func control(feed:bool)->void:
 setup("same_turn_feed" if feed else "same_turn_empty")
 var initial:=advance(press(grinder))
 check(ids(initial)==[1] and initial.objects[0].stock==16,"new virtual station with 16 cycles")
 check(initial.actors[0].last_result=="deployed" and near(initial.actors[0].charge,82.0),"ordinary deploy costs 18")
 check(frame_empty(Vector2i(100,100)) and initial.write_count_last==0,"deployment creates no native frame")
 tick()
 var cells:=pocket(Vector2i(100,100),feed)
 check(mat(cells[0])==(STONE if feed else 0) and mat(cells[1])==0,"authored input and empty output")
 var result:=advance(alternate(grinder))
 check(ids(result).is_empty() and result.actors[0].last_result=="retrieved","owner removes matching virtual station")
 check(near(result.actors[0].charge,82.4),"ordinary recharge only, retrieval has no refund")
 check(mat(cells[0])==0 and mat(cells[1])==(SAND if feed else 0),"same-turn object pass precedes retrieval")
 check(int(result.source_slots_last)==int(feed) and int(result.sink_slots_last)==int(feed),"physical source and sink match actual conversion")
 tick()
 check(mat(cells[1])==(SAND if feed else 0),"native product remains in its pocket")
 var again:=advance(alternate(grinder))
 check(again.actors[0].last_result=="nothing-to-retrieve" and again.write_count_last==0 and ids(again).is_empty(),"no repeated retrieval or product creation")
 tick()
 check(mat(cells[1])==(SAND if feed else 0),"native material unchanged after repeated retrieve")
 print(JSON.stringify({"arm":arm,"slots":ids(result),"outlet":mat(cells[1]),"charged_after_retrieve":result.actors[0].charge,"source":result.source_slots_last,"sink":result.sink_slots_last}))
func owner_arm()->void:
 setup("owner_oldest_and_fresh")
 var first:=advance(press(grinder))
 check(ids(first)==[1] and first.objects[0].owner==0,"actor A station")
 tick()
 var cells:=pocket(Vector2i(100,100),true)
 var wrong_owner:=advance({},alternate(grinder))
 check(wrong_owner.actors[1].last_result=="nothing-to-retrieve" and ids(wrong_owner)==[1],"actor B cannot retrieve A station")
 check(device(wrong_owner,1).stock==15 and device(wrong_owner,1).cycles==1 and mat(cells[1])==SAND,"retained used station and actual product")
 tick()
 var wrong_type:=advance(alternate(glass))
 check(wrong_type.actors[0].last_result=="nothing-to-retrieve" and ids(wrong_type)==[1],"different selected station category does not retrieve")
 tick()
 idle(6)
 poses[0]=Vector2(140,100)
 var new_two:=advance(press(grinder),press(grinder))
 var a2:=0
 var b1:=0
 for o:Dictionary in new_two.objects:
  if int(o.entity_id)!=1 and int(o.owner)==0:a2=int(o.entity_id)
  if int(o.owner)==1:b1=int(o.entity_id)
 check(ids(new_two).size()==3 and ids(new_two).has(1) and a2>1 and b1>a2,"two A stations and independent B station")
 print(JSON.stringify({"stage":"actual_deploy","ids":ids(new_two),"a2":a2,"b1":b1}))
 check(frame_empty(Vector2i(160,100)) and frame_empty(Vector2i(100,180)),"new virtual stations do not paint native frames")
 tick()
 var charge_before:=float(new_two.actors[0].charge)
 poses[0]=Vector2(200,210)
 var distant:=advance(alternate(grinder))
 check(ids(distant)==[a2,b1] and distant.actors[0].last_result=="retrieved","ordinary oldest matching own station is removed even from staged distant position")
 check(near(distant.actors[0].charge,minf(100.0,charge_before+0.4)),"retrieval cannot refund charge")
 check(mat(cells[1])==SAND and int(device(distant,a2).get("stock",-1))==16 and int(device(distant,b1).get("stock",-1))==16,"native old product and other stations preserved")
 tick()
 var bown:=advance({},alternate(grinder))
 check(ids(bown)==[a2] and bown.actors[1].last_result=="retrieved" and int(device(bown,a2).get("owner",-1))==0,"B removes only its own station")
 tick()
 var second:=advance(alternate(grinder))
 check(ids(second).is_empty() and second.actors[0].last_result=="retrieved","A retrieves remaining matching station")
 tick()
 idle(6)
 poses[0]=Vector2(140,140)
 var before:Dictionary=runtime.snapshot()
 var redeploy:=advance(press(grinder))
 var fresh_id:int=int(redeploy.objects[0].entity_id) if redeploy.objects.size()==1 else 0
 var fresh:Dictionary=device(redeploy,fresh_id)
 check(fresh_id>b1 and int(fresh.get("stock",-1))==16 and int(fresh.get("cycles",-1))==0,"paid new station is distinct fresh allowance, not packed custody")
 check(near(redeploy.actors[0].charge,minf(100.0,float(before.actors[0].charge)+0.4)-18.0),"full new placement cost")
 check(mat(cells[1])==SAND,"past physical product still present")
 tick()
 print(JSON.stringify({"arm":arm,"old_product":mat(cells[1]),"new_entity":ids(redeploy),"fresh_cycles":fresh.get("stock",-1),"charge":redeploy.actors[0].charge}))
func age_arm()->void:
 setup("finite_idle_expiry")
 var s:=advance(press(grinder))
 check(ids(s)==[1] and s.objects[0].age==0.0,"ordinary initial lifetime")
 tick()
 var n:=0
 while not s.objects.is_empty() and n<680:
  s=advance()
  check(s.source_slots_last==0 and s.sink_slots_last==0,"idle station generates/deletes no native material")
  n+=1
  tick()
 check(ids(s).is_empty() and n>=674 and n<=680,"finite actual owner-step lifetime expiry")
 check(near(s.actors[0].charge,100.0),"ordinary elapsed recharge")
 var result:=advance(alternate(grinder))
 check(result.actors[0].last_result=="nothing-to-retrieve" and result.write_count_last==0,"expired station cannot be recovered")
 tick()
 print(JSON.stringify({"arm":arm,"elapsed_owner_steps":n,"nominal_seconds":n*DT,"charge":result.actors[0].charge,"remaining":ids(result)}))
func run()->void:
 if not ClassDB.class_exists(&"CyberNativeCellWorld"):
  push_error("native World missing");quit(1);return
 world=ClassDB.instantiate(&"CyberNativeCellWorld")
 grinder=Catalog.index_for(&"stone_grinder")
 glass=Catalog.index_for(&"glass_reclaimer")
 control(false);control(true);owner_arm();age_arm()
 print("EL019 checks=%d failures=%d actual_native_turns=%d"%[checks,failures,turns])
 quit(0 if failures==0 else 1)
