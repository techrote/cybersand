extends SceneTree
# EL031 fictional virtual equipment capacity, not physical actor logistics.
const Runtime=preload("res://scripts/usable_runtime.gd")
const Catalog=preload("res://scripts/usable_catalog.gd")
const SIZE:=Vector2i(256,256)
const DT:=1.0/15.0
const EMPTY:=0
const WALL:=1
const SAND:=2
const STONE:=13
const COST:=18.0
var w:Object
var rt
var idx:int
var checks:=0
var fails:=0
var turns:=0
var arm:=""
var centres:=PackedVector2Array()
var bounds:Array=[]
func _initialize()->void:run.call_deferred()
func ck(ok:bool,msg:String)->void:
 checks+=1
 if not ok:
  fails+=1;push_error("EL031 "+arm+" "+msg)
func reset(name:String,n:int)->void:
 arm=name
 ck(w.diagnostic_reset({"workers":1,"extent":SIZE}),"reset")
 w.set_simulation_window_enabled(true);w.set_simulation_window(Vector2i.ZERO,SIZE,0,0)
 rt=Runtime.new()
 ck(rt.configure(n),"ordinary owner slots")
 centres.resize(n)
 bounds.resize(n)
 position(20)
func position(x:int)->void:
 for i in range(centres.size()):
  centres[i]=Vector2(x,35+44*i)
  bounds[i]=Rect2(x-4,31+44*i,8,8)
func idle()->Array:
 var a:Array=[]
 for i in range(centres.size()):a.append({})
 return a
func press()->Dictionary:return {"usable_index":idx,"trigger_pressed":true,"aim":Vector2.RIGHT,"power":1.0}
func retrieve()->Dictionary:return {"usable_index":idx,"alternate_pressed":true}
func snap()->Dictionary:return rt.snapshot()
func turn(a:Array,expected:int=0)->Dictionary:
 ck(w.simulation_tick(),"native World tick");turns+=1
 rt.step(DT,w,centres,bounds,a)
 var s:Dictionary=snap()
 if expected==0:ck(int(s.write_count_last)==0 and int(s.source_slots_last)==0 and int(s.sink_slots_last)==0,"no unrelated material writes")
 return s
func owned(s:Dictionary,owner:int)->Array:
 var result:Array=[]
 for obj in s.objects:
  if int(obj.owner)==owner:result.append(obj)
 return result
func ids(s:Dictionary)->Array:
 var result:Array=[]
 for obj in s.objects:result.append(int(obj.entity_id))
 return result
func approx(a:float,b:float)->bool:return absf(a-b)<0.0002
func no_charge(s:Dictionary,before:Dictionary,owner:int)->bool:
 return approx(float(s.actors[owner].charge),minf(100.0,float(before.actors[owner].charge)+6.0*DT)) and approx(float(s.actors[owner].cooldown),0.0)
func fill(owners:Array)->void:
 for x in [20,70,120,170]:
  position(x)
  var a:=idle()
  for owner in owners:a[owner]=press()
  var s:=turn(a)
  for owner in owners:ck(s.actors[owner].last_result=="deployed","fill ordinary deployment")
  for _i in range(6):turn(idle())
func owner_cap()->void:
 reset("per-owner-cap",2)
 fill([0])
 position(220)
 var before:=snap()
 ck(before.objects.size()==4 and owned(before,0).size()==4 and float(before.actors[0].cooldown)==0.0,"four slots but global spare")
 var a:=idle();a[0]=press();a[1]=press()
 var s:=turn(a)
 ck(s.actors[0].last_result=="capacity" and no_charge(s,before,0),"owner cap refuses charge-free")
 ck(s.actors[1].last_result=="deployed" and s.objects.size()==5,"independent owner may deploy despite first cap")
 ck(owned(s,0).size()==4 and owned(s,1).size()==1,"distinct owner slots")
 print(JSON.stringify({"arm":arm,"before":before.objects.size(),"after":s.objects.size(),"results":[s.actors[0].last_result,s.actors[1].last_result],"charge_before":before.actors[0].charge,"charge_after":s.actors[0].charge}))
