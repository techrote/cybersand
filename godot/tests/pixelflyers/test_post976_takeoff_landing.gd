extends "res://tests/pixelflyers/test_flight_workbench.gd"

# One actual Main/native/Rapier operation. The only pilot actuator is the
# ordinary W key. Setup authors a stationary aircraft just above a native pad;
# no pose, velocity, sleep flag, gravity or solver state is written in flight.
# The inherited headless harness overrides only the OS focus predicate.
const AircraftCatalogue = preload("res://scripts/pixelflyers/catalogue.gd")
const PAD_Y := 416.0
const FLIGHT_HEIGHT := 90.0
const MAX_WALL_SECONDS := 150.0
const TERMINAL := "PIXELFLYERS_TAKEOFF_LANDING_RESULT "

var flight_trace: Array = []
var pilot_events: Array = []
var witnesses: Dictionary = {}
var phase := "preparation"
var aircraft_body: RigidBody2D
var operation_epoch := -1
var operation_session := -1
var last_observed_tick := -1
var unobserved_steps := 0
var maximum_wind := 0.0
var maximum_thrust := 0.0
var maximum_clearance := 0.0
var maximum_tilt := 0.0
var thrust_held := false
var initial_profile: Dictionary = {}

func until(predicate: Callable,label: String,timeout_ms: int = 20000) -> bool:
	var remaining := int(MAX_WALL_SECONDS*1000.0)-int((Time.get_ticks_usec()-started_usec)/1000)
	return await super.until(predicate,label,mini(timeout_ms,maxi(1,remaining)))

func xy(value: Vector2) -> Array:
	return [value.x,value.y]

func elapsed() -> float:
	return float(Time.get_ticks_usec()-started_usec)/1000000.0

func write_checkpoint() -> void:
	var path := OS.get_environment("PIXELFLYERS_WORKBENCH_EVIDENCE")
	if path.is_empty(): return
	var file := FileAccess.open(path+".partial",FileAccess.WRITE)
	if file!=null:
		file.store_string(JSON.stringify({"complete":false,"source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
			"native_sha256_start":native_sha256_start,"phase":phase,"checks":checks,"failures":failures,
			"stages":stages,"diagnostics":diagnostics,"witnesses":witnesses,
			"events":pilot_events,"trace":flight_trace,"wall_seconds":elapsed()},"\t",true,true))
		file.close()

func pilot_key(code: Key,down: bool) -> void:
	key(code,down)
	pilot_events.append({"seconds":elapsed(),"phase":phase,"physical_tick":last_observed_tick,
		"key":OS.get_keycode_string(code),"pressed":down})

func thrust(down: bool) -> void:
	if down==thrust_held: return
	thrust_held = down
	pilot_key(KEY_W,down)

func resume_pilot() -> bool:
	release_keys()
	thrust_held = false
	var focused: Control = root.gui_get_focus_owner()
	if focused!=null: focused.release_focus()
	if host.paused:
		pilot_key(KEY_P,true)
		pilot_key(KEY_P,false)
	var tick: int = host.physical_actor_session.tick
	return await until(func() -> bool: return ready() and not host.paused \
		and host.physical_actor_session.tick>=tick+3 and not host._actor_input_rearm,
		"ordinary P resumes the current owner and neutral keys rearm input")

