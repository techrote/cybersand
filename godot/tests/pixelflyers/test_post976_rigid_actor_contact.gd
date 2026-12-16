extends "res://tests/pixelflyers/test_flight_workbench.gd"

# One ordinary Wisp and the selectable passive barrel share Main's physical
# owner. Only initial placement is authored. W supplies stock thrust; no body
# pose, velocity, sleep flag, gravity or solver state is written after launch.
const TERMINAL := "PIXELFLYERS_RIGID_ACTOR_CONTACT_RESULT "
const MAX_WALL_SECONDS := 90.0
var encounter_trace: Array = []
var pilot_events: Array = []
var contact_witness: Dictionary = {}
var aircraft_body: RigidBody2D
var barrel_body: RigidBody2D
var operation_epoch := -1
var operation_session := -1
var thrust_held := false
var maximum_thrust := 0.0
var maximum_drag := 0.0
var initial_profile: Dictionary = {}

func elapsed() -> float:
	return float(Time.get_ticks_usec()-started_usec)/1000000.0

func xy(value: Vector2) -> Array:
	return [value.x,value.y]

func until(predicate: Callable,label: String,timeout_ms: int = 20000) -> bool:
	var remaining := int(MAX_WALL_SECONDS*1000.0)-int((Time.get_ticks_usec()-started_usec)/1000)
	return await super.until(predicate,label,mini(timeout_ms,maxi(1,remaining)))

func write_checkpoint() -> void:
	var path := OS.get_environment("PIXELFLYERS_WORKBENCH_EVIDENCE")
	if path.is_empty(): return
	var file := FileAccess.open(path+".partial",FileAccess.WRITE)
	if file!=null:
		file.store_string(JSON.stringify({"complete":false,"checks":checks,"failures":failures,
			"stages":stages,"diagnostics":diagnostics,"contact_witness":contact_witness,
			"events":pilot_events,"trace":encounter_trace,"wall_seconds":elapsed()},"\t",true,true))
		file.close()

func pilot_key(code: Key,down: bool) -> void:
	key(code,down)
	pilot_events.append({"seconds":elapsed(),"key":OS.get_keycode_string(code),"pressed":down,
		"physical_tick":host.physical_actor_session.tick if is_instance_valid(host) and host.physical_actor_session!=null else -1})

func thrust(down: bool) -> void:
	if down==thrust_held: return
	thrust_held = down
	pilot_key(KEY_W,down)

func body_sample(body: RigidBody2D,other: RigidBody2D) -> Dictionary:
	var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
	var velocity: Vector2 = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var omega: float = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
	if not check(pose.origin.is_finite() and velocity.is_finite() and is_finite(omega),"finite actual actor motion"): return {}
	var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(body.get_rid())
	if not check(direct!=null,"actual Rapier contact state available"): return {}
	var pair_contacts: Array = []
	for index: int in direct.get_contact_count():
		if direct.get_contact_collider(index)==other.get_rid():
			pair_contacts.append({"other_rid":other.get_rid().get_id(),
				"impulse":xy(direct.get_contact_impulse(index)),
				"point":xy(direct.get_contact_local_position(index))})
	return {"position":xy(pose.origin),"velocity":xy(velocity),"angle":pose.get_rotation(),
		"angular_velocity":omega,"mass":body.mass,"rid":body.get_rid().get_id(),"pair_contacts":pair_contacts}

