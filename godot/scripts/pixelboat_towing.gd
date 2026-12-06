extends RefCounted

# One session-owned main-thread operator. A line joins existing bodies at
# retained local fittings, never spawns payloads or changes either body pose.
const Gear=preload("res://scripts/pixelboat_equipment.gd")
const MAX_LINES: int=8
const ATTACH_RANGE: float=96.0
var session: Node2D
var lines: Dictionary={}
var driven: Dictionary={}
var last_tick: int=-1
var last_error: String=""

func configure(owner: Node2D) -> bool:
	close()
	session=owner
	var staged: Dictionary={}
	for index: int in session._rigs.size():
		var rig: Node2D=session._rigs[index]
		if rig._boat_runtime==null: continue
		var saved: Dictionary=rig._boat_runtime.equipment.tow_saved
		if saved.is_empty() or saved.state!="attached": continue
		var source: int=int(session._definitions[index].instance_id)
		var link:=_make_link(source,int(saved.target_instance),int(saved.target_part),saved)
		if link.is_empty() or staged.size()>=MAX_LINES:
			last_error="Saved tow endpoints or bounded line state were refused."
			return false
		staged[source]=link
	lines=staged
	for source: int in lines: _store(lines[source])
	return true

func close() -> void:
	lines.clear()
	driven.clear()
	last_tick=-1
	session=null

func _actor(instance: int,part: int) -> Dictionary:
	if not is_instance_valid(session): return {}
	var slot: int=session.slot_for_instance(instance)
	if slot<0 or slot>=session._rigs.size(): return {}
	var rig: Node2D=session._rigs[slot]
	if not is_instance_valid(rig) or not rig.fault.is_empty() or part<0 or part>=rig._parts.size(): return {}
	var body: RigidBody2D=rig._parts[part]
	if not is_instance_valid(body) or not body.get_rid().is_valid(): return {}
	return {"rig":rig,"body":body,"slot":slot}

func _make_link(source: int,target: int,part: int,saved: Dictionary={}) -> Dictionary:
	if source==target: return {}
	var a:=_actor(source,0)
	var b:=_actor(target,part)
	if a.is_empty() or b.is_empty() or a.rig._boat_runtime==null: return {}
	if part>0 and not b.rig._detached.has(part): return {}
	var fittings_a:=_fittings(a,0,true)
	var fittings_b:=_fittings(b,part,false)
	var local_a: Vector2=fittings_a[0]
	var local_b: Vector2=fittings_b[0]
	var length: float=0.0
	var work: float=0.0
	var brake: float=0.0
	var breaks: int=0
	if not saved.is_empty():
		if not Gear.valid_saved_tow(saved): return {}
		local_a=Vector2(saved.source_local[0],saved.source_local[1])
		local_b=Vector2(saved.target_local[0],saved.target_local[1])
		if not _retained_fitting(local_a,fittings_a) or not _retained_fitting(local_b,fittings_b): return {}
		length=float(saved.length)
		work=float(saved.winch_work)
		brake=float(saved.brake_work)
		breaks=int(saved.breaks)
	else:
		# Both ends are real authored deck fittings. Choose the shortest clear
		# cast, so approaching a casualty from astern does not require passing
		# through it merely to reach the opposite end of the vessel.
		var nearest: float=INF
		for fitting_a: Vector2 in fittings_a:
			for fitting_b: Vector2 in fittings_b:
				var from: Vector2=_pose(a.body)*fitting_a
				var to: Vector2=_pose(b.body)*fitting_b
				var separation: float=from.distance_to(to)
				if separation>ATTACH_RANGE or separation>=nearest: continue
				if not _clear_path(from,to,a.rig,b.rig): continue
				nearest=separation
				local_a=fitting_a
				local_b=fitting_b
		if not is_finite(nearest): return {}
	var point_a: Vector2=_pose(a.body)*local_a
	var point_b: Vector2=_pose(b.body)*local_b
	var distance: float=point_a.distance_to(point_b)
	if not is_finite(distance): return {}
	if saved.is_empty():
		if distance>ATTACH_RANGE or not _clear_path(point_a,point_b,a.rig,b.rig): return {}
		length=maxf(4.0,distance)
	return {"source":source,"target":target,"part":part,"epoch":session.epoch,
		"source_rig":a.rig.get_instance_id(),"target_rig":b.rig.get_instance_id(),
		"source_body":a.body.get_instance_id(),"target_body":b.body.get_instance_id(),
		"source_local":local_a,"target_local":local_b,"length":length,"reel":0.0,
		"state":"attached","load":0.0,"raw_load":0.0,"source_point":point_a,"target_point":point_b,
		"winch_work":work,"brake_work":brake,"breaks":breaks,"power":0.0,"force":Vector2.ZERO,
		"source_torque":0.0,"target_torque":0.0,"angular_residual":0.0}

