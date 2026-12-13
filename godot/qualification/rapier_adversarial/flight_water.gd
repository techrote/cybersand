extends RefCounted

# Neutral force, mass, joint and impact specimens. No production aircraft,
# vessel, cellular-fluid or ownership helper is imported by this module.
const FORCE_ERROR: float = 0.002
const IMPULSE_ERROR: float = 0.0001
const MOMENTUM_ERROR: float = 0.002
const PIN_ERROR: float = 2.0
const FLOOR_PENETRATION: float = 2.0
const CCD_PENETRATION: float = 0.25
const WALL_X: float = 128.0
const FLOOR_Y: float = 320.0
const RELEASE_TICK: int = 60
const BREAK_TICK: int = 180

var _kind: String = ""
var _seed: int = 0
var _ids: Array[String] = []
var _groups: Array[Dictionary] = []
var _expected: Dictionary = {}
var _contacts: Dictionary = {}
var _initial: Dictionary = {}
var _max_x: Dictionary = {}
var _max_bottom: Dictionary = {}
var _max_pin: float = 0.0
var _max_spring: float = 0.0
var _max_linear_error: float = 0.0
var _max_angular_error: float = 0.0
var _worst_linear: Dictionary = {}
var _worst_angular: Dictionary = {}
var _oracle_samples: int = 0
var _transitions: int = 0
var _releases: int = 0
var _broken_joints: int = 0
var _probe_records: Array[Dictionary] = []
var _max_surface_speed: float = 0.0
var _surface_positive: bool = false
var _surface_negative: bool = false
var _radius: float = 1.0
var _wall_width: float = 1.0
var _shape_specs: Dictionary = {}
var _initial_crash_energy: float = 0.0
var _maximum_crash_energy: float = 0.0


static func cases() -> Array[Dictionary]:
	return [
		{"id":"buoyancy_wrench", "lane":"flight_water", "steps":240, "warmup":0, "minimum_steps":240,
		 "minimum_bodies":1, "expected":"pass", "tags":["buoyancy","force","torque","compound"],
		 "description":"Six-point prescribed buoyancy wrench with independent F dt/m and torque dt/I oracles."},
		{"id":"buoyancy_omitted_force_control", "lane":"flight_water", "steps":240, "warmup":0, "minimum_steps":240,
		 "minimum_bodies":1, "expected":"fail", "control_for":"buoyancy_wrench",
		 "expected_failure_codes":["BUOYANCY_FORCE_NOT_APPLIED","BUOYANCY_TORQUE_NOT_APPLIED"],
		 "tags":["hostile_control","buoyancy","force"],
		 "description":"Same prescribed lift receipt, deliberately omit actual force submission; oracle must reject it."},
		{"id":"mass_payload_transitions", "lane":"flight_water", "steps":180, "warmup":0, "minimum_steps":121,
		 "minimum_bodies":1, "expected":"pass", "tags":["mass","inertia","payload","first_impulse"],
		 "description":"Probe actual first impulse before any step after custom mass, COM and inertia changes; no synchronization repair."},
		{"id":"payload_release_recoil", "lane":"flight_water", "steps":180, "warmup":0, "minimum_steps":121,
		 "minimum_bodies":2, "expected":"pass", "tags":["payload","joint","release","momentum"],
		 "description":"Detach pin-bound payloads and apply equal opposite impulses; measure immediate total linear momentum and later separation."},
		{"id":"compound_hull_impacts", "lane":"flight_water", "steps":240, "warmup":0, "minimum_steps":180,
		 "minimum_bodies":1, "expected":"pass", "tags":["hull","compound","impact","contact"],
		 "description":"49 by 12 pixel six-rectangle hulls strike a hard floor at 180 pixels/s plus gravity; retain penetration/contact failures."},
		{"id":"thin_wall_ccd_fast", "lane":"flight_water", "steps":30, "warmup":0, "minimum_steps":6,
		 "minimum_bodies":1, "expected":"pass", "tags":["ccd","thin_geometry","high_speed"],
		 "description":"Radius-one bodies at 12000 pixels/s hit a one-pixel wall; one fixed step travels 200 pixels."},
		{"id":"thin_wall_no_ccd_control", "lane":"flight_water", "steps":30, "warmup":0, "minimum_steps":6,
		 "minimum_bodies":1, "expected":"fail", "control_for":"thin_wall_ccd_fast",
		 "expected_failure_codes":["CCD_PENETRATION","CCD_TUNNEL","CCD_CONTACT_MISSING","CCD_VELOCITY_NOT_ARRESTED"],
		 "tags":["hostile_control","ccd","thin_geometry","high_speed"],
		 "description":"Identical high-speed launch with CCD deliberately disabled; reject tunneling rather than accepting finite trajectories."},
		{"id":"thin_wall_missing_barrier_control", "lane":"flight_water", "steps":30, "warmup":0, "minimum_steps":6,
		 "minimum_bodies":1, "expected":"fail", "control_for":"thin_wall_ccd_fast",
		 "expected_failure_codes":["CCD_PENETRATION","CCD_TUNNEL","CCD_CONTACT_MISSING","CCD_VELOCITY_NOT_ARRESTED"],
		 "tags":["hostile_control","ccd","missing_geometry"],
		 "description":"Same CCD launch with the barrier deliberately absent; finite motion and completed steps must not certify contact."},
		{"id":"thin_wall_ccd_tiny", "lane":"flight_water", "steps":30, "warmup":0, "minimum_steps":6,
		 "minimum_bodies":1, "expected":"pass", "tags":["ccd","tiny_shapes","thin_geometry","high_speed"],
		 "description":"Radius-one-eighth bodies at 12000 pixels/s hit a quarter-pixel wall with unchanged penetration bound."},
		{"id":"landing_gear", "lane":"flight_water", "steps":360, "warmup":0, "minimum_steps":240,
		 "minimum_bodies":3, "expected":"pass", "tags":["landing_gear","spring","groove","mass_ratio","contact"],
		 "description":"Heavy fuselage, two light wheels, damped springs and travel grooves land on hard terrain."},
		{"id":"control_surface_breakup", "lane":"flight_water", "steps":240, "warmup":0, "minimum_steps":240,
		 "minimum_bodies":3, "expected":"pass", "tags":["control_surface","pin","torque","breakup"],
		 "description":"Light hinged surfaces receive reversing torques against a heavy fuselage, then detach at tick 180."},
		{"id":"aircraft_ground_impact", "lane":"flight_water", "steps":240, "warmup":0, "minimum_steps":180,
		 "minimum_bodies":4, "expected":"pass", "tags":["aircraft","ccd","ground_impact","breakup","debris"],
		 "description":"Four-part pinned aircraft strike hard terrain at 1000 pixels/s; impact precedes deterministic joint removal and debris impulses."}
	]


