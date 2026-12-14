extends SceneTree

# Real aircraft rig + Rapier + native cellular payload owner. Tests the copied
# ownership boundary while a body is rotating. This does not claim continuous
# fluid momentum: the established whole-cell World transfer begins at rest.
const Aircraft = preload("res://scripts/pixelflyers/catalogue.gd")
const Rig = preload("res://scripts/pixelflyers/aircraft_rig.gd")
const PayloadOwner = preload("res://scripts/pixelflyers/payload_owner.gd")
const Atmosphere = preload("res://scripts/pixelflyers/atmosphere.gd")
const Structure = preload("res://scripts/pixelflyers/aircraft_structure.gd")
const DT := 1.0 / 60.0
var failures: Array[String] = []
var checks := 0
var records: Array = []
var scene_owner: Node2D

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		failures.append(label)
		push_error("PIXELFLYERS_FLIGHT_MASS: "+label)
	return value

func observe(body: RigidBody2D) -> Dictionary:
	var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
	return {"position":pose.origin,"angle":pose.get_rotation(),
		"velocity":PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
		"omega":PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY),
		"mass":body.mass,"inertia":body.inertia,"com":body.center_of_mass}

func inverse_dynamics(body: RigidBody2D, label: String) -> Dictionary:
	# Inspect reported inverses and independently exercise actual Rapier impulses.
	# Equal opposite physical probes restore momentum without a velocity write
	# or an intervening simulation step. The production rig must synchronize.
	var before := observe(body)
	var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(body.get_rid())
	if not check(direct!=null,"live direct physical state "+label): return {}
	var inverse_mass: float = direct.inverse_mass
	var inverse_inertia: float = direct.inverse_inertia
	check(inverse_mass>0.0 and absf(inverse_mass*float(before.mass)-1.0)<0.00001,
		"reported inverse mass current before first physical probe "+label)
	check(inverse_inertia>0.0 and absf(inverse_inertia*float(before.inertia)-1.0)<0.00001,
		"reported inverse inertia current before first physical probe "+label)
	var impulse := Vector2(0.5,-0.25)
	var torque_impulse: float = 0.125 * float(before.inertia)
	PhysicsServer2D.body_apply_central_impulse(body.get_rid(),impulse)
	PhysicsServer2D.body_apply_torque_impulse(body.get_rid(),torque_impulse)
	var after := observe(body)
	var expected_velocity: Vector2 = Vector2(before.velocity)+impulse/float(before.mass)
	var expected_omega: float = float(before.omega)+torque_impulse/float(before.inertia)
	var velocity_error: float = Vector2(after.velocity).distance_to(expected_velocity)
	var angular_error: float = absf(float(after.omega)-expected_omega)
	check(velocity_error<0.0001,"actual first physical delta v equals J/current mass "+label)
	check(angular_error<0.0001,"actual first physical delta omega equals torque/current inertia "+label)
	PhysicsServer2D.body_apply_central_impulse(body.get_rid(),-impulse)
	PhysicsServer2D.body_apply_torque_impulse(body.get_rid(),-torque_impulse)
	var restored := observe(body)
	check(Vector2(restored.velocity).distance_to(Vector2(before.velocity))<0.0001
		and absf(float(restored.omega)-float(before.omega))<0.0001,
		"opposite physical probe restores motion without stepping "+label)
	check(Vector2(restored.position)==Vector2(before.position) and float(restored.angle)==float(before.angle)
		and Vector2(restored.com)==Vector2(before.com) and float(restored.mass)==float(before.mass)
		and float(restored.inertia)==float(before.inertia),"physical probes preserve pose and authored material properties "+label)
	return {"label":label,"godot_reported_inverse_mass":inverse_mass,
		"godot_reported_inverse_inertia":inverse_inertia,"before":before,"after":after,"restored":restored,
		"impulse":impulse,"torque_impulse":torque_impulse,"expected_velocity":expected_velocity,
		"expected_omega":expected_omega,"velocity_error":velocity_error,"angular_velocity_error":angular_error}

func point_velocity(state: Dictionary, local_point: Vector2) -> Vector2:
	var radius: Vector2 = (local_point-Vector2(state.com)).rotated(float(state.angle))
	return Vector2(state.velocity)+Vector2(-radius.y,radius.x)*float(state.omega)

