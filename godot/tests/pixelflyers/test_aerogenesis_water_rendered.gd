extends "res://tests/pixelflyers/test_airframe_coupled_destruction.gd"

# Separate ordinary-host Water campaign. The inherited harness supplies only
# production launcher/pause/copy/capture operations, not a simulation or solver.
# PIXELFLYERS_WATER_SCREENSHOTS enables actual graphical framebuffer captures;
# leaving it unset allows the same physical witnesses to run headlessly.
var water_stages: Array = []
var water_sources := {}

class WaterStepObserver extends Node:
	var observe: Callable
	func _physics_process(_delta: float) -> void:
		observe.call()

func _observe_water_step(samples: Dictionary, epoch: int, first_step: int) -> void:
	# This read-only test observer runs after Main's ordinary physics callback.
	# process_frame can miss several completed steps on a slow graphical host.
	# No clock, force, World operation or step request belongs to this observer.
	if host._physical_epoch!=epoch or host.physical_actor_session==null: return
	var completed: int = host.physical_actor_session.tick-first_step
	if completed<=int(samples.last_step) or completed>120: return
	samples.contiguous = bool(samples.contiguous) and completed==int(samples.last_step)+1
	samples.owner_completed = bool(samples.owner_completed) \
		and host._workbench_completed_step==host.physical_actor_session.tick \
		and host._workbench_completed_step_usec>int(samples.last_completed_usec)
	samples.last_completed_usec = host._workbench_completed_step_usec
	samples.last_step = completed
	samples.physical_observations = int(samples.physical_observations)+1
	var current: Dictionary = ui.pixelflyers_snapshot()
	var body: Dictionary = ui.body_state(1)
	samples.finite = bool(samples.finite) and not body.is_empty() and Vector2(body.position).is_finite() \
		and Vector2(body.linear_velocity).is_finite() and is_finite(float(body.angular_velocity))
	var copied: Dictionary = current.observation.get("pixelflyers",{}).get("hydromechanics",{})
	var sample := int(copied.get("sample",-1))
	var hydro: Dictionary = copied.get("native",{})
	if sample<0 or sample==int(samples.last_sample) or hydro.is_empty(): return
	samples.unique = int(samples.unique)+1
	samples.last_sample = sample
	var wet := float(hydro.get("wet_area",0.0))
	var area := float(hydro.get("area",0.0))
	var impulse: Vector2 = hydro.get("impulse",Vector2.ZERO)
	var buoyancy: Vector2 = hydro.get("buoyancy_impulse",Vector2.ZERO)
	var resistance: Vector2 = hydro.get("resistance_impulse",Vector2.ZERO)
	samples.finite = bool(samples.finite) and impulse.is_finite() and buoyancy.is_finite() and resistance.is_finite() and is_finite(wet) and is_finite(area)
	samples.bounded = bool(samples.bounded) and wet>=0.0 and wet<=area+0.00001
	samples.impulses_sum_once = bool(samples.impulses_sum_once) and impulse.distance_to(buoyancy+resistance)<0.0001
	if wet>0.01: samples.wet = int(samples.wet)+1
	if wet>float(samples.maximum_wet):
		samples.maximum_wet = wet
		samples.peak = {"copied":copied.duplicate(true),"body":body.duplicate(true),"physical_step":host.physical_actor_session.tick}
	samples.maximum_upward = maxf(float(samples.maximum_upward),-buoyancy.y)
	samples.maximum_total = maxf(float(samples.maximum_total),impulse.length())
	samples.maximum_age = maxi(int(samples.maximum_age),int(copied.get("age",0)))
	if int(samples.unique)==1 or int(samples.unique)%20==0:
		samples.trace.append({"physical_step":host.physical_actor_session.tick,"native_tick":host.latest_snapshot.tick_index,
			"main_completed_step":host._workbench_completed_step,"main_completed_usec":host._workbench_completed_step_usec,
			"physics_frame":Engine.get_physics_frames(),"copied":copied.duplicate(true),"body":body.duplicate(true)})

func _water_case(model: String, position: Vector2, velocity: Vector2, edits: Array) -> Dictionary:
	var candidate := Setup.fresh(PackedInt32Array(ui.applied.liquid_policy),Vector2i(512,512))
	candidate.edits = edits
	candidate.actors = [Setup.instance(model,1,position)]
	candidate.actors[0]["pixelflyers_motion"] = {"velocity":[velocity.x,velocity.y],"angular_velocity":0.0}
	candidate.actors[0].pixelflyers.atmosphere = Atmosphere.preset("clear",Vector2(512,512))
	candidate.actors[0].pixelflyers.assistance = "manual"
	candidate.actors[0].pixelflyers["impact_damage"] = false
	candidate.selected = 1
	candidate.next_id = 2
	candidate.sandbox_capacity = {"version":1,"logical_limit":32,"body_limit":128,"proxy_limit":2048}
	return candidate