func sample() -> Dictionary:
	if not check(is_instance_valid(aircraft_body) and ready(),"actual aircraft owner remains available"): return {}
	if not check(host._physical_epoch==operation_epoch \
		and host.physical_actor_session.get_instance_id()==operation_session,
		"one physical owner and generation throughout departure and arrival"): return {}
	if not check(not host.simulation_worker.has_failed() and host._workbench_frame_error.is_empty(),
		"native and presentation owners remain healthy"): return {}
	var snapshot: Dictionary = ui.pixelflyers_snapshot()
	var aircraft: Dictionary = snapshot.observation.get("pixelflyers",{})
	var forces: Dictionary = aircraft.get("forces",{})
	var pose: Transform2D = PhysicsServer2D.body_get_state(aircraft_body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
	var velocity: Vector2 = PhysicsServer2D.body_get_state(aircraft_body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var angular_velocity: float = PhysicsServer2D.body_get_state(aircraft_body.get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
	var bounds := collider_axis_bounds(aircraft_body,"y")
	if not check(bool(bounds.valid) and pose.origin.is_finite() and velocity.is_finite() \
		and is_finite(angular_velocity),"finite actual collider and motion observation"): return {}
	var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(aircraft_body.get_rid())
	if not check(direct!=null,"actual backend exposes completed contact state"): return {}
	var contacts: Array = []
	var contact_impulse := 0.0
	for index: int in direct.get_contact_count():
		var measured_impulse: Vector2 = direct.get_contact_impulse(index)
		contact_impulse += measured_impulse.length()
		contacts.append({"collider_rid":direct.get_contact_collider(index).get_id(),
			"impulse":xy(measured_impulse),
			"reported_contact_point":xy(direct.get_contact_local_position(index))})
	var tick: int = host.physical_actor_session.tick
	if last_observed_tick>=0: unobserved_steps += maxi(0,tick-last_observed_tick-1)
	last_observed_tick = tick
	var wind: Vector2 = aircraft.get("atmosphere",{}).get("velocity",Vector2.ZERO)
	var applied_thrust: Vector2 = forces.get("thrust",Vector2.ZERO)
	maximum_wind = maxf(maximum_wind,wind.length())
	maximum_thrust = maxf(maximum_thrust,applied_thrust.length())
	var clearance: float = PAD_Y-float(bounds.maximum)
	maximum_clearance = maxf(maximum_clearance,clearance)
	maximum_tilt = maxf(maximum_tilt,absf(wrapf(pose.get_rotation(),-PI,PI)))
	if not check(bool(forces.get("valid",false)),"production flight forces accepted"): return {}
	if not check(applied_thrust.length()<=float(initial_profile.max_thrust)*1.00001 \
		and Vector2(forces.get("assistance_force",Vector2.ZERO)).length()<0.000001 \
		and is_equal_approx(float(forces.get("gravity_multiplier",0.0)),1.0),
		"stock bounded manual thrust and ordinary backend gravity"): return {}
	if not check(clearance>-3.0 and pose.origin.x>100.0 and pose.origin.x<412.0 \
		and pose.origin.y>80.0 and maximum_tilt<0.25,
		"aircraft remains over the finite pad with bounded upright attitude"): return {}
	var row := {"seconds":elapsed(),"phase":phase,"physical_tick":tick,
		"native_tick":snapshot.native_tick,"position":xy(pose.origin),"velocity":xy(velocity),
		"angle":pose.get_rotation(),"angular_velocity":angular_velocity,"bottom":bounds.maximum,
		"clearance":clearance,"contacts":contacts,"contact_impulse":contact_impulse,
		"wind":xy(wind),"thrust":xy(applied_thrust),
		"key_w":thrust_held,"sleeping":PhysicsServer2D.body_get_state(aircraft_body.get_rid(),PhysicsServer2D.BODY_STATE_SLEEPING),
		"mass":aircraft_body.mass,"gravity":initial_profile.gravity,
		"mechanical_step_usec":snapshot.performance.get("step_usec"),
		"native_step_usec":snapshot.performance.get("native_usec"),
		"atmosphere_update_usec":snapshot.performance.get("weather",{}).get("last_update_usec")}
	flight_trace.append(row)
	if flight_trace.size()%60==0: write_checkpoint()
	return row

func next_sample() -> Dictionary:
	var tick: int = host.physical_actor_session.tick
	var deadline := Time.get_ticks_msec()+5000
	while host.physical_actor_session.tick==tick and Time.get_ticks_msec()<deadline and elapsed()<MAX_WALL_SECONDS:
		await process_frame
	if not check(host.physical_actor_session.tick>tick,"completed physical step advances within bound"): return {}
	return sample()

func install_pad() -> bool:
	if not await pause(): return false
	var definition := AircraftCatalogue.definition("pxf_wisp")
	if not check(not definition.is_empty(),"stock Wisp definition is available"): return false
	# The single initial placement avoids a damaging drop while still requiring
	# real gravity and contact to establish ground support before any throttle.
	var spawn := Vector2(256.0,PAD_Y-float(definition.bounds.end.y)-0.25)
	var candidate := Setup.fresh(PackedInt32Array(ui.applied.liquid_policy),Vector2i(512,512))
	candidate.edits = [[64,416,384,16,Setup.WALL]]
	candidate.actors = [Setup.instance("pxf_wisp",1,spawn)]
	candidate.actors[0].pixelflyers.atmosphere = Atmosphere.default_config()
	candidate.selected = 1
	candidate.next_id = 2
	var old_epoch: int = host._physical_epoch
	if not check(ui.apply(candidate),"author one ordinary stationary Wisp above a native material pad"): return false
	if not await until(func() -> bool: return ready() and host._physical_epoch>old_epoch \
		and host.world_extent==Vector2i(512,512),"install calm finite takeoff and landing range",30000): return false
	if not check(host.physical_actor_session.bodies().size()==1 and ui.pilot_id()==1,
		"one ordinary selected aircraft owns the pilot controls"): return false
	aircraft_body = host.physical_actor_session.bodies()[0]
	operation_epoch = host._physical_epoch
	operation_session = host.physical_actor_session.get_instance_id()
	initial_profile = ui.pixelflyers_snapshot().state.flight.duplicate(true)
	check(float(initial_profile.gravity)>0.0 and float(initial_profile.max_thrust)>aircraft_body.mass*float(initial_profile.gravity),
		"unaltered Wisp has positive gravity and enough bounded vertical thrust")
	check(ui.pixelflyers_snapshot().state.assistance=="manual","explicit manual aircraft without hover assistance")
	check(host.physical_actor_session.bridge.collider_counts().terrain_collider_count>0,
		"native material pad supplies actual shared terrain colliders")
	stages.append({"stage":"authored_calm_pad","extent":[512,512],"pad":[64,416,384,16,Setup.WALL],
		"model":"pxf_wisp","spawn":xy(spawn),"profile":initial_profile,
		"epoch":operation_epoch,"session_id":operation_session,
		"placement_scope":"One authored initial position; no initial velocity override and no in-flight body writes."})
	return failures.is_empty()

func ground_settle(label: String,limit: int = 360) -> bool:
	phase = label
	thrust(false)
	var supported := false
	var stable_steps := 0
	var first_contact: Dictionary = {}
	for step: int in limit:
		var row := await next_sample()
		if row.is_empty(): return false
		# Rapier can publish speculative contact points before they carry load.
		# Ground support requires a measured completed collision impulse.
		if float(row.contact_impulse)>0.000001:
			supported = true
			if first_contact.is_empty(): first_contact = row.duplicate(true)
		if supported and absf(float(row.clearance))<1.5 and Vector2(row.velocity[0],row.velocity[1]).length()<1.0:
			stable_steps += 1
		else: stable_steps = 0
		if stable_steps>=60:
			witnesses[label] = {"contact_confirmed":true,"first_contact":first_contact,
				"stable_steps":stable_steps,"settled":row.duplicate(true),
				"scope":"Measured terrain support impulse followed by one simulated second of stationary support; ordinary automatic sleep is allowed."}
			return true
	return check(false,label+" did not establish stable actual native-pad contact")

func depart_and_hold() -> bool:
	phase = "takeoff_and_hold"
	var airborne_steps := 0
	var stable_steps := 0
	var first_airborne: Dictionary = {}
	var start_tick: int = host.physical_actor_session.tick
	for step: int in 600:
		var row := await next_sample()
		if row.is_empty(): return false
		var clearance := float(row.clearance)
		var vertical_speed := float(row.velocity[1])
		# Bounded feedback chooses an ordinary binary key from observed altitude
		# and speed. Actuator response, drag, gravity and contacts remain native.
		var desired_speed := clampf((clearance-FLIGHT_HEIGHT)*1.2,-48.0,32.0)
		thrust(vertical_speed>desired_speed+0.4)
		if clearance>40.0 and row.contacts.is_empty():
			airborne_steps += 1
			if first_airborne.is_empty(): first_airborne = row.duplicate(true)
		else: airborne_steps = 0
		if airborne_steps>0 and absf(clearance-FLIGHT_HEIGHT)<8.0 and absf(vertical_speed)<10.0:
			stable_steps += 1
		else: stable_steps = 0
		if stable_steps>=90:
			witnesses.takeoff = {"passed":true,"first_airborne":first_airborne,
				"airborne_steps":airborne_steps,"stable_hold_steps":stable_steps,
				"completed_steps":int(row.physical_tick)-start_tick,"hold":row.duplicate(true)}
			return check(maximum_thrust>aircraft_body.mass*float(initial_profile.gravity),
				"ordinary W produced enough real propulsion to depart from the contacted pad")
	return check(false,"ordinary bounded keys did not achieve a stable airborne hold")

func descend_and_touchdown() -> bool:
	phase = "controlled_descent"
	var previous: Dictionary = flight_trace[-1].duplicate(true)
	for step: int in 900:
		var row := await next_sample()
		if row.is_empty(): return false
		var clearance := float(row.clearance)
		var vertical_speed := float(row.velocity[1])
		if float(row.contact_impulse)>0.000001:
			thrust(false)
			var arrival_speed := Vector2(previous.velocity[0],previous.velocity[1]).length()
			witnesses.touchdown = {"contact_confirmed":true,"before":previous,
				"contact":row.duplicate(true),"preceding_speed":arrival_speed,
				"speed_limit":16.0,"unobserved_steps":unobserved_steps,
				"scope":"First measured nonzero completed contact impulse; speculative zero-impulse manifolds do not count as touchdown."}
			if not check(arrival_speed<16.0 and int(row.physical_tick)-int(previous.physical_tick)==1,
				"first actual touchdown follows a directly observed controlled approach below 16 cells/s"): return false
			return await ground_settle("landed",240)
		var desired_speed := clampf(clearance*0.65,2.0,26.0)
		thrust(clearance>0.30 and vertical_speed>desired_speed+0.4)
		previous = row.duplicate(true)
	return check(false,"ordinary bounded keys did not produce actual pad touchdown")

func run() -> void:
	started_usec = Time.get_ticks_usec()
	native_sha256_start = FileAccess.get_sha256(native_path())
	root.size = Vector2i(1280,720)
	root.gui_embed_subwindows = true
	if await launcher() and await install_pad() and await resume_pilot() \
		and await ground_settle("grounded_before_takeoff") and await depart_and_hold():
		await descend_and_touchdown()
	check(witnesses.has("grounded_before_takeoff") and witnesses.has("takeoff") \
		and witnesses.has("touchdown") and witnesses.has("landed"),
		"all required ground departure, airborne hold, controlled touchdown and support witnesses completed")
	check(maximum_wind<0.000001,"controlled calm-air reference retains zero sampled wind")
	if flight_trace.size()>1:
		check(int(flight_trace[-1].native_tick)>int(flight_trace[0].native_tick),
			"actual native material worker advances alongside the aircraft operation")
	await finish()

func finish() -> void:
	release_keys()
	key(KEY_P,false)
	if is_instance_valid(host):
		var worker = host.simulation_worker
		var owner_id := host.get_instance_id()
		host.queue_free()
		await process_frame
		await process_frame
		check(not is_instance_id_valid(owner_id) and not worker._thread.is_started(),
			"normal teardown joins the actual native worker and retires the owner")
	var result := {"schema":"pixelflyers-post976-takeoff-landing-v1","complete":true,
		"passed":failures.is_empty(),"checks":checks,"failures":failures,
		"source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"native_sha256_start":native_sha256_start,"native_sha256":FileAccess.get_sha256(native_path()),
		"context":{"version":Engine.get_version_info(),"display":DisplayServer.get_name(),"os":OS.get_name()},
		"wall_seconds":elapsed(),"stages":stages,"diagnostics":diagnostics,"witnesses":witnesses,
		"maximum_clearance":maximum_clearance,"maximum_thrust":maximum_thrust,
		"maximum_wind":maximum_wind,"maximum_tilt":maximum_tilt,"unobserved_steps":unobserved_steps,
		"events":pilot_events,"trace":flight_trace,
		"scope":"Actual production launcher/Main, native material pad and Rapier Wisp. Ordinary P and W input events with bounded key feedback; stock manual flight, gravity and terrain. Only the inherited headless focus predicate is overridden. One compact calm VTOL operation; no fixed-wing landing, weather landing, damage recovery or owner-PC performance claim."}
	var path := OS.get_environment("PIXELFLYERS_WORKBENCH_EVIDENCE")
	if not path.is_empty():
		var file := FileAccess.open(path,FileAccess.WRITE)
		if file!=null:
			file.store_string(JSON.stringify(result,"\t",true,true))
			file.close()
	print(TERMINAL+JSON.stringify(result,"",true,true))
	quit(0 if failures.is_empty() else 1)
