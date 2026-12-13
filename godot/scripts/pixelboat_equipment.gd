extends RefCounted
const Controller = preload("res://scripts/pixelboat_controller.gd")
var rig: Node2D
var settings: Dictionary = {}
var geometry: Dictionary = {}
var previous_buttons: Dictionary = {}
var anchor_state: String = "stowed"
var drogue_state: String = "stowed"
var anchor_point := Vector2.ZERO
var anchor_length: float = 0.0
var drogue_length: float = 0.0
var anchor_load: float = 0.0
var drogue_load: float = 0.0
var anchor_part: int = -1
var drogue_part: int = -1
var payload_parts: Array[int] = []
var cooldown: float = 0.0
var releases: int = 0
var breaks: int = 0
var last_kick := Vector2.ZERO
var last_release: Dictionary = {}
# Transient held-control winch. No new actor, Water owner or persisted cable.
var cargo_target: int = -1
var cargo_load: float = 0.0
var cargo_recoveries: int = 0
# Cross-vessel lines belong to the session's one main-thread marine manager.
# These copied values join existing per-vessel voyage persistence and displays.
var tow_saved: Dictionary = {}
var tow_view: Dictionary = {"state":"stowed"}

func configure(owner: Node2D, value: Dictionary) -> void:
	rig=owner
	settings=value.duplicate(true)
	geometry=rig._definition.boat_equipment.duplicate(true)
	for index: int in range(rig._part_defs.size()):
		match str(rig._part_defs[index].get("role","")):
			"boat_payload": payload_parts.append(index)
			"boat_anchor": anchor_part=index
			"boat_drogue": drogue_part=index

func cancel() -> void:
	previous_buttons.clear()
	last_kick=Vector2.ZERO
	cargo_target=-1
	cargo_load=0.0

func anchor_attachment() -> Vector2:
	return Vector2(geometry.anchor_attachment)+Vector2(float(settings.anchor_offset_x),float(settings.anchor_offset_y))

func _pose(index: int) -> Transform2D:
	return PhysicsServer2D.body_get_state(rig._parts[index].get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)

func _velocity(index: int, point: Vector2) -> Vector2:
	var body: RigidBody2D=rig._parts[index]
	var velocity: Vector2=PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var angular: float=PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
	var arm: Vector2=point-_pose(index)*body.center_of_mass
	return velocity+Vector2(-arm.y,arm.x)*angular

func _release(part: int) -> bool:
	if part<=0 or part>=rig._parts.size() or rig._detached.has(part): return false
	var body: RigidBody2D=rig._parts[part]
	var pose: Transform2D=_pose(part)
	var velocity: Vector2=_velocity(part,pose*body.center_of_mass)
	for joint: Dictionary in rig._joints:
		if int(joint.b)!=part or not bool(joint.get("enabled",false)): continue
		for key: String in ["node","guide_node","spring_node"]:
			if joint.has(key) and is_instance_valid(joint[key]):
				joint[key].free()
				joint[key]=null
		joint.enabled=false
	rig._detached[part]=0.0
	# Body identity, mass and solver velocity survive release. The hull never
	# includes this independently represented payload's mass.
	last_release={"part":part,"mass":body.mass,"position":pose.origin,"velocity":velocity,"momentum":body.mass*velocity}
	releases+=1
	return true

func _stow(part: int,require_near: bool=true) -> bool:
	var hull: Transform2D=_pose(0)
	var pose: Transform2D=_pose(part)
	var target: Vector2=hull*Vector2(rig._part_defs[part].offset)
	if require_near and pose.origin.distance_to(target)>5.0: return false
	var made: int=0
	for joint: Dictionary in rig._joints:
		if int(joint.b)!=part: continue
		if is_instance_valid(joint.get("node")): joint.node.free()
		var point: Vector2=pose*Vector2(-1.2 if made==0 else 1.2,0)
		var pin:=PinJoint2D.new()
		pin.position=rig.to_local(point)
		pin.softness=0.0
		rig._attach_joint_node(pin,0,part,5000.0)
		joint.node=pin
		joint.enabled=true
		joint.anchor_a_local=hull.affine_inverse()*point
		joint.anchor_b_local=pose.affine_inverse()*point
		joint.initial_relative_angle=pose.get_rotation()-hull.get_rotation()
		made+=1
	for index: int in range(rig._parts.size()):
		if index==part: continue
		var other: RigidBody2D=rig._parts[index]
		if not rig._detached.has(index) or float(rig._detached[index])<0.2:
			other.add_collision_exception_with(rig._parts[part])
			rig._parts[part].add_collision_exception_with(other)
		else:
			other.remove_collision_exception_with(rig._parts[part])
			rig._parts[part].remove_collision_exception_with(other)
	rig._detached.erase(part)
	return made==2

