extends SceneTree
# Matched actual vehicle controls, original adverse terrain and corrected apron.
# The new mode may fail mobility; this apparatus reports it without relabeling
# it as qualification. Native capacity, body ownership and controller laws stay.
const Runtime=preload("res://scripts/machinery_lab/machinery_runtime.gd")
const Worlds=preload("res://scripts/pixeltanks/pixeltanks_worlds.gd")
const Engineering=preload("res://scripts/pixeltanks/pixeltanks_engineering_landscapes.gd")
const EXTENT:=Vector2i(8192,1024)
var failures: Array[String]=[]
var checks: int=0
var rows: Array[Dictionary]=[]
var route_rows: Array[Dictionary]=[]
var coupled_steps: int=0
func _initialize()->void: call_deferred("_run")
func check(value: bool,label: String)->void:
	checks+=1
	if not value:
		failures.append(label)
		printerr("BERM_FAIL: "+label)

func _run()->void:
	var child_count: int=root.get_child_count()
	# Pressure-only is evaluated before the combined experiment. The historical
	# legacy/V1 controls and unchanged original predicates remain visible.
	var variants: Array=[["legacy",false,false,false,false],["shear",true,false,false,false],["pressure",false,true,false,false],["pressure_shear",true,true,false,false],["berm",false,false,false,true],["pressure_berm",false,true,false,true],["pressure_distributed",false,true,true,false],["pressure_distributed_berm",false,true,true,true],["all",true,true,true,true],["bearing",false,true,false,true,true],["bearing_all",true,true,true,true,true]]
	for spec: Array in variants:
		for apron: bool in [false,true]:
			await _matched(str(spec[0])+("_apron" if apron else "_unapron"),bool(spec[1]),bool(spec[2]),apron,bool(spec[3]),bool(spec[4]),bool(spec[5]) if spec.size()>5 else false)
	check(rows.size()==variants.size()*2,"all matched physical comparisons")
	if rows.size()==variants.size()*2:
		check(float(rows[0].travel)<=5.0,"retained original adverse forward predicate")
		check(float(rows[2].travel)<=5.0,"retained V1 adverse forward predicate")
		for i: int in range(rows.size()):
			if i%2==1: check(float(rows[i].travel)>5.0,str(rows[i].case)+" retains original apron predicate")
			else: check(int(rows[0].initial_sand)==int(rows[i].initial_sand) and int(rows[0].initial_earth)==int(rows[i].initial_earth),"matched original soil inventory")
	if OS.get_environment("CYBERSAND_BERM_ROUTES")=="1":
		for i: int in range(Engineering.IDS.size()):
			await _route(Engineering.IDS[i],Engineering.RECOMMENDED[i])
		check(route_rows.size()==7,"seven actual continuous pressure and berm travel investigations")
		if OS.get_environment("CYBERSAND_BEARING_ROUTES")=="1":
			for i: int in range(Engineering.IDS.size()):
				await _route(Engineering.IDS[i],Engineering.RECOMMENDED[i],true)
			check(route_rows.size()==14,"seven additional bearing candidate route investigations")
	check(root.get_child_count()==child_count,"all investigation owners retired")
	print("BERM_COMPARISON "+JSON.stringify({"checks":checks,"failures":failures,"source":OS.get_environment("MECHANOGENESIS_SOURCE_SHA"),"cases":rows,"routes":route_rows,"coupled_steps":coupled_steps,"scope":"diagnostic; original predicates unchanged; waypoint is not full expedition; negative variants retained","owner_physically_qualified":false}))
	quit(0 if failures.is_empty() else 1)

func _native_count(runtime: Node,material: int)->int:
	var extent: Vector2i=runtime.config.extent
	var total: int=0
	for y: int in range(0,extent.y,512):
		for x: int in range(0,extent.x,1024):
			var size:=Vector2i(mini(1024,extent.x-x),mini(512,extent.y-y))
			var crop: Dictionary=runtime.world.mechanical_terrain_snapshot(Vector2i(x,y),size)
			if not bool(crop.get("ok",false)):return -1
			total+=PackedByteArray(crop.get("cells",PackedByteArray())).count(material)
	return total

