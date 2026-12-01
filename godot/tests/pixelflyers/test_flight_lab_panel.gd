extends SceneTree

# Presentation/dispatch witness. The values use native catalogue structure and
# production force evaluation; this test does not claim a flight trajectory.
const FlightPanel = preload("res://scripts/pixelflyers/flight_lab_panel.gd")
const Aircraft = preload("res://scripts/pixelflyers/catalogue.gd")
const Structure = preload("res://scripts/pixelflyers/aircraft_structure.gd")
const Flight = preload("res://scripts/pixelflyers/flight_model.gd")
const Atmosphere = preload("res://scripts/pixelflyers/atmosphere.gd")
const Environments = preload("res://scripts/pixelflyers/environments.gd")
var checks := 0
var failures := 0

class WorkbenchFixture extends Control:
	var host: Control
	var calls: Array = []
	var snapshot: Dictionary = {}
	func _cancel() -> void: calls.append(["cancel"])
	func pixelflyers_environment(id: String,extent: Vector2i,aircraft: String) -> bool:
		calls.append(["environment",id,extent,aircraft])
		return true
	func pixelflyers_edit(operation: String,values: Dictionary = {}) -> bool:
		calls.append(["edit",operation,values.duplicate(true)])
		return true
	func pixelflyers_experiment(id: String,action: String) -> bool:
		calls.append(["experiment",id,action])
		return true
	func pixelflyers_snapshot() -> Dictionary: return snapshot.duplicate(true)
	func toggle_pause() -> bool: calls.append(["pause"]); return true
	func step_once() -> bool: calls.append(["step"]); return true

func _initialize() -> void:
	run.call_deferred()

func check(accepted: bool,label: String) -> void:
	checks += 1
	if not accepted:
		failures += 1
		push_error("PIXELFLYERS_PANEL: "+label)