static func _fittings(actor: Dictionary,part: int,source: bool) -> Array[Vector2]:
	var result: Array[Vector2]=[]
	if part==0 and actor.rig._boat_runtime!=null:
		var equipment: Dictionary=actor.rig._definition.boat_equipment
		result.append(equipment.drogue_attachment if source else equipment.anchor_attachment)
		result.append(equipment.anchor_attachment if source else equipment.drogue_attachment)
	else: result.append(actor.body.center_of_mass)
	return result

static func _retained_fitting(point: Vector2,fittings: Array[Vector2]) -> bool:
	for fitting: Vector2 in fittings:
		if point.distance_squared_to(fitting)<0.00000001: return true
	return false

func _clear_path(a: Vector2,b: Vector2,source: Node2D,target: Node2D) -> bool:
	if not session.bridge._space.is_valid(): return false
	var space: PhysicsDirectSpaceState2D=PhysicsServer2D.space_get_direct_state(session.bridge._space)
	if space==null: return false
	var excluded: Array[RID]=[]
	for body: RigidBody2D in source._parts: excluded.append(body.get_rid())
	for body: RigidBody2D in target._parts: excluded.append(body.get_rid())
	var query:=PhysicsRayQueryParameters2D.create(a,b,1,excluded)
	return space.intersect_ray(query).is_empty()

func attach(source: int,target: int,part: int=0) -> bool:
	if lines.has(source) or lines.size()>=MAX_LINES: return false
	var link:=_make_link(source,target,part)
	if link.is_empty():
		last_error="Reach a real fitting within 96 cells with a clear cable path."
		return false
	lines[source]=link
	_store(link)
	last_error=""
	return true

func attach_nearest(source: int) -> bool:
	var a:=_actor(source,0)
	if a.is_empty() or a.rig._boat_runtime==null: return false
	var choices: Array[Dictionary]=[]
	for index: int in session._rigs.size():
		var target: int=int(session._definitions[index].instance_id)
		if target==source: continue
		var rig: Node2D=session._rigs[index]
		for part: int in rig._parts.size():
			if part>0 and not rig._detached.has(part): continue
			var link:=_make_link(source,target,part)
			if not link.is_empty(): choices.append({"target":target,"part":part,"distance":Vector2(link.source_point).distance_to(link.target_point)})
	choices.sort_custom(func(a_value: Dictionary,b_value: Dictionary) -> bool:
		if a_value.distance!=b_value.distance: return a_value.distance<b_value.distance
		if a_value.target!=b_value.target: return a_value.target<b_value.target
		return a_value.part<b_value.part)
	for choice: Dictionary in choices:
		if attach(source,int(choice.target),int(choice.part)): return true
	last_error="No reachable vessel or released payload is within the cable's 96-cell casting range."
	return false

func has_line(source: int) -> bool:
	return lines.has(source)

func toggle(source: int) -> bool:
	if lines.has(source):
		release(source)
		return true
	return attach_nearest(source)

func release(source: int) -> void:
	if not lines.has(source): return
	var link: Dictionary=lines[source]
	link.state="released"
	link.load=0.0
	link.force=Vector2.ZERO
	_store(link)
	lines.erase(source)

func set_reel(source: int,value: float) -> bool:
	if not is_finite(value) or absf(value)>1.0: return false
	if lines.has(source): lines[source].reel=value
	return true

func cancel_controls(source: int=-1) -> void:
	for id: int in lines:
		if source<0 or id==source: lines[id].reel=0.0

func _matches(link: Dictionary,a: Dictionary,b: Dictionary) -> bool:
	return not a.is_empty() and not b.is_empty() and session.epoch==int(link.epoch) \
		and a.rig.get_instance_id()==int(link.source_rig) and b.rig.get_instance_id()==int(link.target_rig) \
		and a.body.get_instance_id()==int(link.source_body) and b.body.get_instance_id()==int(link.target_body)

func _break(link: Dictionary,reason: String) -> void:
	link.state="broken"
	link.reason=reason
	link.breaks=int(link.breaks)+1
	link.load=0.0
	link.force=Vector2.ZERO
	_store(link)
	lines.erase(int(link.source))

static func _pose(body: RigidBody2D) -> Transform2D:
	return PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)

static func _velocity(body: RigidBody2D,pose: Transform2D,point: Vector2) -> Vector2:
	var linear: Vector2=PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var angular: float=PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
	var arm: Vector2=point-pose*body.center_of_mass
	return linear+Vector2(-arm.y,arm.x)*angular

