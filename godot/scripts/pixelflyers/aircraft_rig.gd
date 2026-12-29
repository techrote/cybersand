extends "res://scripts/physical_actor_rig.gd"

# Main-thread aircraft owner. Native structure owns local material; the existing
# cellular worker owns World transfer. Only acknowledged copied payload state
# can change physical mass. Structural edits rebuild at Workbench's safe boundary.
const Aircraft = preload("res://scripts/pixelflyers/catalogue.gd")
const Structure = preload("res://scripts/pixelflyers/aircraft_structure.gd")
const Aero = preload("res://scripts/pixelflyers/flight_model.gd")
const Air = preload("res://scripts/pixelflyers/atmosphere.gd")
const Cargo = preload("res://scripts/pixelflyers/payload.gd")
const MassSync = preload("res://scripts/pixelflyers/mass_properties_sync.gd")
var structure = Structure.new()
var flight = Aero.new()
var atmosphere = Air.new()
var _aircraft_state: Dictionary = {}
var _flight_forces: Dictionary = {}
var _air_sample: Dictionary = {}
var _held: Dictionary = {}
var _cargo_receipt: Dictionary = {}
var _last_payload_sample := -1
var _mass_revision := 0
var _last_velocity := Vector2.ZERO
var _acceleration := Vector2.ZERO
var _last_dt := 1.0/60.0
var _contact_cursor := 0
var _last_contacts_sample := -1
var _environment_contacts: Array = []
var _weather_sampler := Callable()
var _impact_contacts: Array = []
var _last_impact_tick := -120

func configure(definition: Dictionary, origin: Vector2, slot: int = 0, incarnation: int = 1,
		_review_fleet_index: int = -1, _review_options: Dictionary = {},
		_workbench_physical: bool = false, starting_angle: float = 0.0) -> Error:
	if configured: return ERR_ALREADY_IN_USE
	if not is_inside_tree() or not origin.is_finite() or slot<0 or slot>=SandboxCapacity.MAX_ACTORS or incarnation<1 or not is_finite(starting_angle): return ERR_INVALID_PARAMETER
	var id := str(definition.get("id",""))
	var state: Variant = definition.get("pixelflyers",{})
	fault = Aircraft.validate_state(state,id)
	if not fault.is_empty(): return ERR_INVALID_DATA
	if definition != Aircraft.definition(id,state):
		fault = "Aircraft geometry must match native material state."
		return ERR_INVALID_DATA
	if not bool(structure.restore(state.structure).get("accepted",false)) or not flight.configure(state.flight) or not atmosphere.configure(state.atmosphere): return ERR_INVALID_DATA
	if state.has("actuators") and not flight.restore_continuation(state.actuators): return ERR_INVALID_DATA
	var project_gravity: float = float(ProjectSettings.get_setting("physics/2d/default_gravity",980.0))
	if project_gravity <= 0.0 or not is_finite(project_gravity) or ProjectSettings.get_setting("physics/2d/default_gravity_vector",Vector2.DOWN) != Vector2.DOWN: return ERR_INVALID_DATA
	_definition = definition.duplicate(true)
	_profile = _definition.profile
	_part_defs = _definition.parts
	_aircraft_state = state.duplicate(true)
	rig_id = StringName(id)
	actor_slot = slot
	epoch = incarnation
	_gravity = float(state.flight.gravity)
	var part: Dictionary = _part_defs[0]
	var body := RigidBody2D.new()
	body.name = "MaterialAircraft"
	body.position = to_local(origin)
	body.rotation = starting_angle
	body.mass = float(part.mass)
	body.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
	body.center_of_mass = part.center_of_mass
	body.inertia = float(part.inertia)
	body.gravity_scale = _gravity/project_gravity
	body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.linear_damp = 0.0
	body.angular_damp = 0.0
	body.max_contacts_reported = MAX_CONTACTS_PER_PART
	body.contact_monitor = true
	body.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	body.collision_layer = TERRAIN_MASK
	body.collision_mask = TERRAIN_MASK
	var contact := PhysicsMaterial.new()
	contact.friction = float(part.friction)
	contact.bounce = float(part.bounce)
	body.physics_material_override = contact
	for rect: Dictionary in part.collision_rects:
		var shape := RectangleShape2D.new()
		shape.size = rect.size
		var collider := CollisionShape2D.new()
		collider.shape = shape
		collider.position = rect.center
		body.add_child(collider)
	add_child(body)
	if not MassSync.synchronize(body):
		fault = "Pinned Rapier mass properties could not synchronize."
		body.free()
		return ERR_INVALID_DATA
	body.linear_velocity = Vector2(float(definition.get("initial_speed",0.0)),0.0).rotated(starting_angle)
	# This owner has just created the body. Pinned Rapier can report it
	# sleeping even after a nonzero launch velocity is authored; acquiring the
	# current shared bridge correctly preserves that flag and clears motion.
	# Activate creation explicitly so gravity-only flight can begin. Existing
	# shared bodies and their intentional sleeping states are untouched.
	PhysicsServer2D.body_set_state(body.get_rid(),PhysicsServer2D.BODY_STATE_SLEEPING,false)
	_parts.append(body)
	_sizes.append(part.size)
	_inertias.append(body.inertia)
	_exclusions.append(body.get_rid())
	_total_mass = body.mass
	_assembly_inertia = body.inertia
	_transforms.resize(1)
	_velocities.resize(1)
	_angular_velocities.resize(1)
	configured = true
	fault = ""
	refresh_observation()
	_last_velocity = _velocities[0]
	return OK

