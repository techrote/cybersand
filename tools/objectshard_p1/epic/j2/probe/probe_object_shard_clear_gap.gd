extends "res://tests/test_owner_playthrough_m5.gd"

# Qualification only: real Rubble Press, original release / support / wake
# operations and source-matched Godot/Rapier mechanical owner. Do not publish
# a pass from position alone; launch the paired arms and adjudicate jointly.
var evidence: Dictionary = {}
var plateau: int = 0
var target_id: int = -1
var config: Dictionary = {}
var corridor := Rect2i(244,157,24,13)
var removable_count: int = 48

func _paint(material: int, rect: Rect2i) -> bool:
	workshop._rectangle_material = material
	workshop._queue_renaissance_rectangle(rect.position, rect.end - Vector2i.ONE)
	if not await drain():
		return false
	for x: int in range(rect.position.x, rect.end.x):
		for y: int in range(rect.position.y, rect.end.y):
			var q: Dictionary = workshop._world.object_shard_inspect_cell(Vector2i(x,y))
			if int(q.get("material",-1)) != material or q.get("owner","") != "World":
				return false
	return true

func _prepare_minimal() -> bool:
	var height: int = clampi(int(config.get("height",4)),3,6)
	var width: int = clampi(int(config.get("width",8)),3,12)
	var air: int = clampi(int(config.get("space",1)),1,8)
	var n: int = clampi(int(config.get("bricks",2)),1,8)
	var bx: int = 256 - n/2
	var side: bool = bool(config.get("side_stops",false))
	var supports: Array[Rect2i] = [Rect2i(244,170,24,2)]
	if side:
		supports.append(Rect2i(bx-1,169,1,1))
		supports.append(Rect2i(bx+n,169,1,1))
		removable_count += 2
	# Tie the sacrificial ledge to an off-footprint column and the native
	# World boundary. A detached Wall ledge can itself promote to a body.
	# The far dummy generates a real M5 owner lane using an ordinary cut;
	# without M5 the existing Wake RedBrick command must refuse.
	if not await _paint(1,Rect2i(243,170,1,54)):
		return false
	for supporting_rect: Rect2i in supports:
		if not await _paint(1,supporting_rect):
			return false
	if not await _paint(7,Rect2i(256-width/2,169-air-height,width,height)):
		return false
	for r: Rect2i in [Rect2i(110,140,7,7),Rect2i(118,140,7,7),Rect2i(117,143,1,1)]:
		if not await _paint(43,r):
			return false
	evidence["promotion"] = workshop._owner.synchronize_population()
	if not evidence.promotion.get("accepted",false) or workshop._owner._material_bodies.size()!=2:
		return false
	var dummy := -1
	for body: Dictionary in workshop._owner.material_snapshot().shards:
		if not body.get("has_body",false):
			continue
		if float(body.position_x) > 200.0:
			target_id = int(body.id)
		else:
			dummy = int(body.id)
	if not await _paint(43,Rect2i(bx,169,n,1)):
		evidence["mini_setup_stage"] = "paint_ambient_before_m5"
		return false
	workshop._gallery_recipe = {"key":"minimal-certified-gap","title":"Minimal certified gap","hold_sources":false,
		"domain":"Qualification-only authored plate and brick over removable Wall.",
		"instructions":"Scripted shadow fixture; no gameplay defaults changed.","support_groups":[
		{"name":"minimal certified floor","rectangles":supports}]}
	if target_id < 0 or dummy < 0 or not await cut_and_release(dummy,bool(config.get("compact_dummy",false))):
		evidence["minimal_route_refusal"] = report.get("route_refusal",{})
		return false

	corridor = Rect2i(244,169,24,13)
	return true

func _wake_region() -> Dictionary:
	var minimal: bool = str(config.get("scene","press"))=="minimal"
	return workshop._wake_brick_region(Vector2i(244,169 if minimal else 157),
		Vector2i(267,169 if minimal else 165))

