extends SceneTree
# EL025: fictional game equipment, discrete native cells and virtual station stock.
const Runtime=preload("res://scripts/usable_runtime.gd")
const Catalog=preload("res://scripts/usable_catalog.gd")
const SIZE:=Vector2i(256,256)
const C:=Vector2i(100,100)
const D:=Vector2i(140,100)
const GLASS:=35
const SAND:=2
const SUPPORT:=58
const DT:=1.0/15.0
var w:Object
var rt:RefCounted
var checks:=0
var failures:=0
var turns:=0
var arm:=""
var idx:int
var centres:PackedVector2Array
var bounds:Array
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:
  failures+=1
  push_error("EL025 "+arm+" "+msg)
func mat(p:Vector2i)->int:return w.stored_material_at(p.x,p.y)
func paint(p:Vector2i,m:int)->void:w.emit_disc(p.x,p.y,0,m)
func inlet(c:Vector2i)->Vector2i:return c+Vector2i(-2,-1)
func outlet(c:Vector2i)->Vector2i:return c+Vector2i(2,-1)
func pocket(p:Vector2i)->void:
 for y:int in range(-1,2):
  for x:int in range(-1,2):
   if x!=0 or y!=0:paint(p+Vector2i(x,y),SUPPORT)
func advance(actions:Array=[{},{}])->Dictionary:
 rt.step(DT,w,centres,bounds,actions)
 return rt.snapshot()
func tick()->void:
 check(w.simulation_tick(),"actual native World tick")
 turns+=1
func by_owner(s:Dictionary,owner:int)->Dictionary:
 for o:Dictionary in s.objects:
  if int(o.owner)==owner:return o
 return {}
func setup(shared:bool)->void:
 arm="shared" if shared else "separate"
 check(w.diagnostic_reset({"workers":1,"extent":SIZE}),"native reset")
 w.set_simulation_window_enabled(true)
 w.set_simulation_window(Vector2i.ZERO,SIZE,0,0)
 rt=Runtime.new()
 check(rt.configure(2),"same ordinary capacity two owners")
 centres=PackedVector2Array([Vector2(80,100),Vector2(120,100) if shared else Vector2(160,100)])
 bounds=[Rect2(centres[0]-Vector2(4,4),Vector2(8,8)),Rect2(centres[1]-Vector2(4,4),Vector2(8,8))]
 var s:=advance([{"usable_index":idx,"trigger_pressed":true,"aim":Vector2.RIGHT,"power":1.0},{"usable_index":idx,"trigger_pressed":true,"aim":Vector2.LEFT,"power":1.0}])
 check(s.objects.size()==2,"two admitted virtual stations")
 if s.objects.size()!=2:return
 check(s.actors[0].last_result=="deployed" and s.actors[1].last_result=="deployed","ordinary actor receipts")
 check(is_equal_approx(float(s.actors[0].charge),82.0) and is_equal_approx(float(s.actors[1].charge),82.0),"each separately paid 18 energy")
 check(int(s.objects[0].entity_id)!=int(s.objects[1].entity_id),"distinct virtual entity identities")
 check(s.objects[0].position==Vector2(C) and s.objects[1].position==Vector2(C if shared else D),"actual admitted locations")
 check(int(s.objects[0].stock)==16 and int(s.objects[1].stock)==16,"finite individual allowance")
 check(mat(C)==0 and mat(D)==0,"no native frame minted")
 tick()
 for c:Vector2i in ([C] if shared else [C,D]):
  pocket(inlet(c));pocket(outlet(c))
func witness(shared:bool)->void:
 setup(shared)
 var locations:Array=[C] if shared else [C,D]
 var rounds:int=33 if shared else 17
 var cumulative:int=0
 for i:int in range(rounds):
  var expected:int=1 if shared and i<32 else (2 if not shared and i<16 else 0)
  for c:Vector2i in locations:
   check(mat(inlet(c))==0 and mat(outlet(c))==0,"clear before external test feed")
   paint(inlet(c),GLASS)
   check(mat(inlet(c))==GLASS,"one explicit feed slot")
  var s:=advance()
  cumulative+=expected
  check(int(s.source_slots_last)==expected and int(s.sink_slots_last)==expected and int(s.write_count_last)==2*expected,"exact receipt, no duplicate output")
  for c:Vector2i in locations:
   check(mat(inlet(c))==(0 if expected else GLASS),"input identity")
   check(mat(outlet(c))==(SAND if expected else 0),"output identity")
  if shared:
   if i<16:
    var a:=by_owner(s,0)
    var b:=by_owner(s,1)
    check(not a.is_empty() and int(a.get("stock",-1))==15-i and int(a.get("cycles",-1))==i+1,"first independent allowance")
    check(not b.is_empty() and int(b.get("stock",-1))==16 and int(b.get("cycles",-1))==0 and str(b.get("status",""))=="waiting-input","second sees consumed single feed")
   elif i<32:
    var b:=by_owner(s,1)
    check(by_owner(s,0).is_empty(),"first retired independently")
    check(not b.is_empty() and int(b.get("stock",-1))==31-i and int(b.get("cycles",-1))==i-15,"second now serves same native port")
   else:check(s.objects.is_empty(),"both exhausted before extra feed")
  elif i<16:
   check(s.objects.size()==2,"both independent stations present")
   for owner:int in range(2):
    var o:=by_owner(s,owner)
    check(int(o.get("stock",-1))==15-i and int(o.get("cycles",-1))==i+1,"matching disjoint owner allowance")
  else:check(s.objects.is_empty(),"both exhausted before extra independent feed")
  tick()
  for c:Vector2i in locations:
   check(mat(inlet(c))==(0 if expected else GLASS) and mat(outlet(c))==(SAND if expected else 0),"native pocket retains actual identities")
   if expected:paint(outlet(c),0)
  if i in [0,15,16,31,32]:
   print(JSON.stringify({"arm":arm,"batch":i+1,"outputs":expected,"cumulative":cumulative,"owner0_stock":by_owner(s,0).get("stock",-1),"owner1_stock":by_owner(s,1).get("stock",-1),"remaining_input":mat(inlet(C))}))
  # Advance six ordinary turns with no new feed before next sample; retirement
  # and cooldown proceed in real runtime. In the last arm keep extra feed.
  for j:int in range(6):
   var hold:=advance()
   check(hold.write_count_last==0 and hold.source_slots_last==0 and hold.sink_slots_last==0,"no extra processing without eligible active station")
   tick()
  if expected==0:
   for c:Vector2i in locations:check(mat(inlet(c))==GLASS and mat(outlet(c))==0,"exhausted station cannot consume extra feed")
 check(cumulative==32,"combined 32 genuine slots exactly")
func run()->void:
 if not ClassDB.class_exists(&"CyberNativeCellWorld"):
  push_error("native World missing");quit(1);return
 w=ClassDB.instantiate(&"CyberNativeCellWorld")
 idx=Catalog.index_for(&"glass_reclaimer")
 witness(true);witness(false)
 print("EL025 checks=%d failures=%d actual_native_turns=%d"%[checks,failures,turns])
 quit(0 if failures==0 else 1)