func toggle_anchor() -> void:
	if settings.anchor_mode=="laboratory":
		if anchor_state=="laboratory": anchor_state="stowed"
		else:
			anchor_length=float(settings.tether_length)
			anchor_point=_pose(0)*anchor_attachment()+Vector2(0,anchor_length)
			anchor_state="laboratory"
		return
	if anchor_state=="physical": anchor_state="retrieving"
	elif anchor_state=="retrieving": anchor_state="physical"
	else:
		_release(anchor_part)
		anchor_length=float(settings.tether_length)
		anchor_state="physical"

func toggle_drogue() -> void:
	if drogue_state=="deployed": drogue_state="retrieving"
	elif drogue_state=="retrieving": drogue_state="deployed"
	else:
		_release(drogue_part)
		drogue_length=float(settings.tether_length)
		drogue_state="deployed"

static func tether(a: Vector2,b: Vector2,va: Vector2,vb: Vector2,length: float,slack: float,
		stiffness: float,damping: float,maximum: float,threshold: float,dt: float,reduced_mass: float) -> Dictionary:
	var delta:=b-a
	var distance:=delta.length()
	var extension: float=maxf(0.0,distance-length-slack)
	if extension<=0.0 or distance<0.0001:
		return {"force":Vector2.ZERO,"load":0.0,"raw_load":0.0,"broken":false,"distance":distance}
	var direction:=delta/distance
	var relative: float=(vb-va).dot(direction)
	var raw: float=maxf(0.0,stiffness*extension+damping*relative)
	if threshold>0.0 and raw>threshold:
		return {"force":Vector2.ZERO,"load":0.0,"raw_load":raw,"broken":true,"distance":distance}
	# Implicit spring-damper response remains bounded for light equipment.
	var divisor: float=1.0+(damping*dt+stiffness*dt*dt)/maxf(0.02,reduced_mass)
	var load_value: float=minf(maximum,raw/divisor)
	return {"force":direction*load_value,"load":load_value,"raw_load":raw,"broken":false,"distance":distance}

func _load_tether(forces: Array,torques: Array,part: int,attachment: Vector2,target: Vector2,length: float,dt: float) -> Dictionary:
	var a: Vector2=_pose(0)*attachment
	var hull: RigidBody2D=rig._parts[0]
	var mass_value: float=hull.mass
	var target_velocity:=Vector2.ZERO
	if part>=0:
		mass_value=1.0/(1.0/hull.mass+1.0/rig._parts[part].mass)
		target_velocity=_velocity(part,target)
	var receipt:=tether(a,target,_velocity(0,a),target_velocity,length,float(settings.tether_slack),
		float(settings.tether_stiffness),float(settings.tether_damping),float(settings.tether_max_force),
		float(settings.break_threshold),dt,mass_value)
	var force: Vector2=receipt.force
	forces[0]+=force
	torques[0]+=(a-_pose(0)*hull.center_of_mass).cross(force)
	if part>=0:
		forces[part]-=force
		torques[part]-=(target-_pose(part)*rig._parts[part].center_of_mass).cross(force)
	return receipt

