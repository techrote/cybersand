extends SceneTree

# Controlled copied packets and real admission/claim/publication/controller
# code. No worker thread or native/Rapier tick starts; synthetic tick changes
# are explicitly fixture values, never application or performance evidence.
const Workbench = preload("res://scripts/shared_workbench.gd")

class ClockWorld extends RefCounted:
	var tick_index: int = 100

class IntentWorker extends "res://scripts/simulation_worker.gd":
	var cell_only: bool = true
	func _create_world(): return ClockWorld.new()
	func _paused_step_cell_only() -> bool: return cell_only

class Host extends "res://scripts/main.gd":
	var offers: Array[CyberSimulationSnapshot] = []
	func workbench_mechanical_active() -> bool: return false
	func workbench_mechanical_replacement_required() -> bool: return false
	func persistent_operation_allowed(_operation: String, _identity: Dictionary = {}) -> String: return ""
	func publish_actor_keyboard_input() -> void: pass
	func publish_actor_usable_input() -> void: pass
	func _publish_physical_body_state() -> void: pass
	func cancel_playable_course_input() -> void: pass
	func _offer_material_snapshot(snapshot: CyberSimulationSnapshot, _now_usec: int = -1) -> void:
		offers.append(snapshot)

var checks := 0
var failures := 0
var baseline := false

func _initialize() -> void:
	baseline = OS.get_cmdline_user_args().has("--baseline-control")
	run.call_deferred()

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("PAUSED_STEP_INTENT: "+label)

func packet(serial: int = 10, tick: int = 100, step: int = 0, extra: Dictionary = {}, freeze: bool = true) -> CyberSimulationSnapshot:
	var p := CyberSimulationSnapshot.new()
	p.serial = serial
	p.tick_index = tick
	p.physics_world_generation = 7
	p.render_world_generation = 7
	p.backend_name = "native-phased"
	p.paused = true
	p.render_patch_cells = PackedByteArray([1,2,3,4])
	p.lab_context = {"workbench_step_serial":step,"workbench_pause_ack_serial":4,
		"workbench_refusal":"","paused_step_cell_only":true}
	p.lab_context.merge(extra,true)
	if freeze: p.lab_context.make_read_only()
	return p

func owner() -> IntentWorker:
	var w := IntentWorker.new(false)
	w._running = true
	w._paused = true
	w._frame_command_paused = true
	w._workbench_pause_request_serial = 4
	w._world_generation = 7
	w._backend_name = "native-phased"
	w._workbench_extent = Vector2i(32,32)
	w._published_snapshot = packet()
	w._paint_context = {"generation":7,"tick":100,"paused":true}
	return w

func request() -> Dictionary:
	return {"step":true,"workbench_step_serial":1,"scenario_mode":"Inspect"}

func fence() -> Dictionary:
	return {"generation":7,"tick":100,"serial":1,"pause_ack":4}

func submit(w: IntentWorker, command: Dictionary = {}, bound: Dictionary = {}) -> Dictionary:
	return w.call("try_queue_paused_step",request() if command.is_empty() else command,
		fence() if bound.is_empty() else bound)

func latch(w: IntentWorker) -> Dictionary:
	# Controlled scheduling boundary; uses the real slot object and owner
	# helpers. No native World method or additional command is executed.
	w._mutex.lock()
	var command: Dictionary = w._lab_request
	w._lab_request = {}
	w._world_change_inflight = true
	w._mutex.unlock()
	return command

func disposition(w: IntentWorker) -> Dictionary:
	return w.paint_state().get("paused_step_disposition",{})

func publication(w: IntentWorker, command: Dictionary, failed: bool = false, generation: int = 7) -> CyberSimulationSnapshot:
	w._world.tick_index = 101 # Controlled completed-tick value, not native work.
	w._workbench_step_serial = int(command.workbench_step_serial)
	w.call("_finish_paused_step",command,true)
	check(str(w.get("_paused_step_intent").get("state",""))=="executed" and disposition(w).is_empty(),
		"executed intent stays reserved and cannot claim publication success")
	var p := packet(11,101,int(command.workbench_step_serial),{},false)
	p.simulation_failed = failed
	p.physics_world_generation = generation
	w._mutex.lock()
	w.call("_publish_paused_step_locked",p)
	w._published_snapshot = p
	w._paint_context.tick = 101
	w._world_change_inflight = false
	w._mutex.unlock()
	p.lab_context.make_read_only()
	return p

