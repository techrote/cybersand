extends SceneTree

# Private fresh Worlds through the accepted public diagnostic API. No live
# application owner is borrowed, and no Rapier body is created or stepped.
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> bool:
	checks+=1
	if not value:
		failures+=1
		push_error("RR002_ACCEPTED_WATER: "+label)
	return value

func plain(value: Variant) -> Variant:
	if value is Vector2 or value is Vector2i: return [value.x,value.y]
	if value is Dictionary:
		var result := {}
		for key: Variant in value: result[str(key)]=plain(value[key])
		return result
	if value is Array or value is PackedInt32Array or value is PackedFloat64Array or value is PackedByteArray:
		var result: Array=[]
		for item: Variant in value: result.append(plain(item))
		return result
	return value

func sample(serial: int) -> Dictionary:
	return {"states":PackedFloat64Array([1,108,431,0,8,14,0,0,0,1,serial,260.0/12.0,108,431,.78,1.0/60.0,1]),
		"geometry":PackedFloat64Array([0,0,8,14]),
		"bodies":[{"id":1,"instance_id":1,"generation":1,"first_proxy":1,"count":1,"budget":20.0,
			"gravity":92.12,"external_drive":false}]}

func census(world: Variant) -> Dictionary:
	var result := {}
	for spec: Array in [["top",104,423,8,1],["right",112,424,1,14],["bottom",104,438,8,1],
		["left",103,424,1,14],["inside",104,424,8,14]]:
		result[spec[0]]=world.water_experiment_observation(Vector2i(spec[1],spec[2]),Vector2i(spec[3],spec[4]))
	return result

func metric(row: Array) -> Dictionary:
	var materials := int(row[16].size()/4)
	var water_faces: Array=[]
	for face: int in 4: water_faces.append(row[16][face*materials+3])
	return {"id":row[0],"sample":row[1],"displacement":Vector2(row[2],row[3]),
		"boundary":Vector2(row[4],row[5]),"pixel":Vector2(row[6],row[7]),
		"accumulated_adapter":Vector2(row[8],row[9]),"generic_prefinal":Vector2(row[10],row[11]),
		"intermediate_caps":row[12],"generic_final_cap":row[13],"displaced":row[14],"unresolved":row[15],
		"water_faces_top_right_bottom_left":water_faces,"bearing":Vector2(row[17],row[18]),"support_samples":row[19]}

func fixture(name: String, wave: bool, substeps: int, retain_inside: bool, boundary_gain: float, contact_gain: float) -> void:
	var world: Variant=ClassDB.instantiate(&"CyberNativeCellWorld")
	var options := {"extent":Vector2i(512,512),"workers":1,"workbench":true,"telemetry":true,
		"wave_flow":wave,"wave_substeps":substeps,"boundary":boundary_gain,"contact":contact_gain}
	if not check(world.diagnostic_reset(options),name+" fresh public diagnostic World"): return
	for r: Array in [[14,260,6,184,1],[492,260,6,184,1],[14,438,484,6,1],[20,338,472,100,3]]:
		if not check(world.diagnostic_fill_rect(Vector2i(r[0],r[1]),Vector2i(r[2],r[3]),r[4]),name+" authored cells"):return
	if not retain_inside:
		if not check(world.diagnostic_fill_rect(Vector2i(104,424),Vector2i(8,14),0),name+" declared empty body interior"):return
	var initial_census := census(world)
	var initial_water: Dictionary=world.water_experiment_observation(Vector2i.ZERO,Vector2i(512,512))
	var rows: Array=[]
	for tick: int in 3:
		var value := sample(tick+1)
		if not check(world.prepare_workbench_coupling(value.states,value.geometry,value.bodies,1,1,true),name+" admitted fixed-body sample"):break
		var before: Array=world.diagnostic_body_metrics()
		if not check(before.size()==1,name+" preparation diagnostic owner"):break
		if not check(world.simulation_tick(),name+" completed native tick"):break
		var after: Array=world.diagnostic_body_metrics()
		var packet: Dictionary=world.workbench_coupling_results()
		if not check(after.size()==1 and packet.get("valid",false) and packet.rows.size()==1,name+" matched post-tick diagnostic and packet"):break
		var response: Dictionary=packet.rows[0]
		check(not response.has("hydromechanics"),name+" accepted response has no donor displaced-volume model")
		var decoded := metric(after[0])
		check(Vector2(response.passive_impulse)==Vector2.ZERO and Vector2(response.event_accepted)==Vector2.ZERO,name+" no granular passive/event contribution")
		check(Vector2(decoded.bearing)==Vector2.ZERO and not bool(decoded.generic_final_cap),name+" no bearing or generic cap")
		check(Vector2(response.impulse).distance_to(Vector2(decoded.displacement)+Vector2(decoded.boundary)+Vector2(decoded.pixel))<.00001,name+" component sum matches response")
		rows.append({"tick":tick+1,"before_tick_raw":before[0],"after_tick_raw":after[0],
			"before_tick":metric(before[0]),"after_tick":decoded,"response":response,
			"census_after_tick":census(world),"wave":world.get_wave_flow_status()})
	var final_water: Dictionary=world.water_experiment_observation(Vector2i.ZERO,Vector2i(512,512))
	check(rows.size()==3,name+" three complete observations")
	check(initial_water.water_integer==final_water.water_integer,name+" authoritative Water quantity preserved")
	print("RR002_RESULT ",JSON.stringify(plain({"fixture":name,"classification":"accepted Linux native binary; private diagnostic World with explicit configuration",
		"options":options,"pose":[108,431,0],"shape":[8,14],"mass":1.0,"inertia":260.0/12.0,
		"inside_water_retained":retain_inside,"initial_census":initial_census,"initial_water":initial_water,"final_water":final_water,
		"rows":rows,"limits":["No live application or Rapier state accessed","Prescribed fixed pose, not a settling trajectory",
			"Diagnostic Wave defaults are recorded; ordinary gameplay mass-weighted push is equivalent only at full Water cells"]})))

func run() -> void:
	if not check(ClassDB.class_exists(&"CyberNativeCellWorld"),"accepted native class loaded"):
		quit(1);return
	check(not ClassDB.class_exists(&"RapierPhysicsServer2D"),"no Rapier in isolated accepted-native probe")
	fixture("wave2_empty_interior",true,2,false,.19,.025)
	fixture("wave1_empty_interior",true,1,false,.19,.025)
	fixture("wave2_retained_interior",true,2,true,.19,.025)
	fixture("wave2_boundary_off",true,2,false,0,.025)
	fixture("wave2_contact_off",true,2,false,.19,0)
	fixture("current_empty_interior",false,1,false,.19,.025)
	print("RR002_TERMINAL ",JSON.stringify({"checks":checks,"failures":failures,"fixtures":6,"schema":"rr002.accepted-water-components.v1"}))
	quit(1 if failures else 0)
