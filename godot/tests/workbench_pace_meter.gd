extends RefCounted

# Passive replay observer. Never poll a live World. During Structures only the
# accepted, published interval + segment pair is a clock. In ordinary play use
# the immutable snapshot and the Rapier bridge, as in Engine Lab.
var host: Control
var tree: SceneTree
var structures := false
var events := []
var samples := []
var scope_changes := []
var phase := "paused"
var info := {}
var prior_scope := {}
var closed := false
var crawler: Node
var chassis: RigidBody2D
var draws := 0
var actor_draws := 0
var missing_draws := 0
var busy_draws := 0
var invalid_pose_draws := 0
var last_draw := 0
var max_draw_gap := 0

func start(owner: Control, ui: Control, scene: String) -> bool:
	host = owner
	tree = owner.get_tree()
	structures = host.workbench_mechanical_active()
	var request := "--region" in OS.get_cmdline_user_args()
	var limited := request and not structures
	if request and structures and ui.set_simulation_scope("tiles",Vector2i(32,0)):
		push_error("Structures unexpectedly admitted a scoped World")
		return false
	var status := "Structures owns Whole" if structures and request else ""
	if not structures:
		var margin := Vector2i.ZERO if scene == "meridian" else Vector2i(32,0)
		if not ui.set_simulation_scope("tiles" if limited else "whole",margin): return false
		if limited and scene == "meridian" and not ui.wideworld.set_basin(true): return false
		var end := Time.get_ticks_msec()+5000
		while not ui.simulation_scope.acknowledged(host,host.simulation_worker.workbench_scope_status(),false):
			if Time.get_ticks_msec()>=end:
				push_error("Scope not acknowledged: "+str(host.simulation_worker.workbench_scope_status()))
				return false
			await tree.process_frame
	tree.root.grab_focus()
	for wait: int in 12: await tree.process_frame
	var publisher: Dictionary = host.material_publication_status()
	info = {"scene":scene,"structures":structures,"region_requested":request,"restriction":status,
		"scope":ui.simulation_scope.mode,"basin":ui.simulation_scope.basin,"extent":host.world_extent,
		"window":tree.root.size,"rate":Engine.physics_ticks_per_second,"fps_cap":Engine.max_fps,
		"vsync":DisplayServer.window_get_vsync_mode(),"render_target":host.render_snapshot_hz,
		"source":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"gpu":RenderingServer.get_video_adapter_name(),
		"renderer":RenderingServer.get_current_rendering_driver_name(),"publication":publisher.backend,
		"slots":host._material_blit_publisher.staging_slots if host._material_blit_publisher != null else 0,
		"workers":host.latest_snapshot.native_worker_request,"args":OS.get_cmdline_user_args()}
	var snap: RefCounted = host.latest_snapshot
	info["wave"] = snap.lab_context.get("wave_flow",{}).get("enabled",null)
	info["driver"] = snap.lab_context.get("water_driver",{}).get("settings",{})
	info["seaway"] = ui.applied.get("pixelboats",{})
	info["capacity"] = snap.scheduler_thread_capacity_hint
	if scene in ["lockflight","relay"]:
		var id := 1 if scene=="lockflight" else 2
		var session: Node = host.physical_actor_session
		var rig: Node = session._rigs[session.slot_for_instance(id)]
		crawler = rig._vehicle
		chassis = rig.bodies()[0]
		info["tracked"] = ui.actor(ui.applied,id).model
		info["hydro"] = crawler.definition.get("hydromechanics",{})
	tree.process_frame.connect(_sample)
	RenderingServer.frame_post_draw.connect(_draw)
	mark("paused")
	return publisher.backend == "blit" and tree.root.size == Vector2i(1600,900)

func _draw() -> void:
	draws += 1
	if structures and is_instance_valid(host) and not host.paused:
		if host.physical_actor_overlay.visible and not host.physical_actor_overlay._parts.is_empty(): actor_draws += 1
		else: missing_draws += 1
		if host.workbench_mechanics.has_provisional_step():
			if not host.workbench_mechanics.material.ready_to_publish(): busy_draws += 1
			var accepted: Dictionary = host._workbench_actor_frame
			var parts: Array = host.physical_actor_overlay._parts
			var frame: Dictionary = host.workbench_presentation_frame
			if accepted.get("step",-1) != host.physical_actor_session.tick:
				invalid_pose_draws += 1
			elif frame.has("interpolated_poses"):
				if not _completed_blend(frame,accepted,parts): invalid_pose_draws += 1
			elif parts != accepted.get("completed_parts",[]):
				invalid_pose_draws += 1
	var now := Time.get_ticks_usec()
	if last_draw > 0: max_draw_gap = maxi(max_draw_gap,now-last_draw)
	last_draw = now