func configure(lab, config: Dictionary) -> void:
	_kind = str(config.id)
	_seed = int(config.get("seed", 1))
	var count: int = int(config.get("bodies", 32))
	lab.check(count >= int(config.get("minimum_bodies", 1)), "FLIGHT_WATER_MINIMUM_BODIES", {"requested":count,"minimum":config.get("minimum_bodies",1)})
	if count < int(config.get("minimum_bodies", 1)):
		return
	match _kind:
		"buoyancy_wrench", "buoyancy_omitted_force_control": _build_buoyancy(lab, count)
		"mass_payload_transitions": _build_mass(lab, count)
		"payload_release_recoil": _build_payload(lab, count)
		"compound_hull_impacts": _build_hulls(lab, count)
		"thin_wall_ccd_fast", "thin_wall_no_ccd_control", "thin_wall_ccd_tiny", "thin_wall_missing_barrier_control": _build_ccd(lab, count)
		"landing_gear": _build_landing(lab, count)
		"control_surface_breakup": _build_surfaces(lab, count)
		"aircraft_ground_impact": _build_crash(lab, count)
		_: lab.check(false, "FLIGHT_WATER_UNKNOWN_CASE", {"id":_kind})
	lab.metric("fixture_scope", "neutral rigid-body workload; no cellular Water, aerodynamic model, production transfer or owner-feel acceptance")
	lab.metric("requested_dynamic_bodies", count)
	lab.metric("actual_dynamic_bodies", _ids.size())
	lab.metric("complete_assemblies", _groups.size())
	lab.metric("oracle_bounds", {"force_delta_velocity":FORCE_ERROR,"force_delta_omega":FORCE_ERROR,
		"immediate_impulse":IMPULSE_ERROR,"release_momentum":MOMENTUM_ERROR,"pin_anchor_pixels":PIN_ERROR,
		"floor_penetration_pixels":FLOOR_PENETRATION,"ccd_penetration_pixels":CCD_PENETRATION})


func _add(lab, id: String, spec: Dictionary) -> bool:
	var ok: bool = lab.add_body(id, spec)
	lab.check(ok, "FLIGHT_WATER_BODY_ADMISSION", {"body":id})
	if ok:
		_ids.append(id)
		_initial[id] = lab.state(id)
		_contacts[id] = 0
		_shape_specs[id] = spec.get("shapes",[]).duplicate(true)
	return ok


func _joint(lab, id: String, spec: Dictionary) -> void:
	lab.check(lab.add_joint(id,spec), "FLIGHT_WATER_JOINT_ADMISSION", {"joint":id})


func _box(size: Vector2, offset: Vector2 = Vector2.ZERO) -> Dictionary:
	return {"kind":"box","size":size,"position":offset}