func host_with(w: IntentWorker) -> Host:
	var h := Host.new()
	h.simulation_worker = w
	h.paused = true
	h._flight_pacing = false
	h._pubpres_trace_enabled = false
	h._workbench_same_frame_enabled = false
	h._workbench_native_rendezvous_enabled = false
	h.latest_snapshot = w._published_snapshot
	h.tower_context = h.latest_snapshot.lab_context
	h.consumed_snapshot_serial = 10
	h.worker_publication_counter.observe(10)
	var panel := Workbench.new()
	panel.host = h
	panel.applied = {"extent":[32,32],"actors":[]}
	h.shared_workbench = panel
	return h

func release_detached(value: Variant, seen: Dictionary) -> void:
	if value is Array:
		for item: Variant in value: release_detached(item,seen)
		return
	if value is Dictionary:
		for item: Variant in value.values(): release_detached(item,seen)
		return
	if not value is Object or not is_instance_valid(value) or seen.has(value.get_instance_id()): return
	seen[value.get_instance_id()] = true
	if value.get_script()!=null:
		for property: Dictionary in value.get_property_list():
			if (int(property.usage)&PROPERTY_USAGE_SCRIPT_VARIABLE)!=0:
				release_detached(value.get(property.name),seen)
	if value is Node and value.get_parent()==null: value.free()

func close(h: Host) -> void:
	h.simulation_worker._running = false
	release_detached(h,{})

func control() -> void:
	var w := owner()
	var h := host_with(w)
	var panel: Control = h.shared_workbench
	check(panel.step_once(),"ordinary Step admission preserved")
	check(panel.step_pending,"enqueue is never completion")
	check(w._world.tick_index==100 and h.rapier_bridge.manual_step_count()==0,"admission executes no native/Rapier tick")
	if baseline:
		check(panel.step_requested and w._lab_request.is_empty(),"original G waits for physics before queueing")
		h._physics_process(0.0)
		check(not panel.step_requested and panel.step_pending,"original callback consumes request exactly once")
		check(w._lab_request.get("workbench_step_serial")==panel.step_serial and w._lab_request_revision==1,
			"original G one serialized command control")
	else:
		check(not panel.step_requested and w._lab_request_revision==1,"candidate queues copied intent before physics")
		var copied: Dictionary = w._lab_request.duplicate(true)
		h._physics_process(0.0)
		check(w._lab_request==copied and w._lab_request_revision==1,"later physics cannot dispatch the accepted intent twice")
		var command := latch(w)
		check(w.call("_check_paused_step_owner",command,false),"exclusive owner prevalidates copied intent")
		check(w.call("_check_paused_step_owner",command,false,true),"exclusive owner claims exact intent")
		var p := publication(w,command)
		check(str(disposition(w).get("state",""))=="completed","only healthy publication completes intent")
		h._physics_process(0.0)
		check(not panel.step_pending and h.latest_snapshot==p and h.consumed_snapshot_serial==11,
			"existing full consumer acknowledges exact completed immutable publication")
		check(h.offers.size()==1 and h.offers[0]==p,"full material consumer receives exact packet once")
		h._physics_process(0.0)
		h.consume_worker_snapshot()
		check(h.offers.size()==1 and w._lab_request_revision==1,"no repeated consume or retry after completion")
	check(w._world.tick_index==(100 if baseline else 101) and h.rapier_bridge.manual_step_count()==0,
		"only controlled tick value changed; no Rapier work")
	close(h)

