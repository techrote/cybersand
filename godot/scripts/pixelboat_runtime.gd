extends RefCounted
const Profile=preload("res://scripts/pixelboat_profile.gd")
const Controller=preload("res://scripts/pixelboat_controller.gd")
const Mass=preload("res://scripts/pixelboat_mass.gd")
const Equipment=preload("res://scripts/pixelboat_equipment.gd")
const MARINE_FIELDS: Array[String]=["breach_a","breach_b","breach_a_x","breach_a_y","breach_b_x","breach_b_y",
	"tank_fill","tank_trim","tank_rate","emergency_blow","damage_enabled","depth_hold","depth_target"]
var rig: Node2D
var equipment: RefCounted
var settings: Dictionary={}
var flood_settings: Dictionary={"version":1,"valve_mask":0,"bilge":false,"ingress_per_second":12.0,"bilge_per_second":18.0}
var flood: Dictionary={}
var pending_flood: Dictionary={}
var mass_properties: Dictionary={}
var base_mass: float=0.0
var base_inertia: float=0.0
var ballast: float=0.0
var trim: float=0.0
var applied_ballast: float=0.0
var applied_trim: float=0.0
var previous_buttons: Dictionary={}
var previous_velocity:=Vector2.ZERO
var acceleration:=Vector2.ZERO
var last_transition: Dictionary={}
var diagnostics: Dictionary={}
var external_drives: Array[bool]=[]
var water_density_value: float=0.02
var last_damage: Dictionary={}
var neutral_tank_fill: float=0.0
var depth_integral: float=0.0
var coupled_delta: float=0.0

func configure(owner: Node2D,tuning: Dictionary,water_density: float=0.02) -> bool:
	rig=owner
	water_density_value=water_density
	settings=Profile.resolved_tuning(tuning)
	if settings.is_empty(): return false
	equipment=Equipment.new()
	equipment.configure(rig,settings)
	for key: String in ["initial_breach_a","initial_breach_b","initial_breach_a_x","initial_breach_a_y",
		"initial_breach_b_x","initial_breach_b_y","initial_tank_fill","initial_tank_trim"]:
		if not settings.has(key): continue
		if int(flood_settings.version)==1: flood_settings=_marine_settings(flood_settings)
		flood_settings[key.trim_prefix("initial_")]=settings[key]
		flood_settings.damage_enabled=true
	if bool(settings.get("level_trim",false)) and int(flood_settings.version)==1:
		flood_settings=_marine_settings(flood_settings)
	base_mass=rig._parts[0].mass
	base_inertia=rig._parts[0].inertia
	# Reserve all valid loading before committing a native owner. The 168-cell
	# reservoir fits local x±14,y±3; its origin second moment bounds COM inertia.
	var maximum_water: float=168.0*water_density
	var water_bound: Dictionary={"mass":maximum_water,"center_of_mass_local":Vector2.ZERO,"inertia":maximum_water*205.0}
	for sign_value: float in [-1.0,1.0]:
		if base_mass<0.02 or Mass.properties(base_mass,base_inertia,float(equipment.geometry.ballast_capacity),_ballast_position(sign_value),water_bound).is_empty():
			rig.fault="Vessel exceeds native capacity (mass 100, inertia 1000000) after reserving full ballast and compartments."
			return false
	mass_properties=Mass.properties(base_mass,base_inertia,0.0,Vector2.ZERO)
	ballast=clampf(float(settings.ballast),0.0,float(equipment.geometry.ballast_capacity))
	trim=float(settings.trim)
	rig._parts[0].angular_damp=float(settings.angular_damping)
	_apply_loading(false)
	return not mass_properties.is_empty()