func run() -> void:
	root.size = Vector2i(1280,900)
	root.gui_embed_subwindows = true
	var workbench := WorkbenchFixture.new()
	workbench.host = workbench
	root.add_child(workbench)
	var panel := FlightPanel.new()
	workbench.add_child(panel)
	panel.mount(workbench)
	await process_frame
	panel.open()
	await process_frame
	check(panel.visible,"Lab opens through existing window policy")
	check(panel.widgets.aircraft.item_count==10,"ten catalogue aircraft available")
	check(panel.widgets.canvas.item_count==8 and panel.widgets.environment.item_count==7,"all declared canvases and environments available")
	check(panel.widgets.experiment.item_count==16,"sixteen actual apparatus presets discoverable")
	check(panel.tabs.get_tab_count()==5,"five bounded laboratory pages")
	check(panel.widgets.has("environment_damage"),"native environmental material coupling is explicitly selectable")
	var call_count := workbench.calls.size()
	panel.widgets.weather.select(4)
	panel._stage_weather()
	check(workbench.calls.size()==call_count,"staging atmospheric fields does not mutate the running world")
	panel.widgets.density.value = 0.0
	panel._apply_weather()
	var field := Atmosphere.new()
	var request: Array = workbench.calls[-1]
	check(request[0]=="edit" and request[1]=="atmosphere" and field.configure(request[2].configuration),"Apply dispatches a complete valid native-independent atmosphere configuration")
	check(float(request[2].configuration.density)==0.0,"zero-density experiment is reachable without incompatible density floor")
	panel._edit("damage_wing")
	check(workbench.calls[-1]==["edit","damage_wing",{}],"material edit delegates to Workbench owner")
	panel._experiment("prepare")
	check(workbench.calls[-1][0]=="experiment" and workbench.calls[-1][2]=="prepare","experiment preparation delegates rather than inventing a second simulator")
	check(panel._telemetry.text.contains("Select or create"),"absent aircraft does not fabricate telemetry")
	var state := Aircraft.initial_state("pxf_icarus")
	check(not state.is_empty(),"real native-backed catalogue airframe available")
	var structure := Structure.new()
	check(structure.restore(state.structure).get("accepted",false),"native structure restored for displayed observation")
	var motion := {"position":Vector2(120,180),"velocity":Vector2(140,0),"angle":0.0,
		"angular_velocity":0.1,"mass":3.2,"inertia":120.0,"center_of_mass":Vector2.ZERO}
	var flight := Flight.new()
	check(flight.configure(state.flight),"actual flight model configured")
	field.configure(state.atmosphere)
	var atmosphere := field.sample(motion.position,1.0)
	var forces := flight.advance(motion,{"thrust":0.7},atmosphere,1.0/60.0,structure.mechanical_state())
	check(bool(forces.get("valid",false)),"displayed force vectors come from production model")
	var observation := {"model":"pxf_icarus","run_id":"panel-witness","epoch":1,"instance_id":1,
		"simulation_time_seconds":42.0/60.0,
		"position":motion.position,"velocity":motion.velocity,"rotation":0.0,"angular_velocity":0.1,
		"pixelflyers":{"flight_model":"surfaces","forces":forces,"atmosphere":atmosphere,
			"structure":structure.mechanical_state(),"payload":state.payload,"payload_receipt":{},
			"mass":3.2,"inertia":120.0,"center_of_mass":Vector2.ZERO,"acceleration":Vector2.ZERO}}
	workbench.snapshot = {"observation":observation,"state":state,"environment":Environments.build("aerolab"),
		"extent":Vector2i(512,512),"paused":false,"semantic_tick":42,"native_tick":30,"render_fps":60.0,
		"experiment":{"id":"thrust_response","tick":42,"running":true},"status":""}
	panel.refresh()
	check(panel._telemetry.text.contains("3.20") and panel._telemetry.text.contains("Semantic tick 42"),"actual mass and semantic tick displayed independently of render FPS")
	check(panel._material_state.text.contains(str(state.payload.stock)),"material ledger observed")
	check(panel._map.has_aircraft and panel._map.aircraft_position==motion.position,"sparse navigation uses actual observed position")
	check(not panel._telemetry.text.contains("Measured timings") and not panel._telemetry.text.contains("Accepted Water coupling"),"missing performance and Water receipts remain absent")
	workbench.snapshot.state.atmosphere = Atmosphere.preset("thermals",Vector2(512,512))
	panel.refresh()
	panel._sync_staged_controls()
	panel.widgets.wind_x.value = 12.0
	panel._apply_weather()
	request = workbench.calls[-1]
	check(request[2].configuration.regions==workbench.snapshot.state.atmosphere.regions,"wind adjustment preserves authored thermal regions")
	workbench.snapshot.observation.pixelflyers["leaking"] = true
	panel.refresh()
	check(panel._material_state.text.contains("breached; releases while running"),"actual native containment flag is visible")
	# Supplied presentation fixtures validate display/export ownership only.
	workbench.snapshot.performance = {"step_usec":123.5,"body_count":1,"active_blocks":4,"godot_tracked_static_bytes":1048576,"snapshot_copy_usec":NAN}
	workbench.snapshot.observation.pixelflyers["hydromechanics"] = {"sample":7,"snapshot":10,"age":0,"response_scale":0.25,"fixed_delta":1.0/60.0,
		"native":{"buoyancy_impulse":Vector2(0,-4),"resistance_impulse":Vector2(0,1),"buoyancy_torque":0.5,"resistance_torque":-0.2,"wet_area":20.0,"area":100.0,"capacity_scale":1.0}}
	panel.refresh()
	check(panel._telemetry.text.contains("Rapier step 123.50 µs") and panel._telemetry.text.contains("active material blocks 4"),"supplied timing and material-block measurements remain labeled")
	check(panel._telemetry.text.contains("Godot static allocator: 1.00 MiB") and not panel._telemetry.text.contains("RSS"),"Godot allocator measurement is not relabeled as process RSS")
	check(panel._telemetry.text.contains("Native buoyancy impulse (0.00, -4.00)") and panel._telemetry.text.contains("response scale 0.25"),"raw native Water impulse and response scale remain separate")
	check(panel._telemetry.text.contains("snapshot copy unavailable"),"invalid numeric timing is displayed as unavailable")
	panel.start_recording()
	check(panel._recorder.samples().is_empty(),"recorder waits for a measured physical-time interval")
	workbench.snapshot.semantic_tick = 43
	workbench.snapshot.observation.simulation_time_seconds = 43.0/60.0
	panel.refresh()
	check(panel._recorder.samples().size()==1 and is_equal_approx(panel._recorder.samples()[0].dt,1.0/60.0),"recording uses actual completed physics time")
	var measured_row: Dictionary = panel._recorder.samples()[0]
	check(measured_row.step_usec==123.5 and measured_row.active_blocks==4 and measured_row.godot_tracked_static_bytes==1048576,"recording retains supplied measurements with original units")
	check(measured_row.hydro_buoyancy_impulse==[0.0,-4.0] and measured_row.hydro_response_scale==0.25,"recording neither reapplies response scaling nor converts an impulse into a force")
	check(not measured_row.has("snapshot_copy_usec") and not measured_row.has("memory_bytes"),"invalid timing and unavailable process-memory fields remain absent from export")
	panel.refresh()
	check(panel._recorder.samples().size()==1,"repeated UI refresh cannot duplicate a semantic sample")
	workbench.snapshot.semantic_tick = 48
	workbench.snapshot.observation.simulation_time_seconds = 48.0/60.0
	panel.refresh()
	var rows: Array = panel._recorder.samples()
	check(rows.size()==2 and not rows[-1].has("acceleration"),"sampling gaps remain explicit and do not invent per-step acceleration")
	workbench.snapshot.observation.epoch = 2
	panel.refresh()
	check(not panel._recording and panel._status.text.contains("reconstruction"),"reconstruction terminates a recording segment")
	panel._close()
	check(not panel.visible and workbench.calls[-1]==["cancel"],"closing cancels held Workbench inputs")
	workbench.queue_free()
	await process_frame
	print("PIXELFLYERS_PANEL_RESULT "+JSON.stringify({"checks":checks,"failures":failures,
		"scope":"Window policy, command ownership, native-backed aircraft telemetry, supplied measurement/Water receipt presentation and bounded recording. No rendered Windows or trajectory claim."}))
	quit(1 if failures>0 else 0)
