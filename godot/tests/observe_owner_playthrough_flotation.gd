extends "res://tests/test_pixelboats_hydromechanics.gd"

# Source-bound observation of the real authored Mechanical Basin and ordinary
# native/Rapier owner. This records physical outcomes; it does not substitute
# numerical predicates for graphical or owner acceptance of flotation.
const Scenes = preload("res://scripts/pixelboats_scenes.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Maritime = preload("res://scripts/pixelboat_maritime_profile.gd")
const BASIN := Vector2i(512,512)
var selected_vessel: StringName = Boat.ID
var selected_model := "wet-surface-v1"
var selected_workers := 1
var selected_spray := ""
var selected_ticks := 1200
var selected_water_solver := "wave"
var rows: Array[Dictionary] = []

func actor(mass: float = 1.0, position: Vector2 = Vector2(168,287), angle: float = 0.0) -> Dictionary:
	var value: Dictionary = super.actor(mass,position,angle)
	value.model = str(selected_vessel)
	value.canvas_extent = BASIN
	value.workbench_control = Registry.default_control(str(selected_vessel))
	value.workbench_control.source = "human"
	value.workbench_options.hydromechanics = Maritime.hydro(selected_vessel) if selected_model == "maritime-v2" else Boat.hydro_defaults(selected_vessel)
	var drag_text := OS.get_environment("CYBERSAND_OWNER_BOAT_DRAG")
	if not drag_text.is_empty(): value.workbench_options.hydromechanics.drag = float(drag_text)
	var calm_text := OS.get_environment("CYBERSAND_OWNER_BOAT_CALM")
	if not calm_text.is_empty() and float(calm_text) > 0.0: value.workbench_options.flotation_damping = float(calm_text)
	var pitch_text := OS.get_environment("CYBERSAND_OWNER_BOAT_CALM_PITCH")
	if not pitch_text.is_empty() and float(pitch_text) > 0.0: value.workbench_options.flotation_pitch_damping = float(pitch_text)
	return value

func prepare(sample: Dictionary, wave: bool = true) -> bool:
	var generic := PackedFloat32Array()
	for member: Dictionary in sample.bodies:
		var offset := (int(member.first_proxy)-1)*17
		var values: PackedFloat64Array = sample.states
		var center := Vector2(values[offset+12],values[offset+13])-Vector2(member.get("hydromechanical_com_offset",Vector2.ZERO)).rotated(values[offset+3])
		generic.append_array(PackedFloat32Array([member.id,center.x,center.y,values[offset+3],values[offset+4],values[offset+5],values[offset+6],values[offset+7],values[offset+8],values[offset+9],values[offset+10]]))
	var options: Dictionary = ClassDB.class_call_static(&"CyberNativeCellWorld",&"gameplay_water_options")
	options.merge({"workbench_extent":BASIN,"workbench_response":"LA-SELECTIVE","workbench_sample":sample,
		"region":PackedInt32Array([0,0,BASIN.x,BASIN.y]),"intent":"exploratory","definition_hash":checked.hash,
		"initial_bodies":generic,"workbench_worker_threads":selected_workers,"workbench_wave_flow":wave and selected_water_solver == "wave","workbench_wave_substeps":2,"workbench_ballistic":true},true)
	if selected_water_solver != "wave":
		for key: String in options.keys():
			if key.begins_with("workbench_wave_") and key != "workbench_wave_flow": options.erase(key)
	var recipe := Scenes.create("mechanical_basin",bridge.default_liquid_policy(),BASIN)
	var cells: PackedInt32Array = Setup.rectangles(recipe).runs
	var token: int = bridge.prepare_liquid_world(world,cells,checked.transport.packed,
		PackedInt32Array(checked.definition.water_semantics),PackedInt32Array(),bridge.default_liquid_policy(),options)
	if token <= 0 or not bridge.commit_liquid_world(world,token):
		printerr("OWNER_FLOTATION_PREPARATION_REFUSAL: ",bridge.get_last_error())
		return false
	if not selected_spray.is_empty():
		var settings := {"enabled":selected_spray != "disabled","launch_scale":1.4,"threshold":0.25,"budget":96,
			"upward_bias":0.65,"reaction_gain":0.0,"jet_enabled":false,"submerged_lift":selected_spray != "impact-only"}
		return bool(world.set_water_spray(settings).get("accepted",false))
	return true

func observe_case(model: StringName, hydro: String, pump_ticks: int = 0) -> void:
	selected_vessel = model
	selected_model = hydro
	if not start_boat(1.0,Vector2(168,Scenes.waterline(BASIN)-10)): return
	var start_water: String = world.get_wave_flow_status().water_quantity
	var trace: Array[Dictionary] = []
	var started := Time.get_ticks_usec()
	var force_sums := Vector2.ZERO
	var y_range := Vector2(INF,-INF)
	var pitch_range := Vector2(INF,-INF)
	var speed_peak := 0.0
	var late_count := 0
	var failure_interval := {}
	for tick: int in selected_ticks:
		var action := {"move":Vector2.ZERO,"boat":{"pump":tick < pump_ticks},"effort":1.0}
		if not step_action(action):
			failure_interval = {"physical_tick":session.tick,"native_tick":world.get_tick_index(),
				"observation":session.observation(0),"native_packet":world.workbench_coupling_results(),
				"physics_application":session.bridge.last_application.duplicate(true)}
			break
		var observation: Dictionary = session.observation(0)
		var loading: Dictionary = session._rigs[0].pixelboat_state()
		var packet: Dictionary = world.workbench_coupling_results()
		var summed_buoyancy := Vector2.ZERO
		var summed_resistance := Vector2.ZERO
		var summed_total := Vector2.ZERO
		var wet_area := 0.0
		var area := 0.0
		for row: Dictionary in packet.rows:
			var water: Dictionary = row.get("hydromechanics",{})
			summed_buoyancy += Vector2(water.get("buoyancy_impulse",Vector2.ZERO))
			summed_resistance += Vector2(water.get("resistance_impulse",Vector2.ZERO))
			summed_total += Vector2(row.impulse)
			wet_area += float(water.get("wet_area",0.0))
			area += float(water.get("area",0.0))
		if tick >= selected_ticks-240:
			late_count += 1
			force_sums += Vector2(-summed_buoyancy.y/DT,float(loading.effective_weight))
			y_range.x = minf(y_range.x,Vector2(observation.position).y)
			y_range.y = maxf(y_range.y,Vector2(observation.position).y)
			var pitch := wrapf(float(observation.rotation),-PI,PI)
			pitch_range.x = minf(pitch_range.x,pitch)
			pitch_range.y = maxf(pitch_range.y,pitch)
			speed_peak = maxf(speed_peak,absf(Vector2(observation.velocity).y))
		if tick % 10 == 0 or tick == selected_ticks-1:
			trace.append({"tick":session.tick,"position":observation.position,"velocity":observation.velocity,
				"rotation":observation.rotation,"angular_velocity":observation.angular_velocity,
				"hull_hydro":observation.hydromechanics,"weight":loading.effective_weight,
				"assembly_mass":loading.attached_mass,"assembly_com":loading.assembly_center_of_mass,
				"gravity_multiplier":loading.gravity_multiplier,"ballast":loading.ballast,"water_mass":loading.water_mass,
				"wet_area":wet_area,"area":area,"buoyancy_impulse":summed_buoyancy,"resistance_impulse":summed_resistance,
				"total_response_impulse":summed_total,"native_step_ms":world.get_water_spray().get("native_tick_ms",null),"spray":world.get_water_spray()})
	check(session.tick == selected_ticks,"complete real neutral-flotation intervals: "+str(model)+" / "+hydro)
	check(world.get_wave_flow_status().water_quantity == start_water,"closed Water conserved: "+str(model)+" / "+hydro)
	var result := {"vessel":str(model),"model":hydro,"pump_ticks":pump_ticks,"workers":selected_workers,
		"dt":DT,"water_solver_request":selected_water_solver,"spray":selected_spray,"ticks":session.tick,"elapsed_usec":Time.get_ticks_usec()-started,"water_start":start_water,
		"water_end":world.get_wave_flow_status().water_quantity,"water_config":world.get_wave_flow_status(),
		"water_driver":world.get_water_driver(),"late_count":late_count,
		"late_mean_buoyancy_and_weight":force_sums/maxi(1,late_count),"late_y_range":y_range,
		"late_pitch_range":pitch_range,"late_peak_abs_vertical_speed":speed_peak,"failure_interval":failure_interval,"trace":trace}
	rows.append(result)
	print("OWNER_FLOTATION_CASE ",JSON.stringify(plain({"vessel":model,"model":hydro,"pump_ticks":pump_ticks,
		"late_mean_buoyancy_and_weight":result.late_mean_buoyancy_and_weight,"late_y_range":y_range,
		"late_pitch_range":pitch_range,"late_peak_abs_vertical_speed":speed_peak,"last":trace.back()})))

func run() -> void:
	if not check(ClassDB.class_exists("CyberDemoBridge") and ClassDB.class_exists("RapierPhysicsServer2D"),"native and Rapier runtime available"):
		quit(1)
		return
	checked = Contract.validate(Contract.parse(FileAccess.get_file_as_string("res://tests/fixtures/lcb/lcb.dam.water.freemass.reference.v1.json")).definition)
	bridge = ClassDB.instantiate(&"CyberDemoBridge")
	host = Node2D.new()
	root.add_child(host)
	var water_solver := OS.get_environment("CYBERSAND_OWNER_BOAT_SOLVER")
	if not water_solver.is_empty(): selected_water_solver = water_solver
	if not check(selected_water_solver in ["wave","current"],"this matched observer supports Wave and Current Water only"):
		host.free()
		quit(1)
		return
	selected_spray = OS.get_environment("CYBERSAND_OWNER_BOAT_SPRAY")
	if selected_spray.is_empty(): selected_spray = "full"
	var ticks_text := OS.get_environment("CYBERSAND_OWNER_BOAT_TICKS")
	if not ticks_text.is_empty(): selected_ticks = maxi(240,int(ticks_text))
	var vessel_text := OS.get_environment("CYBERSAND_OWNER_BOAT_VESSEL")
	var model_text := OS.get_environment("CYBERSAND_OWNER_BOAT_MODEL")
	for model: StringName in [Boat.ID,&"pixelboat_platform"]:
		if not vessel_text.is_empty() and str(model) != vessel_text: continue
		for hydro: String in ["wet-surface-v1","maritime-v2"]:
			if not model_text.is_empty() and hydro != model_text: continue
			observe_case(model,hydro)
	if vessel_text.is_empty() and model_text.is_empty(): observe_case(Boat.ID,"wet-surface-v1",120)
	if session != null:
		session.close()
		session.free()
	host.free()
	var result := {"schema":"cybersand.owner-playthrough-flotation-observation.v1","checks":checks,"failures":failures,
		"source_revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"godot":Engine.get_version_info(),"native_sha256":FileAccess.get_sha256("res://addons/cybersand_native/bin/"+("cybersand_native.windows.x86_64.dll" if OS.get_name()=="Windows" else "libcybersand_native.linux.x86_64.so")),
		"cases":rows,"scope":"actual native World and Rapier neutral input; graphical playfeel remains separate"}
	var output := OS.get_environment("CYBERSAND_OWNER_FLOTATION_OUTPUT")
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output.get_base_dir())
		var file := FileAccess.open(output,FileAccess.WRITE)
		if check(file != null,"observation output writable"):
			result.checks = checks
			result.failures = failures
			file.store_string(JSON.stringify(plain(result),"  ")+"\n")
	print("OWNER_PLAYTHROUGH_FLOTATION: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