func parameters(value: Dictionary) -> bool:
	var candidate: Dictionary=settings.duplicate(true)
	var water: Dictionary=flood_settings.duplicate(true)
	for key: Variant in value:
		if key in MARINE_FIELDS:
			if int(water.version)==1: water=_marine_settings(water)
			water[key]=value[key]
		elif key in ["valve_mask","bilge","ingress_per_second","bilge_per_second"]: water[key]=value[key]
		else: candidate[key]=value[key]
	if bool(candidate.get("level_trim",false)) and int(water.version)==1: water=_marine_settings(water)
	if not Profile.validate_boat(candidate).is_empty() or not _valid_flood_settings(water): return false
	if float(candidate.ballast)>float(equipment.geometry.ballast_capacity): return false
	if candidate.anchor_mode!=settings.anchor_mode and equipment.anchor_state!="stowed": return false
	if water.get("depth_hold",false)!=flood_settings.get("depth_hold",false) \
		or water.get("depth_target",0.0)!=flood_settings.get("depth_target",0.0): depth_integral=0.0
	settings=candidate
	flood_settings=water
	ballast=float(settings.ballast)
	trim=float(settings.trim)
	rig._boat_controller.tuning=settings.duplicate(true)
	equipment.settings=settings.duplicate(true)
	rig._parts[0].angular_damp=float(settings.angular_damping)
	return true

func _marine_settings(previous: Dictionary) -> Dictionary:
	var bounds: Rect2=equipment.geometry.hull_bounds
	var result: Dictionary={"breach_a":0.0,"breach_b":0.0,"breach_a_x":bounds.position.x-1.5,"breach_a_y":3.0,
		"breach_b_x":bounds.end.x+1.5,"breach_b_y":3.0,"tank_fill":-1.0,"tank_trim":0.0,"tank_rate":24.0,
		"emergency_blow":false,"damage_enabled":false,"depth_hold":false,"depth_target":0.0}
	result.merge(previous,true)
	result.version=2
	return result

static func _valid_flood_settings(value: Variant) -> bool:
	if not value is Dictionary or not value.has_all(["version","valve_mask","bilge","ingress_per_second","bilge_per_second"]): return false
	if not value.version is int or value.version not in [1,2] or value.size()!=(5 if value.version==1 else 18): return false
	if not value.valve_mask is int or value.valve_mask<0 or value.valve_mask>7 or not value.bilge is bool \
		or not Profile._range(value.ingress_per_second,0.0,32.0) or not Profile._range(value.bilge_per_second,0.0,64.0): return false
	if value.version==1: return true
	if not value.has_all(MARINE_FIELDS): return false
	for key: String in ["breach_a","breach_b"]:
		if not Profile._range(value[key],0.0,1.0): return false
	for key: String in ["breach_a_x","breach_a_y","breach_b_x","breach_b_y"]:
		if not Profile._range(value[key],-64.0,64.0): return false
	for key: String in ["emergency_blow","damage_enabled","depth_hold"]:
		if not value[key] is bool: return false
	return (value.tank_fill==-1.0 or Profile._range(value.tank_fill,0.0,1.0)) and Profile._range(value.tank_trim,-1.0,1.0) \
		and Profile._range(value.tank_rate,0.0,64.0) and Profile._range(value.depth_target,0.0,16384.0)

func accept_flood(value: Dictionary) -> bool:
	if not value.get("generation",null) is int or not value.get("revision",null) is int or int(value.revision)<0: return false
	if not Profile._range(value.get("mass",null),0.0,32.0) or not Profile._range(value.get("inertia",null),0.0,10000.0): return false
	var center: Variant=value.get("center_of_mass_local",null)
	if not center is Vector2 or not center.is_finite() or center.length()>64.0: return false
	var incoming: Variant=value.get("incoming_velocity",Vector2.ZERO)
	if not incoming is Vector2 or not incoming.is_finite(): return false
	var previous: Dictionary=pending_flood if not pending_flood.is_empty() else flood
	if previous.has("generation") and (int(previous.generation)!=int(value.generation) or int(value.revision)<=int(previous.revision)): return false
	pending_flood=value.duplicate(true)
	return true

