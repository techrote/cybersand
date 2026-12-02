extends SceneTree
# Research-only observer around ordinary Workbench owners; reconstructed v2.
const Setup = preload("res://scripts/workbench_setup.gd")
const WaterScenes = preload("res://scripts/workbench_water_comparison_scenes.gd")
const LIMIT_MS := 180000

class ObservedMain extends "res://scripts/main.gd":
	var capture := false
	var detailed := true
	var body_limit := 1
	var begin_step := 0
	var end_step := 0
	var started := 0
	var finished := 0
	var native_start := -1
	var native_end := -1
	var observed_snapshot: CyberSimulationSnapshot
	var rows: Array[Dictionary] = []
	var physics_callbacks: Array = []
	var process_callbacks: Array = []
	var physics_callbacks_seen := 0
	var process_callbacks_seen := 0
	var apply_usec := 0
	var action: Dictionary = {}
	var errors: Array[String] = []
	var pause_receipt: Dictionary = {}
	var trace_stride := 1
	var callback_timing := true
	var completed_observations := 0
	var response_totals: Dictionary = {"associated_batches":0,"unassociated_batches":0,"body_actions":0,"refusals":0,"unassociated_body_actions":0,"age_histogram":{}}
	var journal: FileAccess
	var journal_cycle := 0

	func reset_observation_arrays() -> void:
		rows = []
		physics_callbacks = []
		process_callbacks = []
		physics_callbacks_seen = 0
		process_callbacks_seen = 0
		completed_observations = 0
		response_totals = {"associated_batches":0,"unassociated_batches":0,"body_actions":0,"refusals":0,"unassociated_body_actions":0,"age_histogram":{}}

	func pause_after_callback() -> void:
		var tick: int = physical_actor_session.tick if physical_actor_session != null else -1
		var accepted: bool = paused or shared_workbench.toggle_pause()
		pause_receipt = {"method":"public_ui_deferred","accepted":accepted,
			"physical_tick":tick,"window_end_step":end_step,
			"message":shared_workbench.message,"frame_error":_workbench_frame_error}
		if not accepted: errors.append("public Pause refused: "+shared_workbench.message)

	func _publish_workbench_keyboard() -> void:
		if action.is_empty():
			super._publish_workbench_keyboard()
			return
		if paused or shared_workbench==null or physical_actor_session==null: return
		physical_actor_session.submit_workbench_action(shared_workbench.pilot_id(),action,
			{"q":false,"e":false,"s":false,"boost":false},false)

	func _physics_process(delta: float) -> void:
		var t: int = Time.get_ticks_usec()
		super._physics_process(delta)
		if capture and started>0:
			physics_callbacks_seen += 1
			if detailed and callback_timing and physics_callbacks.size()<36000:
				physics_callbacks.append([t,Time.get_ticks_usec()-t])

	func _process(delta: float) -> void:
		var t: int = Time.get_ticks_usec()
		super._process(delta)
		if capture and started>0:
			process_callbacks_seen += 1
			if detailed and callback_timing and process_callbacks.size()<36000:
				process_callbacks.append([t,Time.get_ticks_usec()-t])

	func apply_latest_rigid_body_results(snapshot: CyberSimulationSnapshot = null) -> void:
		var t: int = Time.get_ticks_usec()
		super.apply_latest_rigid_body_results(snapshot)
		apply_usec = Time.get_ticks_usec()-t
		observed_snapshot = snapshot if snapshot!=null else latest_snapshot

	func _publish_physical_body_state() -> void:
		var t: int = Time.get_ticks_usec()
		super._publish_physical_body_state()
		if detailed and not rows.is_empty() and physical_actor_session!=null \
				and int(rows.back().step)==physical_actor_session.tick and not rows.back().has("publish_body_usec"):
			rows.back()["publish_body_usec"] = Time.get_ticks_usec()-t
			rows.back()["publish_body_started_usec"] = t
			rows.back()["publish_body_completed_usec"] = Time.get_ticks_usec()
			rows.back()["publication_timer_scope"] = "after_this_completed_step"

	func _record_completed_playable_course_step() -> void:
		super._record_completed_playable_course_step()
		if not capture or physical_actor_session==null: return
		var tick: int = physical_actor_session.tick
		var now: int = Time.get_ticks_usec()
		if tick<=begin_step:
			if tick==begin_step:
				started = now
				native_start = observed_snapshot.tick_index if observed_snapshot!=null else -1
			return
		if started==0:
			started = now
			native_start = observed_snapshot.tick_index if observed_snapshot!=null else -1
		completed_observations += 1
		if tick!=begin_step+completed_observations:
			errors.append("nonconsecutive completed physical step")
			capture = false
			pause_after_callback.call_deferred()
			return
		if detailed:
			var live_bridge: Variant = physical_actor_session.bridge
			var matched: bool = observed_snapshot!=null \
				and int(live_bridge.last_application.get("snapshot",-1))==observed_snapshot.serial \
				and observed_snapshot.rigid_body_epoch==live_bridge._epoch
			response_totals["associated_batches" if matched else "unassociated_batches"] += 1
			for live_response: Dictionary in live_bridge.last_application.get("bodies",[]):
				if not matched:
					response_totals.unassociated_body_actions += 1
					continue
				response_totals.body_actions += 1
				if live_response.has("refusal"): response_totals.refusals += 1
				if matched and live_response.has("age"):
					var age: String = str(live_response.age)
					response_totals.age_histogram[age] = int(response_totals.age_histogram.get(age,0))+1
		if trace_stride>1 and tick<end_step and posmod(tick-begin_step,trace_stride)!=0: return
		if rows.size()>=36000:
			errors.append("observation capacity")
			capture = false
			pause_after_callback.call_deferred()
			return
		var row: Dictionary = {"step":tick,"wall_usec":now,"manual_steps":rapier_bridge.manual_step_count()}
		if detailed:
			row.merge({"space_step_ms":rapier_bridge.last_step_time_ms(),
				"flush_queries_ms":rapier_bridge.last_flush_time_ms(),
				"terrain_build_ms":rapier_bridge.last_hard_surface_build_time_ms(),
				"active_bodies":rapier_bridge.last_active_body_count(),
				"pending_terrain_chunks":rapier_bridge.pending_hard_surface_chunks(),
				"apply_results_usec":apply_usec})
			if observed_snapshot!=null:
				var s: CyberSimulationSnapshot = observed_snapshot
				row.merge({"snapshot_serial":s.serial,"snapshot_epoch":s.rigid_body_epoch,
					"native_tick":s.tick_index,"native_tick_ms":s.simulation_time_ms,
					"worker_step_ms":s.worker_step_time_ms,"native_started_usec":s.last_native_tick_started_usec,
					"native_completed_usec":s.last_native_tick_completed_usec,
					"first_physics_handoff_usec":s.first_physics_handoff_usec,
					"consumed_body_sample":s.last_native_tick_body_sample,
					"completed_sample":s.lab_context.get("workbench_completed_sample",-1),
					"native_contacts":s.rigid_body_contacts_last_tick,
					"native_displaced":s.rigid_body_displaced_last_tick,"native_unresolved":s.rigid_body_unresolved_last_tick,
					"scanned_cells":s.scanned_last_tick,"active_blocks":s.active_blocks_last_tick,
					"eligible_blocks":s.eligible_blocks_last_tick,"scheduler_jobs":s.scheduler_jobs_last_tick,
					"native_worker_request":s.native_worker_request,"native_worker_capacity":s.scheduler_thread_capacity_hint})
				var wave: Dictionary = s.lab_context.get("wave_flow",{})
				var wave_observation: Dictionary = {}
				for key: String in ["enabled","workers_requested","workers_observed","maximum_participants",
						"ticks","rounds","last_tasks","last_solved_chunks","storage_bytes","capacity_refusals",
						"resident_cell_bytes","active_chunks","chunks","water_quantity","water_cells","completed_tick"]:
					if wave.has(key): wave_observation[key] = wave[key]
				row["wave_flow"] = wave_observation
				row["material_phase_jobs"] = s.scheduler_jobs_last_tick
			var b: Variant = physical_actor_session.bridge
			var associated: bool = observed_snapshot!=null \
				and int(b.last_application.get("snapshot",-1))==observed_snapshot.serial \
				and observed_snapshot.rigid_body_epoch==b._epoch
			var responses: Array[Dictionary] = []
			for response: Dictionary in b.last_application.get("bodies",[]):
				var observed: Dictionary = {}
				for key: String in ["id","instance_id","sample","age","torque","refusal"]:
					if response.has(key): observed[key] = response[key]
				for key: String in ["impulse","correction"]:
					if response.has(key):
						var v: Vector2 = response[key]
						observed[key] = [v.x,v.y]
				responses.append(observed)
			row["native_response"] = {"accepted":b.last_application.get("accepted",false),
				"refusal":b.last_application.get("refusal",""),"snapshot":b.last_application.get("snapshot",-1),
				"associated_with_observed_snapshot":associated,"owner_epoch":b._epoch,"owner_session":b._session,
				"current_published_sample":b._serial,"bodies":responses}
			var states: Array[Dictionary] = []
			for slot: int in range(mini(b._body_rids.size(),body_limit)):
				var rid: RID = b._body_rids[slot]
				var pose: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
				var velocity: Vector2 = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
				var angular: float = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
				var state: Array = [pose.origin.x,pose.origin.y,pose.get_rotation(),velocity.x,velocity.y,angular]
				states.append({"slot":slot,"state":state,
					"reported_sleeping":PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_SLEEPING)})
				if slot==0: row["first_body"] = state
				if not pose.is_finite() or not velocity.is_finite() or not is_finite(angular):
					errors.append("nonfinite authoritative body state")
			row["body_states"] = states
		rows.append(row)
		if journal!=null:
			journal.store_line(JSON.stringify({"event":"sample","cycle":journal_cycle,"row":row}))
			journal.flush()
		if tick>=end_step:
			finished = now
			native_end = observed_snapshot.tick_index if observed_snapshot!=null else -1
			capture = false
			pause_after_callback.call_deferred()