func deferred() -> void:
	for kind: String in ["slot","reset","transition","paint","paint_result","art","art_result","legacy", \
		"legacy_inflight","capture","capture_result","mechanical","persistent","persistent_mode","persistent_request", \
		"resident_request","prepared","frame_hold","source","equipment","spray","emitters","bodies", \
		"sample_states","sample_bodies","effects","usables","usable_frame","profile","actor_reset", \
		"stopped","running","frame_running","snapshot_failed","snapshot_running","backend","cell_only", \
		"missing_proof","stale_ack","new_pause","generation","tick","paint_generation","paint_tick","paint_running"]:
		var w := owner()
		match kind:
			"slot": w._lab_request = {"floor":3}
			"reset": w._reset_requested = true
			"transition": w._world_change_inflight = true
			"paint": w._paint_pending = {"id":1}
			"paint_result": w._paint_result = {"id":1}
			"art": w._art_pending = {"id":1}
			"art_result": w._art_result = {"id":1}
			"legacy": w._pending_emissions.append(Vector4i(1,1,1,1))
			"legacy_inflight": w._legacy_edit_inflight = true
			"capture": w._material_capture_request = {"id":1}
			"capture_result": w._material_capture_result = {"id":1}
			"mechanical": w._mechanical_lease_active = true
			"persistent": w._persistent_lease = true
			"persistent_mode": w._persistent_mode = true
			"persistent_request": w._persistent_request = {"id":1}
			"resident_request": w._resident_prefetch_request = {"id":1}
			"prepared": w._prepared_physical_publication = {"id":1}
			"frame_hold": w._prepared_physical_frame_hold = {"id":1}
			"source": w._workbench_source_commands.append({"command":"stop"})
			"equipment": w._workbench_equipment_commands.append({"command":"stop"})
			"spray": w._water_spray_requests.append({})
			"emitters": w._workbench_emitters.append({"id":1})
			"bodies": w._rigid_body_states = PackedFloat32Array([1])
			"sample_states": w._workbench_sample = {"states":PackedFloat64Array([1])}
			"sample_bodies": w._workbench_sample = {"bodies":[{}]}
			"effects": w._pending_physical_effects.append({})
			"usables": w._pending_physical_usables.append({})
			"usable_frame": w._physical_usable_frame = {"id":1}
			"profile": w._pending_player_environment_profile = {"id":1}
			"actor_reset": w._reset_actor_prototype_request = true
			"stopped": w._running = false
			"running": w._paused = false
			"frame_running": w._frame_command_paused = false
			"snapshot_failed": w._published_snapshot.simulation_failed = true
			"snapshot_running": w._published_snapshot.paused = false
			"backend": w._published_snapshot.backend_name = "gdscript-serial-fallback"
			"cell_only": w._published_snapshot = packet(10,100,0,{"paused_step_cell_only":false})
			"missing_proof": w._published_snapshot = packet(10,100,0,{"paused_step_cell_only":null})
			"stale_ack": w._published_snapshot = packet(10,100,0,{"workbench_pause_ack_serial":3})
			"new_pause": w._workbench_pause_request_serial = 5
			"generation": w._published_snapshot.physics_world_generation = 8
			"tick": w._published_snapshot.tick_index = 101
			"paint_generation": w._paint_context.generation = 8
			"paint_tick": w._paint_context.tick = 101
			"paint_running": w._paint_context.paused = false
		var old: Dictionary = w._lab_request.duplicate(true)
		var revision: int = w._lab_request_revision
		var epoch: int = w._paint_epoch
		check(not submit(w).get("accepted",false),kind+" defers")
		check(w._lab_request==old and w._lab_request_revision==revision and w._paint_epoch==epoch,
			kind+" preserves prior command/revision/paint epoch")
		check(w.get("_paused_step_intent").is_empty(),kind+" reserves no intent")
		w._running = false

func copied_and_malformed() -> void:
	var w := owner()
	var command := request()
	var bound := fence()
	check(submit(w,command,bound).get("accepted",false),"copied intent accepted")
	command.step = false
	command.workbench_step_serial = 99
	bound.generation = 99
	check(w._lab_request.step and w._lab_request.workbench_step_serial==1 \
		and w.get("_paused_step_intent").generation==7,"caller mutations cannot retarget copied command or fence")
	var revision: int = w._lab_request_revision
	var epoch: int = w._paint_epoch
	check(not submit(w).get("accepted",false) and w._lab_request_revision==revision and w._paint_epoch==epoch,
		"second admission cannot overwrite or retry accepted intent")
	w._running = false
	for kind: String in ["step_type","serial_type","mode_type","extra_command","fence_type","missing_ack", \
		"ack_type","proof_type","paint_type","body_type","refusal_type"]:
		w = owner()
		command = request()
		bound = fence()
		match kind:
			"step_type": command.step = 1
			"serial_type": command.workbench_step_serial = "1"
			"mode_type": command.scenario_mode = Resource.new()
			"extra_command": command.reset = true
			"fence_type": bound.generation = Resource.new()
			"missing_ack": bound.erase("pause_ack")
			"ack_type": w._published_snapshot = packet(10,100,0,{"workbench_pause_ack_serial":"4"})
			"proof_type": w._published_snapshot = packet(10,100,0,{"paused_step_cell_only":Resource.new()})
			"paint_type": w._paint_context.tick = Resource.new()
			"body_type": w._workbench_sample = {"states":Resource.new()}
			"refusal_type": w._published_snapshot = packet(10,100,0,{"workbench_refusal":Resource.new()})
		var admitted: Dictionary = w.call("try_queue_paused_step",command,bound)
		check(not admitted.get("accepted",false) and w._lab_request.is_empty() and w._lab_request_revision==0,
			kind+" fails closed without queue mutation")
		w._running = false

