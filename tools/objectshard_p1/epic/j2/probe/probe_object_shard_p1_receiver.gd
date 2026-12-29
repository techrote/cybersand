extends "res://tests/probe_object_shard_clear_gap.gd"

# P1 qualification only (2026-12-18): full-body cargo resting through one
# woken RedBrick on a full-body receiver, then a known receiver drive. One
# process per arm. Records receiver/cargo solver traces, rest certificates,
# reciprocal support-reaction records and gravity-reset (omission) totals.
# Exit 0 = recorded, not adjudicated. No defaults or gameplay code change.

var receiver_id: int = -1
var cargo_id: int = -1

func _prepare_stack() -> bool:
	var loaded: bool = bool(config.get("loaded",true))
	var floor := Rect2i(236,170,40,2)
	if not await _paint(1,Rect2i(235,170,1,54)) or not await _paint(1,floor):
		return false
	# Receiver: 16x3 Wood, one air cell above the floor.
	if not await _paint(7,Rect2i(248,166,16,3)):
		return false
	# Cargo: 8x4 Wood above the receiver (loaded) or parked on the far floor.
	var cargo_rect := Rect2i(252,157,8,4) if loaded else Rect2i(266,165,8,4)
	if not await _paint(7,cargo_rect):
		return false
	for r: Rect2i in [Rect2i(110,140,7,7),Rect2i(118,140,7,7),Rect2i(117,143,1,1)]:
		if not await _paint(43,r):
			return false
	evidence["promotion"] = workshop._owner.synchronize_population()
	if not evidence.promotion.get("accepted",false) or workshop._owner._material_bodies.size()!=3:
		evidence["bodies"] = workshop._owner._material_bodies.size()
		return false
	var dummy := -1
	for body: Dictionary in workshop._owner.material_snapshot().shards:
		if not body.get("has_body",false):
			continue
		if float(body.position_x) < 200.0:
			dummy = int(body.id)
		elif int(body.mass) == 48:
			receiver_id = int(body.id)
		else:
			cargo_id = int(body.id)
	target_id = cargo_id
	# Brick on the receiver's settled top surface (y167 after a one-cell fall).
	var bx: int = int(config.get("brick_x",256))
	if not await _paint(43,Rect2i(bx,int(config.get("brick_y",165)),int(config.get("brick_w",1)),int(config.get("brick_h",1)))):
		return false
	workshop._gallery_recipe = {"key":"p1-receiver","title":"P1 receiver","hold_sources":false,
		"domain":"Qualification-only stacked plates.","instructions":"Scripted P1 fixture; no gameplay defaults changed.",
		"support_groups":[{"name":"floor","rectangles":[floor]}]}
	if receiver_id < 0 or cargo_id < 0 or dummy < 0 or not await cut_and_release(dummy,false):
		evidence["route_refusal"] = report.get("route_refusal",{})
		return false
	return true

func _body(id: int) -> Dictionary:
	if not workshop._owner._material_bodies.has(id):
		return {}
	var node: RigidBody2D = workshop._owner._material_bodies[id].node
	var rid: RID = node.get_rid()
	var t: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
	var v: Vector2 = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var native: Dictionary = workshop._owner._material_bodies[id].native
	return {"id":id,"rid":str(rid.get_id()),"x":t.origin.x,"y":t.origin.y,"rotation":t.get_rotation(),"vx":v.x,"vy":v.y,
		"omega":float(PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)),
		"sleeping":bool(PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_SLEEPING)),
		"mass":float(PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_MASS)),
		"inertia":float(PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_INERTIA)),
		"com":PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS),
		"generation":int(native.get("generation",-1)),"body_generation":int(native.get("body_generation",-1)),
		"contacts":PhysicsServer2D.body_get_direct_state(rid).get_contact_count()}

