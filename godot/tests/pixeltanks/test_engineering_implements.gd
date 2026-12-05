extends SceneTree
const Definitions=preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
const Equipment=preload("res://scripts/pixeltanks/pixeltanks_equipment.gd")
const Runtime=preload("res://scripts/machinery_lab/machinery_runtime.gd")
var checks: int=0
var failures: Array[String]=[]
var cases: Array[Dictionary]=[]
var steps: int=0

func _initialize()->void: call_deferred("_run")

func check(value: bool,label: String)->void:
	checks+=1
	if not value:
		failures.append(label)
		printerr("ENGINEERING_IMPLEMENTS_FAIL: "+label)

func _run()->void:
	check(Definitions.ids().size()==8 and Definitions.workshop_ids().size()==12,"legacy catalogue retained; four appended Workshop machines")
	check(not Equipment.validate_spec({"kind":"excavator","bucket_width":99.0}).is_empty(),"oversized bucket refused")
	check(not Equipment.validate_spec({"kind":"blade","tool_limit":25}).is_empty(),"excess transfer refused")
	check(not Equipment.validate_spec({"kind":"crane","boom_length":14.0}).is_empty(),"unsupported geometry refused")
	check(not Equipment.validate_spec({"kind":"excavator","tool_radius":2.5}).is_empty(),"fractional radius refused")
	var original_children: int=root.get_child_count()
	for id: String in Definitions.ENGINEERING_IDS:
		await _exercise(id)
	check(cases.size()==4 and steps==480,"four actual machinery constructions and 480 coupled turns")
	check(root.get_child_count()==original_children,"all owners retired")
	print("ENGINEERING_IMPLEMENTS "+JSON.stringify({"checks":checks,"failures":failures,"cases":cases,"semantic_steps":steps,"source":OS.get_environment("MECHANOGENESIS_SOURCE_SHA"),"owner_physically_qualified":false}))
	quit(0 if failures.is_empty() else 1)

func _exercise(id: String)->void:
	var definition: Dictionary=Definitions.entry(id,"raycast_virtual")
	check(not definition.is_empty() and Definitions.validate(definition).is_empty() and Equipment.validate_spec(definition.equipment).is_empty(),"bounded definition "+id)
	check(Definitions.entry(id,"linked_tracks").is_empty(),"no new physical link architecture "+id)
	var runtime: Node=Runtime.new()
	root.add_child(runtime)
	var admitted: bool=runtime.configure({"vehicle":id,"architecture":"raycast_virtual","environment":"quarry_works","extent":Vector2i(1024,512),"workers":2})
	check(admitted,"actual native and Rapier construction "+id)
	if not admitted:
		runtime.free()
		return
	var apparatus: Node=runtime.equipment
	var geometry: Dictionary=apparatus.implement_geometry()
	var equipment: Dictionary=apparatus.refresh_observation()
	if id=="grading_dozer":
		check(geometry.get("blade",Vector2.ZERO)==Vector2(4,18),"actual dozer blade geometry")
	elif id=="front_loader":
		check(geometry.get("boom",Vector2.ZERO).x==14.0 and geometry.get("stick",Vector2.ZERO).x==10.0 and geometry.get("bucket",Vector2.ZERO)==Vector2(12,8),"actual short-reach loader geometry")
		check(equipment.outriggers.is_empty(),"loader has no support feet")
	elif id=="precision_excavator":
		check(geometry.get("bucket",Vector2.ZERO)==Vector2(6,5) and geometry.get("stick",Vector2.ZERO).x==12.0,"actual compact bucket and arm")
		check(equipment.outriggers.size()==2,"precision machine has supports")
	else:
		check(not geometry.has("boom") and equipment.outriggers.size()==2 and float(apparatus.recovery_limits().max_force)==20000.0,"dedicated recovery supports and rated winch")
	var valid: bool=true
	var native_query_peak: int=0
	for turn: int in range(120):
		var previous: int=runtime.tick
		var state: Dictionary=runtime.step({"drive":0.0 if turn<40 or turn>=100 else 0.2,"brake":turn<40 or turn>=100,"terrain_assist":true},true)
		steps+=runtime.tick-previous
		var receipt: Dictionary=state.material.get("terramechanics",{})
		valid=valid and not bool(state.failed) and int(state.tick)==previous+1 and bool(receipt.get("ok",false))
		valid=valid and int(receipt.get("removed_cells",-1))==int(receipt.get("deposited_cells",-2)) and int(receipt.get("lost_cells",1))==0
		valid=valid and int(receipt.get("removed_cells",999))<=48 and int(receipt.get("examined_cells",99999))<=24576
		valid=valid and int(state.vehicle.get("native_contact_queries",999))<=int(state.vehicle.get("native_contact_query_limit",0))
		native_query_peak=maxi(native_query_peak,int(state.vehicle.get("native_contact_queries",0)))
		if not valid: break
		if turn%60==0: await process_frame
	var final: Dictionary=runtime.observation()
	check(valid and runtime.tick==120,"actual bounded coupling "+id)
	check(int(final.metrics.native_ticks)==120 and int(final.metrics.rapier_steps)==120 and int(final.metrics.coupled_steps)==120,"stage count "+id)
	var cargo: Dictionary=apparatus.excavation.manifest()
	check(bool(cargo.get("ok",false)) and int(cargo.get("count",-1))==int(apparatus.refresh_observation().bucket_cells),"native cargo custody "+id)
	cases.append({"case":id,"geometry":geometry,"metrics":final.metrics,"maximum_native_queries":native_query_peak,"cargo":cargo,"tether_rating":apparatus.recovery_limits()})
	runtime.close()
	check(not runtime.active(),"retirement "+id)
	runtime.free()
	await process_frame
