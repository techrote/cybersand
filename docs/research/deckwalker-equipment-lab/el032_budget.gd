extends SceneTree
# Fictional in-game material allocation experiment. No production edits.
const Runtime=preload("res://scripts/usable_runtime.gd")
const Catalog=preload("res://scripts/usable_catalog.gd")
const SIZE:=Vector2i(512,512)
const DT:=1.0/15.0
const FOAM:=37
var w:Object
var checks:=0
var fails:=0
var turns:=0
var idx:int
var arm:=""
func _initialize()->void:run.call_deferred()
func ck(ok:bool,msg:String)->void:
 checks+=1
 if not ok:
  fails+=1;push_error("EL032 "+arm+" "+msg)
func count_lane(lane:int)->int:
 var total:=0
 for y in range(40+56*lane-25,40+56*lane+26):
  for x in range(24,80):
   if w.stored_material_at(x,y)==FOAM:total+=1
 return total
func pulse(name:String,requested:Array,reverse:bool)->Array:
 arm=name
 ck(w.diagnostic_reset({"workers":1,"extent":SIZE}),"reset")
 w.set_simulation_window_enabled(true);w.set_simulation_window(Vector2i.ZERO,SIZE,0,0)
 var rt=Runtime.new()
 ck(rt.configure(8),"ordinary eight owner slots")
 var centres:=PackedVector2Array()
 var bounds:Array=[]
 var actions:Array=[]
 for i in range(8):
  var lane:=7-i if reverse else i
  var y:=40+56*lane
  centres.append(Vector2(32,y))
  bounds.append(Rect2(28,y-4,8,8))
  actions.append({"usable_index":idx,"trigger_pressed":true,"aim":Vector2.RIGHT,"power":1.0} if requested.has(i) else {})
 ck(w.simulation_tick(),"native world tick");turns+=1
 rt.step(DT,w,centres,bounds,actions)
 var s:Dictionary=rt.snapshot()
 var counts:Array=[]
 var results:Array=[]
 var charges:Array=[]
 var sum:=0
 for i in range(8):
  var n:=count_lane(i)
  counts.append(n);sum+=n
 for i in range(8):
  var lane:=7-i if reverse else i
  var n:int=counts[lane]
  var a:Dictionary=s.actors[i]
  results.append(a.last_result)
  charges.append(a.charge)
  ck(n==0 if not requested.has(i) else n>=0 and n<=28,"per-bay bounded native occupancy")
  ck(a.last_result==("applied" if n>0 else "blocked") if requested.has(i) else a.last_result=="none","receipt follows native outcome")
  ck(absf(float(a.charge)-(99.15 if n>0 else 100.0))<0.0002,"charge only on applied pulse")
  ck(absf(float(a.cooldown)-(0.08 if n>0 else 0.0))<0.0002,"cooldown only on applied pulse")
 ck(sum==int(s.write_count_last) and sum==int(s.source_slots_last) and int(s.sink_slots_last)==0,"exact native occupied slots match writes")
 ck(sum<=128 and int(s.read_count_last)<=2048,"shared ordinary bounds")
 print(JSON.stringify({"arm":arm,"lane_count":counts,"owner_results":results,"owner_charge":charges,"total":sum,"reads":s.read_count_last,"writes":s.write_count_last,"refused_reads":s.refused_reads_last,"refused_writes":s.refused_writes_last}))
 if name=="all-eight-forward":
  var retry:Array=[]
  for i in range(8):
   retry.append({"usable_index":idx,"trigger_pressed":true,"aim":Vector2.RIGHT,"power":1.0} if i in [4,7] else {})
  ck(w.simulation_tick(),"native retry tick");turns+=1
  ck(count_lane(7)==0,"late lane still empty before retry")
  rt.step(DT,w,centres,bounds,retry)
  var after:Dictionary=rt.snapshot()
  ck(count_lane(7)==28 and after.actors[7].last_result=="applied","blocked late owner full unopposed retry")
  ck(int(after.write_count_last)==28 and int(after.source_slots_last)==28 and int(after.sink_slots_last)==0,"retry receipt exactly late lane")
  ck(absf(float(after.actors[7].charge)-99.15)<0.0002,"late actor pays only for successful retry")
  ck(absf(float(after.actors[4].charge)-99.55)<0.0002 and float(after.actors[4].cooldown)>0.0,"partial accepted owner cannot immediately repeat")
  ck(int(after.refused_reads_last)==0 and int(after.refused_writes_last)==0,"ordinary budget reset")
  print(JSON.stringify({"arm":"next-turn-retry","late_lane":count_lane(7),"writes":after.write_count_last,"read_refusals":after.refused_reads_last,"write_refusals":after.refused_writes_last,"late_charge":after.actors[7].charge,"partial_charge":after.actors[4].charge,"partial_cooldown":after.actors[4].cooldown}))
 return counts
func run()->void:
 if not ClassDB.class_exists(&"CyberNativeCellWorld"):
  quit(1);return
 w=ClassDB.instantiate(&"CyberNativeCellWorld")
 idx=Catalog.index_for(&"foam_sprayer")
 var solitary:=pulse("single-late-owner",[7],false)
 ck(solitary[7]==28,"matched unobstructed late owner full pulse")
 var forward:=pulse("all-eight-forward",[0,1,2,3,4,5,6,7],false)
 var reverse:=pulse("all-eight-reverse",[0,1,2,3,4,5,6,7],true)
 ck(forward[0]==28 and forward[7]==0,"low index has full pulse; late none")
 var reflected:Array=reverse.duplicate();reflected.reverse()
 ck(forward==reflected,"same allocation follows owner order, not physical lane")
 var repeat:=pulse("all-eight-repeat",[0,1,2,3,4,5,6,7],false)
 ck(forward==repeat,"exact deterministic allocation")
 print("EL032 checks=%d failures=%d actual_native_turns=%d"%[checks,fails,turns])
 quit(0 if fails==0 else 1)
