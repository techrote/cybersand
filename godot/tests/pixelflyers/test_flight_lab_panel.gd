extends SceneTree

# Presentation/dispatch witness. The values use native catalogue structure and
# production force evaluation; this test does not claim a flight trajectory.
const FlightPanel = preload("res://scripts/pixelflyers/flight_lab_panel.gd")
const WorkbenchOwner = preload("res://scripts/shared_workbench.gd")
const Timing = preload("res://scripts/pixelflyers/timing_observation.gd")
const Snapshot = preload("res://scripts/simulation_snapshot.gd")
const Aircraft = preload("res://scripts/pixelflyers/catalogue.gd")
const Structure = preload("res://scripts/pixelflyers/aircraft_structure.gd")
const Flight = preload("res://scripts/pixelflyers/flight_model.gd")
const Atmosphere = preload("res://scripts/pixelflyers/atmosphere.gd")
const Environments = preload("res://scripts/pixelflyers/environments.gd")
var checks := 0
var failures := 0

class LoadOwnerFixture extends WorkbenchOwner:
	var load_requests: Array[String] = []
	var admit_load := true
	func load_setup() -> bool:
		load_requests.append(_name.text)
		return admit_load
	func native_load_setup() -> bool:
		return super.load_setup()

class WorkbenchFixture extends Control:
	var host: Control
	var calls: Array = []
	var snapshot: Dictionary = {}
	var accept_snapshots := true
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
	func pixelflyers_save_snapshot(label: String) -> bool:
		calls.append(["snapshot_save",label])
		return accept_snapshots
	func pixelflyers_load_snapshot(label: String) -> bool:
		calls.append(["snapshot_reopen",label])
		return accept_snapshots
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

func _snapshot_owner_admission() -> void:
	# Real facade/apply methods, with only the file-loader endpoint replaced.
	# Controlled queue states represent the acknowledged-pause/capture boundary;
	# this fixture never constructs or impersonates a running native World.
	var owner := LoadOwnerFixture.new()
	# Current Workbench checks its mechanical host before considering a
	# replacement. Supply an inert host, not a null reference; native ownership
	# remains absent and the actual aircraft transaction fences still run.
	owner.host = Control.new()
	owner._name.text = "existing-snapshot"
	owner.pixel_flight.pending = {"operation":"save","pause_serial":7}
	check(not owner.pixelflyers_load_snapshot("replacement") and owner.load_requests.is_empty() \
		and owner._name.text=="existing-snapshot","actual Reopen facade cannot race an accepted save waiting for pause")
	check(not owner.apply({}) and owner.message.contains("aircraft transaction"),"external generic World replacement is fenced before native preparation")
	check(not owner.native_load_setup() and owner.message.contains("aircraft transaction"),"generic Load respects the accepted aircraft pause boundary")
	check(not owner.restore_start() and owner.message.contains("aircraft transaction"),"Restore start respects the accepted aircraft pause boundary")
	owner.pixel_flight.pending = {}
	owner.pixel_flight._save_name = "accepted-save"
	check(not owner.pixelflyers_load_snapshot("replacement") and owner.load_requests.is_empty() \
		and owner._name.text=="existing-snapshot","actual Reopen facade cannot race a captured snapshot awaiting file commit")
	check(not owner.apply({}) and owner.message.contains("aircraft transaction"),"generic replacement retains the accepted snapshot commit boundary")
	check(not owner.native_load_setup() and owner.message.contains("aircraft transaction"),"generic Load respects the accepted snapshot commit boundary")
	check(not owner.restore_start() and owner.message.contains("aircraft transaction"),"Restore start respects the accepted snapshot commit boundary")
	owner.pixel_flight._save_name = ""
	check(owner.pixelflyers_load_snapshot("  admitted-flight  ") and owner.load_requests==["admitted-flight"] \
		and owner._name.text=="admitted-flight","idle facade uses the ordinary named load admission exactly once")
	owner.admit_load = false
	check(not owner.pixelflyers_load_snapshot("refused-flight") and owner.load_requests[-1]=="refused-flight",
		"actual facade propagates loader refusal")
	owner._name.text = "retained-name"
	var calls: int = owner.load_requests.size()
	check(not owner.pixelflyers_load_snapshot("../bad") and owner.load_requests.size()==calls \
		and owner._name.text=="retained-name","invalid facade name cannot replace UI identity or reach the loader")
	_free_detached_script_nodes(owner)
	owner.free()