func checkpoint(value: Dictionary) -> bool:
	# Caller has paused and drained the cellular owner. Finish its latest
	# transfer before serializing retained body velocities and mass.
	var previous: Dictionary=pending_flood if not pending_flood.is_empty() else flood
	var duplicate: bool=previous.has("generation") and value.get("generation")==previous.generation and value.get("revision")==previous.revision
	if duplicate:
		for key: String in ["mass","inertia","center_of_mass_local","ingress_total","discharge_total"]:
			if previous.has(key) and value.get(key)!=previous[key]: return false
	elif not accept_flood(value): return false
	_apply_loading()
	if not rig.fault.is_empty(): return false
	rig.cancel()
	rig.refresh_observation()
	return true

func owns_water() -> bool:
	return float(flood.get("mass",0.0))>0.0 or float(pending_flood.get("mass",0.0))>0.0

func _ballast_position(value: float) -> Vector2:
	return Vector2(value*float(equipment.geometry.ballast_travel),float(equipment.geometry.ballast_height))

func _transition(next: Dictionary,added: float,removed: float,incoming: Vector2,source: Vector2,
		conserve: bool,outgoing_source: Vector2=Vector2.INF) -> void:
	if next.is_empty():
		rig.fault="Pixelboat loading exceeded the bounded mass-property contract."
		return
	# Unchanged properties do not wake sleeping bodies or reset solver state.
	if next==mass_properties and added==0.0 and removed==0.0: return
	var body: RigidBody2D=rig._parts[0]
	var pose: Transform2D=equipment._pose(0)
	var velocity: Vector2=PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var angular: float=PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
	var receipt:=Mass.transition(mass_properties,next,velocity,angular,pose.get_rotation(),added,removed,incoming,source,outgoing_source)
	if conserve and receipt.is_empty():
		rig.fault="Pixelboat momentum update produced invalid state."
		return
	body.center_of_mass_mode=RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
	body.mass=float(next.mass)
	body.inertia=float(next.inertia)
	body.center_of_mass=Vector2(next.center_of_mass_local)
	if conserve:
		PhysicsServer2D.body_set_state(body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,receipt.linear_velocity)
		PhysicsServer2D.body_set_state(body.get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY,receipt.angular_velocity)
	PhysicsServer2D.body_set_state(body.get_rid(),PhysicsServer2D.BODY_STATE_SLEEPING,false)
	rig._inertias[0]=float(next.inertia)
	mass_properties=next
	last_transition=receipt
	last_transition["added_mass"]=added
	last_transition["removed_mass"]=removed

func _apply_loading(conserve: bool=true) -> void:
	if ballast!=applied_ballast or trim!=applied_trim:
		var next:=Mass.properties(base_mass,base_inertia,ballast,_ballast_position(trim),flood)
		var delta_mass: float=ballast-applied_ballast
		var source:=_ballast_position(trim if delta_mass>=0.0 else applied_trim)
		var pose: Transform2D=equipment._pose(0)
		var incoming: Vector2=equipment._velocity(0,pose*source)
		_transition(next,maxf(0.0,delta_mass),maxf(0.0,-delta_mass),incoming,source,conserve)
		applied_ballast=ballast
		applied_trim=trim
	if not pending_flood.is_empty():
		var next:=Mass.properties(base_mass,base_inertia,ballast,_ballast_position(trim),pending_flood)
		var delta_mass: float=float(pending_flood.mass)-float(flood.get("mass",0.0))
		var added: float=maxf(0.0,delta_mass)
		var removed: float=maxf(0.0,-delta_mass)
		# Skipped observations use cumulative transfer counters. Absolute loading
		# replaces mass, so repeated observations cannot add the same water twice.
		if flood.is_empty() or flood.has("ingress_total") or flood.has("cumulative_ingress"):
			var quantum: float=maxf(1.0,float(pending_flood.get("quantity_per_cell",1)))
			var density: float=float(pending_flood.get("water_density",0.02))
			var in_count: float=float(pending_flood.get("ingress_total",pending_flood.get("cumulative_ingress",0)))
			var out_count: float=float(pending_flood.get("discharge_total",pending_flood.get("cumulative_discharge",0)))
			var old_in: float=float(flood.get("ingress_total",flood.get("cumulative_ingress",0)))
			var old_out: float=float(flood.get("discharge_total",flood.get("cumulative_discharge",0)))
			var cumulative_added: float=maxf(0.0,in_count-old_in)*density/quantum
			var cumulative_removed: float=maxf(0.0,out_count-old_out)*density/quantum
			if absf(cumulative_added-cumulative_removed-delta_mass)<0.00001:
				added=cumulative_added
				removed=cumulative_removed
		var source: Vector2=pending_flood.center_of_mass_local
		var outlet: Vector2=flood.get("center_of_mass_local",source)
		var incoming: Vector2=pending_flood.get("incoming_velocity",Vector2.ZERO)
		_transition(next,added,removed,incoming,source,conserve,outlet)
		flood=pending_flood.duplicate(true)
		pending_flood.clear()
	rig._total_mass=0.0
	for part: int in range(rig._parts.size()):
		if not rig._detached.has(part): rig._total_mass+=rig._parts[part].mass

