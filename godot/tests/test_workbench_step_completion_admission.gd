extends "res://tests/test_workbench_paused_step_intent.gd"

# Controlled copied packets through actual admission/claim/publication/Main
# code. ClockWorld never executes a native/Rapier tick. --baseline-control runs
# the same first completed-turn case on H and proves its original deferral.
var completed_rows: Array[Dictionary] = []

func complete_turn(w: Variant, command: Dictionary, serial: int, tick: int,
		kind: String = "healthy") -> CyberSimulationSnapshot:
	w._world.tick_index = tick # Explicit controlled value, not native execution.
	w._workbench_step_serial = serial
	w.call("_finish_paused_step",command,kind!="cancelled")
	var p := packet(10+serial,tick,serial,{},false)
	p.paused = false
	p.lab_context.paused = false
	p.lab_context.erase("paused_step_cell_only") # Ticking production publications omit it.
	p.simulation_world_revision = 17
	p.simulation_failed = kind=="failed"
	if kind=="refused": p.lab_context.workbench_refusal = "controlled refusal"
	if kind=="publication_serial": p.serial = 0
	if kind=="generation": p.physics_world_generation = 8
	w._paint_context.tick = tick
	w._paint_context.paused = false
	w._paint_context.revision = 18 if kind=="revision" else 17
	w._world_change_inflight = false
	if kind=="unpaused": w._paused = false
	if kind=="new_pause": w._workbench_pause_request_serial += 1
	if kind=="owner_ack": w._workbench_pause_ack_serial = 3
	if kind=="reset": w.queue_reset(Vector2.ZERO)
	if kind=="control": w.queue_lab({"floor":2})
	w._mutex.lock()
	if baseline: w.call("_publish_paused_step_locked",p)
	else: w.call("_publish_paused_step_locked",p,kind!="body")
	w._published_snapshot = p
	w._mutex.unlock()
	p.lab_context.make_read_only()
	return p

func first_completion(kind: String = "healthy") -> Dictionary:
	var w := owner()
	w._workbench_pause_ack_serial = 4
	w._paint_context.revision = 17
	var h := host_with(w)
	check(h.shared_workbench.step_once(),kind+" initial ordinary Step")
	check(not h.shared_workbench.step_requested and h.shared_workbench.step_pending,
		kind+" starts from an already fenced private Step")
	var command := latch(w)
	check(w.call("_check_paused_step_owner",command,false,true),kind+" owner claim")
	var p := complete_turn(w,command,1,101,kind)
	return {"worker":w,"host":h,"packet":p,"command":command}

func successor_request() -> Dictionary:
	return {"step":true,"workbench_step_serial":2,"scenario_mode":"Inspect"}

func successor_fence() -> Dictionary:
	return {"generation":7,"tick":101,"serial":2,"pause_ack":4,
		"completion_publication":11,"completion_step_serial":1}

func unchanged_control() -> void:
	var f := first_completion()
	var w: Variant = f.worker
	var h: Variant = f.host
	h._physics_process(0.0)
	check(not h.shared_workbench.step_pending and h.latest_snapshot==f.packet,"H consumes actual-shape completed packet")
	check(not f.packet.paused and not f.packet.lab_context.has("paused_step_cell_only") \
		and not w.paint_state().paused,"completed turn is not a paused publication")
	check(h.shared_workbench.step_once(),"H admits next ordinary UI request")
	check(h.shared_workbench.step_requested and w._lab_request.is_empty(),
		"H still defers next dispatch without an idle publication")
	close(h)

func missing_proof_publications() -> void:
	for kind: String in ["cancelled","failed","refused","publication_serial","generation","revision","unpaused","new_pause","owner_ack","reset","control","body"]:
		var f := first_completion(kind)
		var w: Variant = f.worker
		check(w.get("_paused_step_completion_ready").is_empty(),kind+" publication cannot mint readiness")
		var revision: int = w._lab_request_revision
		var epoch: int = w._paint_epoch
		var slot: Dictionary = w._lab_request.duplicate(true)
		check(not submit(w,successor_request(),successor_fence()).get("accepted",false),kind+" cannot authorize successor")
		check(w._lab_request_revision==revision and w._paint_epoch==epoch and w._lab_request==slot,
			kind+" deferral preserves revisions and queued control")
		close(f.host)

func stale_and_busy() -> void:
	for kind: String in ["publication","generation","tick","world_revision","paint_epoch","authoring", \
		"settings","unpaused","frame_unpaused","new_pause","control","reset","stopped","failed", \
		"body","mechanical","replacement","persistent","source","spray","paint_result","capture_result"]:
		var f := first_completion()
		var w: Variant = f.worker
		match kind:
			"publication":
				var newer := packet(12,101,1,{},false)
				newer.paused = false
				w._published_snapshot = newer
			"generation": w._paint_context.generation = 8
			"tick": w._paint_context.tick = 102
			"world_revision": w._paint_context.revision = 18
			"paint_epoch": w._paint_epoch += 1
			"authoring": w._authoring_generation += 1
			"settings": w._construction_settings_revision += 1
			"unpaused": w._paused = false
			"frame_unpaused": w._frame_command_paused = false
			"new_pause":
				w.set_frame_state(0.0,false,false,Vector2i.ZERO,Vector2i.ZERO,Vector2i.ZERO,0,0,true,false,true)
				w.set_frame_state(0.0,false,true,Vector2i.ZERO,Vector2i.ZERO,Vector2i.ZERO,0,0,true,false,true)
			"control": w.queue_lab({"floor":2})
			"reset": w.queue_reset(Vector2.ZERO)
			"stopped": w.stop_worker()
			"failed": w._published_snapshot.simulation_failed = true
			"body": w._rigid_body_states = PackedFloat32Array([1.0])
			"mechanical": w._mechanical_lease_active = true
			"replacement": w._mechanical_replacement_required = true
			"persistent": w._persistent_lease = true
			"source": w._workbench_source_commands.append({"command":"start"})
			"spray": w._water_spray_requests.append({"enabled":true})
			"paint_result": w._paint_result = {"ok":true}
			"capture_result": w._material_capture_result = {"ok":true}
		var revision: int = w._lab_request_revision
		var epoch: int = w._paint_epoch
		var slot: Dictionary = w._lab_request.duplicate(true)
		check(not submit(w,successor_request(),successor_fence()).get("accepted",false),kind+" successor defers")
		check(w._lab_request_revision==revision and w._paint_epoch==epoch and w._lab_request==slot,
			kind+" deferral is non-mutating")
		close(f.host)