func create_rig(model: String, state: Dictionary = {}) -> Node2D:
	if state.is_empty(): state = Aircraft.initial_state(model)
	var rig := Rig.new()
	scene_owner.add_child(rig)
	if not check(rig.configure(Aircraft.definition(model,state),Vector2(96,96),0,1)==OK,
		"actual aircraft owner configures "+model):
		rig.free()
		return null
	records.append({"label":"initial_inverse_dynamics","model":model,
		"measurement":inverse_dynamics(rig.bodies()[0],"initial "+model)})
	return rig

func physics_step(rig: Node2D, controls: Dictionary) -> Dictionary:
	rig.advance({"pixelflyers":controls},DT,true)
	check(str(rig.fault).is_empty(),"live rig force calculation stays valid")
	ClassDB.class_call_static(&"RapierPhysicsServer2D",&"space_step",scene_owner.get_world_2d().space,DT)
	ClassDB.class_call_static(&"RapierPhysicsServer2D",&"space_flush_queries",scene_owner.get_world_2d().space)
	rig.complete_step()
	var state := observe(rig.bodies()[0])
	check(Vector2(state.position).is_finite() and Vector2(state.velocity).is_finite()
		and is_finite(float(state.omega)),"finite physical aircraft after transfer/forcefield step")
	return state

func sample(rig: Node2D, serial: int, controls: Dictionary) -> Dictionary:
	# Real runtime intent, with the same sample serial representation as the
	# Workbench bridge. The body's current Rapier state supplies every pose field.
	rig.advance({"pixelflyers":controls},DT,true)
	rig.complete_step()
	var state := observe(rig.bodies()[0])
	var com: Vector2 = Vector2(state.position)+Vector2(state.com).rotated(float(state.angle))
	return {"session":1,"epoch":1,
		"states":PackedFloat64Array([1,state.position.x,state.position.y,state.angle,48,24,
			state.velocity.x,state.velocity.y,state.omega,state.mass,serial,state.inertia,
			com.x,com.y,0.4,DT,1]),
		"bodies":[{"instance_id":1,"actor_instance_id":1,"generation":1}],
		"pixelflyers":[rig.payload_intent(1,1,true)]}

func transfer_transition(rig: Node2D, owner: RefCounted, world: Object, serial: int,
		controls: Dictionary, label: String) -> Dictionary:
	var body: RigidBody2D = rig.bodies()[0]
	var before := observe(body)
	var supplied := sample(rig,serial,controls)
	var packet: Dictionary = owner.consume(world,Vector2i(512,512),supplied,true)
	if not check(packet.actors.size()==1,"native payload owner receipt "+label): return {}
	var receipt: Dictionary = packet.actors[0]
	check(bool(receipt.telemetry.ledger_closed),"native whole-cell ledger closes "+label)
	var accepted: bool = rig.accept_payload(receipt,int(packet.sample))
	check(accepted,"current receipt accepted across counter boundary "+label)
	var after := observe(body)
	check(Vector2(before.position).distance_to(after.position)<0.00001
		and absf(float(before.angle)-float(after.angle))<0.00001,"mass update preserves body origin/orientation "+label)
	check(absf(float(before.omega)-float(after.omega))<0.00001,"mass update preserves angular velocity "+label)
	var maximum_error := 0.0
	for point: Vector2 in [Vector2.ZERO,Vector2(-20,-2),Vector2(18,1),Vector2(0,18)]:
		maximum_error = maxf(maximum_error,point_velocity(before,point).distance_to(point_velocity(after,point)))
	check(maximum_error<0.0001,"rotating material-point velocity stays continuous "+label)
	check(is_equal_approx(float(PhysicsServer2D.body_get_param(body.get_rid(),PhysicsServer2D.BODY_PARAM_MASS)),float(after.mass)),
		"reported server mass matches accepted material mass "+label)
	check(is_equal_approx(float(PhysicsServer2D.body_get_param(body.get_rid(),PhysicsServer2D.BODY_PARAM_INERTIA)),float(after.inertia)),
		"reported server inertia matches accepted material inertia "+label)
	check(rig.capture_aircraft_state().payload==receipt.state,"main aircraft and native inventory agree "+label)
	var stable: Dictionary = rig.capture_aircraft_state()
	check(not rig.accept_payload(receipt,int(packet.sample)),"repeated receipt is idempotently refused "+label)
	check(rig.capture_aircraft_state()==stable and observe(body)==after,"repeated receipt cannot change state/motion "+label)
	var record := {"label":label,"sample":serial,"accepted":accepted,"before":before,"after":after,
		"point_velocity_error":maximum_error,"payload":receipt.telemetry,"outcomes":packet.outcomes,
		"inverse_dynamics":inverse_dynamics(body,"accepted payload "+label)}
	records.append(record)
	return packet