func advance(action: Dictionary, delta: float, allowed: bool = true) -> void:
	if not configured or not fault.is_empty(): return
	if not is_finite(delta) or delta<=0.0 or delta>MAX_DELTA:
		cancel()
		return
	_refresh_states()
	if not fault.is_empty(): return
	_action = action.duplicate(true) if allowed else {}
	_held = action.get("pixelflyers",{}).duplicate(true) if allowed else {}
	if not Aircraft.input_valid(_held):
		cancel()
		return
	var controls := _held.duplicate(true)
	controls.erase("dispense")
	controls.erase("collect")
	controls["trim"] = clampf(float(_aircraft_state.trim)+float(controls.get("trim",0.0)),-1.0,1.0)
	controls["flaps"] = bool(_aircraft_state.flaps) or bool(controls.get("flaps",false))
	controls["airbrake"] = bool(_aircraft_state.airbrake) or bool(controls.get("airbrake",false))
	controls["glide"] = bool(_aircraft_state.glide) or bool(controls.get("glide",false))
	controls["assistance"] = str(_aircraft_state.assistance) if allowed else "manual"
	controls["powered"] = bool(_aircraft_state.unlimited_energy) or float(_aircraft_state.energy)>0.0
	var body: RigidBody2D = _parts[0]
	var motion := {"position":_transforms[0].origin,"velocity":_velocities[0],"angle":_transforms[0].get_rotation(),"angular_velocity":_angular_velocities[0],"mass":body.mass,"inertia":body.inertia,"center_of_mass":body.center_of_mass}
	var mechanical := structure.mechanical_state()
	var sampled: Dictionary = flight.advance_sampled(motion,controls,_sample_air,delta,mechanical)
	_air_sample = sampled.atmosphere
	_flight_forces = sampled.forces
	if not bool(_flight_forces.get("valid",false)):
		fault = "Flight rejected: " + str(_flight_forces.get("reason","invalid state"))
		cancel()
		return
	PhysicsServer2D.body_set_constant_force(body.get_rid(),_flight_forces.total_force)
	PhysicsServer2D.body_set_constant_torque(body.get_rid(),float(_flight_forces.total_torque))
	_last_impulse = Vector2(_flight_forces.total_force)*delta
	_last_torque_impulse = float(_flight_forces.total_torque)*delta
	_last_dt = delta
	if not bool(_aircraft_state.unlimited_energy):
		_aircraft_state.energy = maxf(0.0,float(_aircraft_state.energy)-(Vector2(_flight_forces.thrust).length()+Vector2(_flight_forces.assistance_force).length())*delta/5000.0)
	_aircraft_state.elapsed = float(_aircraft_state.elapsed)+delta
	_tick += 1
	_sense()
	_publish_with_structure(mechanical)

func bind_weather_sampler(sampler: Callable, configuration: Dictionary = {}) -> void:
	_weather_sampler = sampler
	if not configuration.is_empty() and atmosphere.configure(configuration):
		_aircraft_state.atmosphere = configuration.duplicate(true)