func sample() -> Dictionary:
	if not check(ready() and is_instance_valid(aircraft_body) and is_instance_valid(barrel_body),"both actual actors remain owned"): return {}
	if not check(host._physical_epoch==operation_epoch and host.physical_actor_session.get_instance_id()==operation_session,
		"one unchanged physical owner through the encounter"): return {}
	if not check(not host.simulation_worker.has_failed() and host._workbench_frame_error.is_empty(),"native and presentation owners remain healthy"): return {}
	var aircraft := body_sample(aircraft_body,barrel_body)
	var barrel := body_sample(barrel_body,aircraft_body)
	if aircraft.is_empty() or barrel.is_empty(): return {}
	var snapshot: Dictionary = ui.pixelflyers_snapshot()
	var forces: Dictionary = snapshot.observation.get("pixelflyers",{}).get("forces",{})
	var applied_thrust: Vector2 = forces.get("thrust",Vector2.ZERO)
	var applied_drag: Vector2 = forces.get("drag",Vector2.ZERO)
	if not check(bool(forces.get("valid",false)) and applied_thrust.is_finite() and applied_drag.is_finite(),"actual stock aerodynamic force receipt is finite"): return {}
	if not check(applied_thrust.length()<=float(initial_profile.max_thrust)*1.00001
		and Vector2(forces.get("assistance_force",Vector2.ZERO)).length()<0.000001
		and is_equal_approx(float(forces.get("gravity_multiplier",0.0)),1.0),"bounded manual thrust and ordinary gravity remain enabled"): return {}
	maximum_thrust = maxf(maximum_thrust,applied_thrust.length())
	maximum_drag = maxf(maximum_drag,applied_drag.length())
	var row := {"physical_tick":host.physical_actor_session.tick,"native_tick":snapshot.native_tick,
		"seconds":elapsed(),"aircraft":aircraft,"barrel":barrel,"thrust":xy(applied_thrust),
		"drag":xy(applied_drag),"key_w":thrust_held}
	encounter_trace.append(row)
	if encounter_trace.size()%60==0: write_checkpoint()
	return row

func next_sample() -> Dictionary:
	var tick: int = host.physical_actor_session.tick
	var deadline := Time.get_ticks_msec()+5000
	while host.physical_actor_session.tick==tick and Time.get_ticks_msec()<deadline and elapsed()<MAX_WALL_SECONDS:
		await process_frame
	if not check(host.physical_actor_session.tick>tick,"completed physical step advances within bound"): return {}
	return sample()

func install_encounter() -> bool:
	if not await pause(): return false
	var candidate := Setup.fresh(PackedInt32Array(ui.applied.liquid_policy),Vector2i(512,512))
	candidate.edits = [[64,448,384,16,Setup.WALL]]
	candidate.actors = [Setup.instance("pxf_wisp",1,Vector2(256,300)),Setup.instance(Setup.BARREL,2,Vector2(256,244))]
	candidate.actors[0].pixelflyers.atmosphere = Atmosphere.default_config()
	candidate.selected = 1
	candidate.next_id = 3
	var old_epoch: int = host._physical_epoch
	if not check(ui.apply(candidate),"author ordinary Wisp and selectable passive barrel"): return false
	if not await until(func() -> bool: return ready() and host._physical_epoch>old_epoch and host.world_extent==Vector2i(512,512),"install shared actor encounter",30000): return false
	var bodies: Array = host.physical_actor_session.bodies()
	if not check(bodies.size()==2 and ui.pilot_id()==1,"two ordinary rigid actors with Wisp selected"): return false
	aircraft_body = bodies[0]
	barrel_body = bodies[1]
	operation_epoch = host._physical_epoch
	operation_session = host.physical_actor_session.get_instance_id()
	initial_profile = ui.pixelflyers_snapshot().state.flight.duplicate(true)
	if not check(float(initial_profile.gravity)>0.0 and float(initial_profile.aero_scale)>0.0 and float(initial_profile.max_thrust)>0.0,
		"stock gravity aerodynamic scale and propulsion are positive"): return false
	check(ui.pixelflyers_snapshot().state.assistance=="manual","stock manual aircraft controls")
	stages.append({"stage":"authored_encounter","aircraft":"pxf_wisp","other_actor":Setup.BARREL,
		"spawns":[[256,300],[256,244]],"profile":initial_profile,"epoch":operation_epoch,
		"scope":"Only initial placement authored. Default impact erosion remains disabled; this is contact and finite continuation, not a structural-damage or controlled-recovery claim."})
	return failures.is_empty()