# The current Workbench also owns detached controls inside RefCounted boat and
# Water presenters. This unmounted fixture must retire those presenters' nodes
# as well as direct fields; do not rely on a native World teardown that it never
# created. Visit script owners once to tolerate their backreferences.
func _free_detached_script_nodes(owner: Object, visited: Dictionary = {}) -> void:
	if not is_instance_valid(owner): return
	var id := owner.get_instance_id()
	if visited.has(id): return
	visited[id] = true
	for property: Dictionary in owner.get_property_list():
		if (int(property.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE)==0: continue
		var value: Variant = owner.get(property.name)
		if typeof(value)!=TYPE_OBJECT or not is_instance_valid(value) or value==owner: continue
		if value is RefCounted and value.get_script()!=null:
			_free_detached_script_nodes(value,visited)
		elif value is Node:
			var node: Node = value
			if node.get_parent()!=null: continue
			_free_detached_script_nodes(node,visited)
			node.free()

func run() -> void:
	_snapshot_owner_admission()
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
	check(panel.widgets.canvas.item_count==7 and panel.widgets.environment.item_count==17,"seventeen environments and seven currently admitted canvases available")
	check(Environments.build("aerolab",Vector2i(8192,2048)).is_empty(),"historical sixteen-million-cell canvas cannot bypass current admission")
	for old_id: String in ["skyline","stratos","velocity_range","tempest","aerolab","archipelago","relay","canyon_run","thermal_frontier","firewatch","airframe_range"]:
		check(old_id in Environments.IDS,"original environment remains available: "+old_id)
	check(panel.widgets.has("impact_damage") and panel.widgets.assistance.item_count==6,"impact failure and optional unpowered glide assistance are discoverable")
	check(panel.widgets.experiment.item_count==17,"seventeen actual apparatus presets discoverable")
	check(panel.tabs.get_tab_count()==5,"five bounded laboratory pages")
	check(panel.widgets.has("environment_damage"),"native environmental material coupling is explicitly selectable")
	check(panel.widgets.has("snapshot_name") and panel.widgets.has("snapshot_save") and panel.widgets.has("snapshot_reopen"),"named current-flight persistence actions are reachable from Flight deck")
	check(panel.widgets.snapshot_name.max_length==48,"snapshot filename entry remains bounded")
	check(panel.widgets.snapshot_scope.text.contains("fractional fluid quantities") and panel.widgets.snapshot_scope.text.contains("airborne World parcels are not saved"),"material-only World persistence limits are visible beside Save and Reopen")
	panel.widgets.snapshot_name.text = "  flight-test_01  "
	panel.widgets.snapshot_save.pressed.emit()
	check(workbench.calls[-1]==["snapshot_save","flight-test_01"] and panel.widgets.snapshot_name.text=="flight-test_01","Save button delegates the canonical name to current-flight snapshot capture")
	panel.widgets.snapshot_reopen.pressed.emit()
	check(workbench.calls[-1]==["snapshot_reopen","flight-test_01"],"Reopen button delegates the same name to Workbench load admission")
	var snapshot_calls: int = workbench.calls.size()
	for invalid_name: String in ["","../flight","two names"]:
		panel.widgets.snapshot_name.text = invalid_name
		panel.widgets.snapshot_reopen.pressed.emit()
		check(workbench.calls.size()==snapshot_calls and panel._status.text.contains("1–48"),"invalid snapshot name cannot reach a World reconstruction: "+invalid_name)
	panel.widgets.snapshot_name.text = "flight-test_01"
	workbench.accept_snapshots = false
	panel.widgets.snapshot_save.pressed.emit()
	check(panel._status.text.contains("refused"),"a refused owner snapshot request is not presented as completed")
	workbench.accept_snapshots = true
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
	var forces := flight.advance(motion,{"thrust":0.7,"assistance":"hover"},atmosphere,1.0/60.0,structure.mechanical_state())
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
	var assistance_entry: Vector2 = Vector2.ZERO
	for entry: Dictionary in forces.forces:
		if entry.kind=="assistance": assistance_entry = entry.force
	check(assistance_entry.length()>0.0 and assistance_entry==forces.assistance_force,
		"assistance telemetry is the actual post-budget force submitted by the production model")
	check(panel._telemetry.text.contains("Assistance force "+FlightPanel._vector(assistance_entry))
		and panel._telemetry.text.contains("Assistance mode hover"),"actual assistance force and mode are visible")
	panel._vectors.size = Vector2(450,190)
	var arrows: Dictionary = panel._vectors.diagram_vectors()
	check(arrows.has("assistance_force") and Vector2(arrows.assistance_force).dot(assistance_entry)>0.0
		and Vector2(arrows.effective_weight).y>0.0 and Vector2(arrows.assistance_force).y<0.0,
		"force diagram includes bounded upward assistance alongside downward effective weight")
	panel._vectors.values = {"thrust":Vector2(10,0),"assistance_force":Vector2(INF,0)}
	var finite_arrows: Dictionary = panel._vectors.diagram_vectors()
	check(not finite_arrows.has("assistance_force") and finite_arrows.has("thrust")
		and Vector2(finite_arrows.thrust).is_finite() and Vector2(finite_arrows.thrust).x>0.0,
		"unavailable assistance cannot suppress other valid measured arrows")
	panel.refresh()
	panel._select_value("history_metric","assistance_force_magnitude")
	panel._refresh_history()
	check(panel._history.metric=="assistance_force_magnitude","assistance force magnitude is selectable in bounded history")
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
	workbench.snapshot.performance = {"step_usec":123.5,"native_usec":11111.0,"worker_step_usec":100.0,"body_count":1,"active_blocks":4,"godot_tracked_static_bytes":1048576,"snapshot_copy_usec":NAN}
	var timing_source := Snapshot.new()
	timing_source.serial = 77
	timing_source.physics_world_generation = 5
	timing_source.rigid_body_epoch = 2
	timing_source.tick_index = 44
	timing_source.paused = true
	timing_source.published_usec = 200000
	timing_source.worker_handoff_usec = 201000
	timing_source.last_native_tick_world_generation = 5
	timing_source.last_native_tick_started_usec = 108889
	timing_source.last_native_tick_completed_usec = 120000
	timing_source.last_native_tick_body_sample = 13
	timing_source.render_exchange_time_ms = 1.2
	timing_source.hard_surface_packet_time_ms = 0.3
	timing_source.snapshot_publication_time_ms = 0.7
	workbench.snapshot.performance.merge(Timing.snapshot_fields(timing_source,240000))
	workbench.snapshot.observation.pixelflyers["hydromechanics"] = {"sample":7,"snapshot":10,"age":0,"response_scale":0.25,"fixed_delta":1.0/60.0,
		"native":{"buoyancy_impulse":Vector2(0,-4),"resistance_impulse":Vector2(0,1),"buoyancy_torque":0.5,"resistance_torque":-0.2,"wet_area":20.0,"area":100.0,"capacity_scale":1.0}}
	panel.refresh()
	check(panel._telemetry.text.contains("Rapier step 123.50 µs") and panel._telemetry.text.contains("cellular core jobs 4"),"supplied timing and native scheduled-core measurements remain labeled")
	check(panel._telemetry.text.contains("last native tick 11111.00 µs") and panel._telemetry.text.contains("latest worker turn 100.00 µs") \
		and panel._telemetry.text.contains("Cellular counts exclude Wave"),"different latest timing observations are not presented as one synchronous material step")
	check(panel._telemetry.text.contains("render capture (within snapshot copy) 1200.00 µs")
		and panel._telemetry.text.contains("terrain packet (within snapshot copy) 300.00 µs")
		and panel._telemetry.text.contains("snapshot publication 700.00 µs"),"publication subscopes are labeled without implying additive capture cost")
	check(panel._telemetry.text.contains("Timing snapshot 77 · paused publication")
		and panel._telemetry.text.contains("World 5 · tick 44 · body sample 13 · age 120.00 ms"),
		"copied native completion age remains distinct from a newer paused publication")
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
	check(measured_row.timing.native_completed_usec==120000 and measured_row.timing.native_age_usec==120000
		and measured_row.snapshot_publication_usec==700.0,"panel recording retains copied clock identity and separate publication measurements")
	check(measured_row.hydro_buoyancy_impulse==[0.0,-4.0] and measured_row.hydro_response_scale==0.25,"recording neither reapplies response scaling nor converts an impulse into a force")
	check(measured_row.assistance_force==[assistance_entry.x,assistance_entry.y] and measured_row.assistance_force_magnitude>0.0,
		"panel recording preserves the actual assistance force without reapplying force caps")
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
	workbench.snapshot.performance.timing.native_world_generation = 4
	panel.refresh()
	check(panel._telemetry.text.contains("Native completion identity unavailable") and not panel._telemetry.text.contains("age 120.00 ms"),
		"a retired-World timing identity cannot retain a displayed current age")
	panel._close()
	check(not panel.visible and workbench.calls[-1]==["cancel"],"closing cancels held Workbench inputs")
	workbench.queue_free()
	await process_frame
	print("PIXELFLYERS_PANEL_RESULT "+JSON.stringify({"checks":checks,"failures":failures,
		"scope":"Window policy, named snapshot dispatch, actual owner admission fences and visible material-only limits, command ownership, native-backed aircraft telemetry, supplied measurement/Water receipt presentation and bounded recording. File persistence is qualified separately; no rendered Windows or trajectory claim."}))
	quit(1 if failures>0 else 0)