func live_cargo_and_wrap() -> void:
	var rig := create_rig("pxf_nimbus")
	if rig==null: return
	var body: RigidBody2D = rig.bodies()[0]
	PhysicsServer2D.body_set_state(body.get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY,1.3)
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	if not check(world.diagnostic_reset({"extent":Vector2i(512,512),"workers":1}),"actual native cellular World configures"):
		rig.free()
		return
	world.set_simulation_window_enabled(false)
	var owner := PayloadOwner.new()
	var initial_mass: float = body.mass
	var first := transfer_transition(rig,owner,world,999998,{"dispense":true},"before_wrap")
	if first.is_empty():
		rig.free()
		return
	check(int(first.actors[0].telemetry.released)==4,"first actual outlet releases four native Water cells")
	check(is_equal_approx(initial_mass-body.mass,0.032),"four released Water cells remove their physical aircraft mass")
	# Actual physical motion carries the aperture away from its previous cells.
	physics_step(rig,{"thrust":0.3})
	var second := transfer_transition(rig,owner,world,999999,{"dispense":true},"last_sample")
	physics_step(rig,{"thrust":0.3})
	var wrapped := transfer_transition(rig,owner,world,0,{"dispense":true},"wrapped_zero")
	check(int(wrapped.actors[0].telemetry.released)>int(second.actors[0].telemetry.released),
		"worker owns a real new material transfer after serial wrap")
	physics_step(rig,{"thrust":0.3})
	transfer_transition(rig,owner,world,1,{"dispense":true},"wrapped_one")
	# Old packets from before the wrap cannot restore mass or old cargo stock.
	var preserved: Dictionary = rig.capture_aircraft_state()
	check(not rig.accept_payload(first.actors[0],999998),"retired pre-wrap receipt cannot resurrect cargo")
	check(rig.capture_aircraft_state()==preserved,"retired pre-wrap receipt preserves current state")
	# Collection uses the last actual release aperture without moving the body.
	var collected := transfer_transition(rig,owner,world,2,{"collect":true},"native_recollection")
	check(int(collected.actors[0].telemetry.collected)>0,"native Water collection adds actual cargo")
	check(float(records[-1].after.mass)>float(records[-1].before.mass),"collected Water increases actual body mass")
	var before_stale: Dictionary = rig.capture_aircraft_state()
	for invalid_sample: int in [-1,1000000,1000001,1,2,500002,500003]:
		check(not rig.accept_payload(collected.actors[0],invalid_sample),
			"out-of-range, duplicate, stale or half-window-ambiguous receipt refused: "+str(invalid_sample))
	check(rig.capture_aircraft_state()==before_stale,"all serial refusals preserve material state")
	var bad: Dictionary = collected.actors[0].duplicate(true)
	bad.state.stock += 1
	var before_bad: Dictionary = rig.capture_aircraft_state()
	check(not rig.accept_payload(bad,3) and rig.capture_aircraft_state()==before_bad,
		"invalid material ledger is refused before physical mutation")
	# Use the same atmosphere and force functions as production, with dynamic
	# mass now supplied by actual transfer. The physical velocity is never reset.
	for weather: String in ["clear","crosswind","thermals","storm","shear"]:
		check(rig.atmosphere.configure(Atmosphere.preset(weather,Vector2(512,512))),"actual field configures "+weather)
		var start: Dictionary = observe(body)
		for tick: int in range(120):
			physics_step(rig,{"thrust":0.3,"brace":true,"unweight":tick>=40 and tick<80})
		var end := observe(body)
		records.append({"label":"cargo_and_field","weather":weather,"steps":120,"before":start,"after":end,
			"forces":rig._flight_forces.duplicate(true),"atmosphere":rig._air_sample.duplicate(true)})
	rig.free()

