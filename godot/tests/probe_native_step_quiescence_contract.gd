extends "res://tests/test_workbench_step_completion_admission.gd"

# Additive controlled protocol qualification. ClockWorld values below model
# a completed native turn explicitly; these are not native timing or physical
# results. Original admission and completion tests remain unchanged.
var quiescence_rows: Array[Dictionary] = []

func quiescence_fixture() -> Dictionary:
	var f: Dictionary = first_completion()
	var w: Variant = f.worker
	var p: CyberSimulationSnapshot = f.packet
	w._paused_step_quiescence_enabled = true
	w._snapshot_serial = p.serial
	w._paint_context.epoch = w._paint_epoch
	w._paint_context.authoring_generation = w._authoring_generation
	w._paint_context.settings_revision = w._construction_settings_revision
	w._paint_context.error = "The canvas is changing."
	p.render_snapshot_serial = 3
	p.world_revision = p.simulation_world_revision
	p.last_native_tick_world_generation = 7
	p.last_native_tick_started_usec = 100
	p.last_native_tick_completed_usec = 110
	p.published_usec = 111
	p.worker_handoff_usec = 112
	p.moves_last_tick = 17
	p.scanned_last_tick = 4096
	p.scheduler_jobs_last_tick = 4
	p.simulation_time_ms = 0.01
	p.lab_context = p.lab_context.duplicate(true)
	p.lab_context["controlled_nested"] = {"values":[1,2,3]}
	p.lab_context.make_read_only()
	return f

func transition(f: Dictionary) -> CyberSimulationSnapshot:
	var w: Variant = f.worker
	w._mutex.lock()
	var p: CyberSimulationSnapshot = w.call("_paused_step_quiescent_successor_locked",f.packet,true)
	w._published_snapshot = p
	w._mutex.unlock()
	return p

func immutable_and_next_step() -> void:
	var f := quiescence_fixture()
	var w: Variant = f.worker
	var h: Variant = f.host
	var original: CyberSimulationSnapshot = f.packet
	var original_values := {}
	for property: Dictionary in original.get_property_list():
		if int(property.usage)&PROPERTY_USAGE_SCRIPT_VARIABLE:
			original_values[property.name] = original.get(property.name)
	var original_context: Dictionary = original.lab_context.duplicate(true)
	var pause_ack: int = w._workbench_pause_ack_serial
	var q := transition(f)
	check(q!=original and q.serial==original.serial+1,"quiescence is a distinct owner-status publication")
	check(q.paused and q.lab_context.paused and w.paint_state().paused,"paint and status share actual quiescent owner state")
	check(not original.paused and not original.lab_context.paused,"completed ticking packet retains its original flags")
	check(q.lab_context.workbench_pause_ack_serial==pause_ack and w._workbench_pause_ack_serial==pause_ack,
		"quiescence cannot advance the pause ACK")
	check(w._paused_step_completion_ready.is_empty() and not q.lab_context.has("paused_step_completion_ready"),
		"predecessor ticket is retired rather than rebound to a new serial")
	check(q.lab_context.paused_step_cell_only and q.lab_context.paused_step_quiescence.completed_publication==original.serial,
		"new paused proof names the exact immutable completed predecessor")
	check(q.lab_context.paused_step_quiescence.publication_serial==q.serial and q.published_usec>=original.worker_handoff_usec,
		"new status has an independent publication clock and serial")
	check(w.paint_state().error.is_empty(),"actual idle owner clears only the stale changing-context error")
	var changed := ["serial","published_usec","worker_handoff_usec","paused","lab_context"]
	for key: String in original_values:
		check(original.get(key)==original_values[key],"completed predecessor remains immutable: "+key)
		if key not in changed: check(q.get(key)==original_values[key],"quiescence retains authoritative value: "+key)
	check(original.lab_context==original_context,"deep copy does not mutate predecessor context")
	q.lab_context.controlled_nested.values[0] = 9
	check(original.lab_context.controlled_nested.values[0]==1,"nested lab context has no writable predecessor alias")
	q.lab_context.controlled_nested.values[0] = 1
	# Delayed Main consumes the fresh status through the unchanged full consumer.
	h._physics_process(0.0)
	check(not h.shared_workbench.step_pending and h.latest_snapshot==q,"Main acknowledges exact completed image through quiescent successor")
	check(h.offers.size()==1 and h.offers[0]==q,"full image consumer receives one status packet")
	h._physics_process(0.0)
	check(h.offers.size()==1,"delayed/repeated Main consumption cannot acknowledge twice")
	var revision: int = w._lab_request_revision
	check(h.shared_workbench.step_once(),"next original Step is admitted from ordinary paused proof")
	check(w._lab_request_revision==revision+1 and not h.shared_workbench.step_requested \
		and h.shared_workbench.step_pending,"next Step reserves exactly one owner token")
	check(not h.shared_workbench._native_step_admission.has("completion_publication"),
		"fresh next Step does not reuse a predecessor completion ticket")
	var command := latch(w)
	check(w.call("_check_paused_step_owner",command,false,true),"fresh paused proof preserves original owner claim")
	check(w._world.tick_index==101 and h.rapier_bridge.manual_step_count()==0,
		"quiescence and next admission execute no native or Rapier tick")
	quiescence_rows.append({"completed_serial":original.serial,"quiescent_serial":q.serial,
		"tick":q.tick_index,"pause_ack":pause_ack,"next_token":revision+1})
	close(h)