func _hull_shapes() -> Array:
	# Nonoverlapping strips in a 49 x 12 envelope. Representative geometry,
	# not a copy or qualification of the authored Pixelboats hull.
	return [_box(Vector2(7,8),Vector2(-21,-2)), _box(Vector2(8,10),Vector2(-13.5,-1)),
		_box(Vector2(9,12),Vector2(-5,0)), _box(Vector2(9,12),Vector2(4,0)),
		_box(Vector2(8,10),Vector2(12.5,-1)), _box(Vector2(8,6),Vector2(20.5,-3))]


func _floor(lab, width: float) -> void:
	lab.check(lab.add_body("terrain", {"mode":"static","position":Vector2(width*0.5,FLOOR_Y+16),
		"shapes":[_box(Vector2(width,32))]}), "FLIGHT_WATER_FLOOR_ADMISSION")


func _fill_remainder(lab, first: int, count: int) -> void:
	for index: int in range(first,count):
		_add(lab,"spare_%d"%index,{"position":Vector2(80+index*160,-100),"gravity_scale":0.0,
			"can_sleep":false,"collision_mask":0,"collision_layer":0,"shapes":[_box(Vector2(4,4))]})
	lab.metric("unassembled_remainder_bodies", count-first)


func _build_buoyancy(lab, count: int) -> void:
	for index: int in range(count):
		_add(lab,"hull_%d"%index,{"position":Vector2(80+index*80,80),"mass":3.5,"inertia":750.0,
			"center_of_mass":Vector2.ZERO,"gravity_scale":0.0,"can_sleep":false,
			"collision_layer":0,"collision_mask":0,"angle":float((index+_seed)%7-3)*0.07,"shapes":_hull_shapes()})


func _build_mass(lab, count: int) -> void:
	for index: int in range(count):
		_add(lab,"mass_%d"%index,{"position":Vector2(80+index*48,80),"mass":2.0,"inertia":200.0,
			"center_of_mass":Vector2(1,-1),"gravity_scale":0.0,"can_sleep":false,
			"collision_layer":0,"collision_mask":0,"velocity":Vector2(12,0),"angular_velocity":0.2,
			"shapes":[_box(Vector2(16,6))]})


func _build_payload(lab, count: int) -> void:
	var group_count: int = count / 2
	for index: int in range(group_count):
		var x: float = 80.0+index*160.0
		var hull: String = "carrier_%d"%index
		var payload: String = "payload_%d"%index
		var joint: String = "payload_pin_%d"%index
		if not _add(lab,hull,{"position":Vector2(x,80),"mass":6.0,"gravity_scale":0.0,
			"velocity":Vector2(90,0),"can_sleep":false,"shapes":[_box(Vector2(28,8))]}): continue
		if not _add(lab,payload,{"position":Vector2(x,104),"mass":2.0,"gravity_scale":0.0,
			"velocity":Vector2(90,0),"can_sleep":false,"shapes":[{"kind":"circle","radius":4.0}]}): continue
		_joint(lab,joint,{"kind":"pin","a":hull,"b":payload,"anchor":Vector2(x,92)})
		_groups.append({"hull":hull,"parts":[payload],"joints":[joint],"release_distance":0.0})
	_fill_remainder(lab,group_count*2,count)


func _build_hulls(lab, count: int) -> void:
	_floor(lab,200.0+count*100.0)
	for index: int in range(count):
		var id: String = "impact_hull_%d"%index
		_add(lab,id,{"position":Vector2(80+index*100,100),"mass":3.5,"velocity":Vector2(0,180),
			"angle":float((index+_seed)%5-2)*0.08,"shapes":_hull_shapes()})
		_max_bottom[id] = -INF


func _build_ccd(lab, count: int) -> void:
	if _kind == "thin_wall_ccd_tiny":
		_radius = 0.125
		_wall_width = 0.25
	var height: float = 64.0+count*8.0
	if _kind != "thin_wall_missing_barrier_control":
		lab.check(lab.add_body("thin_wall",{"mode":"static","position":Vector2(WALL_X,height*0.5),
			"friction":0.0,"shapes":[_box(Vector2(_wall_width,height))]}),"FLIGHT_WATER_WALL_ADMISSION")
	for index: int in range(count):
		var id: String = "fast_%d"%index
		_add(lab,id,{"position":Vector2(16,32+index*8),"velocity":Vector2(12000,0),"mass":1.0,
			"gravity_scale":0.0,"friction":0.0,"can_sleep":false,"ccd":_kind!="thin_wall_no_ccd_control",
			"shapes":[{"kind":"circle","radius":_radius}]})
		_max_x[id] = 16.0
	var actual_modes: Dictionary = {}
	for id: String in _ids:
		actual_modes[id] = lab.state(id).get("ccd_mode",-1)
		var expected_enabled: bool = _kind != "thin_wall_no_ccd_control"
		lab.check((int(actual_modes[id])>0)==expected_enabled and int(actual_modes[id])>=0,
			"CCD_TREATMENT_NOT_DELIVERED",{"body":id,"expected_enabled":expected_enabled,"actual_mode":actual_modes[id]})
	lab.metric("ccd_modes_at_configuration",actual_modes)
	lab.metric("ccd_geometry",{"speed_pixels_per_second":12000.0,"travel_per_step":200.0,
		"body_radius":_radius,"wall_thickness":_wall_width,"wall_x":WALL_X,"start_x":16.0})


