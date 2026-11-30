extends "res://tests/pixeltanks/test_population.gd"

# Reuse actual component lifecycle and native/Rapier step scheduling.
# These experiments characterize the declared support/rut model. They do not
# claim SI pressure, a compaction law, calibrated soil or guaranteed sinkage.
var semantic_ticks: int = 0

func terrain_cells(value: Dictionary) -> PackedByteArray:
	var crop: Dictionary = value.terrain.crop(Vector2i.ZERO,value.extent)
	return PackedByteArray(crop.get("cells",PackedByteArray()))

func changed_cells(before: PackedByteArray, after: PackedByteArray) -> int:
	if before.size()!=after.size(): return -1
	var count: int = 0
	for index: int in range(before.size()):
		if before[index]!=after[index]: count += 1
	return count

func surface_profile(cells: PackedByteArray, extent: Vector2i) -> Dictionary:
	var heights: Array[int] = []
	var depressed_columns: int = 0
	var raised_columns: int = 0
	var maximum_depth: int = 0
	var maximum_height: int = 0
	for x: int in range(64,300):
		var top: int = 320
		for y: int in range(288,320):
			if cells[y*extent.x+x]==2:
				top = y
				break
		heights.append(top)
		if top>312: depressed_columns += 1
		if top<312: raised_columns += 1
		maximum_depth = maxi(maximum_depth,top-312)
		maximum_height = maxi(maximum_height,312-top)
	return {"x_first":64,"x_last_exclusive":300,"initial_surface_y":312,
		"surface_y":heights,"depressed_columns":depressed_columns,
		"raised_columns":raised_columns,"maximum_depression_cells":maximum_depth,
		"maximum_accumulation_cells":maximum_height}

func mechanical_summary(value: Dictionary) -> Dictionary:
	var state: Dictionary = value.vehicles[0].refresh_observation()
	var compression: float = 0.0
	var contacts: int = 0
	var pressure: float = 0.0
	for wheel: Dictionary in state.get("wheels",[]):
		if bool(wheel.get("contact",false)):
			contacts += 1
			compression += float(wheel.get("compression",0.0))
			pressure += float(wheel.get("pressure_estimate",0.0))
	return {"position":state.get("position",Vector2.ZERO),"velocity":state.get("linear_velocity",Vector2.ZERO),
		"mass":state.get("mass",0.0),"inertia":state.get("chassis_inertia",0.0),
		"gravity_multiplier":state.get("effective_gravity_multiplier",1.0),
		"effective_weight":state.get("effective_weight",0.0),
		"normal_load_estimate":state.get("normal_load_estimate",0.0),
		"mean_compression":compression/maxi(1,contacts),
		"mean_pressure_estimate":pressure/maxi(1,contacts),
		"contact_count":contacts,"slip_ratio":state.get("slip_ratio",0.0),
		"track_speed":state.get("track_speed",0.0),"motor_torque":state.get("motor_torque",0.0),
		"pressure_units":"model force per 2D contact length; not Pa"}

func loading_case(label: String, loading: Dictionary, ballast: float, model: String = "scout") -> Dictionary:
	var value: Dictionary = create_case(1,2,false,model)
	expect(not value.is_empty(),label+" native Sand fixture constructed")
	if value.is_empty(): return {}
	expect(value.vehicles[0].set_ballast(ballast),label+" actual inertial ballast configured")
	var initial: int = inventory(value.world,value.extent,2)
	advance_case(value,180,loading)
	var rest: Dictionary = mechanical_summary(value)
	var initial_cells: PackedByteArray = terrain_cells(value)
	var forward: Dictionary = loading.duplicate()
	forward["drive"] = 1.0
	advance_case(value,180,forward,true)
	var driven: Dictionary = mechanical_summary(value)
	var reverse: Dictionary = loading.duplicate()
	reverse["drive"] = -1.0
	advance_case(value,60,reverse,true)
	var final: Dictionary = mechanical_summary(value)
	var after: PackedByteArray = terrain_cells(value)
	expect(inventory(value.world,value.extent,2)==initial,label+" exact Sand count through load and reversal")
	expect(int(value.tick)==420,label+" completes 420 actual coupled ticks")
	expect(rest.contact_count>=2,label+" actual native support reaches suspension")
	var authored_mass: float = float(Definitions.entry(model,"sampled").chassis_mass)
	expect(is_equal_approx(float(rest.mass),authored_mass+ballast),label+" actual inertial mass distinct from loading")
	var row: Dictionary = finish_case(value,"loading_"+label)
	row["rest"] = rest
	row["driven"] = driven
	row["reversed"] = final
	row["forward_distance_cells"] = Vector2(driven.position).x-Vector2(rest.position).x
	row["initial_and_final_sand"] = initial
	row["material_cell_changes_from_settled_start"] = changed_cells(initial_cells,after)
	row["final_surface"] = surface_profile(after,Vector2i(512,512))
	row["loading_action"] = loading
	row["actual_added_ballast"] = ballast
	row["vehicle_id"] = model
	semantic_ticks += int(row.ticks)
	rows.append(row)
	return row