func refuse_changed_fences() -> void:
	var cases: Array[String] = ["disabled","not_cell_only","already_paused","play","frame_play", "pause_epoch",
		"control","reset","generation","paint_generation","paint_tick","paint_revision","paint_epoch",
		"paint_context_epoch","paint_context_authoring","paint_context_settings","authoring","settings",
		"snapshot_serial","work_serial","pause_ack","stopped","failed","snapshot_failed","mechanical",
		"mechanical_replacement","persistent_lease","persistent_mode","persistent_request","prefetch",
		"world_change","actor_reset","extent","paint_pending","paint_result","art_result","capture_result",
		"legacy_emit","source","equipment","spray","emitter","body","physical_effect","physical_usable",
		"usable_frame","sample_state","sample_body","prepared","prepared_frame","prepared_physical_frame",
		"player_profile","render_generation","render_revision","render_serial","native_generation",
		"native_clock","disposition","intent","ticket","workbench_refusal","current_refusal","controlled_water"]
	for kind: String in cases:
		var f := quiescence_fixture()
		var w: Variant = f.worker
		var p: CyberSimulationSnapshot = f.packet
		match kind:
			"disabled": w._paused_step_quiescence_enabled = false
			"already_paused": p.paused = true
			"play": w._paused = false
			"frame_play": w._frame_command_paused = false
			"pause_epoch": w._workbench_pause_request_serial += 1
			"control": w.queue_lab({"floor":2})
			"reset": w.queue_reset(Vector2.ZERO)
			"generation": w._world_generation += 1
			"paint_generation": w._paint_context.generation += 1
			"paint_tick": w._paint_context.tick += 1
			"paint_revision": w._paint_context.revision += 1
			"paint_epoch": w._paint_epoch += 1
			"paint_context_epoch": w._paint_context.epoch += 1
			"paint_context_authoring": w._paint_context.authoring_generation += 1
			"paint_context_settings": w._paint_context.settings_revision += 1
			"authoring": w._authoring_generation += 1
			"settings": w._construction_settings_revision += 1
			"snapshot_serial": w._snapshot_serial += 1
			"work_serial": w._workbench_step_serial += 1
			"pause_ack": w._workbench_pause_ack_serial += 1
			"stopped": w._running = false
			"failed": w._simulation_failed = true
			"snapshot_failed": p.simulation_failed = true
			"mechanical": w._mechanical_lease_active = true
			"mechanical_replacement": w._mechanical_replacement_required = true
			"persistent_lease": w._persistent_lease = true
			"persistent_mode": w._persistent_mode = true
			"persistent_request": w._persistent_request = {"kind":"controlled"}
			"prefetch": w._resident_prefetch_request = {"kind":"controlled"}
			"world_change": w._world_change_inflight = true
			"actor_reset": w._reset_actor_prototype_request = true
			"extent": w._workbench_extent = Vector2i.ZERO
			"paint_pending": w._paint_pending = {"kind":"controlled"}
			"paint_result": w._paint_result = {"ok":true}
			"art_result": w._art_result = {"ok":true}
			"capture_result": w._material_capture_result = {"ok":true}
			"legacy_emit": w._pending_cell_emissions.append({"controlled":true})
			"source": w._workbench_source_commands.append({"controlled":true})
			"equipment": w._workbench_equipment_commands.append({"controlled":true})
			"spray": w._water_spray_requests.append({"controlled":true})
			"emitter": w._workbench_emitters.append({"controlled":true})
			"body": w._rigid_body_states = PackedFloat32Array([1.0])
			"physical_effect": w._pending_physical_effects.append({"controlled":true})
			"physical_usable": w._pending_physical_usables.append({"controlled":true})
			"usable_frame": w._physical_usable_frame = {"controlled":true}
			"sample_state": w._workbench_sample = {"states":PackedFloat64Array([1.0])}
			"sample_body": w._workbench_sample = {"bodies":[{"controlled":true}]}
			"prepared": w._prepared_physical_publication = {"controlled":true}
			"prepared_frame": w._prepared_frame_hold = {"controlled":true}
			"prepared_physical_frame": w._prepared_physical_frame_hold = {"controlled":true}
			"player_profile": w._pending_player_environment_profile = {"controlled":true}
			"render_generation": p.render_world_generation += 1
			"render_revision": p.world_revision += 1
			"render_serial": p.render_snapshot_serial = 0
			"native_generation": p.last_native_tick_world_generation += 1
			"native_clock": p.last_native_tick_completed_usec = 99
			"disposition": w._paused_step_disposition = {"state":"cancelled"}
			"intent": w._paused_step_intent = {"state":"queued"}
			"ticket": w._paused_step_completion_ready = {}
			"current_refusal": w._workbench_refusal = "current owner refusal"
			"controlled_water": w._water_lab_active = true
			"workbench_refusal":
				p.lab_context = p.lab_context.duplicate(true)
				p.lab_context.workbench_refusal = "controlled refusal"
		var serial_before: int = w._snapshot_serial
		var ack_before: int = w._workbench_pause_ack_serial
		var context_before: Dictionary = w._paint_context.duplicate(true)
		var ticket_before: Dictionary = w._paused_step_completion_ready.duplicate(true)
		w._mutex.lock()
		var result: CyberSimulationSnapshot = w.call("_paused_step_quiescent_successor_locked",p,kind!="not_cell_only")
		w._mutex.unlock()
		check(result==p,kind+" refuses a new quiescent status")
		check(w._snapshot_serial==serial_before and w._workbench_pause_ack_serial==ack_before,
			kind+" consumes no publication or pause-ACK serial")
		check(w._paint_context==context_before and w._paused_step_completion_ready==ticket_before,
			kind+" preserves owner context and ticket without false pause metadata")
		close(f.host)

func run() -> void:
	immutable_and_next_step()
	refuse_changed_fences()
	print("NATIVE_STEP_QUIESCENCE_CONTRACT_RESULT ",JSON.stringify({"checks":checks,"failures":failures,
		"rows":quiescence_rows,"scope":"controlled copied values and actual owner protocol; no physical execution or timing claim"}))
	quit(int(failures>0))