func _build_landing(lab, count: int) -> void:
	var group_count: int = count / 3
	_floor(lab,400.0+group_count*160.0)
	for index: int in range(group_count):
		var x: float = 80.0+index*160.0
		var hull: String = "gear_hull_%d"%index
		if not _add(lab,hull,{"position":Vector2(x,80),"mass":12.0,"velocity":Vector2(35,30),
			"shapes":[_box(Vector2(36,8))]}): continue
		var group: Dictionary = {"hull":hull,"parts":[],"joints":[],"mounts":[]}
		for side: int in [-1,1]:
			var wheel: String = "gear_wheel_%d_%d"%[index,side]
			var mount: Vector2 = Vector2(side*14,0)
			if not _add(lab,wheel,{"position":Vector2(x+mount.x,98),"mass":0.75,"velocity":Vector2(35,30),
				"shapes":[{"kind":"circle","radius":3.0}]}): continue
			var spring: String = wheel+"_spring"
			var groove: String = wheel+"_groove"
			_joint(lab,spring,{"kind":"spring","a":hull,"b":wheel,"anchor_a":Vector2(x+mount.x,80),
				"anchor_b":Vector2(x+mount.x,98),"rest_length":18.0,"stiffness":180.0,"damping":12.0})
			_joint(lab,groove,{"kind":"groove","a":hull,"b":wheel,"groove_a":Vector2(x+mount.x,88),
				"groove_b":Vector2(x+mount.x,106),"anchor_b":Vector2(x+mount.x,98)})
			group.parts.append(wheel)
			group.joints.append_array([spring,groove])
			group.mounts.append(mount)
		_groups.append(group)
	_fill_remainder(lab,group_count*3,count)


func _build_surfaces(lab, count: int) -> void:
	var group_count: int = count / 3
	for index: int in range(group_count):
		var x: float = 80.0+index*160.0
		var hull: String = "surface_hull_%d"%index
		if not _add(lab,hull,{"position":Vector2(x,80),"mass":20.0,"gravity_scale":0.0,"can_sleep":false,
			"shapes":[_box(Vector2(32,8))]}): continue
		var group: Dictionary = {"hull":hull,"parts":[],"joints":[],"hull_anchors":[],"part_anchors":[],"break_distances":[]}
		for side: int in [-1,1]:
			var part: String = "surface_%d_%d"%[index,side]
			if not _add(lab,part,{"position":Vector2(x+side*20,80),"mass":0.25,"gravity_scale":0.0,"can_sleep":false,
				"shapes":[_box(Vector2(8,2))]}): continue
			var joint: String = part+"_pin"
			_joint(lab,joint,{"kind":"pin","a":hull,"b":part,"anchor":Vector2(x+side*16,80)})
			group.parts.append(part)
			group.joints.append(joint)
			group.hull_anchors.append(Vector2(side*16,0))
			group.part_anchors.append(Vector2(-side*4,0))
		_groups.append(group)
	_fill_remainder(lab,group_count*3,count)


func _build_crash(lab, count: int) -> void:
	var group_count: int = count / 4
	_floor(lab,300.0+group_count*180.0)
	for index: int in range(group_count):
		var x: float = 100.0+index*180.0
		var hull: String = "crash_hull_%d"%index
		if not _add(lab,hull,{"position":Vector2(x,64),"mass":12.0,"velocity":Vector2(0,1000),
			"shapes":[_box(Vector2(36,10))]}): continue
		var group: Dictionary = {"hull":hull,"parts":[],"joints":[],"break_positions":{}}
		for slot: int in range(3):
			var offset: Vector2 = [Vector2(-26,0),Vector2(26,0),Vector2(0,18)][slot]
			var part: String = "crash_part_%d_%d"%[index,slot]
			if not _add(lab,part,{"position":Vector2(x,64)+offset,"mass":0.5 if slot<2 else 3.0,
				"velocity":Vector2(0,1000),"shapes":[_box(Vector2(16,4) if slot<2 else Vector2(8,8))]}): continue
			var joint: String = part+"_pin"
			_joint(lab,joint,{"kind":"pin","a":hull,"b":part,"anchor":Vector2(x,64)+offset*0.5})
			group.parts.append(part)
			group.joints.append(joint)
		_groups.append(group)
	_fill_remainder(lab,group_count*4,count)
	for group: Dictionary in _groups:
		for id: String in [group.hull]+group.parts:
			var state: Dictionary = lab.state(id)
			_initial_crash_energy += 0.5*float(state.mass)*Vector2(state.velocity).length_squared()+float(state.mass)*156.0*(FLOOR_Y-Vector2(state.position).y)
			_max_bottom[id] = -INF
	lab.metric("crash_energy_before_breakup_limit",{"initial":_initial_crash_energy,"maximum_ratio":1.02,
		"scope":"gravity plus linear/rotational kinetic energy before any deliberate breakup impulse"})