func _row(reactions_seen: int) -> Dictionary:
	var w: Object = workshop._world
	var rest: Dictionary = workshop._owner.supported_rest_status(true) if workshop._owner.has_method("supported_rest_status") else {"unavailable":true}
	var certs: Array = []
	for c: Dictionary in rest.get("certificates",[]):
		if bool(c.get("active",true)):
			certs.append(c)
	rest.erase("certificates")
	var reaction: Dictionary = w.object_shard_support_reaction_status(true) if w.has_method("object_shard_support_reaction_status") else {"unavailable":true}
	return {"tick":w.get_tick_index(),"solver":workshop._owner._manual_step_count,
		"interval":workshop._last_interval_observation.duplicate(true),
		"receiver":_body(receiver_id),"cargo":_body(cargo_id),"certs":certs,"rest":rest,
		"reaction_mode":int(reaction.get("mode",-1)),"reaction_totals":reaction.get("totals",reaction.get("total",-1)),
		"reaction_recent":reaction.get("recent",[]).duplicate(true),"reaction_total":int(reaction.get("total",0)),
		"arrests":int(w.object_shard_status().get("contact_arrests_total",-1)),
		"command":workshop._owner.command_status(),"stop":workshop._terminal_interval_failure.duplicate(true)}

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var raw: Variant = JSON.parse_string(args[-1]) if not args.is_empty() else null
	if raw is Dictionary:
		config = raw
	evidence = {"schema":"cybersand.p1-moving-receiver.v1","config":config,
		"engine":Engine.get_version_info(),"source":OS.get_environment("CYBERSAND_SOURCE"),
		"native_sha":FileAccess.get_sha256("res://addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"),
		"rapier_sha":FileAccess.get_sha256("res://addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"),
		"probe_sha":FileAccess.get_sha256("res://tests/probe_object_shard_p1_receiver.gd")}
	workshop = Workshop.instantiate()
	root.add_child(workshop)
	workshop.set_process(false)
	workshop._scenario = 3
	workshop._workers = int(config.get("workers",1))
	workshop._jam_mode = int(config.get("jam",1))
	workshop._debris_sleep = false
	workshop._shared_acceleration_scene = false
	workshop._replace_world()
	workshop._segments = int(config.get("segments",8))
	await process_frame
	await process_frame
	var w: Object = workshop._world
	if workshop._stopped or not workshop._owner.has_method("set_supported_rest") or not w.has_method("object_shard_set_support_reaction"):
		_finish("RUNTIME_OR_SCENE_REFUSED")
		return
	evidence["set_rest"] = workshop._owner.set_supported_rest(int(config.get("rest",1)))
	evidence["set_mode_initial"] = w.object_shard_set_support_reaction(int(config.get("mode_initial",0)))
	if not await _prepare_stack():
		_finish("STACK_AUTHORING_REFUSED")
		return
	evidence["ids"] = {"receiver":receiver_id,"cargo":cargo_id}
	var trace: Array[int] = [receiver_id,cargo_id]
	workshop._owner.set_motion_trace(trace)
	var rows: Array = []
	evidence["rows"] = rows
	var fork: int = -1
	var prewake := int(config.get("prewake",0))
	for i: int in range(int(config.get("warmup",80))):
		if i == prewake:
			evidence["prewake"] = workshop._wake_brick_region(Vector2i(248,160),Vector2i(263,166))
		if not workshop._step(_none()):
			rows.append(_row(0))
			_finish("SETUP_HELD")
			return
		rows.append(_row(0))
		var sealed_fb := false
		for c: Dictionary in rows[-1].certs:
			sealed_fb = sealed_fb or (bool(c.get("sealed",false)) and int(c.get("owner_id",-1)) == cargo_id
				and str(c.get("support_kind","")) == "full_body" and int(c.get("support_id",-1)) == receiver_id)
		if fork < 0 and (sealed_fb if bool(config.get("fork_on_seal",true)) else i >= int(config.get("fork_index",40))):
			fork = i
			break
	evidence["fork_index"] = fork
	if fork < 0:
		_finish("NO_FORK")
		return
	evidence["fork"] = rows[-1].duplicate(true)
	# Mode switch at the fork (between intervals). Refusals are evidence.
	var mode: int = int(config.get("mode",0))
	evidence["mode_set"] = w.object_shard_set_support_reaction(mode)
	evidence["mode_readback"] = int(w.object_shard_support_reaction_status(false).get("mode",-1))
	if bool(config.get("drain",false)) and not evidence.mode_set.get("accepted",false):
		evidence["drain_rest_off"] = workshop._owner.set_supported_rest(0)
		evidence["drain_step"] = workshop._step(_none())
		rows.append(_row(0))
		evidence["mode_retry"] = w.object_shard_set_support_reaction(mode)
		evidence["mode_readback"] = int(w.object_shard_support_reaction_status(false).get("mode",-1))
	# Partition control: the same physical post window at 1/4/8 segments.
	if config.has("post_segments"):
		workshop._segments = int(config.post_segments)
	evidence["post_segments"] = workshop._segments
	evidence["fork_post_switch"] = _row(0)
	var gnode: RigidBody2D = workshop._owner._material_bodies[receiver_id].node
	var gdirect: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(gnode.get_rid())
	evidence["gravity"] = [gdirect.total_gravity.x,gdirect.total_gravity.y] if gdirect != null else []
	var post: Array = []
	evidence["post"] = post
	var drive: Vector2 = Vector2(float(config.get("drive",[0.0,0.0])[0]),float(config.get("drive",[0.0,0.0])[1]))
	var offset: Vector2 = Vector2(float(config.get("drive_offset",[0.0,0.0])[0]),float(config.get("drive_offset",[0.0,0.0])[1]))
	# force_at offsets are from the body origin in global axes. Declare the
	# mirror about the receiver's centre of mass (one origin for both arms).
	var com_local: Vector2 = PhysicsServer2D.body_get_param(gnode.get_rid(),PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS)
	var basis: Transform2D = PhysicsServer2D.body_get_state(gnode.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
	evidence["receiver_com_offset"] = [basis.basis_xform(com_local).x,basis.basis_xform(com_local).y]
	if offset != Vector2.ZERO and bool(config.get("offset_about_com",false)):
		offset += basis.basis_xform(com_local)
	evidence["applied_offset"] = [offset.x,offset.y]
	# Independent rubble witness: brick-row cells between cargo and receiver.
	var cells: Array = []
	for y: int in range(160,170):
		for x: int in range(246,266):
			var q: Dictionary = w.object_shard_inspect_cell(Vector2i(x,y))
			if int(q.get("material",0)) == 43:
				cells.append([x,y,str(q.get("owner","")),w.rigid_body_id_at(x,y)])
	evidence["fork_brick_cells"] = cells
	evidence["fork_m5_motion"] = workshop._owner.m5_status().get("motion",[]).size()
	for i: int in range(int(config.get("post_intervals",12))):
		var commands: Array[Dictionary] = []
		if drive != Vector2.ZERO:
			if offset == Vector2.ZERO:
				commands = [{"kind":"force","body_id":receiver_id,"force":drive,"torque":0.0}]
			else:
				commands = [{"kind":"force_at","body_id":receiver_id,"force":drive,"offset":offset}]
		var ok: bool = workshop._step(commands)
		post.append(_row(0))
		post[-1]["commands"] = commands.duplicate(true)
		if not ok:
			_finish("POST_HELD")
			return
	_finish("RECORDED_NOT_ADJUDICATED")

func _none() -> Array[Dictionary]:
	var empty: Array[Dictionary] = []
	return empty