func _water_capture(label: String) -> bool:
	var directory := OS.get_environment("PIXELFLYERS_WATER_SCREENSHOTS")
	if directory.is_empty(): return true
	# Reuse the qualified actual-frame capture implementation, preserving its
	# environment for any later sibling work in the same executable process.
	var previous := OS.get_environment("PIXELFLYERS_DESTRUCTION_SCREENSHOTS")
	OS.set_environment("PIXELFLYERS_DESTRUCTION_SCREENSHOTS",directory)
	var accepted: bool = await _capture_rendered(label)
	OS.set_environment("PIXELFLYERS_DESTRUCTION_SCREENSHOTS",previous)
	if not accepted: return false
	var observed: Dictionary = ui.pixelflyers_snapshot()
	var aircraft: Dictionary = observed.observation.pixelflyers
	var receipt: Dictionary = rendered_captures[-1]
	receipt["water_proof"] = {"copied_hydromechanics":aircraft.get("hydromechanics",{}).duplicate(true),
		"hydromechanics_available":not aircraft.get("hydromechanics",{}).is_empty(),
		"cargo_state":observed.state.payload.duplicate(true),"last_native_transfer":aircraft.get("payload_receipt",{}).duplicate(true),
		"qualification_sources_sha256":water_sources.duplicate(true),
		"scope":"Copied native hydromechanics or acknowledged Water cargo state at this actual paused framebuffer. An empty hydromechanics value is explicitly unavailable, not an inferred fluid force."}
	var file := FileAccess.open(directory.path_join(label+".json"),FileAccess.WRITE)
	if not check(file!=null,"append copied Water evidence to actual screenshot receipt"): return false
	file.store_string(JSON.stringify(receipt,"\t"))
	file.close()
	return true

func pelican_native_water() -> bool:
	print("AEROGENESIS_WATER_STAGE ordinary PELICAN Water contact")
	var basin: Array = [[72,262,8,130,58],[432,262,8,130,58],[72,384,368,8,58],[80,270,352,114,3]]
	var candidate := _water_case("pxf_pelican",Vector2(256,250),Vector2(18,4),basin)
	candidate.actors[0].pixelflyers.glide = true
	if not await _install_case(candidate,"PELICAN native Water basin"): return false
	var initial: Dictionary = ui.pixelflyers_snapshot()
	var before_ledger: Dictionary = await material_ledger("before PELICAN actual Water contact")
	if before_ledger.is_empty(): return false
	if not check(int(before_ledger.world.get(3,0))>30000,"actual World initially contains the authored native Water basin"): return false
	var epoch: int = host._physical_epoch
	var first_step: int = host.physical_actor_session.tick
	var first_native: int = host.latest_snapshot.tick_index
	var samples := {"maximum_wet":0.0,"maximum_upward":0.0,"maximum_total":0.0,
		"wet":0,"unique":0,"last_sample":-1,"maximum_age":0,"peak":{},"trace":[],
		"finite":true,"bounded":true,"impulses_sum_once":true,"last_step":0,
		"physical_observations":0,"contiguous":true,"owner_completed":true,"last_completed_usec":0}
	var observer := WaterStepObserver.new()
	observer.process_physics_priority = host.process_physics_priority+1
	observer.observe = _observe_water_step.bind(samples,epoch,first_step)
	root.add_child(observer)
	if not check(ui.toggle_pause(),"run ordinary unpowered PELICAN Water approach"):
		observer.free()
		return false
	var deadline := Time.get_ticks_msec()+60000
	while host._physical_epoch==epoch and host.physical_actor_session.tick-first_step<120 and Time.get_ticks_msec()<deadline:
		if not bool(samples.finite) or host.simulation_worker.has_failed() or not host._workbench_frame_error.is_empty(): break
		await process_frame
	observer.free()
	if not await pause(): return false
	var after: Dictionary = ui.pixelflyers_snapshot()
	var completed: int = host.physical_actor_session.tick-first_step
	check(host._physical_epoch==epoch and completed>=120 and int(samples.physical_observations)==120 \
		and bool(samples.contiguous) and bool(samples.owner_completed),
		"PELICAN completes at least120 ordinary coupled physical steps observed after their owner callback")
	check(int(host.latest_snapshot.tick_index)-first_native>=completed-2,"PELICAN physical progress advances the actual cellular World")
	check(int(samples.unique)>=60 and int(samples.wet)>=20,"copied native hydromechanics report sustained actual Water contact")
	check(float(samples.maximum_wet)>5.0 and float(samples.maximum_upward)>0.01 and float(samples.maximum_total)>0.01,"actual Water yields positive wet area and native fluid impulse")
	check(bool(samples.finite) and bool(samples.bounded) and bool(samples.impulses_sum_once),"native Water observations stay finite, bounded and component-consistent")
	check(Vector2(after.observation.position).distance_to(Vector2(initial.observation.position))>1.0,"PELICAN moves through actual unsteered physics")
	check(after.state.structure==initial.state.structure and after.state.payload==initial.state.payload,
		"Water specimen retains native aircraft structure and cargo without synthetic repair or resupply")
	check(not host.simulation_worker.has_failed() and host._workbench_frame_error.is_empty(),"native Water specimen preserves worker and presentation ownership")
	if not await _water_capture("pelican-native-water-contact"): return false
	water_stages.append({"stage":"ordinary_pelican_native_water","physical_steps":completed,
		"sampling_mode":"read_only_after_main_physics_callback","physical_observations":samples.physical_observations,
		"observed_steps_contiguous":samples.contiguous,"observed_after_completed_owner":samples.owner_completed,
		"host_physics_priority":host.process_physics_priority,"observer_physics_priority":host.process_physics_priority+1,
		"native_steps":int(host.latest_snapshot.tick_index)-first_native,"epoch":epoch,"unique_native_samples":samples.unique,
		"wet_samples":samples.wet,"maximum_wet_area":samples.maximum_wet,"maximum_upward_buoyancy_impulse":samples.maximum_upward,
		"maximum_total_hydro_impulse":samples.maximum_total,"maximum_copied_sample_age":samples.maximum_age,
		"before":initial,"after":after,"initial_world":before_ledger,"peak":samples.peak,"trace":samples.trace,
		"scope":"Actual ordinary Main/Workbench, stock PELICAN native hull and opt-in existing hydromechanics, actual cellular Water, copied native impulse observations and at least120 coupled steps. A read-only test physics callback ordered after Main observes each completed owner step without submitting steps or forces; rendering cadence cannot discard observations. Initial pose/velocity authored once; no subsequent pose steering, extra fluid force, fake Water or automatic repair. This does not establish calibrated seaplane behaviour or full flooding physics."})
	return failures.is_empty()