func before_step(lab, tick: int) -> void:
	match _kind:
		"buoyancy_wrench", "buoyancy_omitted_force_control": _apply_buoyancy(lab,tick)
		"mass_payload_transitions":
			if tick in [0,30,60,90,120]: _probe_mass(lab,tick)
		"payload_release_recoil":
			if tick == RELEASE_TICK: _release_payload(lab)
		"control_surface_breakup": _drive_surfaces(lab,tick)
		"aircraft_ground_impact":
			if tick == 30: _crash_breakup(lab)


func _apply_buoyancy(lab, tick: int) -> void:
	var shapes: Array = _hull_shapes()
	for id: String in _ids:
		var before: Dictionary = lab.state(id)
		if before.is_empty(): continue
		var total: Vector2 = Vector2.ZERO
		var torque: float = 0.0
		for index: int in range(shapes.size()):
			var shape: Dictionary = shapes[index]
			var size: Vector2 = shape.size
			var wet_fraction: float = 0.15+float((tick/30+index+_seed)%5)*0.1
			if tick>=180: wet_fraction = 0.0 # Dry interval must not retain a previous step's force.
			var force: Vector2 = Vector2(0,-0.02*size.x*size.y*156.0*wet_fraction)
			var offset: Vector2 = Vector2(shape.position).rotated(float(before.angle))
			total += force
			torque += offset.cross(force)
			if _kind != "buoyancy_omitted_force_control": lab.apply_force(id,force,offset)
		_expected[id] = {"velocity":Vector2(before.velocity)+total*float(lab.dt)/float(before.mass),
			"omega":float(before.angular_velocity)+torque*float(lab.dt)/float(before.inertia),"force":total,"torque":torque}


func _probe_mass(lab, tick: int) -> void:
	var stage: int = tick/30
	var mass: float = [2.0,10.0,0.25,100.0,2.0][stage]
	var inertia: float = mass*100.0
	var center: Vector2 = Vector2(float(stage%3)-1.0,float((stage+1)%3)-1.0)
	for id: String in _ids:
		lab.set_mass(id,mass)
		lab.set_inertia(id,inertia)
		lab.set_center_of_mass(id,center)
		var before: Dictionary = lab.state(id)
		var impulse: Vector2 = Vector2(0.5,-0.25)
		var torque: float = inertia*0.125
		lab.apply_impulse(id,impulse,torque)
		var after: Dictionary = lab.state(id)
		var linear_error: float = Vector2(after.velocity).distance_to(Vector2(before.velocity)+impulse/mass)
		var angular_error: float = absf(float(after.angular_velocity)-float(before.angular_velocity)-0.125)
		var record: Dictionary = {"body":id,"tick":tick,"mass":mass,"inertia":inertia,"center_of_mass":center,
			"before":before,"after":after,"linear_error":linear_error,"angular_error":angular_error}
		lab.check(linear_error <= IMPULSE_ERROR,"MASS_IMMEDIATE_LINEAR_RESPONSE",record)
		lab.check(angular_error <= IMPULSE_ERROR,"MASS_IMMEDIATE_ANGULAR_RESPONSE",record)
		lab.check(Vector2(after.position)==Vector2(before.position) and float(after.angle)==float(before.angle),
			"MASS_PROBE_ADVANCED_POSE",{"body":id,"tick":tick})
		lab.apply_impulse(id,-impulse,-torque)
		var restored: Dictionary = lab.state(id)
		lab.check(Vector2(restored.velocity).distance_to(Vector2(before.velocity))<=IMPULSE_ERROR
			and absf(float(restored.angular_velocity)-float(before.angular_velocity))<=IMPULSE_ERROR,
			"MASS_OPPOSITE_PROBE_RESTORE",{"body":id,"tick":tick,"before":before,"restored":restored})
		if id == _ids[0] or linear_error>IMPULSE_ERROR or angular_error>IMPULSE_ERROR: _probe_records.append(record)
		_transitions += 1