func owner_races() -> void:
	for kind: String in ["reset_before_latch","reset_after_latch","control_after_validation", \
		"generation_before_validation","generation_before_claim","tick_before_claim","actor_before_claim", \
		"source_before_claim","spray_before_claim","paint_before_claim","stop_before_claim"]:
		var w := owner()
		var admitted := submit(w)
		check(admitted.get("accepted",false),kind+" initial admission")
		var command: Dictionary
		if kind=="reset_before_latch":
			w.queue_reset(Vector2.ZERO)
			check(w._reset_requested and w._lab_request.is_empty(),"reset preserves itself and removes only reserved Step")
		else:
			command = latch(w)
			if kind=="generation_before_validation": w._world_generation = 8
			if kind=="reset_after_latch": w.queue_reset(Vector2.ZERO)
			if kind not in ["generation_before_validation","reset_after_latch"]:
				check(w.call("_check_paused_step_owner",command,false),kind+" initial owner validation")
			match kind:
				"control_after_validation": w.queue_lab({"floor":2})
				"generation_before_claim": w._world_generation = 8
				"tick_before_claim": w._world.tick_index = 101
				"actor_before_claim": w.cell_only = false
				"source_before_claim": w._workbench_source_commands.append({"command":"stop"})
				"spray_before_claim": w._water_spray_requests.append({"enabled":false})
				"paint_before_claim": w._paint_pending = {"id":1}
				"stop_before_claim": w._running = false
			check(not w.call("_check_paused_step_owner",command,false,true),kind+" cannot claim stale/superseded intent")
			if kind=="control_after_validation": check(w._lab_request.get("floor")==2,"later control is preserved")
			if kind=="source_before_claim": check(w._workbench_source_commands.size()==1,"source command is preserved")
			if kind=="spray_before_claim": check(w._water_spray_requests.size()==1,"spray command is preserved")
			if kind=="paint_before_claim": check(not w._paint_pending.is_empty(),"paint command is preserved")
		var result := disposition(w)
		check(result.get("state","")=="cancelled" and result.get("token",-1)==admitted.token \
			and result.get("serial",-1)==1,"bounded cancellation identifies exact accepted intent")
		check(w._world.tick_index==(101 if kind=="tick_before_claim" else 100),kind+" executes no native tick")
		check(not w.call("_check_paused_step_owner",command,false,true),kind+" copied local tag cannot resurrect cancellation")
		w._running = false
	# A control that is admitted AFTER the final claim is next-turn work. It
	# does not retroactively cancel a legitimately claimed old-owner turn.
	var w := owner()
	check(submit(w).get("accepted",false),"claim then reset admission")
	var command := latch(w)
	check(w.call("_check_paused_step_owner",command,false,true),"final claim linearizes later reset")
	w.queue_reset(Vector2.ZERO)
	check(w._reset_requested and w.get("_paused_step_intent").state=="claimed",
		"reset after claim remains pending and does not duplicate/cancel old claim")
	publication(w,command)
	check(disposition(w).get("state","")=="completed" and w._reset_requested,
		"healthy old-owner publication completes once while next-turn reset is preserved")
	w._running = false

func cancellation_and_publication() -> void:
	for kind: String in ["reset","publication_failed","publication_generation","replaced_after_publication"]:
		var w := owner()
		var h := host_with(w)
		check(h.shared_workbench.step_once(),kind+" UI admission")
		check(not h.shared_workbench.step_requested and h.shared_workbench.step_pending,kind+" accepted intent consumes dispatch only")
		if kind=="reset": w.queue_reset(Vector2.ZERO)
		else:
			var command := latch(w)
			check(w.call("_check_paused_step_owner",command,false,true),kind+" owner claim")
			publication(w,command,kind=="publication_failed",8 if kind=="publication_generation" else 7)
			if kind=="replaced_after_publication":
				var replacement := packet(12,0,0)
				replacement.physics_world_generation = 8
				replacement.render_world_generation = 8
				w._published_snapshot = replacement
				w._paint_context.generation = 8
				w._paint_context.tick = 0
		h._physics_process(0.0)
		check(not h.shared_workbench.step_pending and not h.shared_workbench.step_requested \
			and h.shared_workbench.message.begins_with("Refused"),kind+" retires by refusal with no retry")
		check(h.offers.is_empty() and h.consumed_snapshot_serial==10,kind+" does not acknowledge/upload a cancelled packet")
		var revision: int = w._lab_request_revision
		h._physics_process(0.0)
		check(w._lab_request_revision==revision,kind+" cannot enqueue a second Step")
		close(h)

