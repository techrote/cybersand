extends SceneTree
const Runtime=preload("res://scripts/machinery_lab/machinery_runtime.gd")
const Worlds=preload("res://scripts/pixeltanks/pixeltanks_worlds.gd")
const Engineering=preload("res://scripts/pixeltanks/pixeltanks_engineering_landscapes.gd")
const Assist=preload("res://scripts/pixeltanks/pixeltanks_drive_assist.gd")
const Treads=preload("res://scripts/pixeltanks/pixeltanks_virtual_treads.gd")
var checks: int=0
var failures: Array[String]=[]
var cases: Array[Dictionary]=[]
var ticks: int=0
func _initialize()->void: call_deferred("_run")
func check(value: bool,label: String)->void:
	checks+=1
	if not value:
		failures.append(label)
		printerr("MECHANICAL_RENAISSANCE_FAIL: "+label)

func _pure()->void:
	var no_rows: Array[Dictionary]=[]
	var contact: Array[Dictionary]=[{"contact":true,"normal_load":100.0,"slip_ratio":0.8}]
	var idle: Array[Dictionary]=[{"contact":false,"normal_load":100.0,"slip_ratio":1.0}]
	check(Assist.demand_scale(1.0,false,5.0,5.0,true,no_rows,12.0)==1.0,"dry unladen demand unchanged")
	check(Assist.demand_scale(1.0,true,50.0,5.0,true,contact,12.0)==1.0,"brake unchanged")
	check(Assist.demand_scale(0.0,false,50.0,5.0,true,contact,12.0)==1.0,"neutral unchanged")
	check(Assist.demand_scale(1.0,false,5.0,5.0,false,contact,12.0)==1.0,"stale contacts excluded")
	check(Assist.demand_scale(1.0,false,5.0,5.0,true,idle,12.0)==1.0,"unsupported row excluded")
	check(Assist.demand_scale(1.0,false,5.0,5.0,true,contact,0.0)==1.0,"startup slip excluded")
	var loaded: float=Assist.demand_scale(1.0,false,10.0,5.0,true,no_rows,12.0)
	var slipping: float=Assist.demand_scale(1.0,false,10.0,5.0,true,contact,12.0)
	check(loaded<1.0 and slipping<loaded and slipping>=Assist.MIN_SCALE,"load and supported slip reduce only demand")
	check(is_equal_approx(slipping,Assist.demand_scale(-1.0,false,10.0,5.0,true,contact,-12.0)),"reverse symmetric")
	check(Assist.demand_scale(1.0,false,100.0,5.0,true,contact,12.0)>=Assist.MIN_SCALE,"hard lower bound")
	var centers:=PackedVector2Array([Vector2(-12,0),Vector2(0,3),Vector2(12,0)])
	var belt: PackedVector2Array=Treads.outline(centers,Vector2.RIGHT,5.0)
	check(belt.size()>centers.size()*2 and belt[0]==belt[-1],"closed wrapped visual path")
	var marks: Array[Vector4]=Treads.marks(belt,0.0)
	var shifted: Array[Vector4]=Treads.marks(belt,0.5)
	check(marks.size()>0 and marks.size()<=Treads.MAX_MARKS and shifted.size()==marks.size(),"bounded stable tread population")
	check(marks!=shifted and marks==Treads.marks(belt,1.0),"phase moves and wraps")
	check(Treads.marks(PackedVector2Array(),0.0).is_empty(),"empty belt refused")

func _run()->void:
	_pure()
	var original_children: int=root.get_child_count()
	for index: int in range(Engineering.IDS.size()):
		var id: String=Engineering.IDS[index]
		var extent: Vector2i=Engineering.RECOMMENDED[index]
		var layout: Dictionary=Worlds.definition(id,extent)
		check(not layout.is_empty() and layout==Worlds.definition(id,extent),"deterministic layout "+id)
		if layout.is_empty():continue
		check(layout.landmarks.size()==6 and layout.rectangles.size()<32768,"bounded authored route "+id)
		check(Worlds.Expedition.IDS.find(id)>=0 and Worlds.ENVIRONMENTS.find(id)>=0,"ordinary world picker "+id)
		check(Worlds.Expedition.RECOMMENDED[Worlds.Expedition.IDS.find(id)]==extent,"ordinary recommended extent "+id)
		var rects_valid: bool=true
		var water: int=0
		for row: Dictionary in layout.rectangles:
			var rect:=Rect2i(row.origin,row.size)
			rects_valid=rects_valid and rect.size.x>0 and rect.size.y>0 and Rect2i(Vector2i.ZERO,extent).encloses(rect)
			if int(row.material)==3: water+=rect.size.x*rect.size.y
		check(rects_valid and Rect2(Vector2.ZERO,Vector2(extent)).has_point(layout.spawn),"bounded rectangles and spawn "+id)
		check((water>0)==(id in ["floodplain_works","swamp_recovery"]),"authored water basin "+id)
		await _exercise(id,extent)
	check(cases.size()==Engineering.IDS.size(),"all seven actual landscape witnesses")
	check(root.get_child_count()==original_children,"all actual owners retired")
	print("MECHANICAL_RENAISSANCE "+JSON.stringify({"checks":checks,"failures":failures,"cases":cases,"semantic_steps":ticks,"source":OS.get_environment("MECHANOGENESIS_SOURCE_SHA"),"owner_physically_qualified":false}))
	quit(0 if failures.is_empty() else 1)