func _release_payload(lab) -> void:
	for group: Dictionary in _groups:
		var hull: String = group.hull
		var payload: String = group.parts[0]
		var a: Dictionary = lab.state(hull)
		var b: Dictionary = lab.state(payload)
		var momentum: Vector2 = Vector2(a.velocity)*float(a.mass)+Vector2(b.velocity)*float(b.mass)
		lab.check(lab.remove_joint(group.joints[0]),"PAYLOAD_JOINT_REMOVAL",{"joint":group.joints[0]})
		var impulse: Vector2 = Vector2(10,30)
		lab.apply_impulse(payload,impulse)
		lab.apply_impulse(hull,-impulse)
		var after_a: Dictionary = lab.state(hull)
		var after_b: Dictionary = lab.state(payload)
		var after_momentum: Vector2 = Vector2(after_a.velocity)*float(after_a.mass)+Vector2(after_b.velocity)*float(after_b.mass)
		lab.check(after_momentum.distance_to(momentum)<=MOMENTUM_ERROR,"PAYLOAD_RELEASE_MOMENTUM",
			{"hull":hull,"before":momentum,"after":after_momentum})
		lab.check(Vector2(after_b.velocity).distance_to(Vector2(b.velocity)+impulse/float(b.mass))<=IMPULSE_ERROR,
			"PAYLOAD_RELEASE_IMPULSE",{"payload":payload,"before":b.velocity,"after":after_b.velocity})
		group.release_distance = Vector2(b.position).distance_to(Vector2(a.position))
		_releases += 1


func _drive_surfaces(lab, tick: int) -> void:
	if tick < BREAK_TICK:
		var direction: float = 1.0 if tick<60 or tick>=120 else -3.0
		for group: Dictionary in _groups:
			for part: String in group.parts:
				var torque_impulse: float = direction*0.02
				lab.apply_impulse(part,Vector2.ZERO,torque_impulse)
				lab.apply_impulse(group.hull,Vector2.ZERO,-torque_impulse)
	elif tick == BREAK_TICK:
		for group: Dictionary in _groups:
			for slot: int in range(group.parts.size()):
				var part: String = group.parts[slot]
				lab.check(lab.remove_joint(group.joints[slot]),"SURFACE_JOINT_REMOVAL",{"joint":group.joints[slot]})
				var hull: Dictionary = lab.state(group.hull)
				var body: Dictionary = lab.state(part)
				group.break_distances.append(Vector2(body.position).distance_to(Vector2(hull.position)))
				var radial: Vector2 = Vector2(body.position)-Vector2(hull.position)
				var impulse: Vector2 = radial.normalized()*10.0
				lab.apply_impulse(part,impulse)
				lab.apply_impulse(group.hull,-impulse)
				_broken_joints += 1


func _crash_breakup(lab) -> void:
	for group: Dictionary in _groups:
		var contacts: int = int(_contacts.get(group.hull,0))
		for part: String in group.parts: contacts += int(_contacts.get(part,0))
		lab.check(contacts>0,"AIRCRAFT_IMPACT_BEFORE_BREAKUP",{"hull":group.hull,"contacts":contacts})
		for slot: int in range(group.parts.size()):
			var part: String = group.parts[slot]
			lab.check(lab.remove_joint(group.joints[slot]),"AIRCRAFT_JOINT_REMOVAL",{"joint":group.joints[slot]})
			group.break_positions[part] = lab.state(part).position
			var impulse: Vector2 = Vector2(float(slot-1)*35.0,-45.0)
			lab.apply_impulse(part,impulse)
			lab.apply_impulse(group.hull,-impulse)
			_broken_joints += 1


