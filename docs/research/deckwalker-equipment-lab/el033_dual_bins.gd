extends SceneTree
# EL033: fictional finite inventory bins and ordinary storage fixtures only.
const Machines=preload("res://scripts/industry_machines.gd")
const Stock=preload("res://scripts/industry_stock.gd")
const SIZE:=Vector2i(256,256)
const A:=11
const B:=22
const WATER:=3
const SAND:=2
const WALL:=58
const FULL:=255
var w:Object
var stock:RefCounted
var plant:RefCounted
var checks:=0
var failures:=0
var turns:=0
var arm:=""
func _initialize()->void:run.call_deferred()
func ck(ok:bool,msg:String)->void:
 checks+=1
 if not ok:
  failures+=1
  push_error("EL033 "+arm+" "+msg)
func paint(p:Vector2i,m:int)->void:w.emit_disc(p.x,p.y,0,m)
func unit(id:int)->Dictionary:return plant.snapshot().units[id-1]
func native_water()->int:return int(w.water_experiment_observation(Vector2i.ZERO,SIZE).water_integer)
func native_sand()->int:
 var n:=0
 for y in range(SIZE.y):
  for x in range(SIZE.x):
   n+=int(w.stored_material_at(x,y)==SAND)
 return n
func bins()->Array:return [stock.get_amount(A,WATER),stock.get_amount(A,SAND),stock.get_amount(B,WATER),stock.get_amount(B,SAND)]
func census()->void:
 var u:=unit(1)
 var s:=unit(2)
 ck(plant.snapshot().units.size()==2 and u.id==1 and s.id==2 and u.generation==1 and s.generation==1,"same two registrations")
 ck(stock.get_amount(A,WATER)+stock.get_amount(B,WATER)+int(u.stored)*FULL+native_water()==2*FULL,"exact native Water + pack + buffer")
 ck(stock.get_amount(A,SAND)+stock.get_amount(B,SAND)+int(s.stored)+native_sand()==2,"exact native Sand + pack + buffer")
 ck(bins()[0] in [0,FULL] and bins()[2] in [0,FULL] and bins()[1] in [0,1] and bins()[3] in [0,1],"per-actor per-material capacity")
func tick(n:int=1)->void:
 for _i in range(n):
  plant.advance(1.0/60.0,w,stock,{"actors":[],"suspended":false})
  ck(w.simulation_tick(),"real native World turn")
  turns+=1
  census()
func act(action:String,owner:int,id:int)->Dictionary:
 var x:=75 if id==1 else 155
 var before:=bins()
 var save:=unit(id).duplicate(true)
 var result:Dictionary=plant.operate("machine_"+action,{"actor_id":owner,"position":Vector2(x,113),"aim":Vector2.RIGHT,"machine_kind":"hopper"},w,stock)
 if not result.accepted:
  ck(before==bins() and save==unit(id),"refused operation cannot mutate bins or target")
 census()
 return result
func setup(name:String)->void:
 arm=name
 ck(w.diagnostic_reset({"workers":1,"extent":SIZE}),"native reset")
 w.set_simulation_window_enabled(true);w.set_simulation_window(Vector2i.ZERO,SIZE,0,0)
 # Two separated, retaining grade pockets in ordinary game cells.
 for x in range(35,201):paint(Vector2i(x,122),WALL)
 for pair:Array in [[62,115],[142,195]]:
  for x in range(pair[0],pair[1]+1):paint(Vector2i(x,150),WALL)
  for y in range(122,151):
   paint(Vector2i(pair[0],y),WALL);paint(Vector2i(pair[1],y),WALL)
 stock=Stock.new()
 var a:=Stock.defaults();a.hold=1;a.start={"3":1}
 var b:=Stock.defaults();b.hold=1;b.start={"2":1}
 ck(stock.install(A,{"mode":"finite","stock":a},w),"A finite one-per-material bin")
 ck(stock.install(B,{"mode":"finite","stock":b},w),"B finite one-per-material bin")
 ck(stock.water_unit==FULL,"actual native unit")
 var plan:=Machines.fresh();plan.next_id=3
 plan.units=[Machines.unit(1,"hopper",Vector2i(80,120),{"material":WATER,"stored":1,"capacity":2,"flow":"out","enabled":false,"mode":"finite","period":1}),Machines.unit(2,"hopper",Vector2i(160,120),{"material":SAND,"stored":1,"capacity":2,"flow":"out","enabled":false,"mode":"finite","period":1})]
 plant=Machines.new()
 ck(plant.configure(plan,SIZE).is_empty(),"two actual native hopper plans")
 tick()
 ck(unit(1).built and unit(2).built,"both real frames built")
 ck(bins()==[FULL,0,0,1],"independent authored stock")
func trial(block_sand:bool)->void:
 setup("sand-blocked" if block_sand else "open")
 ck(act("unload",A,1).reason=="no_room","full A Water bin rejects without charge")
 ck(act("unload",B,2).reason=="no_room","full B Sand bin rejects without charge")
 ck(act("unload",A,2).accepted and unit(2).stored==0,"A accepts Sand while Water full")
 ck(act("unload",B,1).accepted and unit(1).stored==0,"B accepts Water while Sand full")
 ck(bins()==[FULL,1,FULL,1],"both owners can hold both independent full bins")
 ck(act("unload",A,2).reason=="empty","empty machine cannot mint")
 ck(act("unload",B,1).reason=="empty","empty machine cannot mint Water")
 tick(2)
 ck(act("load",A,1).accepted and unit(1).stored==1,"A returns its Water packet")
 ck(act("load",B,2).accepted and unit(2).stored==1,"B returns Sand slot")
 ck(bins()==[0,1,FULL,0],"cross-owner custody and independent balances")
 ck(act("load",A,1).reason=="no_stock","A empty Water rejects although A Sand full and B Water full")
 ck(act("load",B,2).reason=="no_stock","B empty Sand rejects although B Water full and A Sand full")
 print(JSON.stringify({"arm":arm,"before_enable_bins":bins(),"stored":[unit(1).stored,unit(2).stored],"native_before":[native_water(),native_sand()]}))
 for id in [1,2]:
  var outlet:Vector2i=unit(id).outlet
  if id==2 and block_sand:paint(outlet,WALL)
  else:
   paint(outlet,0);paint(outlet+Vector2i.DOWN,0)
 ck(act("use",A,1).accepted and act("use",B,2).accepted,"ordinary enable each separate storage")
 tick(20)
 ck(unit(1).stored==0 and unit(1).cycles==1 and native_water()==FULL,"exact one native Water discharge")
 ck(unit(2).stored==int(block_sand) and unit(2).cycles==int(not block_sand) and native_sand()==int(not block_sand),"Sand actual discharge versus blocked control")
 ck(bins()==[0,1,FULL,0],"native discharge does not rewrite actor bins")
 print(JSON.stringify({"arm":arm,"after_bins":bins(),"stored":[unit(1).stored,unit(2).stored],"cycles":[unit(1).cycles,unit(2).cycles],"native":[native_water(),native_sand()],"states":[unit(1).state,unit(2).state]}))
func run()->void:
 if not ClassDB.class_exists(&"CyberNativeCellWorld"):
  quit(1);return
 w=ClassDB.instantiate(&"CyberNativeCellWorld")
 trial(false)
 trial(true)
 print("EL033 checks=%d failures=%d actual_native_turns=%d"%[checks,failures,turns])
 quit(0 if failures==0 else 1)