func _plate() -> Dictionary:
	for b: Dictionary in workshop._owner.material_snapshot().shards:
		if b.get("has_body", false) and int(b.id) == target_id:
			var node: RigidBody2D = workshop._owner._material_bodies[target_id].node
			var rid: RID = node.get_rid()
			var live: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(rid)
			return {"id":target_id,"x":b.position_x,"y":b.position_y,"rotation":b.rotation,
				"vx":b.vx,"vy":b.vy,"generation":b.get("generation",-1),
				"body_generation":b.get("body_generation",-1),"gravity_scale":node.gravity_scale,"rid":str(rid),
				"sleeping":PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_SLEEPING),
				"backend_y":live.transform.origin.y if live != null else null,
				"backend_vy":live.linear_velocity.y if live != null else null,
				"contacts":live.get_contact_count() if live != null else null,
				"backend_g":live.total_gravity.y if live != null else null}
	return {}

func _sample() -> Dictionary:
	var status: Dictionary = workshop._owner.supported_rest_status(true) if workshop._owner.has_method("supported_rest_status") else {"unavailable":true}
	var solid: Dictionary = workshop._world.object_shard_status()
	var debris_status: Dictionary = workshop._owner.m5_status()
	var motion_local: Array = []
	for c: Dictionary in debris_status.get("motion",[]):
		var p: Array = c.position
		var xy := Vector2i(int(p[0]),int(p[1]))
		if xy.x>=corridor.position.x and xy.x<corridor.end.x:
			motion_local.append(c)
	var certs: Array = status.get("certificates", [])
	var cert: Dictionary = {}
	for c: Dictionary in certs:
		if int(c.get("owner_id",-1)) == target_id and int(c.get("compact_slot",-2)) == -1:
			cert = c
			break
	status.erase("certificates")
	return {"tick":workshop._world.get_tick_index(),"solver":workshop._owner._manual_step_count,
		"interval":workshop._last_interval_observation.duplicate(true),"plate":_plate(),
		"cert":cert,"status":status,"stop":workshop._terminal_interval_failure.duplicate(true),
		"arrests":solid.get("contact_arrests_total",-1),"persistent_arrests":solid.get("contact_persistent_arrests_total",-1),
		"debris_stats":debris_status.get("debris",{}),"motion_in_band":motion_local}

func _gap(bounds: Rect2i) -> Dictionary:
	var nonempty: Array = []
	var wall_count := 0
	for y: int in range(bounds.position.y,bounds.end.y):
		for x: int in range(bounds.position.x,bounds.end.x):
			var q: Dictionary = workshop._world.object_shard_inspect_cell(Vector2i(x,y))
			var material: int = int(q.get("material",-1))
			var owner: String = str(q.get("owner","unknown"))
			if material == 1:
				wall_count += 1
			if material != 0 or owner != "World":
				nonempty.append([x,y,material,owner])
	return {"rect":[bounds.position.x,bounds.position.y,bounds.size.x,bounds.size.y],
		"wall_count":wall_count,"nonempty":nonempty}