func native_water_cargo() -> bool:
	print("AEROGENESIS_WATER_STAGE ordinary Water cargo delivery")
	var candidate := _water_case("pxf_nimbus",Vector2(256,210),Vector2.ZERO,
		[[144,280,8,96,58],[360,280,8,96,58],[144,368,224,8,58]])
	var flight: Dictionary = candidate.actors[0].pixelflyers.flight
	flight.gravity = 0.0
	flight.aero_scale = 0.0
	flight.angular_damping = 0.0
	flight.max_thrust = 0.0
	flight.torque = 0.0
	if not await _install_case(candidate,"bounded NIMBUS Water delivery specimen"): return false
	var before: Dictionary = ui.pixelflyers_snapshot()
	var before_ledger: Dictionary = await material_ledger("before actual Water cargo delivery")
	if before_ledger.is_empty(): return false
	check(int(before_ledger.world.get(3,0))==0 and int(before.state.payload.stock)==256,
		"delivery starts with finite carried Water and an empty native receiving World")
	if not check(ui.pilot_instance(1),"pilot actual Water carrier"): return false
	if not check(ui.toggle_pause(),"start native Water cargo operation"): return false
	if not await physics_steps(3,"Water carrier neutral control rearm"): return false
	key(KEY_V,true)
	if not await until(func() -> bool: return int(ui.pixelflyers_snapshot().state.payload.released)-int(before.state.payload.released)>=64,
		"ordinary held release transfers at least64 real Water cells",20000): return false
	release_keys()
	if not await pause(): return false
	var after: Dictionary = ui.pixelflyers_snapshot()
	var after_ledger: Dictionary = await material_ledger("after actual Water cargo delivery")
	if after_ledger.is_empty(): return false
	var released: int = int(after.state.payload.released)-int(before.state.payload.released)
	var debit: int = int(before.state.payload.stock)-int(after.state.payload.stock)
	var water_increase: int = int(after_ledger.world.get(3,0))-int(before_ledger.world.get(3,0))
	var transfer: Dictionary = after.observation.pixelflyers.get("payload_receipt",{})
	check(str(transfer.get("operation",""))=="release" and int(transfer.get("material",0))==3 \
		and int(transfer.get("accepted",0))>0,"copied native receipt identifies an acknowledged Water release")
	check(int(transfer.get("native_water_quantity",0))>0 and bool(transfer.get("ledger_closed",false)),
		"accepted Water receipt includes actual native quantity and a closed source ledger")
	check(released>=64 and debit==released,"actual acknowledged Water release debits carried stock exactly")
	check(water_increase>0,"released cargo produces actual native World Water cells")
	check(int(after.state.payload.stock)==int(after.state.payload.supplied)+int(after.state.payload.collected)-int(after.state.payload.released),
		"finite Water cargo ledger closes after actual native transfer")
	var expected_mass_loss: float = float(debit)*float(after.state.payload.mass_per_cell)
	var observed_mass_loss: float = float(before.observation.pixelflyers.mass)-float(after.observation.pixelflyers.mass)
	check(absf(observed_mass_loss-expected_mass_loss)<0.0001,"accepted cargo debit changes actual installed rigid-body mass")
	check(after.state.structure==before.state.structure,"cargo transfer does not silently change the native airframe")
	check(int(after_ledger.world.get(58,0))==int(before_ledger.world.get(58,0)),"native receiving basin remains present through delivery")
	if not await _water_capture("nimbus-actual-water-delivery"): return false
	water_stages.append({"stage":"ordinary_actual_water_cargo","released_units":released,"stock_debit":debit,
		"world_water_cell_increase":water_increase,"expected_body_mass_debit":expected_mass_loss,
		"observed_body_mass_debit":observed_mass_loss,"last_native_transfer":transfer,"before":before,"after":after,
		"ledger_before":before_ledger,"ledger_after":after_ledger,
		"scope":"Ordinary V input releases finite carried Water through the existing native transfer owner. Source stock is debited only after acknowledgement; an independent worker-owned material-plane copy proves actual World Water increase. Gravity/aerodynamics are disabled only for the carrier body to isolate transfer. Material-ID counts do not claim measurement or persistence of all fractional fluid quantities."})
	return failures.is_empty()