var config: Dictionary = {}
var host: Control
var failures: Array[String] = []
var checks := 0
var output := ""
var result: Dictionary = {}
var script_started := 0

func _initialize() -> void:
	script_started = Time.get_ticks_usec()
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--rr002-config="):
			var f := FileAccess.open(arg.trim_prefix("--rr002-config="),FileAccess.READ)
			if f!=null:
				var parsed: Variant = JSON.parse_string(f.get_as_text())
				if parsed is Dictionary: config = parsed
		if arg.begins_with("--rr002-output="): output = arg.trim_prefix("--rr002-output=")
	_run.call_deferred()

func check(ok: bool,label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("RR002_APPLICATION: "+label)
	return ok

func until(predicate: Callable,limit_ms: int=LIMIT_MS) -> bool:
	var deadline: int = Time.get_ticks_msec()+limit_ms
	while Time.get_ticks_msec()<deadline:
		if predicate.call(): return true
		if is_instance_valid(host) and host.simulation_worker.has_failed(): return false
		await process_frame
	return false

func recipe() -> Dictionary:
	var policy := PackedInt32Array(host.shared_workbench.applied.liquid_policy)
	var family: String = str(config.get("family","empty"))
	if family=="mixed_workshop": return Setup.mixed_actor_workshop(policy)
	if family=="water_reference": return Setup.water_evaluation(policy)
	if family=="water_impacts": return WaterScenes.create("impacts",policy)
	var extent: int = int(config.get("extent",512))
	var data := Setup.fresh(policy,Vector2i(extent,extent))
	var count: int = int(config.get("actors",1))
	var model: String = str(config.get("model",Setup.BARREL))
	var floor_y: int = extent-96
	if family!="empty":
		Setup._box(data.edits,Vector2i(0,floor_y),Vector2i(extent,floor_y+8),Setup.WALL)
		Setup._box(data.edits,Vector2i(0,32),Vector2i(4,floor_y),Setup.WALL)
		Setup._box(data.edits,Vector2i(extent-4,32),Vector2i(extent,floor_y),Setup.WALL)
	for i: int in range(count):
		var x: float = 48.0+float(i%8)*48.0
		var y: float = float(floor_y-40-(i/8)*26)
		if model in ["needle","kestrel","midge"]: y = float(extent)/3.0
		data.actors.append(Setup.instance(model,i+1,Vector2(x,y)))
	data.next_id = count+1
	data.selected = 1 if count>0 else 0
	if family in ["water","reactive"]:
		Setup._box(data.edits,Vector2i(16,floor_y-90),Vector2i(extent-16,floor_y),Setup.WATER)
	if family=="granular":
		Setup._box(data.edits,Vector2i(16,floor_y-80),Vector2i(extent-16,floor_y),Setup.SAND)
	if family=="reactive":
		Setup._box(data.edits,Vector2i(32,floor_y-140),Vector2i(104,floor_y-128),Setup.LAVA)
		Setup._box(data.edits,Vector2i(extent-150,floor_y-102),Vector2i(extent-110,floor_y-94),Setup.SODIUM)
		Setup._box(data.edits,Vector2i(extent-110,floor_y-102),Vector2i(extent-70,floor_y-94),Setup.GUNPOWDER)
		data.fire = true
	if count>8: data.sandbox_capacity = {"version":1,"logical_limit":64,"body_limit":128,"proxy_limit":128}
	return data

func workload_inventory() -> Dictionary:
	var session: Variant = host.physical_actor_session
	var shapes := 0
	var joints := 0
	var bodies: Array = session.bodies() if session!=null else []
	var properties: Array[Dictionary] = []
	for body: RigidBody2D in bodies:
		shapes += PhysicsServer2D.body_get_shape_count(body.get_rid())
		properties.append({"mass":body.mass,"declared_inertia":body.inertia,
			"center_of_mass_mode":body.center_of_mass_mode,
			"declared_center_of_mass":[body.center_of_mass.x,body.center_of_mass.y],
			"gravity_scale":body.gravity_scale,"linear_damp":body.linear_damp,
			"angular_damp":body.angular_damp,"linear_damp_mode":body.linear_damp_mode,
			"angular_damp_mode":body.angular_damp_mode,"can_sleep":body.can_sleep})
	if session!=null:
		for rig: Variant in session._rigs: joints += rig.physical_joint_count()
	return {"logical_actors":host.shared_workbench.applied.get("actors",[]).size(),
		"dynamic_bodies":bodies.size(),"dynamic_shapes":shapes,"physical_joints":joints,
		"body_node_properties":properties,"terrain_shapes":host.rapier_bridge.hard_surface_shape_count(),
		"world_extent":host.shared_workbench.applied.get("extent",[]),
		"applied_liquid_policy":host.shared_workbench.applied.get("liquid_policy",[]),
		"fire_enabled":host.shared_workbench.applied.get("fire",false),
		"fixed_dt_seconds":host.rapier_bridge.fixed_delta(),"wait_native_sample":host.engine_lab_wait_native_sample,
		"physics_callback_target_hz":Engine.physics_ticks_per_second,"main_loop_fps_cap":Engine.max_fps,
		"independent_coupling_observed":host.simulation_worker._independent_coupling,
		"pixel_pacing":host.simulation_worker.engine_lab_pixel_pacing(),
		"wave_context":host.tower_context.get("wave_flow",{}).duplicate(true),
		"native_backend":host.latest_snapshot.backend_name,
		"rendering_driver":RenderingServer.get_current_rendering_driver_name(),"display_server":DisplayServer.get_name(),
		"contact_density":"unobserved; native contacts are not Rapier contact-pair counts"}

func snapshot_receipt(snapshot: CyberSimulationSnapshot = null) -> Dictionary:
	var s: CyberSimulationSnapshot = snapshot if snapshot!=null else host.simulation_worker.take_latest_snapshot(0)
	return {"serial":s.serial,"native_tick":s.tick_index,"paused":s.paused,"epoch":s.rigid_body_epoch,
		"workbench_step_serial":s.lab_context.get("workbench_step_serial",-1),
		"completed_sample":s.lab_context.get("workbench_completed_sample",-1),
		"host_display_tick":host.latest_snapshot.tick_index}

func first_body_state() -> Dictionary:
	var bridge: Variant = host.physical_actor_session.bridge
	var rid: RID = bridge._body_rids[0]
	var pose: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
	var velocity: Vector2 = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	return {"position":[pose.origin.x,pose.origin.y],"angle":pose.get_rotation(),
		"velocity":[velocity.x,velocity.y],
		"angular_velocity":PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY),
		"reported_sleeping":PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_SLEEPING)}

