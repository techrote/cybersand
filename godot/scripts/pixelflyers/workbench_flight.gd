extends RefCounted

# Workbench integration, with every state-changing operation waiting for the
# native pause acknowledgement before capturing cargo/structure ownership.
const Aircraft = preload("res://scripts/pixelflyers/catalogue.gd")
const Environments = preload("res://scripts/pixelflyers/environments.gd")
const Atmosphere = preload("res://scripts/pixelflyers/atmosphere.gd")
const Weather = preload("res://scripts/pixelflyers/atmosphere_runtime.gd")
const WeatherView = preload("res://scripts/pixelflyers/atmosphere_view.gd")
const Structure = preload("res://scripts/pixelflyers/aircraft_structure.gd")
const Payload = preload("res://scripts/pixelflyers/payload.gd")
const Experiments = preload("res://scripts/pixelflyers/lab_experiments.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
var workbench: Control
var panel: Window
var pending := {}
var applying := false
var environment := {}
var experiment := {"id":"","tick":0,"running":false,"start_tick":0,"events":[],"last_event":-1}
var _save_name := ""
var _prepared_experiment := {}
var _camera_lead := Vector2.ZERO
var _prepared_camera_zoom := -1
var _navigation: Control
var _environment_reaction_times := {}
var environment_reactions: Array = []
var _scripted_operation := false
var _experiment_continuation := {}
var weather: RefCounted
var _weather_view: Control
# Display choices do not mutate the atmosphere or the authored start.
var sky_visible := false
var weather_visible := true
var wind_visible := false
var damage_history: Array = []
var _impact_damage_times := {}
var _sky: ColorRect
var _sky_shader: ShaderMaterial
# Low-flow Water presentation (2026-12-16 audit). The sky follows the world
# shader's displayed Water coverage instead of stored identity, so a little
# Water over the sky shows sky, not opaque Empty; the last partial quarter fades
# by its fill. false restores the original masks exactly.
var sky_water_projection := true
var sky_water_partial_fade := true

func mount(owner: Control) -> void:
	workbench = owner

func open() -> void:
	if not is_instance_valid(panel):
		panel = load("res://scripts/pixelflyers/flight_lab_panel.gd").new()
		panel.hide()
		workbench.add_child(panel)
		panel.mount(workbench)
	panel.open()

func selected() -> bool:
	return Aircraft.has_model(str(workbench.actor(workbench.applied,workbench.selected_id()).get("model","")))

func has_aircraft(candidate: Dictionary) -> bool:
	for actor: Dictionary in candidate.get("actors",[]):
		if Aircraft.has_model(str(actor.model)): return true
	return false

func load_environment(id: String, extent: Vector2i, model: String, prepared: Dictionary = {}) -> bool:
	if workbench.busy() or not pending.is_empty(): return workbench.refuse("Wait for the aircraft transaction.")
	var scene := Environments.build(id,extent,1)
	if scene.is_empty() or not Aircraft.has_model(model) or model==Aircraft.FRAGMENT: return workbench.refuse("Unknown flight environment or aircraft.")
	var policy: PackedInt32Array = workbench._liquids.bridge.default_liquid_policy()
	if not workbench.applied.is_empty(): policy = workbench.session_policy()
	var candidate := Setup.fresh(policy,scene.extent)
	candidate.edits = scene.edits.duplicate(true)
	candidate.actors = [Setup.instance(model,1,scene.spawn)]
	candidate.actors[0].pixelflyers.atmosphere = scene.atmosphere.duplicate(true)
	candidate.actors[0].pixelflyers["impact_damage"] = id in ["canyon_run","thermal_frontier","firewatch","airframe_range","canyon_descent","storm_corridor","industrial_airlift"]
	candidate.selected = 1
	candidate.next_id = 2
	candidate.sandbox_capacity = {"version":1,"logical_limit":32,"body_limit":128,"proxy_limit":2048}
	candidate["pixelflyers_environment"] = {"version":1,"id":id,"seed":1}
	if prepared.is_empty() and id in ["thermal_frontier","alpine_soaring","mountain_wave"] and model=="pxf_zephyr":
		# Explicit sailplane air launch, not a continuing velocity override.
		candidate.actors[0]["pixelflyers_motion"] = {"velocity":[140.0,0.0],"angular_velocity":0.0}
		candidate.actors[0].pixelflyers.assistance = "glide"
	if prepared.is_empty() and id in ["alpine_soaring","mountain_wave"] and model=="pxf_zephyr":
		candidate.actors[0].pixelflyers.flight.manual_aero_control_speed = 80.0
	if not prepared.is_empty():
		candidate.actors[0].spawn = [prepared.initial_position.x,prepared.initial_position.y]
		candidate.actors[0].spawn_rotation_degrees = rad_to_deg(float(prepared.initial_angle))
		candidate.actors[0]["pixelflyers_motion"] = {"velocity":[prepared.initial_velocity.x,prepared.initial_velocity.y],"angular_velocity":0.0}
		candidate.actors[0].pixelflyers.atmosphere = Atmosphere.preset(str(prepared.weather),Vector2(scene.extent))
		var initial_controls := Experiments.controls_at(str(prepared.id),0)
		candidate.actors[0].pixelflyers.assistance = str(initial_controls.get("assistance","manual"))
	var ok: bool = workbench.apply(candidate)
	if ok:
		_prepared_experiment = prepared.duplicate(true)
		_prepared_camera_zoom = 2 if model=="pxf_kestrel" else 1
		environment = scene
		workbench._pending_pilot_id = 1
		workbench.message = "Loading %s · %s. Press P to fly; open Flight & Wind Lab for controls and measurements." % [scene.title,Environments.canvas_label(scene.extent)]
	return ok

func installed(preserve_view: bool = false, request_serial: int = 0) -> void:
	if not preserve_view:
		_impact_damage_times.clear()
		_environment_reaction_times.clear()
		damage_history.clear()
	if bool(experiment.running):
		var session = workbench.host.physical_actor_session
		var pilot: Dictionary = workbench.actor(workbench.applied,workbench.pilot_id())
		if session!=null and not _experiment_continuation.is_empty() \
				and int(_experiment_continuation.serial)==request_serial \
				and int(_experiment_continuation.instance_id)==int(pilot.get("id",-1)) \
				and str(_experiment_continuation.model)==str(pilot.get("model","")):
			experiment.epoch = session.epoch
			experiment.last_tick = session.tick
		else:
			cancel_experiment()
	_experiment_continuation.clear()
	var metadata: Dictionary = workbench.applied.get("pixelflyers_environment",{})
	environment = Environments.build(str(metadata.id),Setup.extent_of(workbench.applied),int(metadata.seed)) if not metadata.is_empty() else {}
	if is_instance_valid(_navigation): _navigation.hide()
	var aircraft := has_aircraft(workbench.applied)
	var flight_start := aircraft and not environment.is_empty()
	if not preserve_view:
		sky_visible = flight_start
		if not flight_start: workbench.set_flight_view(false)
	elif not aircraft:
		workbench.set_flight_view(false)
	if not workbench.test_play.child:
		DisplayServer.window_set_title("CyberSand · PixelFlyers · Draft/HOLD" if flight_start else "CyberSand · Development workbench")
	if aircraft:
		_install_weather(preserve_view)
		# An actor can join any map. Only a dedicated flight start requests
		# its own camera and the view that consumes brush input.
		if flight_start and not preserve_view:
			if _prepared_camera_zoom>=0:
				workbench._zoom = _prepared_camera_zoom
				workbench._set_view(workbench.host.camera_origin,workbench.ZOOMS[_prepared_camera_zoom])
			workbench._camera.select(1)
			workbench.set_camera(1)
			_camera_lead = Vector2.ZERO
			workbench.set_flight_view(true)
		_prepared_camera_zoom = -1
	elif not preserve_view:
		weather = null
		damage_history.clear()
	elif weather!=null and workbench.host.physical_actor_session!=null:
		workbench.host.physical_actor_session.bind_pixelflyers_weather(weather,0)
	if not _prepared_experiment.is_empty():
		experiment = {"id":str(_prepared_experiment.id),"tick":0,"running":false,"start_tick":0,"events":[],"last_event":-1}
		_prepared_experiment = {}
	# Installation can complete while paused, between the ordinary 150 ms HUD
	# updates. Publish instruments from the new owner before its first draw.
	workbench._flight_status.text = hud()
	workbench._flight_status.visible = not workbench._flight_status.text.is_empty()
	_present_weather()

func _install_weather(retained_world: bool) -> void:
	var session = workbench.host.physical_actor_session
	if session==null: return
	if weather==null or not retained_world or weather.world_size!=Vector2(workbench.host.world_extent):
		var source: Dictionary = {}
		for actor: Dictionary in workbench.applied.get("actors",[]):
			if actor.has("pixelflyers"):
				source = actor.pixelflyers
				break
		if source.is_empty(): return
		var saved: Dictionary = workbench.applied.get("pixelflyers_weather",{})
		var config: Dictionary = saved.get("configuration",source.atmosphere)
		var body: Dictionary = workbench.body_state(workbench.pilot_id())
		var focus: Vector2 = body.get("position",Vector2(workbench.host.world_extent)*0.5)
		var prepared := Weather.new()
		if not prepared.configure(config,Vector2(workbench.host.world_extent),focus,saved):
			workbench.host.paused = true
			workbench.refuse("Shared weather admission failed: "+prepared.last_error)
			return
		weather = prepared
	session.bind_pixelflyers_weather(weather,workbench.pilot_id())
	for actor: Dictionary in workbench.applied.get("actors",[]):
		if actor.has("pixelflyers"): actor.pixelflyers.atmosphere = weather.configuration()

func _present_weather() -> void:
	if weather==null or not has_aircraft(workbench.applied):
		if is_instance_valid(_weather_view):
			_weather_view.clear()
			_weather_view.hide()
		if is_instance_valid(_sky): _sky.hide()
		return
	var session = workbench.host.physical_actor_session
	if session!=null: session.set_weather_focus(workbench.pilot_id())
	if not is_instance_valid(_weather_view):
		_weather_view = WeatherView.new()
		workbench.host.get_node("Layout/World").add_child(_weather_view)
		_weather_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		workbench.host.get_node("Layout/World").move_child(_weather_view,0)
	_weather_view.visible = weather_visible or wind_visible
	_weather_view.clouds_visible = weather_visible
	_weather_view.particles_visible = weather_visible
	_weather_view.vectors_visible = wind_visible
	if sky_visible: _present_sky()
	elif is_instance_valid(_sky): _sky.hide()
	if _weather_view.visible:
		_weather_view.present(weather,Rect2(workbench.host.camera_origin,Vector2(workbench.host.current_view_size)),workbench.host.view_content_rect())

func _present_sky() -> void:
	var host = workbench.host
	if host.texture==null or host.previous_texture==null: return
	if not is_instance_valid(_sky):
		_sky_shader = ShaderMaterial.new()
		_sky_shader.shader = preload("res://shaders/pixelflyers_sky.gdshader")
		_sky = ColorRect.new()
		_sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_sky.material = _sky_shader
		host.world_view.add_child(_sky)
		host.world_view.move_child(_sky,0)
	_sky.show()
	var content: Rect2 = host.view_content_rect()
	_sky.position = content.position
	_sky.size = content.size
	_sky_shader.set_shader_parameter("current_world_texture",host.texture)
	_sky_shader.set_shader_parameter("previous_world_texture",host.previous_texture)
	_sky_shader.set_shader_parameter("world_size_px",Vector2(host.world_extent))
	_sky_shader.set_shader_parameter("view_size_px",Vector2(host.current_view_size))
	_sky_shader.set_shader_parameter("camera_origin_px",host.presentation_camera_origin())
	_sky_shader.set_shader_parameter("snapshot_blend",host.world_shader.get_shader_parameter("snapshot_blend"))
	_sky_shader.set_shader_parameter("water_projection_mask",sky_water_projection)
	_sky_shader.set_shader_parameter("water_partial_fade",sky_water_projection and sky_water_partial_fade)
	for key: String in ["condition_projection_enabled","water_presentation_mode"]:
		var value: Variant = host.world_shader.get_shader_parameter(key)
		_sky_shader.set_shader_parameter(key,0.0 if value==null else float(value))
	host.configure_pixel_camera(_sky_shader)

func cancel_experiment() -> void:
	# Context changes revoke the script, as well as the ordinary held-key lease.
	experiment.running = false
	_prepared_experiment.clear()
	_experiment_continuation.clear()
	if workbench!=null and workbench.host!=null:
		workbench.host.cancel_playable_course_input()

func replacement_submitted(serial: int, preserve: bool) -> void:
	# Only an admitted scripted structural edit can carry the same experiment
	# through the exact replacement request. A later manual replacement cannot.
	if _scripted_operation and preserve and bool(experiment.running):
		var pilot: Dictionary = workbench.actor(workbench.applied,workbench.pilot_id())
		_experiment_continuation = {"serial":serial,"instance_id":workbench.pilot_id(),"model":str(pilot.get("model",""))}
	else:
		cancel_experiment()


func pilot_controls_active() -> bool:
	if workbench.host.paused: return false
	return Aircraft.has_model(str(workbench.actor(workbench.applied,workbench.pilot_id()).get("model","")))

func hud() -> String:
	if is_instance_valid(_navigation): _navigation.hide()
	var session = workbench.host.physical_actor_session
	if session==null: return ""
	var id: int = workbench.pilot_id()
	if id<=0: id = workbench.selected_id()
	var slot: int = session.slot_for_instance(id)
	if slot<0: return ""
	var observation: Dictionary = session._view(slot,false)
	var aircraft: Dictionary = observation.get("pixelflyers",{})
	if aircraft.is_empty(): return ""
	var body: Dictionary = workbench.body_state(id)
	if body.is_empty(): return ""
	var velocity: Vector2 = body.get("linear_velocity",Vector2.ZERO)
	var position: Vector2 = body.get("position",Vector2.ZERO)
	if not environment.is_empty():
		if not is_instance_valid(_navigation):
			_navigation = preload("res://scripts/pixelflyers/flight_navigation.gd").new()
			workbench.host.get_node("Layout/World").add_child(_navigation)
		_navigation.present(str(environment.get("id","Flight")).replace("_"," "),workbench.host.world_extent,
			position,environment.get("landmarks",[]),Rect2(workbench.host.camera_origin,Vector2(workbench.host.current_view_size)))
	var cargo: Dictionary = aircraft.get("payload",{})
	var structure: Dictionary = aircraft.get("structure",{})
	var held: Dictionary = aircraft.get("held",{})
	var flags: PackedStringArray = []
	for item: Array in [["pump","PUMP"],["unweight","UNWEIGHT"],["brace","BRACE"],["dispense","DISPENSING"],["collect","COLLECTING"]]:
		if bool(held.get(item[0],false)): flags.append(item[1])
	for item: Array in [["glide","GLIDE"],["airbrake","AIRBRAKE"],["flaps","FLAPS"],["leaking","LEAKING"]]:
		if bool(aircraft.get(item[0],false)): flags.append(item[1])
	if not str(observation.get("fault","")).is_empty(): flags.append("STOPPED · "+str(observation.fault))
	var entry: Dictionary = Aircraft.record(str(observation.get("model","")))
	var energy := "unlimited" if bool(aircraft.get("unlimited_energy",true)) else "%.0f%%" % float(aircraft.get("energy",0.0))
	var forces: Dictionary = aircraft.get("forces",{})
	var airspeed := "%.1f" % float(forces.airspeed) if forces.has("airspeed") else "unavailable"
	var throttle := "%.0f%%" % (100.0*float(forces.throttle)) if forces.has("throttle") else "unavailable"
	var text := "%s · %s / %s · ground %.1f · air %s cells/s · altitude %.0f · climb %+.1f · pitch %+.0f° · throttle %s · trim %+.2f" % [
		str(entry.get("name",observation.get("model","Aircraft"))),str(aircraft.get("flight_model","")),str(aircraft.get("assistance","manual")),
		velocity.length(),airspeed,float(workbench.host.world_extent.y)-position.y,-velocity.y,
		rad_to_deg(wrapf(-float(body.rotation),-PI,PI)),throttle,float(aircraft.get("trim",0.0))]
	text += "\nMass %.2f · cargo %d/%d · energy %s · structure %d cells" % [float(aircraft.get("mass",0.0)),
		int(cargo.get("stock",0)),int(cargo.get("capacity",0)),energy,int(structure.get("occupied_cells",0))]
	var air: Dictionary = aircraft.get("atmosphere",{})
	if air.has("velocity"):
		text += " · wind %.1f / %.1f · weather %.1fs" % [Vector2(air.velocity).x,Vector2(air.velocity).y,float(air.get("weather_seconds",0.0))]
	text += " · control %.0f%%" % (100.0*float(structure.get("control_authority",1.0)))
	text += " · engine %.0f%%" % (100.0*float(structure.get("propulsion_fraction",1.0))) if float(aircraft.get("installed_max_thrust",0.0))>0.0 else " · unpowered"
	var extent: Vector2i = workbench.host.world_extent
	if position.x<0.0 or position.y<0.0 or position.x>=extent.x or position.y>=extent.y:
		flags.append("OUTSIDE CANVAS · Reset selected to recover")
	if not workbench.host.paused and bool(forces.get("boost_active",false)): flags.append("BOOST")
	if forces.has("gravity_multiplier"): text += " · weight ×%.2f" % float(forces.gravity_multiplier)
	if not flags.is_empty(): text += " · "+" / ".join(flags)
	if workbench.host.paused: text += " · PAUSED [P to fly]"
	if workbench.message.begins_with("Refused"):
		text += "\n"+workbench.message
	return text

func snapshot() -> Dictionary:
	var host = workbench.host
	var session = host.physical_actor_session
	var id: int = workbench.selected_id()
	var slot: int = session.slot_for_instance(id) if session!=null else -1
	var performance: Dictionary = {}
	if session!=null and session.bridge!=null:
		var bridge = session.bridge
		performance.merge(bridge.collider_counts())
		performance["step_usec"] = bridge.last_step_time_ms()*1000.0
		performance["flush_usec"] = bridge.last_flush_time_ms()*1000.0
		performance["collider_update_usec"] = bridge.last_hard_surface_build_time_ms()*1000.0
	if host.latest_snapshot!=null:
		var latest = host.latest_snapshot
		performance.merge({"native_usec":latest.simulation_time_ms*1000.0,"worker_step_usec":latest.worker_step_time_ms*1000.0,
			"snapshot_copy_usec":latest.snapshot_copy_time_ms*1000.0,"active_blocks":latest.active_blocks_last_tick,"scanned_cells":latest.scanned_last_tick})
		performance.merge(preload("res://scripts/pixelflyers/timing_observation.gd").snapshot_fields(latest,Time.get_ticks_usec()))
	performance["godot_tracked_static_bytes"] = Performance.get_monitor(Performance.MEMORY_STATIC)
	if weather!=null: performance["weather"] = weather.diagnostics()
	return {"observation":session._view(slot,false) if slot>=0 else {},"state":session.capture_aircraft_state(id) if slot>=0 else {},"environment":environment.duplicate(true),"extent":host.world_extent,"paused":host.paused,"semantic_tick":session.tick if session!=null else 0,"native_tick":host.latest_snapshot.tick_index if host.latest_snapshot!=null else 0,"render_fps":Engine.get_frames_per_second(),"experiment":experiment.duplicate(true),"environment_reactions":environment_reactions.duplicate(true),"performance":performance,"status":workbench.message}

func queue(operation: String, values: Dictionary = {}) -> bool:
	if workbench.busy() or not pending.is_empty(): return workbench.refuse("Wait for the current aircraft transaction.")
	if not has_aircraft(workbench.applied): return workbench.refuse("Select a PixelFlyers aircraft first.")
	# Inspection can move while we wait for the native fence. Capture the
	# intended aircraft in this session before any pause or input handoff.
	var target := 0
	if operation not in ["apply","save","impact","environment_reaction"]:
		target = workbench.pilot_id() if _scripted_operation else workbench.selected_id()
		if not workbench.actor(workbench.applied,target).has("pixelflyers"):
			return workbench.refuse("Select a material aircraft.")
	if not _scripted_operation: cancel_experiment()
	var resume: bool = not workbench.host.paused
	if resume and not workbench.toggle_pause(): return false
	workbench.host.update_worker_frame_state()
	pending = {"operation":operation,"values":values.duplicate(true),"resume":resume,"scripted":_scripted_operation,"pause_serial":workbench.host.simulation_worker.workbench_pause_request_serial(),"started_usec":Time.get_ticks_usec()}
	if target > 0:
		pending.target = target
		pending.owner = workbench.flight_apply_intent()
	workbench.message = "Waiting for the completed material-transfer boundary…"
	return true

func edit(operation: String, values: Dictionary = {}) -> bool:
	return queue(operation,values)

func queue_apply(arguments: Array) -> bool:
	return queue("apply",{"arguments":arguments,"prior":workbench.flight_apply_intent()})

func _cancel_wait(reason: String) -> void:
	var request := pending
	pending = {}
	if request.operation == "apply":
		# No acknowledged pause means we cannot safely resume play.
		workbench.rollback_flight_apply(request.values.prior,false)
	workbench.refuse(reason)

func poll() -> void:
	_present_weather()
	if weather!=null and weather.quarantined and not workbench.host.paused:
		workbench.toggle_pause()
		workbench.refuse("Shared weather stopped: "+weather.last_error)
	if not _save_name.is_empty():
		var status: Dictionary = workbench.get_flatten_status()
		if status.get("status","")=="complete":
			_capture_all(workbench.applied,true)
			workbench._name.text = _save_name
			_save_name = ""
			if workbench.save_setup(): workbench.message = "Saved flight material snapshot, aircraft geometry, cargo, atmosphere and rigid motion. World fractional fluid amounts, airborne parcels, flow/heat/reaction history restart on reopen."
		elif not workbench.is_flatten_pending():
			_save_name = ""
	if pending.is_empty():
		_poll_impacts()
		if not pending.is_empty(): return
		_poll_environment_contacts()
		return
	var host = workbench.host
	if host.simulation_worker.has_failed():
		_cancel_wait("The native owner stopped; aircraft edit was not applied.")
		return
	var latest = host.latest_snapshot
	if latest==null or not latest.paused or int(latest.lab_context.get("workbench_pause_ack_serial",-1))<int(pending.pause_serial):
		if Time.get_ticks_usec()-int(pending.started_usec)>15000000:
			_cancel_wait("Native pause acknowledgement timed out; aircraft state retained.")
		return
	if pending.operation == "apply" and (not host.paused or not workbench.flight_apply_current(pending.values.prior)):
		_cancel_wait("The paused actor session changed. Request the edit again.")
		return
	if pending.has("target") and (not host.paused or not workbench.flight_apply_current(pending.owner)):
		_cancel_wait("Aircraft owner changed. The queued edit was not applied.")
		return
	host.apply_latest_rigid_body_results(latest)
	var request := pending
	pending = {}
	applying = true
	_scripted_operation = bool(request.get("scripted",false)) and bool(experiment.running)
	if request.operation=="save":
		_save_name = str(request.values.name)
		var receipt: Dictionary = workbench.request_flatten()
		if not receipt.get("accepted",false) and not workbench.is_flatten_pending(): _save_name = ""
	elif request.operation=="apply":
		var arguments: Array = request.values.arguments
		var candidate: Dictionary = arguments[0].duplicate(true)
		_capture_all(candidate,false)
		arguments[0] = candidate
		if not workbench.callv("apply",arguments):
			workbench.rollback_flight_apply(request.values.prior,request.resume)
		elif request.resume and workbench._pending_request_serial == host.pending_microscenario_apply.get("serial",-1):
			# A later worker refusal restores the state at request time.
			# The aircraft pause belongs to this operation.
			host.pending_microscenario_apply.previous_paused = false
	else:
		_commit_edit(str(request.operation),request.values,bool(request.resume),int(request.get("target",0)))
	applying = false
	_scripted_operation = false

func _poll_impacts() -> void:
	if workbench.busy() or workbench.host.paused or not _save_name.is_empty(): return
	var session = workbench.host.physical_actor_session
	if session==null: return
	var contacts: Array = session.drain_pixelflyers_impacts()
	var eligible: Array = []
	for row: Dictionary in contacts:
		var id := int(row.instance_id)
		var now := float(session.capture_aircraft_state(id).get("elapsed",0.0))
		var previous := float(_impact_damage_times.get(id,-1.0))
		# Aircraft elapsed time survives the ordinary retained reconstruction.
		# Fresh instances start at zero and are not blocked by an older ID.
		if now>=previous and now-previous<0.2-0.000001: continue
		eligible.append(row)
	if not eligible.is_empty(): queue("impact",{"actors":eligible})

func _poll_environment_contacts() -> void:
	if workbench.busy() or workbench.host.paused or not _save_name.is_empty(): return
	var session = workbench.host.physical_actor_session
	if session==null: return
	var eligible: Array = []
	for row: Dictionary in session.drain_pixelflyers_contacts():
		var state: Dictionary = session.capture_aircraft_state(int(row.instance_id))
		var now := float(state.get("elapsed",0.0))
		var previous := float(_environment_reaction_times.get(int(row.instance_id),-1.0))
		if now>=previous and now-previous<0.25: continue
		_environment_reaction_times[int(row.instance_id)] = now
		eligible.append(row)
	if not eligible.is_empty(): queue("environment_reaction",{"actors":eligible})

func _capture_all(candidate: Dictionary, motion: bool) -> void:
	var session = workbench.host.physical_actor_session
	if session==null: return
	if weather!=null: candidate["pixelflyers_weather"] = weather.snapshot()
	for actor: Dictionary in candidate.get("actors",[]):
		var live: Dictionary = session.capture_aircraft_state(int(actor.id))
		if live.is_empty() or str(live.model)!=str(actor.model): continue
		var previous: Dictionary = workbench.actor(workbench.applied,int(actor.id)).get("pixelflyers",{})
		var proposed: Dictionary = actor.get("pixelflyers",{})
		for key: String in proposed:
			if proposed[key]!=previous.get(key): live[key] = proposed[key]
		actor.pixelflyers = live
		if motion:
			var body: Dictionary = workbench.body_state(int(actor.id))
			actor.spawn = [body.position.x,body.position.y]
			actor.spawn_rotation_degrees = rad_to_deg(wrapf(float(body.rotation),-PI,PI))
			actor["pixelflyers_motion"] = {"velocity":[body.linear_velocity.x,body.linear_velocity.y],"angular_velocity":body.angular_velocity}

func _commit_edit(operation: String, values: Dictionary, resume: bool, target: int = 0) -> bool:
	var candidate: Dictionary = workbench.applied.duplicate(true)
	_capture_all(candidate,false)
	if operation=="environment_reaction": return _commit_environment_reactions(candidate,values.get("actors",[]),resume)
	if operation=="impact": return _commit_impacts(candidate,values.get("actors",[]),resume)
	var id: int = target if target > 0 else workbench.selected_id()
	var actor: Dictionary = workbench.actor(candidate,id)
	if actor.is_empty() or not actor.has("pixelflyers"): return workbench.refuse("Select a material aircraft.")
	var state: Dictionary = actor.pixelflyers
	var material := Structure.new()
	if not bool(material.restore(state.structure).get("accepted",false)): return workbench.refuse("Native aircraft state refused.")
	var modified_structure := false
	match operation:
		"replace":
			var model := str(values.get("model","pxf_wisp"))
			if not Aircraft.has_model(model) or model==Aircraft.FRAGMENT: return workbench.refuse("Unknown aircraft.")
			actor.model = model
			actor.hash = Aircraft.definition_hash(model)
			actor.pixelflyers = Aircraft.initial_state(model)
			actor.pixelflyers.atmosphere = state.atmosphere.duplicate(true)
			actor.control = Setup.ActorCatalog.default_control(model)
		"model":
			state.flight.model = str(values.get("model","thrust"))
			state.erase("actuators")
		"atmosphere":
			state.atmosphere = values.get("configuration",{}).duplicate(true)
		"ballast": state.ballast = clampf(float(values.get("value",0.0)),0.0,20.0)
		"trim": state.trim = clampf(float(values.get("value",0.0)),-1.0,1.0)
		"trim_mass": state.ballast_offset = [clampf(float(values.get("value",0.0)),-20.0,20.0),float(state.ballast_offset[1])]
		"glide", "flaps", "airbrake", "unlimited_energy", "environment_damage", "impact_damage": state[operation] = bool(values.get("enabled",false))
		"assistance": state.assistance = str(values.get("value","manual"))
		"flight":
			var field := str(values.get("field",""))
			if field not in ["max_thrust","torque","aero_scale","wing_area","angular_damping","body_drag_coefficient","pump_multiplier","unweight_multiplier","assistance_scale","manual_aero_control_speed","separate_drag_centers"]: return workbench.refuse("Unsupported live flight field.")
			state.flight[field] = float(values.get("value",0.0))
			state.erase("actuators")
		"damage_wing":
			var receipt: Dictionary = material.remove_rect(Rect2i(24,8,12,3))
			if not bool(receipt.get("accepted",false)): return workbench.refuse(str(receipt.get("reason","Material edit refused.")))
			modified_structure = true
		"breach_cargo":
			var receipt: Dictionary = material.remove_rect(Rect2i(16,11,2,4))
			if not bool(receipt.get("accepted",false)): return workbench.refuse(str(receipt.get("reason","Compartment edit refused.")))
			modified_structure = true
		"cut_tail", "fragment":
			if operation=="cut_tail":
				var receipt: Dictionary = material.remove_rect(Rect2i(5,10,2,6))
				if not bool(receipt.get("accepted",false)): return workbench.refuse(str(receipt.get("reason","Cut refused.")))
			var breakup_error := _reserve_breakup(candidate,actor,material,state)
			if not breakup_error.is_empty(): return workbench.refuse(breakup_error)
			modified_structure = true
		"cut_linkage", "cut_engine":
			var cut := Rect2i(12,13,1,1) if operation=="cut_linkage" else Rect2i(36,11,1,4)
			var receipt: Dictionary = material.remove_rect(cut)
			if not bool(receipt.get("accepted",false)): return workbench.refuse(str(receipt.get("reason","Functional edit refused.")))
			modified_structure = true
		"restore":
			# Repair is an explicit laboratory source. Preserve cargo ledger;
			# untransferred removed material must be delivered before replacing it.
			if not material.pending_parcels(1).is_empty(): return workbench.refuse("Removed material is still awaiting World transfer. Resume until the outbox drains, or replace the aircraft explicitly.")
			state.structure = Aircraft.initial_state(str(actor.model)).structure
		"refill":
			var cargo := Payload.new()
			cargo.restore(state.payload)
			cargo.provision(int(state.payload.capacity)-int(state.payload.stock))
			state.payload = cargo.snapshot()
		"drop_weight":
			var weight := float(state.ballast)
			if weight<=0.0: return workbench.refuse("Add ballast before dropping a physical weight.")
			if candidate.actors.size()>=int(candidate.sandbox_capacity.logical_limit): return workbench.refuse("No reserved actor slot for dropped weight.")
			var used: Dictionary = Setup.ActorCatalog.resource_usage(candidate.actors)
			if int(used.bodies)>=int(candidate.sandbox_capacity.body_limit): return workbench.refuse("No reserved physical body slot for dropped weight.")
			var cells := PackedByteArray()
			cells.resize(Structure.BALLAST_SIZE.x*Structure.BALLAST_SIZE.y)
			cells.fill(28)
			var fragment := Structure.new()
			if not bool(fragment.configure(Structure.BALLAST_SIZE,cells,[]).get("accepted",false)): return workbench.refuse("Ballast material admission failed.")
			var scale: float = 0.00001*weight/float(fragment.snapshot().mass)
			if not bool(fragment.configure(Structure.BALLAST_SIZE,cells,[],scale).get("accepted",false)): return workbench.refuse("Ballast body admission failed.")
			var geometry := fragment.snapshot()
			if int(used.proxies)+geometry.collision_rects.size()>int(candidate.sandbox_capacity.proxy_limit): return workbench.refuse("No reserved collider proxy for dropped weight.")
			var rack := Vector2(float(state.ballast_offset[0]),float(state.ballast_offset[1]))
			var rack_rect := Rect2(rack-Vector2(Structure.BALLAST_SIZE)*0.5,Vector2(Structure.BALLAST_SIZE))
			for rectangle: Dictionary in material.snapshot().collision_rects:
				var retained := Rect2(Vector2(rectangle.center)-Vector2(rectangle.size)*0.5,Vector2(rectangle.size))
				if rack_rect.intersects(retained): return workbench.refuse("Ballast rack intersects the retained aircraft material.")
			var body: Dictionary = workbench.body_state(int(actor.id))
			if body.is_empty(): return workbench.refuse("Ballast release requires a current physical aircraft pose.")
			var space_world: World2D = workbench.get_world_2d()
			var physical_session: Node2D = workbench.host.physical_actor_session
			# Prepared aircraft live in their own permanent SubViewport space.
			# Query that actual space, not the surrounding Workbench UI's World.
			if physical_session!=null: space_world = physical_session.get_world_2d()
			if space_world==null: return workbench.refuse("Ballast release has no physical World.")
			var direct: PhysicsDirectSpaceState2D = space_world.direct_space_state
			if direct==null: return workbench.refuse("Ballast release cannot inspect physical obstacles.")
			var shape := RectangleShape2D.new()
			shape.size = Vector2(Structure.BALLAST_SIZE)
			var query := PhysicsShapeQueryParameters2D.new()
			query.shape = shape
			query.transform = Transform2D(float(body.rotation),Vector2(body.position)+rack.rotated(float(body.rotation)))
			query.collision_mask = 1
			query.collide_with_bodies = true
			query.collide_with_areas = false
			query.margin = 0.0
			if not direct.intersect_shape(query,1).is_empty(): return workbench.refuse("Ballast rack is blocked by physical terrain or another body.")
			_append_fragment(candidate,actor,fragment,state,rack)
			var dropped: Dictionary = candidate.actors[-1].pixelflyers
			dropped.flight.model = "thrust"
			dropped.flight.wing_area = 0.0
			dropped.flight.surfaces = []
			dropped.flight.body_drag_area = float(Structure.BALLAST_SIZE.x*Structure.BALLAST_SIZE.y)
			state.ballast = 0.0
		_: return workbench.refuse("Unknown aircraft operation: "+operation)
	if modified_structure: state.structure = material.export_state()
	var error := Setup.validate(candidate,false)
	if not error.is_empty(): return workbench.refuse(error)
	if operation in ["model","atmosphere","trim","glide","flaps","airbrake","unlimited_energy","environment_damage","impact_damage","assistance","flight"]:
		var retuned: String = workbench.host.physical_actor_session.retune_pixelflyers(id,state)
		if not retuned.is_empty(): return workbench.refuse(retuned)
		if operation=="atmosphere" and weather!=null:
			if not weather.reconfigure(state.atmosphere): return workbench.refuse(weather.last_error)
			workbench.host.physical_actor_session.bind_pixelflyers_weather(weather,workbench.pilot_id())
			for sibling: Dictionary in candidate.actors:
				if sibling.has("pixelflyers"): sibling.pixelflyers.atmosphere = state.atmosphere.duplicate(true)
			candidate["pixelflyers_weather"] = weather.snapshot()
		workbench.applied = candidate
		workbench.message = "Applied aircraft %s to #%d; live World, geometry, cargo and motion retained." % [operation.replace("_"," "),id]
		if resume and workbench.host.paused: workbench.toggle_pause()
		return true
	var result: bool = workbench.apply(candidate,true,0,false,resume,{}, {},false)
	if result: workbench.message = "Applying aircraft %s through the retained World boundary." % operation.replace("_"," ")
	return result

func _reserve_breakup(candidate: Dictionary, actor: Dictionary, material: RefCounted, state: Dictionary) -> String:
	if workbench.host.physical_actor_session==null:
		return "Breakup requires an active physical generation; material retained unchanged."
	var used: Dictionary = Setup.ActorCatalog.resource_usage(candidate.actors)
	var available: int = mini(8,int(candidate.sandbox_capacity.logical_limit)-candidate.actors.size())
	available = mini(available,int((int(candidate.sandbox_capacity.proxy_limit)-int(used.proxies))/128))
	available = mini(available,int(candidate.sandbox_capacity.body_limit)-int(used.bodies))
	if available<=0: return "" # Disconnected components remain retained without a custody change.
	var generation: int = workbench.host.physical_actor_session.epoch
	var plan: Dictionary = material.prepare_fragments(generation,available,4)
	if not bool(plan.get("accepted",false)): return "Breakup reservation refused: "+str(plan.get("reason","unknown"))
	var trial := candidate.duplicate(true)
	var trial_actor: Dictionary = workbench.actor(trial,int(actor.id))
	trial_actor.pixelflyers.structure = plan.parent_state.duplicate(true)
	for fragment_state: Dictionary in plan.fragment_states:
		var fragment := Structure.new()
		if not bool(fragment.restore(fragment_state).get("accepted",false)): return "Prepared fragment cannot reconstruct."
		_append_fragment(trial,trial_actor,fragment,state)
	var error := Setup.validate(trial,false)
	if not error.is_empty(): return "Prepared breakup retained unchanged: "+error
	# This is a private transaction copy. The live parent remains untouched
	# until the ordinary host has prepared every replacement Rapier body.
	var admitted: Dictionary = material.adopt_fragments(plan,generation)
	if not bool(admitted.get("accepted",false)): return "Breakup admission refused: "+str(admitted.get("reason","unknown"))
	for fragment: RefCounted in admitted.fragments:
		_append_fragment(candidate,actor,fragment,state)
	return ""

func _commit_impacts(candidate: Dictionary, rows: Array, resume: bool) -> bool:
	var changed := false
	var receipts: Array = []
	var admitted_times := {}
	var generation: int = workbench.host.physical_actor_session.epoch
	for row: Dictionary in rows.slice(0,8):
		if int(row.get("generation",-1))!=generation: continue
		var actor: Dictionary = workbench.actor(candidate,int(row.get("instance_id",0)))
		if actor.is_empty() or not actor.has("pixelflyers") or not bool(actor.pixelflyers.get("impact_damage",false)): continue
		var now := float(actor.pixelflyers.get("elapsed",0.0))
		var previous := float(_impact_damage_times.get(int(actor.id),-1.0))
		if now>=previous and now-previous<0.2-0.000001: continue
		var material := Structure.new()
		if not bool(material.restore(actor.pixelflyers.structure).get("accepted",false)): continue
		for contact: Dictionary in row.get("contacts",[]):
			var before := material.snapshot()
			if int(contact.revision)!=material.revision() or str(contact.signature)!=str(before.signature): continue
			var budget := mini(24,mini(maxi(1,int(float(contact.severity)/12.0)),int(before.occupied_cells)-1))
			if budget<=0:
				receipts.append({"instance_id":actor.id,"retained_last_cell":true,"changed_cells":0})
				continue
			var radius := clampf(2.0+float(contact.severity)/35.0,2.0,10.0)
			var receipt: Dictionary = material.damage_disc(contact.cell,radius,budget,int(contact.revision),str(contact.signature))
			receipt["instance_id"] = actor.id
			receipt["impulse"] = contact.impulse
			receipt["severity"] = contact.severity
			receipt["world_point"] = contact.get("world_point",Vector2.ZERO)
			receipt["tick"] = contact.get("tick",-1)
			receipt["semantic_elapsed"] = now
			receipts.append(receipt)
			if bool(receipt.get("accepted",false)) and int(receipt.get("changed_cells",0))>0:
				changed = true
				admitted_times[int(actor.id)] = now
				actor.pixelflyers.structure = material.export_state()
				var breakup_error := _reserve_breakup(candidate,actor,material,actor.pixelflyers)
				if not breakup_error.is_empty(): return workbench.refuse(breakup_error)
				actor.pixelflyers.structure = material.export_state()
	var error := Setup.validate(candidate,false)
	if not error.is_empty(): return workbench.refuse("Impact retained unchanged: "+error)
	var accepted: bool = true
	if changed: accepted = workbench.apply(candidate,true,0,false,resume,{}, {},false)
	elif resume and workbench.host.paused: workbench.toggle_pause()
	if accepted:
		for id: int in admitted_times: _impact_damage_times[id] = admitted_times[id]
		damage_history.append_array(receipts)
		while damage_history.size()>64: damage_history.pop_front()
		if changed: workbench.message = "Measured impact changed native structure, flight surfaces and mass; matter retained or admitted as coherent fragments."
	return accepted

func _commit_environment_reactions(candidate: Dictionary, actors: Array, resume: bool) -> bool:
	var changed := false
	environment_reactions = []
	for row: Dictionary in actors:
		var actor: Dictionary = workbench.actor(candidate,int(row.get("instance_id",0)))
		if actor.is_empty() or not actor.has("pixelflyers") or not bool(actor.pixelflyers.get("environment_damage",false)): continue
		var material := Structure.new()
		if not bool(material.restore(actor.pixelflyers.structure).get("accepted",false)): continue
		var original := material.snapshot()
		var original_revision := material.revision()
		var actor_changed := false
		var reacted_cells: Dictionary = {}
		for contact: Dictionary in row.get("contacts",[]):
			if environment_reactions.size()>=64: break
			if int(contact.get("structure_revision",-1))!=original_revision: continue
			var cell := Vector2i(int(contact.cell[0]),int(contact.cell[1]))
			var index: int = cell.y*int(original.size.x)+cell.x
			if index<0 or index>=original.cells.size() or int(original.cells[index])!=int(contact.target) or reacted_cells.has(index): continue
			reacted_cells[index] = true
			var receipt: Dictionary = material.react_contact(cell,int(contact.environment_material),int(contact.roll))
			environment_reactions.append({"instance_id":int(actor.id),"contact":contact.duplicate(true),"result":receipt.duplicate(true)})
			actor_changed = actor_changed or (bool(receipt.get("accepted",false)) and int(receipt.get("changed_cells",0))>0)
		if not actor_changed: continue
		actor.pixelflyers.structure = material.export_state()
		var breakup_error := _reserve_breakup(candidate,actor,material,actor.pixelflyers)
		if not breakup_error.is_empty(): return workbench.refuse(breakup_error)
		actor.pixelflyers.structure = material.export_state()
		changed = true
	if not changed:
		if resume and workbench.host.paused: workbench.toggle_pause()
		return true
	var error := Setup.validate(candidate,false)
	if not error.is_empty(): return workbench.refuse("Environmental reaction retained unchanged: "+error)
	var accepted: bool = workbench.apply(candidate,true,0,false,resume,{}, {},false)
	if accepted: workbench.message = "Applying measured environmental material reactions, exact geometry and mass."
	return accepted

func _append_fragment(candidate: Dictionary, parent: Dictionary, fragment: RefCounted, source: Dictionary, offset: Vector2 = Vector2.ZERO) -> void:
	var id: int = int(candidate.next_id)
	candidate.next_id = id+1
	var body: Dictionary = workbench.body_state(int(parent.id))
	var position: Vector2 = body.position+offset.rotated(float(body.rotation))
	var actor: Dictionary = Setup.instance(Aircraft.FRAGMENT,id,position)
	var state := source.duplicate(true)
	state.erase("actuators")
	state.model = Aircraft.FRAGMENT
	state.structure = fragment.export_state()
	state.flight.max_thrust = 0.0
	state.flight.torque = 0.0
	state.glide = true
	state.assistance = "manual"
	state.environment_damage = bool(source.get("environment_damage",false))
	state["impact_damage"] = bool(source.get("impact_damage",false))
	state.ballast = 0.0
	state.ballast_offset = [0.0,0.0]
	var cargo := Payload.new()
	cargo.configure({"capacity":0,"stock":0})
	state.payload = cargo.snapshot()
	actor.pixelflyers = state
	actor.spawn_rotation_degrees = rad_to_deg(wrapf(float(body.rotation),-PI,PI))
	var com: Vector2 = fragment.snapshot().center_of_mass+offset
	var velocity := Structure.velocity_after_com_shift(body.linear_velocity,float(body.angular_velocity),float(body.rotation),body.center_of_mass,com)
	actor["pixelflyers_motion"] = {"velocity":[velocity.x,velocity.y],"angular_velocity":body.angular_velocity}
	candidate.actors.append(actor)

func save_snapshot(name: String) -> bool:
	if name.strip_edges().is_empty(): return workbench.refuse("Choose a snapshot name.")
	return queue("save",{"name":name})

func key(event: InputEvent) -> bool:
	if not event is InputEventKey or workbench.host.paused: return false
	if workbench.has_method("modal_input_blocked") and workbench.modal_input_blocked(): return false
	# Preserve ordinary authored-save, Commands and window-manager chords.
	# Ctrl itself remains the held Pump input; Ctrl+W still permits thrust.
	if event.alt_pressed or event.meta_pressed: return false
	var pilot := int(workbench.pilot_id())
	if not Aircraft.has_model(str(workbench.actor(workbench.applied,pilot).get("model",""))): return false
	if event.ctrl_pressed and event.keycode in [KEY_S,KEY_K,KEY_F1]:
		# The command still falls through to its existing UI owner. Revoke this
		# aircraft's held-key lease so the same chord cannot also become Pump
		# plus reverse while a nonmodal save or shelf command is handled.
		if event.pressed and not event.echo: cancel_experiment()
		return false
	var focus = workbench.get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit: return false
	if event.keycode in preload("res://scripts/pixelflyers/input.gd").KEYS: return true
	if event.keycode==KEY_B or event.keycode==KEY_G:
		if pilot!=workbench.selected_id():
			# These keys are already owned by the pilot. Letting them fall
			# through to Burst or Drain would edit an unrelated World source.
			if event.pressed and not event.echo:
				workbench.message = "Inspect the piloted aircraft (#%d) before changing ballast." % pilot
			return true
		if event.pressed and not event.echo:
			var state: Dictionary = snapshot().state
			edit("ballast",{"value":fmod(float(state.get("ballast",0.0))+1.0,6.0)}) if event.keycode==KEY_B else edit("drop_weight")
		return true
	return false

func camera_target(target: Vector2) -> Vector2:
	if not selected(): return target
	var state: Dictionary = workbench.body_state(workbench.selected_id())
	var desired: Vector2 = Vector2(state.get("linear_velocity",Vector2.ZERO))*0.45
	desired.x = clampf(desired.x,-workbench.host.current_view_size.x*0.27,workbench.host.current_view_size.x*0.27)
	desired.y = clampf(desired.y,-workbench.host.current_view_size.y*0.22,workbench.host.current_view_size.y*0.22)
	_camera_lead = _camera_lead.lerp(desired,1.0-exp(-5.0*minf(workbench.get_process_delta_time(),0.1)))
	return target+_camera_lead

func experiment_window_has_focus() -> bool:
	return bool(experiment.running) and is_instance_valid(panel) and panel.visible and panel.has_focus()

func experiment_control(id: String, action: String = "prepare") -> bool:
	if action=="stop":
		cancel_experiment()
		return true
	if action=="prepare":
		if workbench.busy() or not pending.is_empty(): return workbench.refuse("Wait for the current aircraft transaction before preparing an experiment.")
		var extent: Vector2i = workbench.host.world_extent
		if extent not in Environments.CANVASES: extent = Vector2i(2048,1024)
		var prepared := Experiments.definition(id,extent)
		if prepared.is_empty(): return workbench.refuse("Unknown flight experiment.")
		return load_environment(str(prepared.environment),extent,"pxf_"+str(prepared.aircraft),prepared)
	if action=="run":
		if id!=experiment.id or workbench.busy() or not pending.is_empty(): return workbench.refuse("Prepare this experiment and wait for installation.")
		var session = workbench.host.physical_actor_session
		if session==null: return false
		experiment.running = true
		experiment.start_tick = session.tick
		experiment.last_tick = session.tick
		experiment.epoch = session.epoch
		experiment.instance_id = workbench.pilot_id()
		experiment.tick = 0
		experiment.last_event = -1
		experiment.events = []
		if workbench.host.paused: workbench.toggle_pause()
		return true
	return false

func experimental_input() -> Dictionary:
	if not bool(experiment.running): return {}
	var session = workbench.host.physical_actor_session
	if session==null: experiment.running = false; return {}
	if int(experiment.get("epoch",-1))!=session.epoch or int(experiment.get("instance_id",-1))!=workbench.pilot_id():
		cancel_experiment()
		return {}
	experiment.tick += maxi(0,session.tick-int(experiment.get("last_tick",session.tick)))
	experiment.last_tick = session.tick
	var definition := Experiments.definition(str(experiment.id),workbench.host.world_extent)
	if int(experiment.tick)>=int(definition.duration_ticks):
		experiment.running = false
		workbench.message = "Experiment completed %d actual physical steps. Export the measured record in Flight Physics Lab." % int(experiment.tick)
		workbench.host.cancel_playable_course_input()
		return {}
	var controls := Experiments.controls_at(str(experiment.id),int(experiment.tick))
	controls.erase("assistance")
	for event: Dictionary in definition.events:
		if int(event.tick)>int(experiment.tick) or int(event.tick)<=int(experiment.last_event): continue
		experiment.last_event = int(event.tick)
		var operation := str(event.operation)
		var accepted := true
		_scripted_operation = true
		match operation:
			"dispense": controls["dispense"] = true
			"ballast": accepted = edit("ballast",{"value":float(session.capture_aircraft_state(experiment.instance_id).ballast)+float(event.delta)})
			"trim_mass": accepted = edit("trim_mass",{"value":float(event.delta)*10.0})
			"drop_weight": accepted = edit("drop_weight")
			"remove_region": accepted = edit("damage_wing")
			"sever_tail": accepted = edit("cut_tail")
			_: accepted = false
		_scripted_operation = false
		experiment.events.append({"tick":int(experiment.tick),"operation":operation,"accepted":accepted,"reason":workbench.message})
		if not accepted:
			experiment.running = false
			workbench.host.cancel_playable_course_input()
			return {}
	return controls