func acknowledgement_mix() -> void:
	var state := Aircraft.initial_state("pxf_icarus")
	var structure := Structure.new()
	check(bool(structure.restore(state.structure).get("accepted",false)),"mixed ACK fixture restores authoritative material")
	var removal: Dictionary = structure.remove_rect(Rect2i(24,8,2,1))
	if not check(removal.accepted and removal.changed_cells==2,"mixed ACK fixture removes two actual wing cells"): return
	state.structure = structure.export_state()
	var rig := create_rig("pxf_icarus",state)
	if rig==null: return
	var body: RigidBody2D = rig.bodies()[0]
	var mass: float = body.mass
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	check(world.diagnostic_reset({"extent":Vector2i(512,512),"workers":1}),"mixed ACK actual native World")
	world.set_simulation_window_enabled(false)
	var worker := PayloadOwner.new()
	# Split a copied two-parcel publication into bounded delivery batches. The
	# second publication repeats the first, already settled parcel together with
	# the second still-owned parcel; both writes/receipts come from native World.
	var original := sample(rig,50,{})
	check(original.pixelflyers[0].debris.size()==2,"actual rig publishes two immutable removed-material parcels")
	var first: Dictionary = original.duplicate(true)
	first.pixelflyers[0].debris.resize(1)
	var receipt_a: Dictionary = worker.consume(world,Vector2i(512,512),first,false)
	check(receipt_a.actors[0].debris_accepted.size()==1,"paused worker settles first actual parcel")
	check(rig.accept_payload(receipt_a.actors[0],50),"main accepts first ownership acknowledgement")
	check(rig.structure.pending_parcels(8).size()==1,"one actual parcel remains owned by aircraft")
	var mixed: Dictionary = original.duplicate(true)
	mixed.states[10] = 51
	var receipt_b: Dictionary = worker.consume(world,Vector2i(512,512),mixed,false)
	check(receipt_b.actors[0].debris_accepted.size()==2,"worker repeats settled and newly accepted parcel identities")
	check(rig.accept_payload(receipt_b.actors[0],51),"mixed previous/new ACK is admitted")
	var after: Dictionary = rig.structure.snapshot()
	check(after.pending_material_cells==0 and after.released_material_cells==2,
		"mixed ACK settles new parcel without re-settling old parcel")
	check(absf(float(after.mass_balance_error))<0.000001 and after.cell_balance_error==0,
		"native structural ownership ledgers close after mixed ACK")
	check(is_equal_approx(body.mass,mass),"settling already detached material cannot remove aircraft mass twice")
	var verified := 0
	for parcel: Dictionary in original.pixelflyers[0].debris:
		var cell := Vector2i(Vector2(parcel.point).floor())
		if world.stored_material_at(cell.x,cell.y)==parcel.material: verified += 1
	check(verified==2,"both acknowledged original materials exist in actual native World cells")
	# A later copied receipt can repeat the settled IDs. No unowned IDs are sent
	# to the native owner's atomic acknowledgement operation.
	check(rig.accept_payload(receipt_b.actors[0],52),"later repeated parcel receipt remains safe")
	var repeated: Dictionary = rig.structure.snapshot()
	check(repeated.pending_material_cells==0 and repeated.released_material_cells==2
		and is_equal_approx(float(repeated.released_material_mass),float(after.released_material_mass)),
		"later repeated parcel receipt cannot duplicate ownership transfer")
	records.append({"label":"mixed_material_acknowledgement","first":receipt_a,"mixed":receipt_b,
		"remaining_pending":after.pending_material_cells,"released_cells":after.released_material_cells,
		"released_mass":after.released_material_mass,"world_verified_cells":verified,"unchanged_aircraft_mass":mass})
	rig.free()