func terrain_receipt() -> Dictionary:
	var snapshot: CyberSimulationSnapshot = host.simulation_worker.take_latest_snapshot(0)
	return {"wall_usec":Time.get_ticks_usec(),"native_revision":snapshot.hard_surface_revision,
		"required_revision":snapshot.lab_context.get("workbench_hard_surface_revision",-1),
		"installed_revision":host.last_hard_surface_revision,
		"pending_chunks":host.rapier_bridge.pending_hard_surface_chunks(),
		"terrain_shapes":host.rapier_bridge.hard_surface_shape_count(),
		"paint":host.simulation_worker.paint_state(),"native":snapshot_receipt(snapshot),
		"physical_tick":host.physical_actor_session.tick,"manual_steps":host.rapier_bridge.manual_step_count()}

func all_body_states() -> Array[Dictionary]:
	var states: Array[Dictionary] = []
	for rid: RID in host.physical_actor_session.bridge._body_rids:
		var pose: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
		var velocity: Vector2 = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		var angular: float = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
		states.append({"position":[pose.origin.x,pose.origin.y],"angle":pose.get_rotation(),
			"velocity":[velocity.x,velocity.y],"angular_velocity":angular,
			"sleeping":PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_SLEEPING)})
		check(pose.is_finite() and velocity.is_finite() and is_finite(angular),"finite longitudinal body state")
	return states