# Reconstruct each displayed part from accepted end points, including compound
# offsets. The outstanding Rapier pose must not supply either end of the pair.
func _completed_blend(frame: Dictionary, end: Dictionary, parts: Array) -> bool:
	var start: Dictionary = frame.get("interpolation_from",{})
	var originals: Array = end.get("completed_parts",[])
	if start.is_empty() or not host.workbench_physical_frame_owned(start) or frame.physical_frame != end \
			or start.step+1 != end.step or parts.is_empty() or originals.size()!=parts.size(): return false
	var duration := mini(33333,end.completed_usec-start.completed_usec)
	if duration <= 0: return false
	var t := float(frame.draw_usec-end.completed_usec)/float(duration)
	if t < 0.0 or t >= 1.0 or t != frame.interpolation_alpha: return false
	var offsets := {}
	for id: int in end.instances:
		var a: Dictionary = start.instances.get(id,{})
		var b: Dictionary = end.instances[id]
		if a.is_empty() or a.rid!=b.rid or a.generation!=b.generation or a.slot!=b.slot or frame.poses.get(b.slot)!=b.pose: return false
		var display := Transform2D(lerp_angle(a.pose.get_rotation(),b.pose.get_rotation(),t),a.pose.origin.lerp(b.pose.origin,t))
		if frame.interpolated_poses.get(b.slot)!=display: return false
		offsets[b.slot] = display*b.pose.affine_inverse()
	for i: int in parts.size():
		var expected: Dictionary = originals[i].duplicate()
		var slot: int = expected.get("physical_body_index",expected.get("water_body_index",-1))
		if not offsets.has(slot): return false
		expected.transform = offsets[slot]*expected.transform
		if expected!=parts[i]: return false
	return true


func mark(label: String) -> void:
	if closed or not is_instance_valid(host): return
	if phase != label and not samples.is_empty(): _sample(false)
	phase = label
	_sample(false)
	events.append([label,samples.size()-1])
	if structures:
		if not info.has("costs"): info["costs"] = []
		info.costs.append([label,host.workbench_mechanics.material._owner.segment_cost_status()])

func _sample(callback: bool = true) -> void:
	if not is_instance_valid(host) or host.latest_snapshot==null or host.physical_actor_session==null: return
	var now := Time.get_ticks_usec()
	var s: RefCounted = host.simulation_worker.take_latest_snapshot(0) if structures else host.latest_snapshot
	var actor: Node = host.physical_actor_session
	var m: Node = host.workbench_mechanics
	var ack: Dictionary = host.simulation_worker.workbench_scope_status()
	if ack != prior_scope or scope_changes.is_empty():
		scope_changes.append([samples.size(),ack])
		prior_scope = ack
	var pub: Dictionary = host._material_publication_last
	var row := [now,phase,int(callback),int(host.paused),m.completed_intervals if structures else s.tick_index,
		m.completed_segments if structures else actor.bridge.manual_step_count(),actor.tick,Engine.get_frames_drawn(),draws,
		max_draw_gap,host.last_uploaded_render_snapshot_serial,s.render_pending_patch_bytes,s.physical_actor_effect_admission.get("pending_requests",-1),
		s.worker_overruns,m.throttled_callbacks if structures else 0,s.simulation_time_ms,s.worker_step_time_ms,s.snapshot_publication_time_ms,
		host.upload_time_ms,pub.get("tile_assembly_usec",-1),pub.get("backend_submit_usec",-1),
		m.last_interval.get("public_turn_usec",-1) if structures else -1,s.scanned_last_tick,s.render_tick_index,s.tick_index,
		int(host._actor_window_has_focus()),pub.get("submitted_bytes",0),s.hard_surface_packet_time_ms,s.render_exchange_time_ms,
		m.material._owner.manual_step_count() if structures else actor.bridge.manual_step_count(),
		s.last_native_tick_lateness_usec,host._material_image_patch_usec,host._history_copies if "_history_copies" in host else 0]
	var pose: Transform2D = PhysicsServer2D.body_get_state(chassis.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM) if chassis != null else Transform2D.IDENTITY
	row.append_array([pose.origin.x,pose.origin.y,pose.get_rotation(),crawler._water_observation.get("wet_area",-1) if crawler!=null else -1])
	if callback: max_draw_gap = 0
	if samples.size()<30000: samples.append(row)
	else: info["overflow"] = true

func stop() -> void:
	if closed: return
	closed = true
	if structures:
		info["worker_submissions"] = host.workbench_mechanics.worker_submissions
		info["actor_draws"] = actor_draws
		info["busy_draws"] = busy_draws
		info["invalid_pose_draws"] = invalid_pose_draws
		info["missing_draws"] = missing_draws
		info["worker_late"] = host.workbench_mechanics.worker_late
	if host.has_method("workbench_actor_interpolation_status"):
		info["interpolation"] = host.workbench_actor_interpolation_status()
	for key in ["_independent_holds","_serviced_flight_callbacks","_held_flight_callbacks"]:
		if key in host: info[key] = host.get(key)
	tree.process_frame.disconnect(_sample)
	RenderingServer.frame_post_draw.disconnect(_draw)
	_sample(false)
	var keys := "us phase callback paused native rapier actors drawn post_draw draw_gap_us upload_serial patch_bytes requests overruns throttled native_ms worker_ms publication_ms upload_ms assembly_us submit_us turn_us scanned render_tick snapshot_tick focus submitted_bytes terrain_ms exchange_ms actual_steps late_us patch_us history tank_x tank_y tank_angle tank_wet"
	var file := FileAccess.open(OS.get_environment("CYBERSAND_PACE_FILE"),FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"info":info,"events":events,"scope_changes":scope_changes,"keys":keys.split(" "),"samples":samples}))
		file.close()
	else: push_error("No pace receipt")