func resource_and_cancellation() -> void:
	var state := Aircraft.initial_state("pxf_wisp")
	state.unlimited_energy = false
	state.energy = 0.01
	state.assistance = "hover"
	var rig := create_rig("pxf_wisp",state)
	if rig==null: return
	var first: Dictionary = rig.capture_aircraft_state()
	physics_step(rig,{})
	var after_one: Dictionary = rig.capture_aircraft_state()
	check(float(after_one.energy)<float(first.energy),"assistance-only hover consumes the shared energy resource")
	for tick: int in range(120): physics_step(rig,{})
	var exhausted: Dictionary = rig.capture_aircraft_state()
	check(float(exhausted.energy)==0.0,"bounded energy reaches zero")
	check(Vector2(rig._flight_forces.thrust).is_zero_approx() and Vector2(rig._flight_forces.assistance_force).is_zero_approx(),
		"exhaustion disables both manual and assisted propulsion")
	rig.advance({"pixelflyers":{"pump":true,"boost":true,"thrust":1.0}},DT,true)
	rig.cancel()
	check(rig._held.is_empty(),"cancel clears all held aircraft controls")
	var body: RigidBody2D = rig.bodies()[0]
	check(PhysicsServer2D.body_get_constant_force(body.get_rid()).is_zero_approx()
		and is_zero_approx(PhysicsServer2D.body_get_constant_torque(body.get_rid())),"cancel clears sustained Rapier force and torque")
	rig.advance({"pixelflyers":{"pump":true,"unweight":true,"thrust":1.0}},DT,false)
	check(is_equal_approx(float(rig._flight_forces.gravity_multiplier),1.0),"expired control lease restores ordinary effective gravity")
	check(Vector2(rig._flight_forces.thrust).is_zero_approx() and rig._held.is_empty(),"expired control lease cannot retain propulsion input")
	rig.complete_step()
	records.append({"label":"limited_energy_and_cancel","energy_before":first.energy,"energy_after_one":after_one.energy,
		"energy_exhausted":exhausted.energy,"passive_forces":rig._flight_forces.duplicate(true)})
	rig.free()

func json_value(value: Variant) -> Variant:
	if value is Vector2 or value is Vector2i: return [float(value.x),float(value.y)]
	if value is Dictionary:
		var result := {}
		for key: Variant in value: result[str(key)] = json_value(value[key])
		return result
	if value is Array:
		var result: Array = []
		for item: Variant in value: result.append(json_value(item))
		return result
	return value

func run() -> void:
	if not ClassDB.class_exists("CyberNativeCellWorld") or not ClassDB.class_exists("RapierPhysicsServer2D"):
		push_error("Actual native cellular World and pinned Rapier runtime required")
		quit(2)
		return
	scene_owner = Node2D.new()
	root.add_child(scene_owner)
	PhysicsServer2D.space_set_active(scene_owner.get_world_2d().space,false)
	var started := Time.get_ticks_usec()
	live_cargo_and_wrap()
	await process_frame
	acknowledgement_mix()
	await process_frame
	resource_and_cancellation()
	scene_owner.free()
	var report := {"suite":"pixelflyers_live_flight_mass","engine":Engine.get_version_info().string,
		"checks":checks,"failures":failures,"passed":failures.is_empty(),"wall_seconds":float(Time.get_ticks_usec()-started)/1000000.0,
		"scope":"actual AircraftRig, native cellular World/PayloadOwner, and Rapier; no rendered Workbench or World/body contact",
		"momentum_scope":"remaining rigid material point velocity continuous; whole-cell World transfer starts at rest",
		"records":records,"sources":{}}
	for path: String in ["res://scripts/pixelflyers/aircraft_rig.gd","res://scripts/pixelflyers/aircraft_structure.gd",
		"res://scripts/pixelflyers/flight_model.gd","res://scripts/pixelflyers/payload_owner.gd","res://scripts/pixelflyers/payload.gd",
		"res://scripts/pixelflyers/mass_properties_sync.gd","res://tests/pixelflyers/test_flight_mass_transition.gd"]:
		report.sources[path] = FileAccess.get_sha256(path)
	report = json_value(report)
	var path := OS.get_environment("PIXELFLYERS_FLIGHT_REPORT")
	if not path.is_empty():
		var file := FileAccess.open(path,FileAccess.WRITE)
		if file!=null: file.store_string(JSON.stringify(report,"\t"))
	print("PIXELFLYERS_FLIGHT_MASS_REPORT="+JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