func world_receipt() -> Dictionary:
	var snapshot: CyberSimulationSnapshot = host.simulation_worker.take_latest_snapshot(0)
	var wave: Dictionary = snapshot.lab_context.get("wave_flow",{})
	return {"native":snapshot_receipt(snapshot),"world_generation":snapshot.render_world_generation,
		"water_quantity":wave.get("water_quantity",""),"wave_rounds":wave.get("rounds",-1),
		"wave_ticks":wave.get("ticks",-1),"wave_storage_bytes":wave.get("storage_bytes",-1),
		"godot_static_memory_bytes":OS.get_static_memory_usage()}

func progress_checkpoint(phase: String, records: Array[Dictionary]) -> void:
	var receipt: Dictionary = {"schema":"rr002-longitudinal-progress-v1","phase":phase,
		"elapsed_usec":Time.get_ticks_usec()-script_started,"checks":checks,"failures":failures,"cycles":records}
	var file := FileAccess.open(output.get_base_dir().path_join("progress.json"),FileAccess.WRITE)
	if file!=null: file.store_string(JSON.stringify(receipt,"\t")+"\n")
	if host.journal!=null:
		host.journal.store_line(JSON.stringify({"event":"progress","phase":phase,"completed_cycles":records.size(),
			"elapsed_usec":receipt.elapsed_usec,"checks":checks,"failures":failures}))
		host.journal.flush()