func encounter() -> bool:
	release_keys()
	var focused: Control = root.gui_get_focus_owner()
	if focused!=null: focused.release_focus()
	if host.paused:
		pilot_key(KEY_P,true)
		pilot_key(KEY_P,false)
	var start: int = host.physical_actor_session.tick
	if not await until(func() -> bool: return ready() and not host.paused and host.physical_actor_session.tick>=start+3 and not host._actor_input_rearm,
		"ordinary P resumes and neutral input rearms"): return false
	var previous := sample()
	if previous.is_empty(): return false
	thrust(true)
	for step: int in 240:
		var row := await next_sample()
		if row.is_empty(): return false
		var contacts: Array = row.aircraft.pair_contacts+row.barrel.pair_contacts
		if not contacts.is_empty():
			var maximum_impulse := 0.0
			for contact: Dictionary in contacts:
				maximum_impulse = maxf(maximum_impulse,Vector2(contact.impulse[0],contact.impulse[1]).length())
			# Rapier can report a speculative contact before its solver applies
			# any impulse. Keep that row, but await an actual resolved collision.
			if maximum_impulse<=0.0:
				previous = row
				continue
			contact_witness = {"before":previous,"contact":row,"maximum_reported_impulse":maximum_impulse}
			thrust(false)
			if not check(maximum_impulse>0.0,"actual aircraft-barrel pair contact carries nonzero solver impulse"): return false
			var first_tick: int = row.physical_tick
			for continuation: int in 90:
				row = await next_sample()
				if row.is_empty(): return false
			contact_witness["continued"] = row
			contact_witness["continued_steps"] = int(row.physical_tick)-first_tick
			check(maximum_thrust>0.0 and maximum_drag>0.0,"ordinary W and actual relative-airflow drag acted during encounter")
			check(int(row.native_tick)>int(contact_witness.contact.native_tick),"native worker continues alongside the two rigid actors")
			return failures.is_empty()
		previous = row
	return check(false,"ordinary Wisp and barrel did not produce observed pair contact")

func run() -> void:
	started_usec = Time.get_ticks_usec()
	native_sha256_start = FileAccess.get_sha256(native_path())
	root.size = Vector2i(1280,720)
	root.gui_embed_subwindows = true
	if await launcher() and await install_encounter(): await encounter()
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
		check(not is_instance_id_valid(owner_id) and not worker._thread.is_started(),"ordinary teardown joins worker and retires both actors")
	var result := {"schema":"pixelflyers-post976-rigid-actor-contact-v1","complete":true,"passed":failures.is_empty(),
		"checks":checks,"failures":failures,"source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"native_sha256_start":native_sha256_start,"native_sha256":FileAccess.get_sha256(native_path()),
		"context":{"version":Engine.get_version_info(),"display":DisplayServer.get_name(),"os":OS.get_name()},
		"wall_seconds":elapsed(),"stages":stages,"diagnostics":diagnostics,"contact_witness":contact_witness,
		"maximum_thrust":maximum_thrust,"maximum_drag":maximum_drag,"events":pilot_events,"trace":encounter_trace,
		"scope":"Actual Main/native/Rapier Wisp and ordinary passive barrel; stock gravity/aerodynamics, ordinary P/W keys, measured actor-pair contact and finite continuation. No in-flight body-state writes. No structural-damage or controlled post-collision recovery claim."}
	var path := OS.get_environment("PIXELFLYERS_WORKBENCH_EVIDENCE")
	if not path.is_empty():
		var file := FileAccess.open(path,FileAccess.WRITE)
		if file!=null:
			file.store_string(JSON.stringify(result,"\t",true,true))
			file.close()
	print(TERMINAL+JSON.stringify(result,"",true,true))
	quit(0 if failures.is_empty() else 1)