# Conservative dynamic support corridor. A far-away moving brick can still
# be in the broad named shaft and not support this body. Read exact Rapier
# shape bounds and every stored native cell and foreign mask directly under it.
func _live_gap() -> Dictionary:
	if not workshop._owner._material_bodies.has(target_id):
		return {"available":false}
	var node: RigidBody2D = workshop._owner._material_bodies[target_id].node
	var rid: RID = node.get_rid()
	var t: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
	var low := INF
	var high := -INF
	var bottom := -INF
	var center_masks: Array = []
	var owned_masks: Array[int] = []
	var first_body_mask: int = int(workshop._world.object_shard_status().get("first_mutable_body_id",0))
	for i: int in range(PhysicsServer2D.body_get_shape_count(rid)):
		var shape: RID = PhysicsServer2D.body_get_shape(rid,i)
		if PhysicsServer2D.shape_get_type(shape)!=PhysicsServer2D.SHAPE_RECTANGLE:
			return {"available":false}
		var h: Vector2 = PhysicsServer2D.shape_get_data(shape)
		var st: Transform2D = t * PhysicsServer2D.body_get_shape_transform(rid,i)
		var centre := Vector2i(floori(st.origin.x),floori(st.origin.y))
		var m: int = workshop._world.rigid_body_id_at(centre.x,centre.y)
		center_masks.append([centre.x,centre.y,m])
		if first_body_mask > 0 and m >= first_body_mask and not owned_masks.has(m):
			owned_masks.append(m)
		for corner: Vector2 in [Vector2(-h.x,-h.y),Vector2(-h.x,h.y),Vector2(h.x,-h.y),h]:
			var q: Vector2 = st*corner
			low = minf(low,q.x)
			high = maxf(high,q.x)
			bottom = maxf(bottom,q.y)
	if not is_finite(low) or not is_finite(high) or not is_finite(bottom):
		return {"available":false}
	# From floor(bottom) to ceil(bottom+1): include the margin cell at the
	# support surface and at least one full cell below, rather than rounding it away.
	var rect := Rect2i(floori(low),floori(bottom),ceili(high)-floori(low),ceili(bottom+1.0)-floori(bottom))
	var scan := _gap(rect)
	var masks: Array = []
	for y: int in range(rect.position.y,rect.end.y):
		for x: int in range(rect.position.x,rect.end.x):
			var mask: int = workshop._world.rigid_body_id_at(x,y)
			if mask!=0 and (owned_masks.size()!=1 or mask!=owned_masks[0]):
				masks.append([x,y,mask])
	scan["physical_bottom"] = bottom
	scan["physical_width"] = [low,high]
	scan["available"] = owned_masks.size()==1
	scan["center_masks"] = center_masks
	scan["own_masks"] = owned_masks
	scan["mask_scheme_minimum"] = first_body_mask
	scan["foreign_masks"] = masks
	return scan


func _withdraw(group: int) -> Dictionary:
	workshop._gallery_support_group = group
	var req: Dictionary = workshop._remove_gallery_supports()
	var committed: bool = req.get("accepted",false) and await drain() and workshop._cleared_support_groups.has(group)
	var actual: Dictionary = {}
	for event_index: int in range(workshop._diagnostic_events.size()-1,-1,-1):
		var event: Dictionary = workshop._diagnostic_events[event_index]
		if event.kind == "gallery-support-removal" and int(event.receipt.group) == group:
			actual = event.receipt.receipt
			break
	return {"request":req,"committed":committed,"actual":actual}

func _run_intervals(n: int, rows: Array) -> bool:
	for turn: int in range(n):
		var accepted: bool = workshop._step()
		rows.append(_sample())
		if not accepted:
			return false
	return true

