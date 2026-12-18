extends "res://tests/test_owner_playthrough_m5.gd"

# Read-only capture except the normal authored cap withdrawal inside this test World.
# -- --rest=1 --withdraw=1 [--at=<accepted tick from sealed arm>]
# Start with --rest=1 --withdraw=1; if it seals, replay on/keep and off/withdraw
# in fresh instances at the same tick. Output is RAW, not normalized gate input.
const CAP_MIN := Vector2i(104,177)
const CAP_MAX := Vector2i(110,180)
var slot := -1
var rid := RID()
var binding := ""
var rows: Array = []
var record: Dictionary = {}
var rest := 1
var withdraw := true
var at := -1

func _done(code: int, why: String) -> void:
	record["verdict"] = why
	record["samples"] = rows
	print("M2_CAP_RAW ", JSON.stringify(record))
	if is_instance_valid(workshop):
		workshop._retire_world()
		workshop.free()
	quit(code)

func _cap_cells() -> Array:
	var cells: Array = []
	for y in range(CAP_MIN.y, CAP_MAX.y+1):
		for x in range(CAP_MIN.x, CAP_MAX.x+1):
			var cell: Dictionary = workshop._world.object_shard_inspect_cell(Vector2i(x,y))
			cells.append([x,y,int(cell.get("material",-1))])
	return cells

func _micro() -> Dictionary:
	var candidates: Array = []
	for row: Dictionary in workshop._owner.m5_status().get("microfragments",[]):
		if row.get("active",false):
			candidates.push_back(row)
	return candidates[0] if candidates.size()==1 else {}

func _cert() -> Dictionary:
	for cert: Dictionary in workshop._owner.supported_rest_status(true).get("certificates",[]):
		if int(cert.get("compact_slot",-1))==slot and cert.get("sealed",false):
			return cert
	return {}

func _sample() -> Dictionary:
	var micro := _micro()
	var obs: Dictionary = micro.get("observation",{})
	if int(micro.get("slot",-1))!=slot or str(obs.get("resource_id",""))!=binding or micro.get("quarantined",true):
		return {}
	var pose: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
	var lin: Vector2 = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(rid)
	var contacts: Array = []
	if direct != null:
		for i: int in range(direct.get_contact_count()):
			contacts.append({"rid":str(direct.get_contact_collider(i).get_id()),"shape":direct.get_contact_collider_shape(i)})
	return {"tick":int(workshop._world.get_tick_index()),"completed_solver_steps":int(workshop._owner._manual_step_count),
		"slot":slot,"rid":binding,"obs":obs,"certificate":_cert(),"position":[pose.origin.x,pose.origin.y],
		"angle":pose.get_rotation(),"velocity":[lin.x,lin.y],
		"omega":PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY),
		"gravity_scale":PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE),
		"sleeping":PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_SLEEPING),
		"direct_state_available":direct!=null,"contacts":contacts,"cap_cells":_cap_cells()}

func run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--rest="): rest = int(arg.trim_prefix("--rest="))
		elif arg.begins_with("--withdraw="): withdraw = arg.trim_prefix("--withdraw=")=="1"
		elif arg.begins_with("--at="): at = int(arg.trim_prefix("--at="))
	record = {"rest":rest,"withdraw":withdraw,"at":at,"engine":Engine.get_version_info().string}
	if (rest!=0 and rest!=1) or (rest==0 and at<0):
		_done(2,"INVALID_ARGS")
		return
	workshop = Workshop.instantiate()
	root.add_child(workshop)
	workshop.set_process(false)
	workshop._scenario = Gallery.scenario_for_key("loaded-compact")
	workshop._jam_mode = 1
	workshop._debris_sleep = false
	workshop._sleep_load_mode = 0
	workshop._replace_world()
	workshop._segments = 4
	await process_frame
	await process_frame
	if not workshop._owner.has_method("set_supported_rest"):
		_done(2,"REST_RUNTIME_UNAVAILABLE")
		return
	var applied: Dictionary = workshop._owner.set_supported_rest(rest)
	record["rest_setter"] = applied
	record["rest_status"] = workshop._owner.supported_rest_status()
	if not applied.get("accepted",false) or int(applied.get("mode",-1))!=rest or bool(record.rest_status.get("session_enabled",false))!=(rest==1):
		_done(2,"REST_CONFIG_REFUSED")
		return
	var lower: Array = []
	for s: Dictionary in workshop._owner.material_snapshot().shards:
		if s.get("has_body",false) and float(s.position_y)>165.0: lower.append(s)
	lower.sort_custom(func(a: Dictionary,b: Dictionary)->bool: return float(a.position_x)<float(b.position_x))
	if lower.size()!=2 or not await cut_and_release(int(lower[0].id),true):
		_done(2,"CAP_SETUP_FAILED")
		return
	var m := _micro()
	slot = int(m.get("slot",-1))
	binding = str(m.get("observation",{}).get("resource_id","0"))
	rid = rid_from_int64(int(binding))
	if slot<0 or not rid.is_valid():
		_done(2,"TARGET_COMPACT_NOT_UNIQUE")
		return
	var dwell := 0
	var ready := false
	for i in range(301):
		var now := _sample()
		if now.is_empty():
			_done(2,"COMPACT_BINDING_LOST")
			return
		dwell = dwell+1 if not now.certificate.is_empty() and now.sleeping else 0
		var tick: int = now.tick
		if (at<0 and dwell>=3) or (at==tick and (rest==0 or dwell>=3)):
			rows.append(now)
			ready = true
			break
		if (at>=0 and tick>=at) or i==300:
			break
		if not workshop._step():
			record["hold"] = workshop._terminal_interval_failure
			_done(2,"SETTLE_HELD")
			return
	if not ready:
		_done(2,"NO_SEAL_OR_NO_MATCHED_TICK")
		return
	record["selected_tick"] = rows[0].tick
	for cell: Array in rows[0].cap_cells:
		if int(cell[2])!=1:
			_done(2,"BEFORE_CAP_NOT_ALL_WALL")
			return
	if withdraw:
		workshop._gallery_support_group = 0
		record["withdrawal_begin"] = workshop._remove_gallery_supports()
		if not record.withdrawal_begin.get("accepted",false) or not await drain() or not workshop._cleared_support_groups.has(0):
			_done(2,"CAP_WITHDRAWAL_NOT_COMMITTED")
			return
		record["after_drain"] = _sample()
		for cell: Array in record.after_drain.get("cap_cells",[]):
			if int(cell[2])!=0:
				_done(2,"CAP_NOT_CLEAR")
				return
		if record.after_drain.is_empty():
			_done(2,"BINDING_LOST_ON_WITHDRAWAL")
			return
	for i in range(8):
		if not workshop._step():
			record["hold"] = workshop._terminal_interval_failure
			_done(2,"FALL_WINDOW_HELD")
			return
		var row := _sample()
		if row.is_empty():
			_done(2,"BINDING_LOST_IN_FALL_WINDOW")
			return
		rows.append(row)
	_done(0,"RAW_CAPTURE_ONLY_CHECK_SUPPORT_AND_MOTION")