func after_step(lab, tick: int) -> void:
	for id: String in _ids:
		var state: Dictionary = lab.state(id)
		if state.is_empty():
			lab.check(false,"FLIGHT_WATER_BODY_DISAPPEARED",{"body":id,"tick":tick})
			continue
		_contacts[id] = maxi(int(_contacts.get(id,0)),int(state.contacts))
		if _kind.begins_with("buoyancy_") and _expected.has(id):
			var expected: Dictionary = _expected[id]
			var linear_error: float = Vector2(state.velocity).distance_to(Vector2(expected.velocity))
			var angular_error: float = absf(float(state.angular_velocity)-float(expected.omega))
			if linear_error>_max_linear_error:
				_max_linear_error = linear_error
				_worst_linear = {"body":id,"tick":tick,"error":linear_error,"expected":expected,"actual":state}
			if angular_error>_max_angular_error:
				_max_angular_error = angular_error
				_worst_angular = {"body":id,"tick":tick,"error":angular_error,"expected":expected,"actual":state}
			_oracle_samples += 1
		if _kind.begins_with("thin_wall_"):
			_max_x[id] = maxf(float(_max_x[id]),Vector2(state.position).x)
			if tick == 0:
				lab.metric("ccd_mode_first_step_"+id,state.get("ccd_mode",-1))
				lab.check((int(state.get("ccd_mode",-1))>0)==(_kind!="thin_wall_no_ccd_control")
					and int(state.get("ccd_mode",-1))>=0,"CCD_TREATMENT_CHANGED_DURING_STEP",{"body":id,"actual_mode":state.get("ccd_mode",-1)})
		if _kind == "compound_hull_impacts" or (_kind == "aircraft_ground_impact" and _max_bottom.has(id)):
			var bottom: float = -INF
			for shape: Dictionary in _shape_specs[id]:
				var half: Vector2 = Vector2(shape.size)*0.5
				for corner: Vector2 in [Vector2(-half.x,-half.y),Vector2(half.x,-half.y),Vector2(half.x,half.y),Vector2(-half.x,half.y)]:
					bottom = maxf(bottom,Vector2(state.position).y+(Vector2(shape.get("position",Vector2.ZERO))+corner).rotated(float(state.angle)).y)
			_max_bottom[id] = maxf(float(_max_bottom[id]),bottom)
	if _kind == "aircraft_ground_impact" and tick<30:
		var energy: float = 0.0
		for group: Dictionary in _groups:
			for id: String in [group.hull]+group.parts:
				var state: Dictionary = lab.state(id)
				var inverse_inertia: float = float(state.get("inverse_inertia",0.0))
				var inertia: float = 1.0/inverse_inertia if inverse_inertia>0.0 else 0.0
				energy += 0.5*float(state.mass)*Vector2(state.velocity).length_squared()+0.5*inertia*pow(float(state.angular_velocity),2)+float(state.mass)*156.0*(FLOOR_Y-Vector2(state.position).y)
		_maximum_crash_energy = maxf(_maximum_crash_energy,energy)
	if _kind == "landing_gear":
		for group: Dictionary in _groups:
			var hull: Dictionary = lab.state(group.hull)
			for slot: int in range(group.parts.size()):
				var wheel: Dictionary = lab.state(group.parts[slot])
				var mount: Vector2 = Vector2(hull.position)+Vector2(group.mounts[slot]).rotated(float(hull.angle))
				_max_spring = maxf(_max_spring,mount.distance_to(Vector2(wheel.position)))
	if _kind == "control_surface_breakup" and tick < BREAK_TICK:
		for group: Dictionary in _groups:
			var hull: Dictionary = lab.state(group.hull)
			for slot: int in range(group.parts.size()):
				var body: Dictionary = lab.state(group.parts[slot])
				var point_a: Vector2 = Vector2(hull.position)+Vector2(group.hull_anchors[slot]).rotated(float(hull.angle))
				var point_b: Vector2 = Vector2(body.position)+Vector2(group.part_anchors[slot]).rotated(float(body.angle))
				_max_pin = maxf(_max_pin,point_a.distance_to(point_b))
				var relative_speed: float = float(body.angular_velocity)-float(hull.angular_velocity)
				_max_surface_speed = maxf(_max_surface_speed,absf(relative_speed))
				_surface_positive = _surface_positive or relative_speed>0.05
				_surface_negative = _surface_negative or relative_speed< -0.05