func _finish(verdict: String) -> void:
	evidence["classification"] = verdict
	if workshop != null:
		evidence["events"] = workshop._diagnostic_events.duplicate(true)
		if workshop._owner != null and workshop._owner.has_method("motion_trace"):
			evidence["motion_trace"] = workshop._owner.motion_trace()
	evidence["last"] = _sample() if workshop != null and target_id != -1 else {}
	var where := OS.get_environment("CYBERSAND_SUPPORT_OUT")
	if not where.is_empty():
		var f := FileAccess.open(where,FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(evidence,"\t",true,true))
			f.close()
	print("CLEAR_GAP ",verdict," ",where," ",evidence.get("intervention_tick",-1))
	if workshop != null:
		workshop._retire_world()
		workshop.free()
	quit(0 if verdict == "RECORDED_NOT_ADJUDICATED" else 1)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var raw: Variant = JSON.parse_string(args[-1]) if not args.is_empty() else null
	if raw is Dictionary:
		config = raw
	evidence = {"schema":"cybersand.rubble-press-clear-gap.v1","config":config,
		"engine":Engine.get_version_info(),"source":OS.get_environment("CYBERSAND_SOURCE"),
		"native_sha":FileAccess.get_sha256("res://addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so"),
		"rapier_sha":FileAccess.get_sha256("res://addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so"),
		"probe_sha":FileAccess.get_sha256("res://tests/probe_object_shard_clear_gap.gd")}
	workshop = Workshop.instantiate()
	root.add_child(workshop)
	workshop.set_process(false)
	var minimal: bool = str(config.get("scene","press")) == "minimal"
	workshop._scenario = 3 if minimal else Gallery.scenario_for_key("rubble-press")
	workshop._workers = int(config.get("workers",1))
	workshop._jam_mode = int(config.get("jam",1))
	workshop._debris_sleep = false
	workshop._shared_acceleration_scene = bool(config.get("shared60",false))
	workshop._replace_world()
	workshop._segments = int(config.get("segments",4))
	await process_frame
	await process_frame
	if workshop._stopped or not workshop._owner.has_method("set_supported_rest"):
		_finish("RUNTIME_OR_SCENE_REFUSED")
		return
	evidence["set_rest"] = workshop._owner.set_supported_rest(int(config.get("rest",1)))
	if not evidence.set_rest.get("accepted",false):
		_finish("REST_CONFIGURATION_REFUSED")
		return
	var setup_rows: Array = []
	if minimal:
		if not await _prepare_minimal():
			_finish("MINIMAL_AUTHORING_OR_DISCOVERY_REFUSED")
			return
	else:
		var feeders: Array[int] = []
		for b: Dictionary in workshop._owner.material_snapshot().shards:
			if b.get("has_body",false) and int(b.mass) == 106:
				feeders.append(int(b.id))
			if b.get("has_body",false) and int(b.mass) == 128:
				target_id = int(b.id)
		if target_id < 0 or feeders.size() != 2:
			_finish("SCENE_SHAPE_MISMATCH")
			return
		for id: int in feeders:
			if not await cut_and_release(id,false):
				evidence["route_refusal"] = report.get("route_refusal",{})
				_finish("FEEDER_CUT_OR_RELEASE_REFUSED")
				return
		if not _run_intervals(int(config.get("fill",180)),setup_rows):
			evidence["setup_rows"] = setup_rows
			_finish("FILL_HELD")
			return
		evidence["catches"] = await _withdraw(0)
		if not evidence.catches.committed:
			_finish("CATCH_WITHDRAWAL_REFUSED")
			return
		setup_rows.clear()
	var first_seal: int = -1
	var warmup := int(config.get("warmup",180))
	var prescribed := int(config.get("match_index",-1))
	var prewake := int(config.get("prewake",0 if minimal else -1))
	for i: int in range(warmup):
		if i == prewake:
			evidence["prewake"] = _wake_region()
		if not _run_intervals(1,setup_rows):
			evidence["setup_rows"] = setup_rows
			_finish("LANDING_HELD")
			return
		if setup_rows[-1].cert.get("sealed",false) and first_seal < 0:
			first_seal = i
		if i == prescribed or prescribed < 0 and first_seal >= 0:
			break
	evidence["first_seal_index"] = first_seal
	evidence["setup_rows"] = setup_rows
	evidence["pre"] = _sample()
	var target_trace: Array[int] = [target_id]
	workshop._owner.set_motion_trace(target_trace)
	evidence["owner_identity"] = workshop._owner.material_diagnostics()
	evidence["pre_gap"] = _gap(corridor)
	evidence["pre_live_gap"] = _live_gap()
	evidence["intervention_tick"] = workshop._world.get_tick_index()
	evidence["removable_count"] = removable_count
	# Identical owner-visible command and actual cohort wake in the sham:
	# withdraw an existing equally sized Wall strip well outside this shaft.
	# The only recipe change is an authored-location marker during observation;
	# every target is revalidated as ambient Wall before mutation.
	var sham: bool = bool(config.get("sham",false))
	if sham:
		workshop._gallery_recipe.support_groups.append({"name":"remote sham Wall",
			"rectangles":[Rect2i(32,224,removable_count/2,2)]})
	evidence["floor"] = await _withdraw((1 if sham else 0) if minimal else (2 if sham else 1))
	if not evidence.floor.committed:
		_finish("DISCHARGE_WITHDRAWAL_REFUSED")
		return
	if bool(config.get("wake",not minimal)):
		evidence["wake"] = _wake_region()
	var rows: Array = []
	evidence["rows"] = rows
	evidence["post_gap"] = _gap(corridor)
	evidence["post_live_gap"] = _live_gap()
	for i: int in range(clampi(int(config.get("fall_samples",16)),8,90)):
		if not _run_intervals(1,rows):
			_finish("FALL_INTERVAL_HELD")
			return
		rows[-1]["gap"] = _gap(corridor)
		rows[-1]["live_gap"] = _live_gap()
	_finish("RECORDED_NOT_ADJUDICATED")