# Recover only existing, detached payload parts of this vessel. A finite
# equal/opposite cradle winch moves them physically; stow binds their actual
# retained pose only after proximity and relative velocity are acceptable.
func _recover_cargo(forces: Array,torques: Array,dt: float) -> int:
	var hull: RigidBody2D=rig._parts[0]
	var hull_pose: Transform2D=_pose(0)
	if not payload_parts.has(cargo_target) or not rig._detached.has(cargo_target):
		cargo_target=-1
		var best: float=48.0
		for part: int in payload_parts:
			if not rig._detached.has(part): continue
			var distance: float=_pose(part).origin.distance_to(hull_pose*Vector2(rig._part_defs[part].offset))
			if distance<best:
				best=distance
				cargo_target=part
	if cargo_target<0: return -1
	var part: int=cargo_target
	var cargo: RigidBody2D=rig._parts[part]
	var cargo_pose: Transform2D=_pose(part)
	var a: Vector2=hull_pose*Vector2(rig._part_defs[part].offset)
	var b: Vector2=cargo_pose*cargo.center_of_mass
	var distance: float=a.distance_to(b)
	var va: Vector2=_velocity(0,a)
	var vb: Vector2=_velocity(part,b)
	if not is_finite(distance) or not va.is_finite() or not vb.is_finite() or distance>64.0:
		cargo_target=-1
		return -1
	var spin_difference: float=absf(float(PhysicsServer2D.body_get_state(hull.get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))-float(PhysicsServer2D.body_get_state(cargo.get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)))
	if distance<=4.5 and (vb-va).length()<=6.0 and spin_difference<=2.5 and _stow(part):
		cargo_target=-1
		cargo_recoveries+=1
		return part
	var reduced_mass: float=1.0/(1.0/hull.mass+1.0/cargo.mass)
	var receipt:=tether(a,b,va,vb,0.0,0.5,48.0,12.0,160.0,0.0,dt,reduced_mass)
	var force: Vector2=receipt.force
	cargo_load=float(receipt.load)
	forces[0]+=force
	torques[0]+=(a-hull_pose*hull.center_of_mass).cross(force)
	forces[part]-=force
	torques[part]-=(b-cargo_pose*cargo.center_of_mass).cross(force)
	return -1

func advance(action: Dictionary,dt: float,gravity_multiplier: float) -> Dictionary:
	var buttons:=Controller.normalized_buttons(action.get("boat",{}))
	var edges: Dictionary={}
	for key: String in ["anchor","ballast","kick","drop","drogue","bilge"]:
		edges[key]=bool(buttons.get(key,false)) and not bool(previous_buttons.get(key,false))
	previous_buttons=buttons.duplicate()
	cooldown=maxf(0.0,cooldown-dt)
	last_kick=Vector2.ZERO
	if edges.anchor: toggle_anchor()
	if edges.drogue: toggle_drogue()
	if edges.drop:
		for part: int in payload_parts:
			if _release(part): break
	if edges.kick and cooldown<=0.0:
		var pose: Transform2D=_pose(0)
		last_kick=Vector2(float(settings.kick_impulse),0).rotated(pose.get_rotation())
		PhysicsServer2D.body_apply_impulse(rig._parts[0].get_rid(),last_kick,
			Vector2(rig._definition.propulsor_mount).rotated(pose.get_rotation()))
		cooldown=float(settings.kick_cooldown)
	var forces: Array=[]
	var torques: Array=[]
	var attached_mass: float=0.0
	for part: int in range(rig._parts.size()):
		forces.append(Vector2.ZERO)
		torques.append(0.0)
		if not rig._detached.has(part):
			attached_mass+=rig._parts[part].mass
			forces[part]=Vector2(0,rig._parts[part].mass*rig._gravity*(gravity_multiplier-1.0))
	anchor_load=0.0
	drogue_load=0.0
	cargo_load=0.0
	if bool(buttons.get("recover",false)) and not bool(edges.drop):
		var captured: int=_recover_cargo(forces,torques,dt)
		if captured>=0:
			attached_mass+=rig._parts[captured].mass
			forces[captured]+=Vector2(0,rig._parts[captured].mass*rig._gravity*(gravity_multiplier-1.0))
	else: cargo_target=-1
	if anchor_state=="laboratory":
		var receipt:=_load_tether(forces,torques,-1,anchor_attachment(),anchor_point,anchor_length,dt)
		anchor_load=float(receipt.load)
		if receipt.broken:
			anchor_state="broken"
			breaks+=1
	elif anchor_state in ["physical","retrieving"]:
		var retrieving: bool=anchor_state=="retrieving"
		if retrieving: anchor_length=maxf(0.0,anchor_length-float(settings.reel_speed)*dt)
		# Retrieve to the authored carry point, not the operational bow fitting.
		var attachment: Vector2=rig._part_defs[anchor_part].offset if retrieving else anchor_attachment()
		var receipt:=_load_tether(forces,torques,anchor_part,attachment,_pose(anchor_part).origin,anchor_length,dt)
		anchor_load=float(receipt.load)
		if receipt.broken:
			anchor_state="broken"
			breaks+=1
		elif retrieving and _stow(anchor_part): anchor_state="stowed"
	if drogue_state in ["deployed","retrieving"]:
		var retrieving: bool=drogue_state=="retrieving"
		if retrieving: drogue_length=maxf(0.0,drogue_length-float(settings.reel_speed)*dt)
		var attachment: Vector2=rig._part_defs[drogue_part].offset if retrieving else geometry.drogue_attachment
		var receipt:=_load_tether(forces,torques,drogue_part,attachment,_pose(drogue_part).origin,drogue_length,dt)
		drogue_load=float(receipt.load)
		if receipt.broken:
			drogue_state="broken"
			breaks+=1
		elif retrieving and _stow(drogue_part): drogue_state="stowed"
	if rig._detached.has(drogue_part):
		# Auxiliaries obey the same semantic age bound as the hull propulsor.
		var hydro: Dictionary=rig._boat_hydro_parts.get(drogue_part,{}) if rig._tick-int(rig._boat_hydro_steps.get(drogue_part,-1000))<=2 else {}
		var wetness: float=clampf(float(hydro.get("wet_area",0.0))/maxf(1.0,float(hydro.get("area",1.0))),0.0,1.0)
		var body: RigidBody2D=rig._parts[drogue_part]
		var relative: Vector2=_velocity(drogue_part,_pose(drogue_part)*body.center_of_mass)-Vector2(hydro.get("mean_flow",Vector2.ZERO))
		var coefficient: float=float(settings.drogue_drag)*wetness
		forces[drogue_part]-=relative*coefficient/(1.0+coefficient*dt/body.mass)
	return {"forces":forces,"torques":torques,"edges":edges,"attached_mass":attached_mass,
		"effective_weight":attached_mass*rig._gravity*gravity_multiplier}