func cancel() -> void:
	previous_buttons.clear()
	external_drives.clear()
	equipment.cancel()
	diagnostics["gravity_multiplier"]=float(settings.base_gravity_multiplier)
	for key: String in ["pump","unweight","brace"]: diagnostics[key]=false
	if diagnostics.has("attached_mass"): diagnostics["effective_weight"]=float(diagnostics.attached_mass)*rig._gravity*float(settings.base_gravity_multiplier)

func _outside_hull(point: Vector2) -> bool:
	for rectangle: Dictionary in rig.collision_rects(0):
		if Rect2(Vector2(rectangle.center)-Vector2(rectangle.size)*0.5,rectangle.size).has_point(point): return false
	return true

func _exterior_breach(contact_local: Vector2,normal_local: Vector2) -> Vector2:
	# Verify the exterior sample against the actual compound hull before
	# retaining a fluid opening, including oblique impacts and shape seams.
	var candidate: Vector2=contact_local-normal_local.normalized()*1.5
	if _outside_hull(candidate): return candidate
	for distance: float in [1.5,2.5,3.5]:
		for direction: Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
			candidate=contact_local+direction*distance
			if _outside_hull(candidate): return candidate
	return Vector2.INF

func _marine_advance(dt: float) -> void:
	if int(flood_settings.version)!=2: return
	var hull: RigidBody2D=rig._parts[0]
	var pose: Transform2D=equipment._pose(0)
	if bool(flood_settings.damage_enabled):
		# Completed Rapier contacts cause persistent seal damage at their actual
		# local impact points. The collider remains structurally intact; native
		# Water admission independently requires the saved breach to be wet.
		var direct: PhysicsDirectBodyState2D=PhysicsServer2D.body_get_direct_state(hull.get_rid())
		if direct!=null:
			var impulses: Array[float]=[0.0,0.0]
			var points: Array[Vector2]=[Vector2.ZERO,Vector2.ZERO]
			for index: int in range(mini(direct.get_contact_count(),8)):
				var other: RID=direct.get_contact_collider(index)
				var own_part: bool=false
				for part: RigidBody2D in rig._parts:
					if part.get_rid()==other: own_part=true
				if own_part: continue
				var impulse: float=direct.get_contact_impulse(index).length()
				# The pinned Rapier backend returns a world normal despite the
				# method's historical "local" name (qualified oblique wall hit).
				var normal: Vector2=direct.get_contact_local_normal(index).rotated(-pose.get_rotation())
				var point: Vector2=_exterior_breach(pose.affine_inverse()*direct.get_contact_local_position(index),normal)
				if not is_finite(impulse) or not point.is_finite() or absf(point.x)>64.0 or absf(point.y)>64.0: continue
				var compartment: int=0 if point.x<0.0 else 1
				if impulse>impulses[compartment]:
					impulses[compartment]=impulse
					points[compartment]=point
			for compartment: int in 2:
				var excess: float=impulses[compartment]-hull.mass*32.0
				if excess<=0.0: continue
				var key: String="breach_a" if compartment==0 else "breach_b"
				flood_settings[key]=minf(1.0,float(flood_settings[key])+minf(0.35,excess/(hull.mass*160.0)))
				flood_settings[key+"_x"]=points[compartment].x
				flood_settings[key+"_y"]=points[compartment].y
				last_damage={"tick":rig._tick,"compartment":compartment,"impulse":impulses[compartment],
					"point_local":points[compartment],"severity":flood_settings[key]}
	if bool(flood_settings.emergency_blow) or bool(flood_settings.bilge): return
	if bool(settings.get("level_trim",false)) and (bool(flood_settings.depth_hold) or float(flood_settings.tank_fill)>=0.0):
		# Optional installed trim governor commands the same finite internal
		# Water pump as manual trim. It cannot apply a pitch force, invent tank
		# capacity, or compensate unavailable Water or a competing open valve.
		var angular: float=PhysicsServer2D.body_get_state(hull.get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
		flood_settings.tank_trim=clampf(-1.5*sin(pose.get_rotation())-0.8*angular,-1.0,1.0)
	if not bool(flood_settings.depth_hold): return
	var dry: float=base_mass+ballast
	var displacement: float=0.0
	for part: int in rig._parts.size():
		if rig._detached.has(part): continue
		if part>0: dry+=rig._parts[part].mass
		for rectangle: Dictionary in rig.collision_rects(part):
			displacement+=Vector2(rectangle.size).x*Vector2(rectangle.size).y*water_density_value
	neutral_tank_fill=(displacement-dry)/maxf(0.001,168.0*water_density_value)
	var velocity: Vector2=PhysicsServer2D.body_get_state(hull.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var error: float=float(flood_settings.depth_target)-pose.origin.y
	# The bounded depth governor changes only metered Water demand. The actual
	# force balance, pump rate, exterior Water and damaged seals determine motion.
	var demand: float=neutral_tank_fill+depth_integral+0.018*error-0.065*velocity.y
	var change: float=0.0015*error*dt
	# Slow bounded integration compensates wet sampling and changing cargo
	# immersion. Anti-windup stops an unreachable target
	# from accumulating an unbounded request. It still actuates only pumps.
	if (demand>0.0 and demand<1.0) or (demand>=1.0 and change<0.0) or (demand<=0.0 and change>0.0):
		depth_integral=clampf(depth_integral+change,-1.0,1.0)
	flood_settings.tank_fill=clampf(neutral_tank_fill+depth_integral+0.018*error-0.065*velocity.y,0.0,1.0)

func advance(action: Dictionary,dt: float) -> void:
	coupled_delta=dt
	_marine_advance(dt)
	var buttons:=Controller.normalized_buttons(action.get("boat",{}))
	if bool(buttons.get("ballast",false)) and not bool(previous_buttons.get("ballast",false)):
		var capacity: float=equipment.geometry.ballast_capacity
		var stage: int=(int(round(ballast/capacity*4.0))+1)%5
		ballast=capacity*float(stage)/4.0
	if bool(buttons.get("bilge",false)) and not bool(previous_buttons.get("bilge",false)):
		flood_settings.bilge=not bool(flood_settings.bilge)
	previous_buttons=buttons.duplicate()
	trim=clampf(trim+clampf(float(action.get("trim",0.0)),-1.0,1.0)*0.6*dt,-1.0,1.0)
	settings.ballast=ballast
	settings.trim=trim
	_apply_loading()
	if not rig.fault.is_empty():
		rig.complete_step()
		return
	var body: RigidBody2D=rig._parts[0]
	var pose: Transform2D=equipment._pose(0)
	var velocity: Vector2=PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var angular: float=PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
	acceleration=(velocity-previous_velocity)/dt
	previous_velocity=velocity
	var wetness: float=float(rig._hydro_observation.get("propulsor_wetness",0.0)) if rig._tick-rig._hydro_received_step<=2 else 0.0
	var mount: Vector2=Vector2(rig._definition.propulsor_mount)-body.center_of_mass
	var arm: Vector2=mount.rotated(pose.get_rotation())
	var propulsor_velocity: Vector2=velocity+Vector2(-angular*arm.y,angular*arm.x)
	var propulsor_flow: Vector2=rig._hydro_observation.get("propulsor_flow",rig._hydro_observation.get("mean_flow",Vector2.ZERO)) if rig._tick-rig._hydro_received_step<=2 else Vector2.ZERO
	var propulsor_speed: float=(propulsor_velocity-propulsor_flow).dot(Vector2.RIGHT.rotated(pose.get_rotation()))
	var response: Dictionary=rig._boat_controller.advance(action,pose.get_rotation(),mount,wetness,dt,angular,body.inertia,propulsor_speed,body.mass)
	response["propulsor_flow"]=propulsor_flow
	var gear: Dictionary=equipment.advance(action,dt,float(response.gravity_multiplier))
	var forces: Array=gear.forces
	var torques: Array=gear.torques
	forces[0]+=Vector2(response.force)
	torques[0]+=float(response.torque)
	external_drives.clear()
	for part: int in range(rig._parts.size()):
		PhysicsServer2D.body_set_constant_force(rig._parts[part].get_rid(),forces[part])
		PhysicsServer2D.body_set_constant_torque(rig._parts[part].get_rid(),torques[part])
		external_drives.append(Vector2(forces[part]).length_squared()>0.000001 or absf(float(torques[part]))>0.000001)
	rig._last_impulse=Vector2(forces[0])*dt+Vector2(equipment.last_kick)
	rig._last_torque_impulse=float(torques[0])*dt
	rig._last_energy_used=0.0
	diagnostics={"attached_mass":gear.attached_mass,"effective_weight":gear.effective_weight,
		"hull_mass":body.mass,"center_of_mass_local":body.center_of_mass,"center_of_mass":pose*body.center_of_mass,
		"inertia":body.inertia,"ballast":ballast,"trim":trim,"water_mass":float(flood.get("mass",0.0)),
		"acceleration":acceleration,"linear_velocity":velocity,"angular_velocity":angular,
		"position":pose.origin,"attitude":pose.get_rotation(),"gravity_multiplier":response.gravity_multiplier,
		"parameters":settings.duplicate(true),"flood_settings":flood_settings.duplicate(true),
		"flooding":flood.duplicate(true),"mass_transition":last_transition.duplicate(true)}
	diagnostics["damage"]=last_damage.duplicate(true)
	diagnostics["neutral_tank_fill"]=neutral_tank_fill
	diagnostics["depth_integral"]=depth_integral
	diagnostics.merge(equipment.observation(),true)
	response.merge(diagnostics,true)
	rig._boat_state=response

func state() -> Dictionary:
	var result: Dictionary=diagnostics.duplicate(true)
	result["parameters"]=settings.duplicate(true)
	result["flood_settings"]=flood_settings.duplicate(true)
	result["flooding"]=flood.duplicate(true)
	result["mass_properties"]=mass_properties.duplicate(true)
	var body: RigidBody2D=rig._parts[0]
	var pose: Transform2D=equipment._pose(0)
	result["hull_mass"]=body.mass
	result["inertia"]=body.inertia
	result["center_of_mass_local"]=body.center_of_mass
	result["center_of_mass"]=pose*body.center_of_mass
	result["water_mass"]=float(flood.get("mass",0.0))
	var attached_mass: float=0.0
	var center:=Vector2.ZERO
	for part: int in range(rig._parts.size()):
		if rig._detached.has(part): continue
		var item: RigidBody2D=rig._parts[part]
		attached_mass+=item.mass
		center+=(equipment._pose(part)*item.center_of_mass)*item.mass
	if attached_mass>0.0: center/=attached_mass
	var assembly_inertia: float=0.0
	for part: int in range(rig._parts.size()):
		if rig._detached.has(part): continue
		var item: RigidBody2D=rig._parts[part]
		var position: Vector2=equipment._pose(part)*item.center_of_mass
		assembly_inertia+=item.inertia+item.mass*position.distance_squared_to(center)
	result["attached_mass"]=attached_mass
	result["assembly_center_of_mass"]=center
	result["assembly_inertia"]=assembly_inertia
	result["gravity_multiplier"]=rig._boat_controller.gravity_multiplier
	result["effective_weight"]=attached_mass*rig._gravity*rig._boat_controller.gravity_multiplier
	result["flotation"]=_flotation_readback(attached_mass)
	result.merge(equipment.observation(),true)
	return result


# Copied native observations of all currently attached parts. This is a
# diagnostic, never a surface target, stabilizer or command to the World.
func _flotation_readback(attached_mass: float) -> Dictionary:
	var result := {"available":false,"reason":"Waiting for current native displacement samples.",
		"coupled_delta":coupled_delta,"water_density":water_density_value,"fluid_gravity":rig._gravity,
		"attached_parts":0,"observed_parts":0,"oldest_sample_age":0}
	var area := 0.0
	var displaced := 0.0
	var center := Vector2.ZERO
	var buoyancy := Vector2.ZERO
	var resistance := Vector2.ZERO
	for part: int in rig._parts.size():
		if rig._detached.has(part): continue
		result.attached_parts += 1
		var age: int = rig._tick-int(rig._boat_hydro_steps.get(part,-1000))
		result.oldest_sample_age = maxi(int(result.oldest_sample_age),age)
		var reading: Dictionary = rig._boat_hydro_parts.get(part,{})
		if age < 0 or age > 2 or reading.is_empty(): continue
		result.observed_parts += 1
		area += float(reading.get("area",0.0))
		var wet: float = float(reading.get("wet_area",0.0))
		displaced += wet
		center += Vector2(reading.get("center_of_buoyancy",Vector2.ZERO))*wet
		buoyancy += Vector2(reading.get("buoyancy_impulse",Vector2.ZERO))
		resistance += Vector2(reading.get("resistance_impulse",Vector2.ZERO))
	if result.observed_parts != result.attached_parts or coupled_delta <= 0.0 or area <= 0.0: return result
	var weight: float = attached_mass*rig._gravity*rig._boat_controller.gravity_multiplier
	var capacity: float = area*water_density_value*rig._gravity
	var pose: Transform2D = equipment._pose(0)
	var velocity: Vector2 = PhysicsServer2D.body_get_state(rig._parts[0].get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var relative: Vector2 = velocity-Vector2(rig._hydro_observation.get("mean_flow",Vector2.ZERO))
	var hull_length: float = float(rig._hydro_observation.get("hull_length",0.0))
	var hull_depth: float = float(rig._hydro_observation.get("hull_depth",0.0))
	var hull_wet_area: float = float(rig._hydro_observation.get("wet_area",0.0))
	result.merge({"available":true,"reason":"","displaced_area":displaced,"full_displacement_area":area,
		"displaced_mass":displaced*water_density_value,"full_displacement_mass":area*water_density_value,
		"center_of_buoyancy":center/displaced if displaced>0.0 else pose.origin,
		"buoyancy_force":buoyancy/coupled_delta,"resistance_force":resistance/coupled_delta,
		"effective_weight":weight,"full_buoyancy_force":capacity,"full_buoyancy_reserve":capacity-weight,
		"required_submerged_fraction":weight/capacity if capacity>0.0 else INF,
		"supported_weight_fraction":-buoyancy.y/(coupled_delta*weight) if weight>0.0 else 0.0,
		"hull_water_relative_velocity":relative,"overloaded":weight>capacity,
		"hull_length":hull_length if hull_length>0.0 else null,"hull_depth":hull_depth if hull_depth>0.0 else null,
		"hull_mean_draft":hull_wet_area/hull_length if hull_length>0.0 else null,
		"draft_scope":"native hull wet area / full longitudinal span; mean immersed section depth, not maximum keel depth or authored-waterline offset",
		"scope":"attached native hull and equipment; excludes contact, tether, legacy overlap and parcel forces"},true)
	return result

func export_state() -> Dictionary:
	var water: Dictionary=pending_flood if not pending_flood.is_empty() else flood
	var center: Vector2=water.get("center_of_mass_local",Vector2.ZERO)
	var result: Dictionary={"version":1,"parameters":settings.duplicate(true),"flood_settings":flood_settings.duplicate(true),
		"equipment":equipment.export_state(),"flood_loading":{"mass":float(water.get("mass",0.0)),
			"inertia":float(water.get("inertia",0.0)),"center_of_mass_local":[center.x,center.y]}}
	if int(flood_settings.version)==2:
		result.version=2
		result["depth_integral"]=depth_integral
	return result

func restore_state(value: Dictionary) -> bool:
	if not value.has_all(["version","parameters","flood_settings","equipment","flood_loading"]): return false
	if not value.version is int or value.version not in [1,2] or value.size()!=(5 if value.version==1 else 6): return false
	if value.version==2 and not Profile._range(value.get("depth_integral"),-1.0,1.0): return false
	if not value.parameters is Dictionary or not Profile.validate_boat(value.parameters).is_empty(): return false
	if not _valid_flood_settings(value.flood_settings) or not value.equipment is Dictionary or not equipment.can_restore_state(value.equipment): return false
	if bool(value.parameters.get("level_trim",false)) and int(value.flood_settings.version)!=2: return false
	if not value.flood_loading is Dictionary or value.flood_loading.size()!=3 or not value.flood_loading.has_all(["mass","inertia","center_of_mass_local"]): return false
	var loading: Dictionary=value.flood_loading
	if not Profile._range(loading.mass,0.0,32.0) or not Profile._range(loading.inertia,0.0,10000.0): return false
	if not loading.center_of_mass_local is Array or loading.center_of_mass_local.size()!=2: return false
	for component: Variant in loading.center_of_mass_local:
		if not Profile._range(component,-32.0,32.0): return false
	if not rig._detached.is_empty(): return false
	var saved_mode: String=str(value.parameters.get("anchor_mode","laboratory"))
	if saved_mode=="laboratory" and (value.equipment.anchor_state in ["physical","retrieving"] or 3 in value.equipment.detached_parts): return false
	if saved_mode=="physical" and value.equipment.anchor_state=="laboratory": return false
	var candidate: Dictionary=Profile.resolved_tuning(value.parameters)
	var water_loading: Dictionary={"mass":float(loading.mass),"inertia":float(loading.inertia),"center_of_mass_local":Vector2(loading.center_of_mass_local[0],loading.center_of_mass_local[1])}
	if Mass.properties(base_mass,base_inertia,float(candidate.ballast),_ballast_position(float(candidate.trim)),water_loading).is_empty(): return false
	var water: Dictionary=value.flood_settings.duplicate(true)
	water.erase("version")
	candidate.merge(water,true)
	# All validation precedes mutation. Restore is for a fresh paused owner;
	# actual retained transforms and velocities are installed by its session.
	if not parameters(candidate): return false
	pending_flood={"mass":float(loading.mass),"inertia":float(loading.inertia),
		"center_of_mass_local":Vector2(loading.center_of_mass_local[0],loading.center_of_mass_local[1])}
	_apply_loading(false)
	if not equipment.restore_state(value.equipment): return false
	depth_integral=float(value.get("depth_integral",0.0))
	cancel()
	rig._boat_controller.cancel()
	return true
