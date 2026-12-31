extends SceneTree
# EL020: virtual selective cleanup, game-world cells only.
const Runtime=preload("res://scripts/usable_runtime.gd")
const Catalog=preload("res://scripts/usable_catalog.gd")
const SIZE:=Vector2i(256,256)
const DT:=1.0/15.0
const WALL:=1
const SAND:=2
const WATER:=3
const STONE:=13
const SUPPORT:=58
const CENTER:=Vector2i(100,100)
const OFFSETS:=[Vector2i(0,0),Vector2i(0,-2),Vector2i(0,2),Vector2i(2,-2),Vector2i(2,0),Vector2i(2,2),Vector2i(5,0)]
const MATERIALS:=[STONE,SAND,WATER,SAND,WATER,STONE,SAND]
var world:Object
var runtime:RefCounted
var checks:=0
var failures:=0
var turns:=0
var arm:=""
var vac:int
var drain:int
func _initialize()->void:run.call_deferred()
func check(ok:bool,reason:String)->void:
 checks+=1
 if not ok:
  failures+=1
  push_error("EL020 "+arm+" "+reason)
func mat(p:Vector2i)->int:return world.stored_material_at(p.x,p.y)
func paint(p:Vector2i,m:int)->void:world.emit_disc(p.x,p.y,0,m)
func near(a:float,b:float)->bool:return absf(a-b)<0.0003
func setup(k:String)->void:
 arm=k
 check(world.diagnostic_reset({"workers":1,"extent":SIZE}),"native reset")
 world.set_simulation_window_enabled(true)
 world.set_simulation_window(Vector2i.ZERO,SIZE,0,0)
 runtime=Runtime.new()
 check(runtime.configure(2),"ordinary two-owner runtime")
func advance(id:int,protected:bool=false)->Dictionary:
 var poses:=PackedVector2Array([Vector2(80,100),Vector2(102,98) if protected else Vector2(80,180)])
 var bounds:Array=[Rect2(76,96,8,8),Rect2(102,98,1,1) if protected else Rect2(76,176,8,8)]
 runtime.step(DT,world,poses,bounds,[{"usable_index":id,"trigger_pressed":true,"aim":Vector2.RIGHT,"power":1.0},{}])
 return runtime.snapshot()
func cells()->Array:
 var out:Array=[]
 for p:Vector2i in OFFSETS:out.append(mat(CENTER+p))
 return out
func tick()->void:
 check(world.simulation_tick(),"actual native World step")
 turns+=1
func mixed(id:int,protected:bool)->void:
 setup(("vacuum" if id==vac else "drain")+("_protected" if protected else "_mixed"))
 # Deliberately test first contact being unsupported Stone and support/wall retention.
 for i:int in OFFSETS.size():paint(CENTER+OFFSETS[i],MATERIALS[i])
 paint(CENTER+Vector2i(1,0),WALL)
 paint(CENTER+Vector2i(1,-1),SUPPORT)
 check(cells()==MATERIALS,"exact authored material inventory")
 var s:=advance(id,protected)
 var expected:Array=MATERIALS.duplicate()
 if id==vac:
  expected[1]=0
  if not protected:expected[3]=0
 else:
  expected[2]=0
  expected[4]=0
 check(cells()==expected,"exact selective local removal and protected/outside retention")
 var n:=1 if id==vac and protected else 2
 check(s.actors[0].last_result=="applied","ordinary selective action applied")
 check(s.sink_slots_last==n and s.source_slots_last==0 and s.write_count_last==n,"explicit sink, no product or carry")
 check(near(s.actors[0].charge,99.25 if id==vac else 99.15),"ordinary energy payment only")
 check(mat(CENTER+Vector2i(1,0))==WALL and mat(CENTER+Vector2i(1,-1))==SUPPORT,"walls/support retained")
 check(s.objects.is_empty() and s.projectiles.is_empty(),"no deployed inventory or virtual container")
 print(JSON.stringify({"arm":arm,"after":cells(),"sink":s.sink_slots_last,"source":s.source_slots_last,"charge":s.actors[0].charge,"result":s.actors[0].last_result}))
 tick()
func blocked(id:int)->void:
 setup("vacuum_blocked" if id==vac else "drain_blocked")
 paint(CENTER,STONE)
 paint(CENTER+Vector2i(2,0),WATER if id==vac else SAND)
 var s:=advance(id)
 check(s.actors[0].last_result=="blocked" and s.write_count_last==0 and s.source_slots_last==0 and s.sink_slots_last==0,"unsupported-only negative does nothing")
 check(near(s.actors[0].charge,100.0) and near(s.actors[0].cooldown,0.0),"blocked costs neither energy nor cooldown")
 check(mat(CENTER)==STONE and mat(CENTER+Vector2i(2,0))==(WATER if id==vac else SAND),"unsupported feed retained")
 print(JSON.stringify({"arm":arm,"result":s.actors[0].last_result,"sink":s.sink_slots_last,"charge":s.actors[0].charge}))
 tick()
func run()->void:
 if not ClassDB.class_exists(&"CyberNativeCellWorld"):
  push_error("native World missing");quit(1);return
 world=ClassDB.instantiate(&"CyberNativeCellWorld")
 vac=Catalog.index_for(&"powder_vacuum")
 drain=Catalog.index_for(&"liquid_drain")
 mixed(vac,false);mixed(drain,false);mixed(vac,true);blocked(vac);blocked(drain)
 print("EL020 checks=%d failures=%d actual_native_turns=%d"%[checks,failures,turns])
 quit(0 if failures==0 else 1)