func copied_ticket_and_replay() -> void:
	var f := first_completion()
	var w: Variant = f.worker
	var state: Dictionary = w.paint_state()
	state.paused_step_completion_ready.publication_serial = 999
	check(w.paint_state().paused_step_completion_ready.publication_serial==11,"returned ticket is a private-value copy")
	for field: String in ["completion_publication","completion_step_serial","generation","tick","serial","pause_ack"]:
		var bound := successor_fence()
		bound[field] = -1
		check(not submit(w,successor_request(),bound).get("accepted",false),"stale "+field+" cannot replay ticket")
		check(w._lab_request_revision==1 and w._lab_request.is_empty(),"stale ticket consumes no slot or revision")
	check(submit(w,successor_request(),successor_fence()).get("accepted",false),"valid ticket remains after rejected copies")
	var revision: int = w._lab_request_revision
	check(not submit(w,successor_request(),successor_fence()).get("accepted",false) \
		and w._lab_request_revision==revision,"accepted ticket cannot be replayed")
	w.queue_lab({"floor":2})
	check(not submit(w,successor_request(),successor_fence()).get("accepted",false) \
		and w._lab_request.get("floor")==2,"later cancellation/control cannot resurrect old ticket")
	close(f.host)

func owner_revalidation() -> void:
	for kind: String in ["actor","pause_epoch","paint_epoch","authoring","settings"]:
		var f := first_completion()
		var w: Variant = f.worker
		check(submit(w,successor_request(),successor_fence()).get("accepted",false),kind+" late owner fence setup")
		var command := latch(w)
		match kind:
			"actor": w.cell_only = false
			"pause_epoch": w._workbench_pause_request_serial += 1
			"paint_epoch": w._paint_epoch += 1
			"authoring": w._authoring_generation += 1
			"settings": w._construction_settings_revision += 1
		check(not w.call("_check_paused_step_owner",command,false,true),kind+" changed after admission rejects owner claim")
		check(disposition(w).get("state","")=="cancelled" and w._world.tick_index==101,
			kind+" late owner refusal grants no tick and no retry")
		close(f.host)

func no_idle_chain() -> void:
	var f := first_completion()
	var w: Variant = f.worker
	var h: Variant = f.host
	var p: CyberSimulationSnapshot = f.packet
	for serial: int in range(1,4):
		check(not p.paused and not p.lab_context.has("paused_step_cell_only") \
			and not w.paint_state().paused,"ticking publication keeps original paused fields")
		check(p.lab_context.workbench_pause_ack_serial==4 and w._workbench_pause_request_serial==4,
			"completion neither requests nor advances pause ACK")
		var ready: Dictionary = w.paint_state().get("paused_step_completion_ready",{})
		check(ready.get("publication_serial",-1)==p.serial and ready.get("serial",-1)==serial,
			"healthy explicit completion has an exact copied ticket")
		h._physics_process(0.0)
		check(not h.shared_workbench.step_pending and h.latest_snapshot==p,"full consumer adopts completed tick once")
		var revision: int = w._lab_request_revision
		check(h.shared_workbench.step_once(),"next ordinary Step without process-frame/idle wait")
		check(not h.shared_workbench.step_requested and h.shared_workbench.step_pending \
			and w._lab_request_revision==revision+1,"completion ticket admits one immediate next command")
		check(h.shared_workbench._native_step_admission.get("completion_publication",-1)==p.serial,
			"controller captures completion publication, not paused proof")
		check(w._published_snapshot==p and w._world.tick_index==p.tick_index,
			"admission publishes no idle packet and executes no tick")
		check(w.get("_paused_step_completion_ready").is_empty(),"acceptance consumes ticket")
		var slot: Dictionary = w._lab_request.duplicate(true)
		h._physics_process(0.0)
		check(w._lab_request==slot and w._lab_request_revision==revision+1,"later physics cannot duplicate accepted Step")
		completed_rows.append({"completed_publication":p.serial,"completed_tick":p.tick_index,
			"next_serial":serial+1,"new_token":w._lab_request_revision,"pause_ack":4,"intervening_idle_publications":0})
		var command := latch(w)
		check(w.call("_check_paused_step_owner",command,false,true),"next command retains owner claim")
		p = complete_turn(w,command,serial+1,101+serial)
	check(h.rapier_bridge.manual_step_count()==0,"copied clock test grants no Rapier work")
	close(h)

func run() -> void:
	if baseline: unchanged_control()
	else:
		no_idle_chain()
		missing_proof_publications()
		stale_and_busy()
		copied_ticket_and_replay()
		owner_revalidation()
	print("STEP_COMPLETION_ADMISSION_RESULT ",JSON.stringify({"checks":checks,"failures":failures,
		"baseline_control":baseline,"completed_rows":completed_rows,
		"scope":"Controlled copied values and actual private protocol; no native/Rapier tick, engine timing or Mature acceptance"}))
	quit(int(failures>0))