func main_exclusions() -> void:
	for kind: String in ["authored_actor","physical_actor","apply","water_apply","water_exit","actor_reset", \
		"replacement","recovery","frame_fault","worker_start","consumer_reentry","adoption_reentry"]:
		var w := owner()
		var h := host_with(w)
		var panel: Control = h.shared_workbench
		# Directly establish the already admitted, copied controller request so
		# each Main guard is tested without weakening ordinary UI admission.
		panel.step_serial = 1
		panel.step_requested = true
		panel.step_pending = true
		match kind:
			"authored_actor": panel.applied.actors = [{"id":1}]
			"physical_actor": h.physical_actor_session = CyberPhysicalActorSession.new()
			"apply": h.pending_microscenario_apply = {"serial":1}
			"water_apply": h.pending_water_apply = {"serial":1}
			"water_exit": h.pending_water_exit = {"serial":1}
			"actor_reset": h._actor_reset_receipt = 1
			"replacement": h._pending_physical_candidate = RefCounted.new()
			"recovery": h._playable_recovery_queued = true
			"frame_fault": h._workbench_frame_error = "controlled refusal"
			"worker_start": h.worker_start_error = ERR_UNAVAILABLE
			"consumer_reentry": h.set("_consuming_worker_snapshot",true)
			"adoption_reentry": h.set("_adopting_paused_workbench_step",true)
		var admitted: Dictionary = h.call("try_enqueue_paused_workbench_step",panel,fence())
		check(not admitted.get("accepted",false) and w._lab_request.is_empty() and w._lab_request_revision==0,
			kind+" keeps original dispatch route without queue mutation")
		check(panel.step_requested and panel.step_pending,kind+" does not consume or acknowledge request")
		close(h)

func serial_and_stop() -> void:
	var w := owner()
	check(submit(w).get("accepted",false),"serial replay setup admitted")
	var command := latch(w)
	check(w.call("_check_paused_step_owner",command,false,true),"serial replay owner claim")
	publication(w,command)
	var next := fence()
	next.tick = 101
	var revision: int = w._lab_request_revision
	check(not submit(w,request(),next).get("accepted",false) and w._lab_request_revision==revision \
		and w._lab_request.is_empty(),"completed serial cannot execute again at a newer tick")
	w._running = false
	for serial: int in [1,2]:
		w = owner()
		w._world_generation = 8
		w._world.tick_index = 0
		w._workbench_step_serial = 1
		w._paint_context.generation = 8
		w._paint_context.tick = 0
		var p := packet(12,0,1)
		p.physics_world_generation = 8
		p.render_world_generation = 8
		w._published_snapshot = p
		next = {"generation":8,"tick":0,"serial":serial,"pause_ack":4}
		var cmd := request()
		cmd.workbench_step_serial = serial
		check(bool(submit(w,cmd,next).get("accepted",false))==(serial==2),
			"new World accepts carried counter and defers restarted/old serial")
		w._running = false
	for stage: String in ["queued","claimed","executed"]:
		w = owner()
		check(submit(w).get("accepted",false),stage+" stop setup")
		if stage!="queued":
			command = latch(w)
			check(w.call("_check_paused_step_owner",command,false,true),stage+" stop claim")
		if stage=="executed":
			w._world.tick_index = 101
			w._workbench_step_serial = 1
			w.call("_finish_paused_step",command,true)
		w.stop_worker()
		check(disposition(w).get("state","")=="cancelled" and w.get("_paused_step_intent").is_empty(),
			stage+" stop itself retires reservation without a later publication")
	w = owner()
	check(submit(w).get("accepted",false),"completed stop setup")
	command = latch(w)
	check(w.call("_check_paused_step_owner",command,false,true),"completed stop claim")
	publication(w,command)
	var completed := disposition(w).duplicate(true)
	w.stop_worker()
	check(disposition(w)==completed and completed.get("state","")=="completed",
		"stop preserves an already completed terminal disposition")

func run() -> void:
	control()
	if not baseline:
		deferred()
		copied_and_malformed()
		owner_races()
		cancellation_and_publication()
		main_exclusions()
		serial_and_stop()
	print("PAUSED_STEP_INTENT_RESULT ",JSON.stringify({"checks":checks,"failures":failures,"baseline_control":baseline,
		"scope":"Controlled copied values and real protocol/consumer code; no native/Rapier execution or timing acceptance"}))
	quit(int(failures>0))