func run() -> void:
	started_usec = Time.get_ticks_usec()
	native_sha256_start = FileAccess.get_sha256(native_path())
	root.size = Vector2i(1920,1080)
	root.gui_embed_subwindows = true
	for source: String in [str(get_script().resource_path),"res://tests/pixelflyers/test_airframe_coupled_destruction.gd",
			"res://tests/pixelflyers/test_flight_workbench.gd","res://scripts/pixelflyers/catalogue.gd",
			"res://authoring/pixelflyers/catalogue.json","res://scripts/pixelflyers/aircraft_rig.gd",
			"res://scripts/pixelflyers/payload.gd","res://scripts/pixelflyers/payload_owner.gd",
			"res://scripts/physical_actor_session.gd","res://scripts/workbench_physics_bridge.gd"]:
		water_sources[source] = FileAccess.get_sha256(source)
	if await launcher():
		if await pelican_native_water(): await native_water_cargo()
	await finish()

func finish() -> void:
	release_keys()
	if is_instance_valid(host):
		var worker = host.simulation_worker
		var owner_id := host.get_instance_id()
		host.queue_free()
		await process_frame
		await process_frame
		check(not is_instance_id_valid(owner_id) and not worker._thread.is_started(),"Water host teardown joins the worker and retires actual bodies")
	for source: String in water_sources:
		check(FileAccess.get_sha256(source)==str(water_sources[source]),"Water campaign source remains unchanged: "+source)
	check(FileAccess.get_sha256(native_path())==native_sha256_start,"Water campaign retains one exact native runtime artifact")
	var result := {"complete":true,"suite":"aerogenesis_ordinary_water_and_cargo","checks":checks,"failures":failures,
		"stages":water_stages,"rendered_captures":rendered_captures,"diagnostics":diagnostics,
		"wall_seconds":float(Time.get_ticks_usec()-started_usec)/1000000.0,"engine":Engine.get_version_info().string,
		"display":DisplayServer.get_name(),"platform":OS.get_name(),"native_runtime_sha256":native_sha256_start,
		"headless_focus_predicate_override":true,
		"source_files_sha256":water_sources,"source_commit_declared":OS.get_environment("PIXELFLYERS_SOURCE_COMMIT"),
		"scope":"Actual ordinary-host PELICAN/native Water hydromechanics and finite native Water cargo delivery. Rendered frames exist only when explicitly requested on an actual graphical display. Owner physical Windows acceptance remains outstanding."}
	var path := OS.get_environment("PIXELFLYERS_WATER_EVIDENCE")
	if not path.is_empty():
		var file := FileAccess.open(path,FileAccess.WRITE)
		if file!=null: file.store_string(JSON.stringify(result,"\t")); file.close()
	print("AEROGENESIS_WATER_RESULT "+JSON.stringify({"complete":true,"checks":checks,"failures":failures,
		"stages":water_stages.size(),"captures":rendered_captures.size(),"wall_seconds":result.wall_seconds}))
	quit(1 if not failures.is_empty() else 0)