func observation() -> Dictionary:
	var payload_count: int=0
	for part: int in payload_parts:
		if not rig._detached.has(part): payload_count+=1
	return {"anchor_state":anchor_state,"anchor_point":anchor_point,"anchor_length":anchor_length,
		"anchor_attachment":Vector2(rig._part_defs[anchor_part].offset) if anchor_state=="retrieving" else anchor_attachment(),
		"drogue_attachment":Vector2(rig._part_defs[drogue_part].offset) if drogue_state=="retrieving" else Vector2(geometry.drogue_attachment),
		"anchor_load":anchor_load,"anchor_part":anchor_part,"drogue_state":drogue_state,"drogue_length":drogue_length,
		"drogue_load":drogue_load,"drogue_part":drogue_part,"payload_count":payload_count,
		"cargo_target":cargo_target,"cargo_load":cargo_load,"cargo_recoveries":cargo_recoveries,
		"tow":tow_view.duplicate(true),
		"payload_releases":payload_parts.size()-payload_count,"equipment_releases":releases,
		"constraint_breaks":breaks,"kick_cooldown":cooldown,"last_kick":last_kick,"last_release":last_release.duplicate(true),
		"tether_law":"unilateral implicit spring-damper; force and overload bounded",
		"body_count":rig._parts.size(),"joint_count":rig.physical_joint_count()}

func export_state() -> Dictionary:
	var detached: Array=rig._detached.keys()
	var grace: Array=[]
	for part: int in detached: grace.append(clampf(float(rig._detached[part]),0.0,0.2))
	var result: Dictionary={"anchor_state":anchor_state,"drogue_state":drogue_state,"anchor_point":[anchor_point.x,anchor_point.y],
		"anchor_length":anchor_length,"drogue_length":drogue_length,"detached_parts":detached,"detached_grace_elapsed":grace,"kick_cooldown":cooldown}
	if not tow_saved.is_empty(): result["tow"]=tow_saved.duplicate(true)
	return result