func finish(lab) -> void:
	match _kind:
		"buoyancy_wrench", "buoyancy_omitted_force_control":
			lab.check(_oracle_samples>=240*_ids.size() and not _ids.is_empty(),"BUOYANCY_ORACLE_EXERCISED",{"samples":_oracle_samples})
			lab.check(_max_linear_error<=FORCE_ERROR,"BUOYANCY_FORCE_NOT_APPLIED",_worst_linear)
			lab.check(_max_angular_error<=FORCE_ERROR,"BUOYANCY_TORQUE_NOT_APPLIED",_worst_angular)
			lab.metric("force_oracle",{"samples":_oracle_samples,"max_linear_error":_max_linear_error,
				"max_angular_error":_max_angular_error,"worst_linear":_worst_linear,"worst_angular":_worst_angular})
		"mass_payload_transitions":
			lab.check(_transitions==5*_ids.size() and not _ids.is_empty(),"MASS_TRANSITIONS_EXERCISED",{"probes":_transitions})
			lab.metric("immediate_mass_probe_records",_probe_records)
			lab.metric("mass_transition_probes",_transitions)
		"payload_release_recoil":
			lab.check(_releases==_groups.size() and _releases>0,"PAYLOAD_RELEASE_EXERCISED",{"releases":_releases})
			for group: Dictionary in _groups:
				var hull: Dictionary = lab.state(group.hull)
				var payload: Dictionary = lab.state(group.parts[0])
				var distance: float = Vector2(payload.position).distance_to(Vector2(hull.position))
				lab.check(distance>float(group.release_distance)+8.0,"PAYLOAD_RELEASE_SEPARATION",{"payload":group.parts[0],"distance":distance,"release_distance":group.release_distance})
		"compound_hull_impacts":
			for id: String in _ids:
				lab.check(int(_contacts[id])>0,"HULL_HARD_CONTACT_MISSING",{"body":id,"contacts":_contacts[id]})
				lab.check(float(_max_bottom[id])<=FLOOR_Y+FLOOR_PENETRATION,"HULL_FLOOR_PENETRATION",{"body":id,"deepest_bottom":_max_bottom[id],"floor_y":FLOOR_Y})
			lab.metric("hull_max_bottom",_max_bottom)
		"thin_wall_ccd_fast", "thin_wall_no_ccd_control", "thin_wall_ccd_tiny", "thin_wall_missing_barrier_control":
			var limit: float = WALL_X-_wall_width*0.5-_radius+CCD_PENETRATION
			for id: String in _ids:
				var state: Dictionary = lab.state(id)
				lab.check(float(_max_x[id])<=limit,"CCD_PENETRATION",{"body":id,"max_center_x":_max_x[id],"maximum_allowed":limit})
				lab.check(float(_max_x[id])<=WALL_X+_wall_width*0.5+_radius+CCD_PENETRATION,"CCD_TUNNEL",
					{"body":id,"max_center_x":_max_x[id],"far_face_plus_radius":WALL_X+_wall_width*0.5+_radius})
				lab.check(int(_contacts[id])>0,"CCD_CONTACT_MISSING",{"body":id,"contacts":_contacts[id]})
				lab.check(absf(Vector2(state.velocity).x)<=1.0,"CCD_VELOCITY_NOT_ARRESTED",{"body":id,"velocity":state.velocity})
				lab.check(float(_max_x[id])>17.0,"CCD_LAUNCH_NOT_EXERCISED",{"body":id,"max_center_x":_max_x[id]})
			lab.metric("ccd_max_center_x",_max_x)
		"landing_gear":
			lab.check(_max_spring<=30.0,"LANDING_GEAR_TRAVEL_ESCAPE",{"max_mount_to_wheel":_max_spring,"limit":30.0})
			for group: Dictionary in _groups:
				var contacts: int = 0
				for part: String in group.parts: contacts += int(_contacts.get(part,0))
				lab.check(contacts>0,"LANDING_GEAR_NO_GROUND_CONTACT",{"hull":group.hull,"wheel_contacts":contacts})
				lab.check(Vector2(lab.state(group.hull).position).y<FLOOR_Y,"LANDING_GEAR_HULL_ESCAPE",{"hull":group.hull})
			lab.metric("landing_gear_max_mount_distance",_max_spring)
		"control_surface_breakup":
			lab.check(_max_pin<=PIN_ERROR,"SURFACE_PIN_ANCHOR_DRIFT",{"max_error":_max_pin,"limit":PIN_ERROR})
			lab.check(_surface_positive and _surface_negative,"SURFACE_TORQUE_REVERSAL_NOT_EXERCISED",{"positive":_surface_positive,"negative":_surface_negative,"max_relative_speed":_max_surface_speed})
			lab.check(_broken_joints==_groups.size()*2 and _broken_joints>0,"SURFACE_BREAKUP_EXERCISED",{"removed":_broken_joints})
			for group: Dictionary in _groups:
				for slot: int in range(group.parts.size()):
					var distance: float = Vector2(lab.state(group.parts[slot]).position).distance_to(Vector2(lab.state(group.hull).position))
					lab.check(distance>float(group.break_distances[slot])+5.0,"SURFACE_BREAKUP_SEPARATION",{"part":group.parts[slot],"distance":distance,"break_distance":group.break_distances[slot]})
			lab.metric("control_surface_max_anchor_error",_max_pin)
		"aircraft_ground_impact":
			lab.check(_broken_joints==_groups.size()*3 and _broken_joints>0,"AIRCRAFT_BREAKUP_EXERCISED",{"removed":_broken_joints})
			lab.check(_maximum_crash_energy<=_initial_crash_energy*1.02,"AIRCRAFT_UNFORCED_ENERGY_GROWTH",
				{"maximum_before_breakup":_maximum_crash_energy,"initial":_initial_crash_energy,"maximum_ratio":1.02})
			for id: String in _max_bottom:
				lab.check(float(_max_bottom[id])<=FLOOR_Y+FLOOR_PENETRATION,"AIRCRAFT_FLOOR_PENETRATION",
					{"body":id,"deepest_bottom":_max_bottom[id],"floor_y":FLOOR_Y})
			lab.metric("crash_peak_energy_before_breakup",_maximum_crash_energy)
			lab.metric("crash_max_bottom",_max_bottom)
			for group: Dictionary in _groups:
				for part: String in group.parts:
					var displacement: float = Vector2(lab.state(part).position).distance_to(Vector2(group.break_positions.get(part,Vector2.ZERO)))
					lab.check(displacement>1.0,"AIRCRAFT_DEBRIS_DID_NOT_MOVE",{"part":part,"displacement_after_break":displacement})
	lab.metric("maximum_reported_contacts_by_body",_contacts)