func longitudinal_cycles() -> Dictionary:
	var count: int = clampi(int(config.get("longitudinal_cycles",0)),0,120)
	var warmup: int = clampi(int(config.get("cycle_warmup_steps",30)),1,600)
	var measured: int = clampi(int(config.get("cycle_measurement_steps",120)),2,3600)
	var records: Array[Dictionary] = []
	var ui: Control = host.shared_workbench
	if not check(str(config.get("family",""))=="water_impacts" and ui.applied.actors.size()==4,
		"longitudinal reset oracle uses the four-barrel accepted impacts recipe"):
		return {"completed":false,"cycles":records}
	for cycle: int in range(count):
		if not failures.is_empty(): break
		var selected: int = cycle%4+1
		var before_epoch: int = host._physical_epoch
		var before_world: Dictionary = world_receipt()
		var before_states: Array[Dictionary] = all_body_states()
		if not check(ui.select_instance(selected),"public longitudinal actor selection"): break
		var reset_started: int = Time.get_ticks_usec()
		var admitted: bool = ui.reset_selected()
		var record: Dictionary = {"cycle":cycle+1,"selected_actor":selected,"before_world":before_world,
			"before_states":before_states,"reset_admitted":admitted}
		if not check(admitted,"public Reset selected admitted: "+ui.message):
			records.append(record)
			break
		var adopted: bool = await until(func() -> bool:
			var s: CyberSimulationSnapshot = host.simulation_worker.take_latest_snapshot(0)
			return host._physical_epoch>before_epoch and host.pending_microscenario_apply.is_empty() \
				and not ui.busy() and host._physical_terrain_ready and s.paused and s.rigid_body_epoch==host._physical_epoch,30000)
		record["reset_adoption_usec"] = Time.get_ticks_usec()-reset_started
		if not check(adopted,"reset adopts fresh paused native and physical owner"):
			records.append(record)
			break
		record["after_world"] = world_receipt()
		record["after_states"] = all_body_states()
		record["new_epoch"] = host._physical_epoch
		var quantity_observed: bool = not str(before_world.water_quantity).is_empty() \
			and not str(record.after_world.water_quantity).is_empty()
		record["water_quantity_observed"] = quantity_observed
		if quantity_observed:
			record["water_quantity_equal"] = before_world.water_quantity==record.after_world.water_quantity
			record["water_quantity_delta"] = int(str(record.after_world.water_quantity))-int(str(before_world.water_quantity))
		var authored: Array = ui.applied.actors[selected-1].spawn
		var selected_pose: Array = record.after_states[selected-1].position
		record["selected_spawn_error_pixels"] = Vector2(authored[0],authored[1]).distance_to(Vector2(selected_pose[0],selected_pose[1]))
		check(float(record.selected_spawn_error_pixels)<0.001,"selected barrel returns to authored spawn")
		var peer_displacement := 0.0
		var peer_state_error := 0.0
		for peer: int in range(4):
			if peer==selected-1: continue
			var a: Array = before_states[peer].position
			var b: Array = record.after_states[peer].position
			peer_displacement = maxf(peer_displacement,Vector2(a[0],a[1]).distance_to(Vector2(b[0],b[1])))
			var previous: Dictionary = before_states[peer]
			var current: Dictionary = record.after_states[peer]
			for field: String in ["angle","angular_velocity"]:
				peer_state_error = maxf(peer_state_error,absf(float(previous[field])-float(current[field])))
			for axis: int in range(2):
				peer_state_error = maxf(peer_state_error,absf(float(previous.velocity[axis])-float(current.velocity[axis])))
		record["maximum_peer_position_change_pixels"] = peer_displacement
		record["maximum_peer_angle_velocity_component_change"] = peer_state_error
		check(peer_displacement<0.001,"reset retains unselected paused barrel positions")
		check(peer_state_error<0.001,"reset retains unselected paused barrel rotation and velocities")
		if not failures.is_empty():
			records.append(record)
			break
		host.reset_observation_arrays()
		host.journal_cycle = cycle+1
		host.begin_step = host.physical_actor_session.tick+warmup
		host.end_step = host.begin_step+measured
		host.started = 0
		host.finished = 0
		host.capture = true
		check(ui.toggle_pause() and not host.paused,"public cycle Play admitted")
		var completed: bool = await until(func() -> bool: return not host.capture,180000)
		check(completed and host.completed_observations==measured,"cycle completed actual requested steps")
		check(await until(func() -> bool:
			return host.paused and host.simulation_worker.take_latest_snapshot(0).paused and not ui.busy(),10000),
			"cycle public Pause acknowledged")
		record["actual_physical_steps"] = host.completed_observations
		record["window_wall_usec"] = host.finished-host.started
		record["samples"] = host.rows
		record["response_totals"] = host.response_totals.duplicate(true)
		record["world_after_window"] = world_receipt()
		record["lifecycle"] = await lifecycle()
		check(host.errors.is_empty() and not host.simulation_worker.has_failed(),"longitudinal owners remain healthy")
		records.append(record)
		progress_checkpoint("cycles",records)
	progress_checkpoint("complete" if failures.is_empty() and records.size()==count else "failed",records)
	return {"requested_cycles":count,"completed":failures.is_empty() and records.size()==count,
		"scope":"continuous initial World followed by public retained-cell actor resets; owner epochs and native Worlds are recorded separately",
		"cycles":records}