func mat(p:Vector2i)->int:return w.stored_material_at(p.x,p.y)
func pocket(p:Vector2i)->void:
 for y in range(-1,2):
  for x in range(-1,2):
   if x or y:w.emit_disc(p.x+x,p.y+y,0,WALL)
func capacity_arm(name:String,claimant:int,releaser:int)->void:
 reset(name,5)
 var owners:Array=[]
 for i in range(5):
  if i!=claimant:owners.append(i)
 fill(owners)
 position(220)
 var before:=snap()
 ck(before.objects.size()==16 and owned(before,claimant).is_empty(),"global capacity 16, no claimant objects")
 var a:=idle();a[claimant]=press()
 var s:=turn(a)
 ck(s.actors[claimant].last_result=="capacity" and no_charge(s,before,claimant) and ids(s)==ids(before),"full global capacity refuses without cost or mutation")
 var oldest:int=int(owned(s,releaser)[0].entity_id)
 before=s
 a=idle();a[claimant]=press();a[releaser]=retrieve()
 s=turn(a)
 var same_turn:bool=releaser<claimant
 ck(s.actors[releaser].last_result=="retrieved" and not ids(s).has(oldest),"oldest matching owner removed")
 ck(no_charge(s,before,releaser),"retrieval does not refund or charge")
 ck(s.objects.size()==(16 if same_turn else 15),"sequential same-turn occupancy")
 ck(s.actors[claimant].last_result==("deployed" if same_turn else "capacity"),"same-tick order witness")
 var result:String=s.actors[claimant].last_result
 if not same_turn:
  ck(no_charge(s,before,claimant),"early claimant refusal charge-free")
  before=s
  a=idle();a[claimant]=press()
  s=turn(a)
  ck(s.actors[claimant].last_result=="deployed" and s.objects.size()==16,"next turn ordinary retry")
 ck(approx(float(s.actors[claimant].charge),minf(100,float(before.actors[claimant].charge)+6.0*DT)-COST),"exact accepted cost")
 ck(owned(s,releaser).size()==3 and owned(s,claimant).size()==1,"one slot reallocated")
 var obj:Dictionary=owned(s,claimant)[0]
 ck(int(obj.entity_id)>16 and int(obj.stock)==16 and int(obj.cycles)==0,"fresh identity and allowance")
 var c:=Vector2i(obj.position)
 var input:=c+Vector2i(-2,-1)
 var output:=c+Vector2i(2,-1)
 pocket(input);pocket(output)
 w.emit_disc(input.x,input.y,0,STONE)
 ck(mat(input)==STONE and mat(output)==EMPTY,"isolated authored feed and outlet")
 s=turn(idle(),1)
 obj=owned(s,claimant)[0]
 ck(mat(input)==EMPTY and mat(output)==SAND,"actual native Stone to Sand")
 ck(int(s.source_slots_last)==1 and int(s.sink_slots_last)==1 and int(s.write_count_last)==2,"exact receipt")
 ck(int(obj.stock)==15 and int(obj.cycles)==1 and obj.status=="processed","new station functional")
 for _i in range(6):turn(idle())
 s=snap()
 ck(mat(output)==SAND and owned(s,claimant)[0].stock==15,"one retained isolated result and no replay")
 print(JSON.stringify({"arm":arm,"release_owner":releaser,"claim_owner":claimant,"same_turn_result":result,"retrieved_id":oldest,"new_id":obj.entity_id,"final_objects":s.objects.size(),"input_final":mat(input),"output_final":mat(output),"remaining":owned(s,claimant)[0].stock}))
func run()->void:
 if not ClassDB.class_exists(&"CyberNativeCellWorld"):
  quit(1);return
 w=ClassDB.instantiate(&"CyberNativeCellWorld")
 idx=Catalog.index_for(&"stone_grinder")
 owner_cap()
 capacity_arm("release-before-claim",4,0)
 capacity_arm("claim-before-release",0,4)
 print("EL031 checks=%d failures=%d actual_native_turns=%d"%[checks,fails,turns])
 quit(0 if fails==0 else 1)
