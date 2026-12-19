extends "res://tests/probe_object_shard_clear_gap.gd"

# P1 qualification only (2026-12-18): signed sideways kick to the certified
# sleeper itself through the public run_material_interval impulse command.
# Reuses the qualified minimal sealed fixture (rest 1, prewake 7, match 7,
# one brick, 8 segments) without any support withdrawal. Each process is one
# arm; arms share a deterministic pre-intervention prefix whose digest the
# adjudicator compares. Exit 0 means recorded, never adjudicated.

const WALL_RECTS: Array[Rect2i] = [Rect2i(243,170,1,54), Rect2i(244,170,24,2)]

func _support_witness() -> Dictionary:
	# Independent of the certificate: the stored native cells of the authored
	# Wall and the brick row the plate rests on, and any body mask over them.
	var wall: int = 0
	var bad: Array = []
	for r: Rect2i in WALL_RECTS:
		for y: int in range(r.position.y,r.end.y):
			for x: int in range(r.position.x,r.end.x):
				var q: Dictionary = workshop._world.object_shard_inspect_cell(Vector2i(x,y))
				if int(q.get("material",-1)) == 1 and str(q.get("owner","")) == "World" \
						and workshop._world.rigid_body_id_at(x,y) == 0:
					wall += 1
				else:
					bad.append([x,y,q.get("material",-1),q.get("owner","")])
	# The woken brick may be relocated by the native contact path during
	# setup (observed: 256 -> 257 before the seal), so the brick row is
	# compared with its exact fork-time snapshot, not authored coordinates.
	var bricks: Array = []
	for x: int in range(240,272):
		var q: Dictionary = workshop._world.object_shard_inspect_cell(Vector2i(x,169))
		if int(q.get("material",-1)) == 43:
			bricks.append([x,169,43,str(q.get("owner",""))])
	var expected: int = 54 + 48
	var bricks_ok: bool = not bricks.is_empty()
	for b: Array in bricks:
		bricks_ok = bricks_ok and str(b[3]) == "World"
	if evidence.has("support_baseline"):
		bricks_ok = bricks_ok and bricks == evidence.support_baseline
	return {"wall_cells":wall,"wall_expected":expected,"wall_bad":bad,"bricks":bricks,
		"intact":wall == expected and bad.is_empty() and bricks_ok}

func _body_mass() -> float:
	var node: RigidBody2D = workshop._owner._material_bodies[target_id].node
	return float(PhysicsServer2D.body_get_param(node.get_rid(),PhysicsServer2D.BODY_PARAM_MASS))

func _fork_digest(s: Dictionary) -> String:
	var p: Dictionary = s.get("plate",{})
	var c: Dictionary = s.get("cert",{})
	return JSON.stringify([s.tick,s.solver,p.get("x"),p.get("y"),p.get("rotation"),p.get("vx"),p.get("vy"),
		p.get("generation"),p.get("body_generation"),p.get("rid"),p.get("sleeping"),c.get("sealed"),
		c.get("since"),c.get("support",{}),_body_mass()]).sha256_text()

func _submit(envelope: Dictionary) -> Dictionary:
	var r: Dictionary = workshop._owner.submit_commands(envelope)
	return {"envelope":envelope.duplicate(true),"receipt":r,"status":workshop._owner.command_status()}