static func valid_saved_tow(value: Variant) -> bool:
	if not value is Dictionary: return false
	if value.is_empty(): return true
	if value.size()!=10 or not value.has_all(["version","state","target_instance","target_part","source_local","target_local","length","winch_work","brake_work","breaks"]): return false
	if not value.version is int or value.version!=1 or value.state not in ["attached","broken","released"]: return false
	if not value.target_instance is int or value.target_instance<1 or value.target_instance>9007199254740991: return false
	if not value.target_part is int or value.target_part<0 or value.target_part>7: return false
	if not value.breaks is int or value.breaks<0 or value.breaks>1000000: return false
	for key: String in ["source_local","target_local"]:
		if not value[key] is Array or value[key].size()!=2: return false
		for component: Variant in value[key]:
			if not (component is float or component is int) or not is_finite(float(component)) or absf(float(component))>64.0: return false
	for key: String in ["length","winch_work","brake_work"]:
		if not (value[key] is float or value[key] is int) or not is_finite(float(value[key])) or float(value[key])<0.0: return false
	return float(value.length)<=300.0 and float(value.winch_work)<=1e12 and float(value.brake_work)<=1e12

static func valid_state(value: Variant) -> bool:
	if not value is Dictionary or value.size()<7 or value.size()>9 or not value.has_all(["anchor_state","drogue_state","anchor_point","anchor_length","drogue_length","detached_parts","kick_cooldown"]): return false
	for key: Variant in value:
		if key not in ["anchor_state","drogue_state","anchor_point","anchor_length","drogue_length","detached_parts","kick_cooldown","detached_grace_elapsed","tow"]: return false
	if value.has("tow") and not valid_saved_tow(value.tow): return false
	if value.anchor_state not in ["stowed","laboratory","physical","retrieving","broken"] or value.drogue_state not in ["stowed","deployed","retrieving","broken"]: return false
	for key: String in ["anchor_length","drogue_length","kick_cooldown"]:
		if not (value[key] is float or value[key] is int) or not is_finite(float(value[key])) or float(value[key])<0.0 or float(value[key])>300.0: return false
	if not value.anchor_point is Array or value.anchor_point.size()!=2: return false
	for item: Variant in value.anchor_point:
		if not (item is float or item is int) or not is_finite(float(item)) or absf(float(item))>1000000.0: return false
	if not value.detached_parts is Array or value.detached_parts.size()>4: return false
	var seen: Dictionary={}
	for item: Variant in value.detached_parts:
		if not item is int or item<1 or item>4 or seen.has(item): return false
		seen[item]=true
	if value.anchor_state in ["physical","retrieving"] and not seen.has(3): return false
	if value.anchor_state=="stowed" and seen.has(3): return false
	if value.drogue_state in ["deployed","retrieving","broken"] and not seen.has(4): return false
	if value.drogue_state=="stowed" and seen.has(4): return false
	if value.has("detached_grace_elapsed"):
		if not value.detached_grace_elapsed is Array or value.detached_grace_elapsed.size()!=value.detached_parts.size(): return false
		for age: Variant in value.detached_grace_elapsed:
			if not (age is float or age is int) or not is_finite(float(age)) or float(age)<0.0 or float(age)>0.2: return false
	return true

func can_restore_state(value: Dictionary) -> bool:
	if not valid_state(value): return false
	for part: int in range(1,rig._parts.size()):
		if part in value.detached_parts: continue
		var target: Vector2=_pose(0)*Vector2(rig._part_defs[part].offset)
		if _pose(part).origin.distance_to(target)>8.0: return false
	return true

func restore_state(value: Dictionary) -> bool:
	if not can_restore_state(value): return false
	for part: int in value.detached_parts: _release(part)
	# Rebind carried apparatus to its actual retained pose. Recovered gear can
	# have a different local pose from the original authored cradle.
	for part: int in range(1,rig._parts.size()):
		if part not in value.detached_parts: _stow(part,false)
	for index: int in range(value.detached_parts.size()):
		var part: int=value.detached_parts[index]
		var age: float=float(value.detached_grace_elapsed[index]) if value.has("detached_grace_elapsed") else 0.0
		rig._detached[part]=age
		if age>=0.2:
			for other: RigidBody2D in rig._parts:
				if other==rig._parts[part]: continue
				other.remove_collision_exception_with(rig._parts[part])
				rig._parts[part].remove_collision_exception_with(other)
	anchor_state=str(value.anchor_state)
	drogue_state=str(value.drogue_state)
	anchor_point=Vector2(value.anchor_point[0],value.anchor_point[1])
	anchor_length=float(value.anchor_length)
	drogue_length=float(value.drogue_length)
	cooldown=float(value.kick_cooldown)
	tow_saved=value.get("tow",{}).duplicate(true)
	tow_view={"state":tow_saved.get("state","stowed")}
	cancel()
	return true