func terrain_edit_and_authored_reload() -> Dictionary:
	# This procedure authors a floor cut through the public brush path. It never
	# edits a body pose, calls a native paint method directly or forces a wake.
	var ui: Control = host.shared_workbench
	var before: Dictionary = terrain_receipt()
	var body_before: Dictionary = first_body_state()
	var extent: int = int(config.get("extent",512))
	var center := Vector2i(48,extent-92)
	ui.applied.brush = 24
	var admitted_at: int = Time.get_ticks_usec()
	var accepted: bool = ui.paint(center,0)
	var record: Dictionary = {"method":"ordinary Workbench paint / Play / Save / Load",
		"before":before,"body_before":body_before,"paint_accepted":accepted,
		"brush_center":[center.x,center.y],"brush_radius":24,"material":0,
		"latency_scope":"frame-polled completion upper bound; not subsystem CPU time"}
	if not check(accepted,"paused public floor erase admitted: "+ui.message): return record
	var observations: Array[Dictionary] = []
	var installed: bool = await until(func() -> bool:
		var receipt: Dictionary = terrain_receipt()
		if observations.size()<1800: observations.append(receipt)
		return int(receipt.native_revision)>int(before.native_revision) \
			and receipt.installed_revision==receipt.native_revision and receipt.pending_chunks==0 \
			and not receipt.paint.get("busy",false) and not receipt.paint.get("legacy_busy",false),30000)
	record["install_observations"] = observations
	record["after_install"] = terrain_receipt()
	record["admission_to_observed_install_usec"] = Time.get_ticks_usec()-admitted_at
	check(installed,"edited native geometry revision fully installed")
	check(host.rapier_bridge.manual_step_count()==int(before.manual_steps),"paused terrain edit performs no Rapier step")
	if not installed: return record
	var after_steps: int = clampi(int(config.get("post_edit_steps",30)),30,120)
	var first: int = host.physical_actor_session.tick
	host.reset_observation_arrays()
	host.started = Time.get_ticks_usec()
	host.finished = 0
	host.begin_step = first
	host.end_step = first+after_steps
	host.capture = true
	if check(ui.toggle_pause() and not host.paused,"public Play after floor edit admitted"):
		check(await until(func() -> bool: return not host.capture,30000),"post-edit physical window completed")
	check(await until(func() -> bool:
		return host.paused and host.simulation_worker.take_latest_snapshot(0).paused and not ui.busy(),10000),
		"post-edit public Pause acknowledged")
	record["post_edit_steps"] = host.rows
	record["body_after"] = first_body_state()
	record["post_edit_elapsed_usec"] = host.finished-host.started
	var downward_motion: float = float(record.body_after.position[1])-float(body_before.position[1])
	record["downward_displacement_pixels"] = downward_motion
	check(downward_motion>5.0,"body falls through erased support during 30-step observation")
	# A level save represents the authored start. Deliberately save after motion
	# so that reload can distinguish that contract from a runtime checkpoint.
	ui._name.text = "rr002-terrain-authored-start"
	var authored: Dictionary = ui.applied.duplicate(true)
	var saved: bool = ui.save_setup()
	record["save_accepted"] = saved
	if not check(saved,"public authored Save admitted: "+ui.message): return record
	var saved_path: String = Setup._path(ui._name.text)
	record["saved_setup_text"] = FileAccess.get_file_as_string(saved_path)
	record["saved_setup_sha256"] = FileAccess.get_sha256(saved_path)
	record["saved_authored_actor_spawns"] = authored.actors.duplicate(true)
	var old_epoch: int = host._physical_epoch
	var load_started: int = Time.get_ticks_usec()
	var loaded: bool = ui.load_setup()
	record["load_accepted"] = loaded
	if not check(loaded,"public authored Load admitted: "+ui.message): return record
	var adopted: bool = await until(func() -> bool:
		return host._physical_epoch>old_epoch and host.pending_microscenario_apply.is_empty() \
			and not ui.busy() and host.physical_actor_session!=null and host._physical_terrain_ready,30000)
	check(adopted,"authored reload installs a new mechanical owner and terrain")
	if not adopted: return record
	record["load_adoption_usec"] = Time.get_ticks_usec()-load_started
	record["old_epoch"] = old_epoch
	record["new_epoch"] = host._physical_epoch
	record["loaded_body"] = first_body_state()
	record["loaded_terrain"] = terrain_receipt()
	check(ui.applied.actors==authored.actors and ui.applied.edits==authored.edits,
		"authored reload retains actor starts and edited terrain recipe")
	var admitted_position := Vector2(result.admitted_first_body.position[0],result.admitted_first_body.position[1])
	var loaded_position := Vector2(record.loaded_body.position[0],record.loaded_body.position[1])
	record["reload_spawn_error_pixels"] = loaded_position.distance_to(admitted_position)
	check(float(record.reload_spawn_error_pixels)<0.001,
		"authored reload restores admitted spawn rather than the evolved live pose")
	record["completed"] = failures.is_empty()
	return record

func lifecycle() -> Dictionary:
	var ui: Control = host.shared_workbench
	for i: int in range(5): await physics_frame
	var before: int = host.rapier_bridge.manual_step_count()
	var before_tick: int = host.physical_actor_session.tick
	var native_before: Dictionary = snapshot_receipt()
	for i: int in range(5): await physics_frame
	check(before==host.rapier_bridge.manual_step_count(),"pause retains actual manual Rapier step count")
	var admitted: bool = ui.step_once()
	var requested_step_serial: int = ui.step_serial
	check(admitted,"ordinary paused Step admitted: "+ui.message)
	if not admitted:
		return {"step_admitted":false,"message":ui.message,"frame_error":host._workbench_frame_error,
			"native_refusal":host.tower_context.get("workbench_refusal",""),"busy":ui.busy()}
	var completed: bool = await until(func() -> bool:
		return not ui.step_requested and not ui.step_pending and host.physical_actor_session.tick==before_tick+1)
	check(completed and host.rapier_bridge.manual_step_count()==before+1,"one public Step completes exactly one actual Rapier step")
	var acknowledged: bool = await until(func() -> bool:
		var s: CyberSimulationSnapshot = host.simulation_worker.take_latest_snapshot(0)
		return s.paused and s.serial>int(native_before.serial) \
			and s.rigid_body_epoch==int(native_before.epoch) and s.rigid_body_epoch==host._physical_epoch \
			and int(s.lab_context.get("workbench_step_serial",-1))==requested_step_serial,10000)
	check(acknowledged,"public Step acknowledged by its exact paused native step serial")
	var native_after: Dictionary = snapshot_receipt()
	check(int(native_after.native_tick)==int(native_before.native_tick)+1,
		"one public Step advances exactly one acknowledged native tick")
	return {"manual_before":before,"manual_after_step":host.rapier_bridge.manual_step_count(),
		"physical_tick_before":before_tick,"physical_tick_after":host.physical_actor_session.tick,
		"native_before":native_before,"native_after":native_after,"requested_step_serial":requested_step_serial,
		"post_step_pause_acknowledged":acknowledged,"step_admitted":admitted,"step_completed":completed}