func repeated_traverse() -> void:
	var value: Dictionary = create_case(1,2,false)
	expect(not value.is_empty(),"repeated traverse fixture constructed")
	if value.is_empty(): return
	advance_case(value,180,{})
	var before: PackedByteArray = terrain_cells(value)
	var initial: int = before.count(2)
	var phases: Array[Dictionary] = []
	var previous: PackedByteArray = before
	var edited_cells_during_motion: int = 0
	for direction: int in [1,-1,1,-1]:
		var start: Dictionary = mechanical_summary(value)
		var moves_before: int = int(value.terrain.telemetry().totals.moved)
		advance_case(value,180,{"drive":float(direction)},true)
		var current: PackedByteArray = terrain_cells(value)
		var finish: Dictionary = mechanical_summary(value)
		var delta: int = changed_cells(previous,current)
		expect(float(direction)*(Vector2(finish.position).x-Vector2(start.position).x)>5.0,
			"repeated traversal advances in commanded direction "+str(direction))
		edited_cells_during_motion += maxi(0,delta)
		expect(current.count(2)==initial,"repeated traverse exact Sand custody phase "+str(phases.size()))
		phases.append({"direction":direction,"ticks":180,"start":start,"finish":finish,
			"distance_cells":Vector2(finish.position).x-Vector2(start.position).x,
			"grain_transfer_events":int(value.terrain.telemetry().totals.moved)-moves_before,
			"cell_changes_from_previous_phase":delta,
			"surface":surface_profile(current,value.extent)})
		previous = current
	var stop: Dictionary = mechanical_summary(value)
	advance_case(value,120,{"brake":true})
	var settled: PackedByteArray = terrain_cells(value)
	expect(int(value.tick)==1020,"repeated traverse and braking completes 1020 actual coupled ticks")
	expect(settled.count(2)==initial,"repeated traverse exact final material count")
	expect(int(value.terrain.telemetry().totals.moved)>0,"real suspension slip invokes conservative native displacement")
	expect(edited_cells_during_motion>0,"native material positions actually change during traversal")
	var difference: int = changed_cells(before,settled)
	var row: Dictionary = finish_case(value,"repeated_granular_traverse")
	row["phases"] = phases
	row["before_braking"] = stop
	row["initial_and_final_sand"] = initial
	row["final_cell_changes_after120_braking_ticks"] = difference
	row["persistent_material_change_observed"] = difference>0
	row["final_surface"] = surface_profile(settled,Vector2i(512,512))
	row["semantics"] = "continuous real forward/reverse driving; no pose reset; actual native Powder; frozen-config pressure and rut approximation"
	semantic_ticks += int(row.ticks)
	rows.append(row)

func _run() -> void:
	var started: int = Time.get_ticks_usec()
	if not ClassDB.class_exists("CyberNativeCellWorld") or not ClassDB.class_exists("RapierPhysicsServer2D"):
		expect(false,"source-matched native and actual Rapier available")
		_finish(started)
		return
	var baseline: Dictionary = loading_case("normal",{},0.0)
	var pump: Dictionary = loading_case("pump",{"pump":true},0.0)
	var unweight: Dictionary = loading_case("unweight",{"unweight":true},0.0)
	var simultaneous: Dictionary = loading_case("simultaneous",{"pump":true,"unweight":true},0.0)
	var ballast: Dictionary = loading_case("ballast",{},4.0)
	var heavy: Dictionary = loading_case("mammoth",{},0.0,"mammoth")
	if not heavy.is_empty() and not baseline.is_empty():
		expect(float(heavy.forward_distance_cells)>5.0,"authored heavy MAMMOTH actually drives across native Sand")
		expect(float(heavy.rest.mass)>float(baseline.rest.mass) and float(heavy.rest.inertia)>float(baseline.rest.inertia),
			"heavy crawler retains distinct actual mass and rotational inertia")
	if not baseline.is_empty() and not pump.is_empty() and not unweight.is_empty() and not simultaneous.is_empty() and not ballast.is_empty():
		expect(is_equal_approx(float(pump.rest.gravity_multiplier),2.0),"Pump applies configured assembly load")
		expect(is_equal_approx(float(unweight.rest.gravity_multiplier),0.2),"Unweight applies configured reduced load")
		expect(is_equal_approx(float(simultaneous.rest.gravity_multiplier),1.0),"simultaneous Pump and Unweight have neutral loading")
		expect(float(pump.rest.normal_load_estimate)>float(baseline.rest.normal_load_estimate)*1.5,
			"Pump increases actual suspension support model force")
		expect(float(unweight.rest.normal_load_estimate)<float(baseline.rest.normal_load_estimate)*0.5,
			"Unweight reduces actual suspension support model force")
		expect(float(pump.rest.mean_compression)>float(baseline.rest.mean_compression),
			"Pump mechanically compresses suspension on actual Sand")
		expect(float(unweight.rest.mean_compression)<float(baseline.rest.mean_compression),
			"Unweight mechanically extends suspension on actual Sand")
		expect(float(ballast.rest.inertia)>float(baseline.rest.inertia),
			"ballast changes actual rotational inertia")
		expect(float(ballast.rest.normal_load_estimate)>float(baseline.rest.normal_load_estimate)*1.5,
			"ballast increases support loading through actual mass")
	repeated_traverse()
	_finish(started)

func _finish(started: int) -> void:
	print("PIXELTANKS_TERRAMECHANICS_RESULT "+JSON.stringify({"schema":1,"checks":checks,
		"failures":failures,"rows":rows,"semantic_ticks":semantic_ticks,
		"wall_seconds":float(Time.get_ticks_usec()-started)/1000000.0,
		"owner_physically_qualified":false,"render_fps":null,"peak_process_rss_bytes":null,
		"scope":"actual runtime components, native cells and Rapier; model characterization, not SI soil calibration"}))
	quit(0 if failures.is_empty() else 1)