func _turn(runtime: Node,command: Dictionary,stats: Dictionary,experimental: bool,pressure: bool,distributed: bool,berms: bool,bearing: bool=false)->bool:
	var previous: int=runtime.tick
	var physical: int=runtime.bridge.manual_step_count()
	var state: Dictionary=runtime.step(command,true)
	var r: Dictionary=state.material.get("terramechanics",{})
	var valid: bool=not bool(state.failed) and int(state.tick)==previous+1 and int(state.native_tick)==runtime.tick and runtime.bridge.manual_step_count()==physical+1 and bool(r.get("ok",false))
	valid=valid and int(r.get("examined_cells",99999))<=24576 and int(r.get("removed_cells",999))<=48 and int(r.get("lost_cells",1))==0 and int(r.get("removed_cells",-1))==int(r.get("deposited_cells",-2))
	valid=valid and int(r.get("recovery_protection_violations",1))==0 and int(r.get("history_count",99999))<=16384 and int(state.collider_count)<=32768
	valid=valid and (str(r.get("soil_profile",""))=="consolidated_shear_v1")==experimental
	valid=valid and (str(r.get("pressure_profile",""))=="finite_rate_pressure_v1")==pressure
	valid=valid and (str(r.get("distributed_pressure_profile",""))=="distributed_pressure_v1")==distributed and (str(r.get("berm_profile",""))=="gravity_bounded_berms_v1")==berms
	valid=valid and (str(r.get("bearing_redistribution_profile",""))=="bearing_redistribution_v2")==bearing
	var redistributed: int=int(r.get("bearing_redistribution_moves",0))
	valid=valid and redistributed>=0 and redistributed<=int(r.get("removed_cells",0))
	stats["bearing_redistribution_moves"]=int(stats.get("bearing_redistribution_moves",0))+redistributed
	if distributed:
		valid=valid and bool(r.get("pressure_frame_complete",false)) and int(r.get("pressure_supported_load_q8",-1))==int(r.get("pressure_distributed_load_q8",-2))
		stats.overlap_doses_merged=int(stats.overlap_doses_merged)+int(r.get("pressure_merged_contributions",0))
		stats.ambiguous_columns=int(stats.ambiguous_columns)+int(r.get("pressure_ambiguous_columns",0))
		stats.stale_samples=int(stats.stale_samples)+int(r.get("pressure_stale_samples",0))
		stats.prepass_examinations=int(stats.prepass_examinations)+int(r.get("pressure_frame_examinations",0))
	var v: Dictionary=state.vehicle
	valid=valid and int(v.native_contact_queries)<=int(v.native_contact_query_limit)
	var track: Dictionary=v.track_lab
	var definition: Dictionary=runtime.config.definition
	var force: float=float(definition.drive_torque)/float(definition.wheel_radius)
	var drive_power: float=force*float(definition.target_speed)
	var brake: bool=bool(command.get("brake",false))
	var rated_force: float=float(track.get("maximum_brake_force",force*2.0)) if brake else force
	valid=valid and float(track.get("traction_absolute",0.0))<=rated_force+.0001 and float(track.get("drive_power_bound_used",0.0))<=drive_power+.0001 and float(track.get("brake_power_bound_used",0.0))<=float(track.get("maximum_brake_power",drive_power*2.0))+.0001
	for contact: Dictionary in runtime.vehicle.raycast_contact_rows():
		valid=valid and absf(float(contact.traction_applied))<=float(contact.terrain_mu)*float(contact.normal_load)+.0001 and absf(float(contact.support_distance_offset))<=.75
	if not valid:
		check(false,"bounded conservative coupled turn "+str(previous)+" "+runtime.last_error)
		return false
	coupled_steps+=1
	stats.turns=int(stats.turns)+1
	stats.moves=int(stats.moves)+int(r.removed_cells)
	stats.recovery_moves=int(stats.recovery_moves)+int(r.get("recovery_moved_cells",0))
	stats.peak_examined=maxi(int(stats.peak_examined),int(r.examined_cells))
	stats.peak_queries=maxi(int(stats.peak_queries),int(v.native_contact_queries))
	stats.supported_turns=int(stats.supported_turns)+int(int(v.contact_count)>0)
	stats.sum_slip=float(stats.sum_slip)+float(v.slip_ratio)
	for contact: Dictionary in r.get("contacts",[]):
		stats.peak_sinkage_q8=maxi(int(stats.peak_sinkage_q8),int(contact.get("max_sinkage_q8",0)))
		stats.peak_compaction_q8=maxi(int(stats.peak_compaction_q8),int(contact.get("compaction_q8",0)))
		stats.peak_pressure_q8=maxi(int(stats.peak_pressure_q8),int(contact.get("pressure_q8",0)))
		var requested: int=int(contact.get("pressure_requested_cells",-1))
		var committed: int=int(contact.get("pressure_moves",0))
		if requested<committed:
			check(false,"pressure requests cannot be below committed moves");return false
		stats.pressure_requested=int(stats.pressure_requested)+requested
		stats.pressure_moves=int(stats.pressure_moves)+committed
		stats.shear_moves=int(stats.shear_moves)+int(contact.get("shear_moves",0))
	if int(stats.pressure_moves)+int(stats.shear_moves)+int(stats.recovery_moves)!=int(stats.moves):
		check(false,"native pressure/shear/recovery movement partition");return false
	return true