func empty_native_window(warmup: int,measured: int) -> void:
	var worker: Variant = host.simulation_worker
	var initial: CyberSimulationSnapshot = worker.take_latest_snapshot(0)
	var first: int = initial.tick_index
	check(host.shared_workbench.toggle_pause() and not host.paused,"empty Play admitted")
	if not check(await until(func() -> bool: return worker.take_latest_snapshot(0).tick_index>=first+warmup),
			"empty native warm-up completed"): return
	var snapshot: CyberSimulationSnapshot = worker.take_latest_snapshot(0)
	var native_start: int = snapshot.tick_index
	var started: int = Time.get_ticks_usec()
	var rows: Array[Dictionary] = []
	var previous: Array[int] = [native_start]
	var completed: bool = await until(func() -> bool:
		var s: CyberSimulationSnapshot = worker.take_latest_snapshot(0)
		if s.tick_index!=previous[0] and rows.size()<36000:
			rows.append({"native_tick":s.tick_index,"wall_usec":Time.get_ticks_usec(),
				"native_tick_ms":s.simulation_time_ms,"worker_step_ms":s.worker_step_time_ms,
				"active_blocks":s.active_blocks_last_tick,"scheduler_jobs":s.scheduler_jobs_last_tick,
				"native_worker_request":s.native_worker_request,"native_worker_capacity":s.scheduler_thread_capacity_hint})
			previous[0] = s.tick_index
		return s.tick_index>=native_start+measured)
	var finished: int = Time.get_ticks_usec()
	var final: CyberSimulationSnapshot = worker.take_latest_snapshot(0)
	check(completed,"bounded empty native completion window")
	check(host.shared_workbench.toggle_pause() and host.paused,"empty public Pause admitted")
	check(await until(func() -> bool: return worker.take_latest_snapshot(0).paused),"empty native pause acknowledged")
	result.merge({"measurement_clock":"native_ticks","steps":rows,
		"measurement_started_usec":started,"measurement_finished_usec":finished,
		"native_tick_start":native_start,"native_tick_end":final.tick_index,
		"actual_physical_steps":0,"lifecycle":{"scope":"no physical owner"}})