func _envelope(commands: Array) -> Dictionary:
	var o: RefCounted = workshop._owner
	return {"generation":o._generation,"roster_revision":o._roster_revision,
		"sequence":o._accepted_sequence + 1,"target_step":o._manual_step_count + 1,"commands":commands}

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var raw: Variant = JSON.parse_string(args[-1]) if not args.is_empty() else null
	if raw is Dictionary:
		config = raw
	var arm: String = str(config.get("arm","sham"))
	evidence = {"schema":"cybersand.p1-certified-sleeper-kick.v1","config":config,"arm":arm,
		"engine":Engine.get_version_info(),"source":OS.get_environment("CYBERSAND_SOURCE"),
		"native_sha":FileAccess.get_sha256("res://addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"),
		"rapier_sha":FileAccess.get_sha256("res://addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"),
		"probe_sha":FileAccess.get_sha256("res://tests/p1_kick_custody.gd"),
		"base_probe_sha":FileAccess.get_sha256("res://tests/probe_object_shard_clear_gap.gd")}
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
	if workshop._stopped or not workshop._owner.has_method("set_supported_rest"):
		_finish("RUNTIME_OR_SCENE_REFUSED")
		return
	evidence["set_rest"] = workshop._owner.set_supported_rest(int(config.get("rest",1)))
	if not evidence.set_rest.get("accepted",false):
		_finish("REST_CONFIGURATION_REFUSED")
		return
	var w=workshop._world
	evidence["set_coupling"] = w.object_shard_set_rubble_coupling(int(config.get("coupling",1)))
	evidence["mode_after_config"]=w.object_shard_rubble_coupling_status(false).get("mode",-1)
	if not evidence.set_coupling.get("accepted",false) or evidence.mode_after_config != int(config.get("coupling",1)):
		_finish("COUPLING_CONFIGURATION_REFUSED")
		return
	if not await _prepare_minimal():
		_finish("MINIMAL_AUTHORING_OR_DISCOVERY_REFUSED")
		return
	var setup_rows: Array = []
	var first_seal: int = -1
	var prescribed := int(config.get("match_index",7))
	var prewake := int(config.get("prewake",7))
	for i: int in range(int(config.get("warmup",60))):
		if i == prewake:
			evidence["prewake"] = _wake_region()
		if not _run_intervals(1,setup_rows):
			evidence["setup_rows"] = setup_rows
			_finish("LANDING_HELD")
			return
		if setup_rows[-1].cert.get("sealed",false) and first_seal < 0:
			first_seal = i
		if i >= prescribed and first_seal >= 0:
			break
	# Optional extra sealed hold before the fork (still deterministic).
	for i: int in range(int(config.get("hold",0))):
		if not _run_intervals(1,setup_rows):
			_finish("HOLD_INTERVAL_HELD")
			return
	evidence["first_seal_index"] = first_seal
	evidence["setup_rows"] = setup_rows
	var pre: Dictionary = _sample()
	pre["custody_check"] = _kick_custody()
	evidence["pre"] = pre
	evidence["pre_rest_full"] = workshop._owner.supported_rest_status(true)
	evidence["pre_support"] = _support_witness()
	evidence["support_baseline"] = evidence.pre_support.bricks.duplicate(true)
	evidence["pre_live_gap"] = _live_gap()
	evidence["mass"] = _body_mass()
	evidence["snapshot_mass"] = -1.0
	for b: Dictionary in workshop._owner.material_snapshot().shards:
		if b.get("has_body",false) and int(b.id) == target_id:
			evidence["snapshot_mass"] = float(b.mass)
	evidence["fork_digest"] = _fork_digest(pre)
	evidence["owner_identity"] = workshop._owner.material_diagnostics()
	evidence["other_live_ids"] = []
	for b: Dictionary in workshop._owner.material_snapshot().shards:
		if b.get("has_body",false) and int(b.id) != target_id:
			evidence.other_live_ids.append(int(b.id))
	if not pre.cert.get("sealed",false) or not bool(pre.plate.get("sleeping",false)):
		_finish("NOT_SEALED_AT_FORK")
		return
	var trace: Array[int] = [target_id]
	workshop._owner.set_motion_trace(trace)
	evidence["command_before"] = workshop._owner.command_status()
	var dv: float = float(config.get("dv",30.0))
	var j: float = dv * float(evidence.mass)
	var kick: Dictionary = {"kind":"impulse","body_id":target_id,"impulse":Vector2.ZERO,"torque":0.0}
	var commands: Array[Dictionary] = []
	var refusals: Array = []
	match arm:
		"plus":
			kick.impulse = Vector2(j,0.0)
			commands = [kick]
		"minus":
			kick.impulse = Vector2(-j,0.0)
			commands = [kick]
		"zero":
			commands = [kick]
		"stale", "wrong":
			var live_kick: Dictionary = kick.duplicate(true)
			live_kick.impulse = Vector2(j,0.0)
			if arm == "stale":
				var e: Dictionary = _envelope([live_kick])
				e.target_step = workshop._owner._manual_step_count
				refusals.append(_submit(e))
				e = _envelope([live_kick])
				e.generation = int(e.generation) - 1
				refusals.append(_submit(e))
				e = _envelope([live_kick])
				e.sequence = int(e.sequence) - 1
				refusals.append(_submit(e))
				e = _envelope([live_kick])
				e.roster_revision = int(e.roster_revision) - 1
				refusals.append(_submit(e))
			else:
				var bogus: Dictionary = live_kick.duplicate(true)
				bogus.body_id = target_id + 1000
				refusals.append(_submit(_envelope([bogus])))
				var malformed: Dictionary = live_kick.duplicate(true)
				malformed["offset"] = Vector2.ZERO
				refusals.append(_submit(_envelope([malformed])))
		"sham":
			pass
		_:
			_finish("UNKNOWN_ARM")
			return
	evidence["refusals"] = refusals
	evidence["commands"] = commands.duplicate(true)
	evidence["impulse_x"] = float(commands[0].impulse.x) if not commands.is_empty() else 0.0
	evidence["intervention_tick"] = workshop._world.get_tick_index()
	evidence["intervention_solver"] = workshop._owner._manual_step_count
	var rows: Array = []
	evidence["rows"] = rows
	var accepted: bool = workshop._step(commands)
	var first: Dictionary = _sample()
	first["custody_check"] = _kick_custody()
	first["support"] = _support_witness()
	first["command"] = workshop._owner.command_status()
	first["rest_full"] = workshop._owner.supported_rest_status(true)
	first["live_gap"] = _live_gap()
	rows.append(first)
	if not accepted:
		_finish("KICK_INTERVAL_HELD")
		return
	for i: int in range(clampi(int(config.get("post",8)),2,30) - 1):
		if not _run_intervals(1,rows):
			_finish("POST_INTERVAL_HELD")
			return
		rows[-1]["custody_check"] = _kick_custody()
		rows[-1]["support"] = _support_witness()
		rows[-1]["command"] = workshop._owner.command_status()
		rows[-1]["live_gap"] = _live_gap()
	evidence["rest_full_after"] = workshop._owner.supported_rest_status(true)
	_finish("RECORDED_NOT_ADJUDICATED")

func _kick_custody() -> Dictionary:
	var s: Dictionary=workshop._owner.material_snapshot(true)
	var m: Dictionary=workshop._owner.m5_presentation_status(true)
	var bodies: Array=[]
	for b in s.shards:
		if b.get("has_body",false):
			bodies.append([b.id,b.mass,b.materials])
	var motion:Array=[]
	for c in m.get("motion",[]):
		motion.append([c.get("serial",""),c.get("position",[]),c.get("material",-1)])
	return {"world_brick":s.world_materials.count(43),"owner_bodies":bodies,"motion":motion,"held":m.get("held_atoms",-1),"coupling":workshop._world.object_shard_rubble_coupling_status(false),"frontier":workshop._owner.command_status()}