func advance(delta: float) -> void:
	if is_instance_valid(session) and session.tick==last_tick: return
	driven.clear()
	if not is_instance_valid(session) or not is_finite(delta) or delta<=0.0 or delta>0.1: return
	last_tick=session.tick
	for source: int in lines.keys():
		var link: Dictionary=lines[source]
		var a:=_actor(source,0)
		var b:=_actor(int(link.target),int(link.part))
		if not _matches(link,a,b):
			_break(link,"An endpoint body or session generation retired.")
			continue
		var body_a: RigidBody2D=a.body
		var body_b: RigidBody2D=b.body
		var pose_a:=_pose(body_a)
		var pose_b:=_pose(body_b)
		var point_a: Vector2=pose_a*Vector2(link.source_local)
		var point_b: Vector2=pose_b*Vector2(link.target_local)
		var va:=_velocity(body_a,pose_a,point_a)
		var vb:=_velocity(body_b,pose_b,point_b)
		var arm_a: Vector2=point_a-pose_a*body_a.center_of_mass
		var arm_b: Vector2=point_b-pose_b*body_b.center_of_mass
		var direction: Vector2=point_a.direction_to(point_b)
		var inverse: float=1.0/body_a.mass+1.0/body_b.mass+pow(arm_a.cross(direction),2)/body_a.inertia+pow(arm_b.cross(direction),2)/body_b.inertia
		var settings: Dictionary=a.rig._boat_runtime.equipment.settings
		var old_length: float=link.length
		link.length=clampf(old_length+float(link.reel)*float(settings.reel_speed)*delta,4.0,300.0)
		var result:=Gear.tether(point_a,point_b,va,vb,float(link.length),float(settings.tether_slack),
			float(settings.tether_stiffness),float(settings.tether_damping),float(settings.tether_max_force),
			float(settings.break_threshold),delta,1.0/maxf(0.000001,inverse))
		link.source_point=point_a
		link.target_point=point_b
		link.raw_load=float(result.raw_load)
		if result.broken or not Vector2(result.force).is_finite():
			_break(link,"Cable overload exceeded its breaking load.")
			continue
		var force: Vector2=result.force
		var torque_a: float=arm_a.cross(force)
		var torque_b: float=arm_b.cross(-force)
		PhysicsServer2D.body_apply_central_force(body_a.get_rid(),force)
		PhysicsServer2D.body_apply_torque(body_a.get_rid(),torque_a)
		PhysicsServer2D.body_apply_central_force(body_b.get_rid(),-force)
		PhysicsServer2D.body_apply_torque(body_b.get_rid(),torque_b)
		link.load=float(result.load)
		link.force=force
		link.source_torque=torque_a
		link.target_torque=torque_b
		link.angular_residual=point_a.cross(force)+point_b.cross(-force)
		link.power=force.dot(va-vb)
		link.winch_work=float(link.winch_work)+maxf(0.0,old_length-float(link.length))*float(link.load)
		link.brake_work=float(link.brake_work)+maxf(0.0,float(link.length)-old_length)*float(link.load)
		if force.length_squared()>0.000001:
			driven["%d:%d" % [source,0]]=true
			driven["%d:%d" % [int(link.target),int(link.part)]]=true
		_store(link)

func is_driven(instance: int,part: int) -> bool:
	return driven.has("%d:%d" % [instance,part])

func _store(link: Dictionary) -> void:
	var a:=_actor(int(link.source),0)
	if a.is_empty() or a.rig._boat_runtime==null: return
	if a.rig.get_instance_id()!=int(link.source_rig) or a.body.get_instance_id()!=int(link.source_body): return
	var gear: RefCounted=a.rig._boat_runtime.equipment
	var local_a: Vector2=link.source_local
	var local_b: Vector2=link.target_local
	gear.tow_saved={"version":1,"state":link.state,"target_instance":int(link.target),"target_part":int(link.part),
		"source_local":[local_a.x,local_a.y],"target_local":[local_b.x,local_b.y],"length":float(link.length),
		"winch_work":float(link.winch_work),"brake_work":float(link.brake_work),"breaks":int(link.breaks)}
	gear.tow_view={"state":link.state,"load":float(link.load),"raw_load":float(link.raw_load),
		"source_fitting":"bow" if local_a.distance_squared_to(Vector2(a.rig._definition.boat_equipment.anchor_attachment))<0.00000001 else "stern",
		"source_point":Vector2(link.source_point),"target_point":Vector2(link.target_point),"target_instance":int(link.target),
		"target_part":int(link.part),"length":float(link.length),"winch_work":float(link.winch_work),
		"brake_work":float(link.brake_work),"breaks":int(link.breaks),"power":float(link.power),
		"force":Vector2(link.force),"source_torque":float(link.source_torque),"target_torque":float(link.target_torque),
		"angular_residual":float(link.angular_residual),"reason":str(link.get("reason",""))}

func observation(source: int) -> Dictionary:
	var a:=_actor(source,0)
	return a.rig._boat_runtime.equipment.tow_view.duplicate(true) if not a.is_empty() and a.rig._boat_runtime!=null else {}