func _stats()->Dictionary:
	return {"turns":0,"moves":0,"pressure_requested":0,"pressure_moves":0,"overlap_doses_merged":0,"ambiguous_columns":0,"stale_samples":0,"prepass_examinations":0,"shear_moves":0,"recovery_moves":0,"peak_examined":0,"peak_queries":0,"supported_turns":0,"sum_slip":0.0,"peak_sinkage_q8":0,"peak_compaction_q8":0,"peak_pressure_q8":0}

func _matched(label: String,experimental: bool,pressure: bool,apron: bool,distributed: bool,berms: bool,bearing: bool=false)->void:
	var runtime: Node=Runtime.new();root.add_child(runtime)
	var configured: bool=runtime.configure({"vehicle":"mammoth","architecture":"raycast_virtual","environment":"cargo_route","extent":EXTENT,"workers":4,"consolidated_shear":experimental,"pressure_consolidation":pressure,"distributed_pressure":distributed,"gravity_bounded_berms":berms,"bearing_redistribution":bearing})
	check(configured,label+" runtime admission")
	if not configured:runtime.free();return
	var initial: Vector2=runtime.observation().position
	if not apron:
		# Constructor-only inverse of the apron: restore its entire original
		# PackedEarth top and original steel inset. No changes once travel starts.
		var y: int=roundi(initial.y+46)
		check(runtime.world.diagnostic_fill_rect(Vector2i(4,y),Vector2i(980,16),56),label+" old departure geometry")
		var x: int=roundi(EXTENT.x*.10)
		check(runtime.world.diagnostic_fill_rect(Vector2i(x-12,y+1),Vector2i(24,5),62),label+" old inset retained")
		check(runtime._sync_terrain(),label+" actual geometry synchronized")
	var count: int=_native_count(runtime,56)
	var sand: int=_native_count(runtime,2)
	var stats: Dictionary=_stats()
	var samples: Array[Dictionary]=[]
	for turn: int in range(240):
		var braking: bool=turn<60 or turn>=210
		var assist: bool=turn>=90 and turn<210
		if not _turn(runtime,{"drive":0.0 if braking else .45,"brake":braking,"terrain_assist":assist},stats,experimental,pressure,distributed,berms,bearing):break
		var observed: Dictionary=runtime.observation()
		var v: Dictionary=observed.vehicle
		var body: PhysicsDirectBodyState2D=PhysicsServer2D.body_get_direct_state(runtime.vehicle.chassis_body().get_rid())
		var soil: Dictionary=observed.material.get("terramechanics",{})
		var geometry: Dictionary={}
		if turn in [31,32,33,34,35,36,37,38,39,40,45,59,90,150,239]:
			var y: int=roundi(initial.y+46)
			var x: int=roundi(initial.x)-60
			var crop: Dictionary=runtime.world.mechanical_terrain_snapshot(Vector2i(x,y-16),Vector2i(120,48))
			var cells: PackedByteArray=crop.get("cells",PackedByteArray())
			var tops: Array[int]=[]
			if cells.size()==120*48:
				for col: int in range(120):
					var first: int=48
					for r: int in range(48):
						if cells[r*120+col]!=0: first=r;break
					tops.append(y-16+first)
			var hull: Array[Dictionary]=[]
			if body!=null:
				for j: int in range(body.get_contact_count()):
					hull.append({"point":body.get_contact_local_position(j),"normal":body.get_contact_local_normal(j),"impulse":body.get_contact_impulse(j)})
			geometry={"x":x,"reference_y":y,"tops":tops,"hull":hull}
		samples.append({"turn":runtime.tick,"position":v.position,"rotation":v.get("rotation",0.0),"transport_velocity":v.get("transport_velocity",Vector2.ZERO),"slip":v.slip_ratio,"support":v.contact_count,"load":v.normal_load_estimate,"traction":v.traction_force_model,"track":v.track_lab,"hull_contacts":body.get_contact_count() if body!=null else -1,"moves":stats.moves,"soil":soil.get("contacts",[]),"overlap_pairs":soil.get("overlapping_station_pairs",0),"collider_count":observed.collider_count,"native_tick":observed.native_tick,"station_rows":runtime.vehicle.raycast_contact_rows(),"geometry":geometry})
		if turn%60==0:await process_frame
	var final: Dictionary=runtime.observation()
	check(runtime.tick==240 and int(stats.turns)==240,label+" original complete turn population")
	check(_native_count(runtime,56)==count and _native_count(runtime,2)==sand,label+" full native earth and sand census conserved")
	check(is_equal_approx(float(final.vehicle.ballast_mass),4.0),label+" original loaded specimen")
	var travel: float=Vector2(final.position).x-initial.x
	var result: Dictionary={"case":label,"initial":initial,"final":final.position,"travel":travel,"travel_pass":travel>5.0,"initial_earth":count,"initial_sand":sand,"stats":stats,"samples":samples,"metrics":final.metrics}
	rows.append(result)
	print("BERM_TRIAL "+JSON.stringify({"case":label,"travel":travel,"travel_pass":travel>5.0,"stats":stats}))
	if (experimental or pressure or distributed or berms) and runtime.tick==240:
		var saved: Dictionary=runtime.capture_state()
		check(bool(saved.get("ok",false)) and saved.get("consolidated_shear",false)==experimental and saved.get("pressure_consolidation",false)==pressure and saved.get("distributed_pressure",false)==distributed and saved.get("gravity_bounded_berms",false)==berms and saved.get("bearing_redistribution",false)==bearing,label+" explicit profile in continuation")
		if bool(saved.get("ok",false)):
			var wrong: Dictionary=saved.duplicate(true)
			wrong.erase("bearing_redistribution" if bearing else ("gravity_bounded_berms" if berms else ("distributed_pressure" if distributed else ("pressure_consolidation" if pressure else "consolidated_shear"))))
			check(not runtime.restore_state(wrong) and runtime.active() and runtime.tick==240,label+" mismatched profile refuses without adopting")
			check(runtime.restore_state(saved),label+" same-profile restoration")
			if runtime.active():
				check(runtime.world.mechanical_terramechanics_save()==saved.terramechanics,label+" exact native soil checkpoint")
	runtime.close();runtime.free();await process_frame