func _sample_air(point: Vector2) -> Dictionary:
	if _weather_sampler.is_valid():
		var value: Variant = _weather_sampler.call(point)
		return value.duplicate(true) if value is Dictionary else {"valid":false}
	# Standalone force/rig apparatus retains its explicit caller-owned clock.
	return atmosphere.sample(point,float(_aircraft_state.elapsed))

func complete_step() -> void:
	if _parts.is_empty(): return
	_capture_impacts()
	PhysicsServer2D.body_set_constant_force(_parts[0].get_rid(),Vector2.ZERO)
	PhysicsServer2D.body_set_constant_torque(_parts[0].get_rid(),0.0)
	var current: Vector2 = PhysicsServer2D.body_get_state(_parts[0].get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	_acceleration = (current-_last_velocity)/_last_dt
	_last_velocity = current

func _capture_impacts() -> void:
	if not bool(_aircraft_state.get("impact_damage",false)) or _tick-_last_impact_tick<12: return
	var body: RigidBody2D = _parts[0]
	var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(body.get_rid())
	if direct==null: return
	var strongest := 0.0
	var point := Vector2.ZERO
	for index: int in mini(direct.get_contact_count(),MAX_CONTACTS_PER_PART):
		var impulse: float = direct.get_contact_impulse(index).length()
		if impulse>strongest:
			strongest = impulse
			# Pinned Rapier exposes this point in world coordinates despite the
			# API name. The donor's actual contact witness qualifies conversion.
			point = direct.get_contact_local_position(index)
	var severity := strongest/maxf(body.mass,0.01)
	# Explicit game-scale impact erosion, not a universal fracture/fatigue law.
	# Normal ground support (~gravity/60) remains below this velocity budget.
	if severity<18.0 or not point.is_finite(): return
	var geometry := structure.snapshot()
	var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
	var local := (point-pose.origin).rotated(-pose.get_rotation())+Vector2(geometry.size)*0.5
	_impact_contacts = [{"cell":local,"impulse":strongest,"severity":severity,"revision":structure.revision(),
		"signature":str(geometry.signature),"tick":_tick,"world_point":point}]
	_last_impact_tick = _tick

func drain_impact_contacts() -> Array:
	var result := _impact_contacts
	_impact_contacts = []
	return result

func reseed_motion_observation() -> void:
	# Restoring velocity is a reconstruction event, not measured acceleration.
	if _parts.is_empty(): return
	_last_velocity = PhysicsServer2D.body_get_state(_parts[0].get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	_acceleration = Vector2.ZERO
	_publish_observation()

func cancel() -> void:
	_held.clear()
	var targets := flight.continuation_state()
	flight.cancel()
	# Cancelling held inputs clears active propulsion, while the configured
	# assistance target and boost cooldown remain semantic aircraft state.
	targets.thrust_level = 0.0
	targets.boost_remaining = 0.0
	flight.restore_continuation(targets)
	if not _parts.is_empty():
		PhysicsServer2D.body_set_constant_force(_parts[0].get_rid(),Vector2.ZERO)
		PhysicsServer2D.body_set_constant_torque(_parts[0].get_rid(),0.0)
	super.cancel()

func presentation_cue() -> Dictionary:
	var result := super.presentation_cue()
	var most := maxf(float(_aircraft_state.get("flight",{}).get("max_thrust",1.0)),0.001)
	result["thrust"] = clampf((Vector2(_flight_forces.get("thrust",Vector2.ZERO))+Vector2(_flight_forces.get("assistance_force",Vector2.ZERO))).length()/most,0.0,1.0)
	result["facing"] = 1.0
	return result

func _publish_observation() -> void:
	_publish_with_structure(structure.mechanical_state())

func _publish_with_structure(mechanical: Dictionary) -> void:
	# Advance has already copied the revision-bound value; no structural
	# mutation occurs during force application or the read-only sense pass.
	super._publish_observation()
	if _parts.is_empty(): return
	var body: RigidBody2D = _parts[0]
	_observation["pixelflyers"] = {"model":str(rig_id),"flight_model":str(_aircraft_state.get("flight",{}).get("model","")),"forces":_flight_forces.duplicate(true),"atmosphere":_air_sample.duplicate(true),"structure":mechanical,"payload":_aircraft_state.get("payload",{}).duplicate(true),"payload_receipt":_cargo_receipt.duplicate(true),"mass":body.mass,"inertia":body.inertia,"center_of_mass":body.center_of_mass,"acceleration":_acceleration,"ballast":float(_aircraft_state.get("ballast",0.0)),"energy":float(_aircraft_state.get("energy",100.0)),"unlimited_energy":bool(_aircraft_state.get("unlimited_energy",true)),"trim":float(_aircraft_state.get("trim",0.0)),"glide":bool(_aircraft_state.get("glide",false)),"elapsed":float(_aircraft_state.get("elapsed",0.0)),"mass_revision":_mass_revision,"held":_held.duplicate(true)}
	_observation.pixelflyers["leaking"] = _compartment_leaking(mechanical)
	_observation.pixelflyers["environment_damage"] = bool(_aircraft_state.get("environment_damage",false))
	_observation.pixelflyers["assistance"] = str(_aircraft_state.get("assistance","manual"))
	_observation.pixelflyers["installed_max_thrust"] = float(_aircraft_state.get("flight",{}).get("max_thrust",0.0))
	_observation.pixelflyers["airbrake"] = bool(_aircraft_state.get("airbrake",false)) or bool(_held.get("airbrake",false))
	_observation.pixelflyers["flaps"] = bool(_aircraft_state.get("flaps",false)) or bool(_held.get("flaps",false))

func capture_aircraft_state() -> Dictionary:
	var result := _aircraft_state.duplicate(true)
	result.structure = structure.export_state()
	result["actuators"] = flight.continuation_state()
	return result

func retune(state: Dictionary) -> String:
	if not configured or not fault.is_empty(): return "Reset the stopped aircraft before retuning."
	var error := Aircraft.validate_state(state,str(rig_id))
	if not error.is_empty(): return error
	var current := capture_aircraft_state()
	for key: String in current:
		if key not in ["flight","atmosphere","trim","flaps","airbrake","glide","assistance","unlimited_energy","environment_damage","actuators","impact_damage"] and current[key]!=state[key]:
			return "Physical or owned material state requires reconstruction: "+key
	if float(state.flight.gravity)!=float(current.flight.gravity): return "Base gravity requires reconstruction."
	var next_flight := Aero.new()
	var next_atmosphere := Air.new()
	if not next_flight.configure(state.flight) or not next_atmosphere.configure(state.atmosphere): return "Invalid live flight settings."
	if state.has("actuators") and not next_flight.restore_continuation(state.actuators): return "Invalid live actuator state."
	cancel()
	flight = next_flight
	atmosphere = next_atmosphere
	_aircraft_state = state.duplicate(true)
	_flight_forces = {}
	_air_sample = {}
	_definition = Aircraft.definition(str(rig_id),state)
	refresh_observation()
	return ""

func compartment_leaking() -> bool:
	if int(_aircraft_state.get("payload",{}).get("stock",0))<=0: return false
	return _compartment_leaking(structure.mechanical_state())

func _compartment_leaking(mechanical: Dictionary) -> bool:
	if int(_aircraft_state.get("payload",{}).get("stock",0))<=0: return false
	for compartment: Dictionary in mechanical.get("compartments",[]):
		if bool(compartment.get("breached",false)): return true
	return false

func drain_environment_contacts() -> Array:
	var result := _environment_contacts
	_environment_contacts = []
	return result

func payload_intent(instance_id: int, generation: int, enabled: bool, running: bool = true) -> Dictionary:
	if not configured: return {}
	_refresh_states()
	var operation := ""
	if enabled:
		if bool(_held.get("dispense",false)): operation = "release"
		elif bool(_held.get("collect",false)): operation = "collect"
	var leaking := running and compartment_leaking()
	if leaking: operation = "release"
	var pose: Transform2D = _transforms[0]
	var debris: Array = []
	for parcel: Dictionary in structure.pending_parcels(8):
		debris.append({"serial":int(parcel.serial),"material":int(parcel.material),"point":pose*Vector2(parcel.local_position)})
	var contacts: Array = []
	if running and bool(_aircraft_state.get("environment_damage",false)):
		for probe: Dictionary in structure.contact_candidates(8,_contact_cursor):
			contacts.append({"cell":probe.cell,"point":pose*Vector2(probe.local_point),"target":probe.target,"revision":probe.revision})
	return {"instance_id":instance_id,"generation":generation,"payload":_aircraft_state.payload.duplicate(true),"operation":operation,"outlet":pose*Vector2(0.0,18.0),"count":1 if leaking else 4,"debris":debris,"contacts":contacts}

func accept_payload(receipt: Dictionary, sample: int) -> bool:
	if sample < 0 or sample >= 1000000 or not receipt.get("state") is Dictionary: return false
	if _last_payload_sample >= 0:
		var distance := posmod(sample - _last_payload_sample, 1000000)
		if distance == 0 or distance >= 500000: return false
	var cargo := Cargo.new()
	if not cargo.restore(receipt.state).is_empty(): return false
	var structural := structure.mechanical_state()
	var addition := cargo.mass_properties()
	var properties := Structure.combine_mass_properties(structural,[Structure.ballast_mass_properties(float(_aircraft_state.ballast),Vector2(_aircraft_state.ballast_offset[0],_aircraft_state.ballast_offset[1])),{"mass":addition.mass,"center":addition.center_of_mass,"inertia":addition.inertia}])
	if not bool(properties.get("valid",false)): return false
	_aircraft_state.payload = receipt.state.duplicate(true)
	_cargo_receipt = receipt.get("receipt",{}).duplicate(true)
	_last_payload_sample = sample
	var contact_sample := int(receipt.get("contacts_sample",-1))
	var contact_distance := posmod(contact_sample-_last_contacts_sample,1000000)
	var fresh_contacts := contact_sample>=0 and contact_sample<1000000 and posmod(sample-contact_sample,1000000)<500000 and (_last_contacts_sample<0 or (contact_distance>0 and contact_distance<500000))
	if fresh_contacts:
		_contact_cursor = posmod(_contact_cursor+clampi(int(receipt.get("contacts_scanned",0)),0,8),maxi(1,int(structure.mechanical_state().get("contact_probe_count",1))))
		_last_contacts_sample = contact_sample
	if fresh_contacts and bool(_aircraft_state.get("environment_damage",false)):
		for contact: Dictionary in receipt.get("contacts",[]):
			if int(contact.get("sample",-1))!=contact_sample: continue
			if int(contact.get("structure_revision",-1))!=structure.revision(): continue
			var cell := Vector2i(int(contact.cell[0]),int(contact.cell[1]))
			var preview: Dictionary = structure.preview_contact(cell,int(contact.environment_material),int(contact.roll))
			if bool(preview.get("accepted",false)) and int(preview.get("changed_cells",0))>0 and _environment_contacts.size()<8:
				_environment_contacts.append(contact.duplicate(true))
	var serials: Variant = receipt.get("debris_accepted",PackedInt64Array())
	if serials is PackedInt64Array and not serials.is_empty():
		# Receipts may repeat already settled parcels. Native acknowledgement is
		# atomic, so only pass serials still owned by this structure's outbox.
		var pending: Dictionary = {}
		for parcel: Dictionary in structure.pending_parcels(8192): pending[int(parcel.serial)] = true
		var newly_accepted := PackedInt64Array()
		for serial: int in serials:
			if pending.has(serial):
				newly_accepted.append(serial)
				pending.erase(serial)
		if not newly_accepted.is_empty(): structure.acknowledge_materials(newly_accepted)
	var body: RigidBody2D = _parts[0]
	if is_equal_approx(body.mass,float(properties.mass)) and body.center_of_mass == properties.center_of_mass and is_equal_approx(body.inertia,float(properties.inertia)):
		_publish_observation()
		return true
	var rid := body.get_rid()
	var pose: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
	var velocity: Vector2 = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var omega: float = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
	var corrected := Structure.velocity_after_com_shift(velocity,omega,pose.get_rotation(),body.center_of_mass,properties.center_of_mass)
	body.mass = float(properties.mass)
	body.center_of_mass = properties.center_of_mass
	body.inertia = float(properties.inertia)
	if not MassSync.synchronize(body):
		fault = "Accepted material transfer could not synchronize physical mass; reset required."
		body.freeze = true
		cancel()
		_publish_observation()
		return false
	PhysicsServer2D.body_set_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,corrected)
	_total_mass = body.mass
	_assembly_inertia = body.inertia
	_inertias[0] = body.inertia
	_last_velocity = corrected
	_mass_revision += 1
	_publish_observation()
	return true