func _run() -> void:
	if not check(not config.is_empty() and not output.is_empty(),"config/output supplied"):
		await finish()
		return
	var warmup: int = int(config.get("warmup_steps",180))
	var measured: int = int(config.get("measurement_steps",300))
	var stride: int = clampi(int(config.get("trace_stride",1)),1,600)
	if not check(warmup>=1 and measured>=2 and warmup+measured<=240000 \
		and ceili(float(measured)/float(stride))<=36000,"bounded requested steps and retained sample count"):
		await finish()
		return
	ProjectSettings.set_setting("cybersand/native_worker_threads",int(config.get("native_workers",0)))
	Engine.max_fps = int(config.get("max_fps",60))
	root.size = Vector2i(1280,800)
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	host.set_script(ObservedMain)
	root.add_child(host)
	if not check(await until(func() -> bool:
		return host.shared_workbench!=null and not host.shared_workbench.applied.is_empty() \
			and not host.shared_workbench.busy()),"ordinary initial Workbench owner"):
		await finish()
		return
	var setup: Dictionary = recipe()
	var old_epoch: int = host._physical_epoch
	var old_world: int = host.latest_snapshot.render_world_generation
	var empty: bool = setup.actors.is_empty()
	var admission_start: int = Time.get_ticks_usec()
	var ui: Control = host.shared_workbench
	if not check(ui.apply(setup),"recipe admitted: "+ui.message):
		await finish()
		return
	if not check(await until(func() -> bool:
		return host.pending_microscenario_apply.is_empty() and not ui.busy() \
			and ((empty and host.latest_snapshot.render_world_generation>old_world) \
			or (not empty and host._physical_epoch>old_epoch and host.physical_actor_session!=null and host._physical_terrain_ready))),
			"new native/Rapier owner and terrain installed"):
		await finish()
		return
	result["admission_usec"] = Time.get_ticks_usec()-admission_start
	if config.has("physics_callback_hz"):
		host.engine_lab_set_rapier_hz(int(config.physics_callback_hz))
	result["workload"] = workload_inventory()
	result["recipe"] = setup
	result["randomization"] = {"authored_seed":null,
		"policy":"No random fixture generation; fixed authored cells and spawns. Native ordinary cell randomness derives from x, y, tick and stream.",
		"source":"native/src/world.cpp::World::deterministic_random; no user seed parameter in Setup-v2"}
	if empty:
		await empty_native_window(warmup,measured)
		await finish()
		return
	result["measurement_clock"] = "physical_steps"
	result["admitted_first_body"] = first_body_state()
	var first: int = host.physical_actor_session.tick
	host.begin_step = first+warmup
	host.end_step = first+warmup+measured
	host.detailed = bool(config.get("detailed",true))
	host.trace_stride = stride
	host.callback_timing = bool(config.get("callback_timing",true))
	host.body_limit = clampi(int(config.get("body_trace_limit",1)),0,128)
	if bool(config.get("journal",false)):
		host.journal = FileAccess.open(output.get_base_dir().path_join("step-journal.jsonl"),FileAccess.WRITE)
		check(host.journal!=null,"durable step journal opened")
		if host.journal!=null:
			host.journal.store_line(JSON.stringify({"event":"begin","schema":"rr002-step-journal-v1","config":config,
				"scope":"completed-step observation before later body-publication fields; final result retains those fields"}))
			host.journal.flush()
	host.capture = true
	if bool(config.get("pilot",false)):
		host.action = {"move":Vector2(0.25,-0.5),"trim":0.0,"primary":false,"effort":1.0}
	if check(ui.toggle_pause() and not host.paused,"public Play admitted"):
		var window_limit: int = clampi(int(config.get("window_timeout_seconds",180)),5,7200)*1000
		var completed: bool = await until(func() -> bool: return not host.capture,window_limit)
		check(completed and host.completed_observations==measured,"bounded physical window completed")
	if not host.paused:
		check(await until(func() -> bool: return host.paused,5000),"public Pause follows callback")
	check(await until(func() -> bool:
		return host.simulation_worker.take_latest_snapshot(0).paused and not ui.busy()),"terminal native pause acknowledged")
	result.merge({"steps":host.rows,"actual_physical_steps":host.completed_observations,
		"trace_stride":host.trace_stride,"response_totals":host.response_totals.duplicate(true),
		"physics_callbacks_seen":host.physics_callbacks_seen,"process_callbacks_seen":host.process_callbacks_seen,
		"callback_sample_capacity":36000,
		"physics_callbacks":host.physics_callbacks,"process_callbacks":host.process_callbacks,
		"measurement_started_usec":host.started,"measurement_finished_usec":host.finished,
		"native_tick_start":host.native_start,"native_tick_end":host.native_end,
		"observer_errors":host.errors,"pause_receipt":host.pause_receipt})
	check(host.errors.is_empty(),"no observer errors; finite-state scope follows recorded body samples")
	check(not host.simulation_worker.has_failed(),"native owner healthy")
	var checkpoint := FileAccess.open(output,FileAccess.WRITE)
	if checkpoint!=null:
		checkpoint.store_string(JSON.stringify(result,"\t")+"\n")
		checkpoint.close()
	if bool(config.get("lifecycle",true)) and failures.is_empty(): result["lifecycle"] = await lifecycle()
	if bool(config.get("terrain_edit",false)) and failures.is_empty():
		result["terrain_edit"] = await terrain_edit_and_authored_reload()
	if int(config.get("longitudinal_cycles",0))>0 and failures.is_empty():
		result["longitudinal"] = await longitudinal_cycles()
	var hold: int = clampi(int(config.get("owner_hold_seconds",0)),0,900)
	if hold>0 and failures.is_empty():
		result["owner_interactive"] = {"requested_seconds":hold,"manual_start":host.rapier_bridge.manual_step_count(),
			"physical_acceptance":"Owner judgement has not been recorded by this instrument."}
		var deadline: int = Time.get_ticks_msec()+hold*1000
		await until(func() -> bool: return Time.get_ticks_msec()>=deadline,hold*1000+1000)
		result.owner_interactive["manual_end"] = host.rapier_bridge.manual_step_count()
		check(not host.simulation_worker.has_failed(),"native owner healthy after interactive interval")
	await finish()

func finish() -> void:
	result.merge({"schema":"rr002-application-v2","config":config,"checks":checks,"failures":failures,
		"godot":Engine.get_version_info().string,"elapsed_usec":Time.get_ticks_usec()-script_started,
		"rendered_frames":Engine.get_frames_drawn(),"app_source":OS.get_environment("RR002_APP_SOURCE"),
		"evidence_class":"measured-current-host","disposition":"Draft/HOLD research"})
	if is_instance_valid(host):
		if host.journal!=null:
			host.journal.store_line(JSON.stringify({"event":"finish","checks":checks,"failures":failures}))
			host.journal.close()
		var worker: Variant = host.simulation_worker
		host.queue_free()
		await process_frame
		await process_frame
		result["worker_joined"] = not worker._thread.is_started()
		check(bool(result.worker_joined),"shutdown joined native owner")
	result["checks"] = checks
	result["failures"] = failures
	if not output.is_empty():
		var file := FileAccess.open(output,FileAccess.WRITE)
		if file!=null: file.store_string(JSON.stringify(result,"\t")+"\n")
		else: check(false,"output writable")
	print("RR002_APPLICATION_RESULT ",JSON.stringify({"checks":checks,"failures":failures,
		"steps":result.get("steps",[]).size(),"output":output}))
	quit(0 if failures.is_empty() else 1)