func _route(id: String,extent: Vector2i,bearing: bool=false)->void:
	var runtime: Node=Runtime.new();root.add_child(runtime)
	var model: String="amphibian" if id in ["swamp_recovery","floodplain_works"] else ("mammoth" if id=="cargo_route" else "scout")
	var admitted: bool=runtime.configure({"vehicle":model,"architecture":"raycast_virtual","environment":id,"extent":extent,"workers":4,"consolidated_shear":false,"pressure_consolidation":true,"gravity_bounded_berms":true,"bearing_redistribution":bearing})
	check(admitted,id+" continuous route admission")
	if not admitted:runtime.free();return
	var initial: Vector2=runtime.observation().position
	var goal: float=extent.x*.22
	var stats: Dictionary=_stats()
	var farthest: float=initial.x
	var max_rise: float=0.0
	var trace: Array[Dictionary]=[]
	var started: int=Time.get_ticks_usec()
	for turn: int in range(6000):
		if not _turn(runtime,{"drive":0.0 if turn<120 else .8,"brake":turn<120,"terrain_assist":true},stats,false,true,false,true,bearing):break
		var position: Vector2=runtime.observation(false).position
		farthest=maxf(farthest,position.x);max_rise=maxf(max_rise,initial.y-position.y)
		if turn%120==0:
			trace.append({"turn":runtime.tick,"position":position,"stats":stats.duplicate()})
			runtime.set_view(Rect2i(Vector2i(position)-Vector2i(256,144),Vector2i(512,288)))
			await process_frame
		if position.x>=goal:break
	var final: Dictionary=runtime.observation()
	route_rows.append({"case":id,"profile":"bearing" if bearing else "pressure_berm","vehicle":model,"extent":extent,"start":initial,"final":final.position,"goal_x":goal,"reached":float(Vector2(final.position).x)>=goal,"farthest_x":farthest,"travel":float(Vector2(final.position).x)-initial.x,"rise":max_rise,"stats":stats,"trace":trace,"elapsed_ms":(Time.get_ticks_usec()-started)/1000.0,"metrics":final.metrics})
	print("BERM_ROUTE "+JSON.stringify({"case":id,"profile":"bearing" if bearing else "pressure_berm","travel":route_rows[-1].travel,"reached":route_rows[-1].reached,"stats":stats}))
	runtime.close();runtime.free();await process_frame