func _exercise(id: String,extent: Vector2i)->void:
	var runtime: Node=Runtime.new()
	root.add_child(runtime)
	var started: int=Time.get_ticks_usec()
	var model: String="amphibian" if id in ["floodplain_works","swamp_recovery"] else ("mammoth" if id=="cargo_route" else "scout")
	var admitted: bool=runtime.configure({"vehicle":model,"architecture":"raycast_virtual","environment":id,"extent":extent,"workers":4})
	check(admitted,"actual native and Rapier admission "+id)
	if not admitted:
		runtime.free()
		return
	var activation_ms: float=(Time.get_ticks_usec()-started)/1000.0
	var initial: Vector2=runtime.observation().position
	var valid: bool=true
	var supported: int=0
	var active: int=0
	var max_queries: int=0
	var min_demand: float=1.0
	var maximum_examined: int=0
	for turn: int in range(240):
		var previous: int=runtime.tick
		var braking: bool=turn<60 or turn>=210
		var enabled: bool=turn>=90 and turn<210
		var state: Dictionary=runtime.step({"drive":0.0 if braking else .45,"brake":braking,"terrain_assist":enabled},true)
		ticks+=runtime.tick-previous
		var receipt: Dictionary=state.material.get("terramechanics",{})
		var vehicle: Dictionary=state.vehicle
		valid=valid and not bool(state.failed) and int(state.tick)==previous+1 and bool(receipt.get("ok",false))
		valid=valid and int(receipt.get("examined_cells",99999))<=24576 and int(receipt.get("removed_cells",999))<=48 and int(receipt.get("lost_cells",1))==0
		valid=valid and int(receipt.get("removed_cells",-1))==int(receipt.get("deposited_cells",-2))
		var scale: float=float(vehicle.get("terrain_assist_scale",-1.0))
		valid=valid and scale>=Assist.MIN_SCALE and scale<=1.0 and (enabled or scale==1.0)
		valid=valid and bool(vehicle.get("terrain_assist_active",false))==enabled
		valid=valid and int(vehicle.get("native_contact_queries",999))<=int(vehicle.get("native_contact_query_limit",0))
		if not valid:break
		supported+=int(int(vehicle.get("contact_count",0))>0)
		active+=int(enabled)
		max_queries=maxi(max_queries,int(vehicle.native_contact_queries))
		min_demand=minf(min_demand,scale)
		maximum_examined=maxi(maximum_examined,int(receipt.examined_cells))
		if turn%60==0:await process_frame
	var final: Dictionary=runtime.observation()
	check(valid and runtime.tick==240,"240 exact coupled turns and bounded custody "+id)
	check(supported>100 and active==120,"actual support and opt-in input "+id)
	check(final.position.x>initial.x+5.0,"actual forward travel "+id)
	check(int(final.collider_count)<=32768,"retained rectangle limit "+id)
	check(int(final.metrics.native_ticks)==240 and int(final.metrics.rapier_steps)==240 and int(final.metrics.coupled_steps)==240,"all three actual stage counts "+id)
	if id=="cargo_route":check(min_demand<1.0,"actual loaded governor reduces demand")
	cases.append({"case":id,"vehicle":model,"extent":extent,"activation_ms":activation_ms,"initial":initial,"final":final.position,"supported_turns":supported,"assist_turns":active,"minimum_demand":min_demand,"maximum_native_queries":max_queries,"maximum_examined":maximum_examined,"metrics":final.metrics})
	runtime.close()
	check(not runtime.active(),"retirement "+id)
	runtime.free()
	await process_frame
