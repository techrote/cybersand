extends "res://tests/test_workbench_session_lifetime.gd"

# Real Workbench, native worker and Rapier space. --rapier-production-owned
# adds the omitted-integration boundary from the production ownership test.
const Production = preload("res://tests/test_rapier_production_workbench.gd")

class StepHost extends Production.TurnHost:
	var refuse_at := ""
	var submitted: Array[int] = []
	func _advance_production_physics() -> void:
		super._advance_production_physics()
		# Retire the actor's prepared turn between real Rapier and semantic
		# completion. The session must reject this integration itself.
		if refuse_at == "actor": physical_actor_session.set_suspended(true)
	func apply_latest_rigid_body_results(snapshot: CyberSimulationSnapshot = null) -> void:
		if refuse_at == "response":
			_fault_workbench_frame("qualification_response")
			return
		super.apply_latest_rigid_body_results(snapshot)
	func _publish_physical_body_state() -> void:
		if refuse_at == "publication":
			_fault_workbench_frame("qualification_publication")
			return
		super._publish_physical_body_state()
	func tower_command(command: Dictionary) -> bool:
		if command.has("workbench_step_serial"):
			submitted.append(int(command.workbench_step_serial))
			if refuse_at == "dispatch": return false
		return super.tower_command(command)

var owned := false

func run() -> void:
	owned = OS.get_cmdline_user_args().has("--rapier-production-owned")
	root.size = Vector2i(1600,900)
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	host.set_script(StepHost)
	root.add_child(host)
	var done := false
	if await until(func() -> bool: return host.shared_workbench != null,"Workbench opens"):
		ui = host.shared_workbench
		if await until(installed,"Workbench ready"): done = await exercise()
	check(done,"full Step recovery sequence")
	host.queue_free()
	await process_frame
	await process_frame
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"all spaces retired")
	var record := {"checks":checks,"failures":failures,"receipts":evidence,"native":_native_sha256,
		"revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"godot":Engine.get_version_info().hash,
		"owned":owned,"screenshots":screenshots,"headless":DisplayServer.get_name()=="headless"}
	print("WB_LIFETIME ",JSON.stringify(record))
	if not output.is_empty():
		var file := FileAccess.open(output.path_join("step-recovery.json"),FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(record,"\t"))
			file.close()
	quit(0 if failures.is_empty() else 1)

func counters() -> Dictionary:
	return {"generation":host.last_uploaded_world_generation,"owner":host.rapier_bridge.get_instance_id(),
		"native":native_tick(),"worker":host.simulation_worker.paint_state().get("tick",-1),
		"physical":physical_tick(),"manual":host.rapier_bridge.manual_step_count(),
		"public_step":host._workbench_completed_step,"ack":host.tower_context.get("workbench_step_serial",-1),
		"submitted":host.submitted.size(),"responses":host.response_calls,"published":host.publication_calls}

func stays_idle(label: String) -> bool:
	var before := counters()
	for i in 5: await physics_frame
	await process_frame
	return check(host.paused and host.physical_actor_session._suspended and counters()==before,label)

func healthy(label: String) -> bool:
	var before := counters()
	if not check(ui.step_once(),label+" Step requested"): return false
	var serial: int = ui.step_serial
	if not await until(paused_publication,label+" paused completion"): return false
	var after := counters()
	evidence.append({"label":label,"before":before,"request":serial,"after":after})
	return check(after.native==before.native+1 and after.worker==after.native and after.ack==serial \
		and after.manual==before.manual+1 and after.physical==before.physical+1 \
		and after.public_step==after.physical and after.submitted==before.submitted+1 \
		and host.submitted.back()==serial and not ui.step_requested and host._workbench_frame_error.is_empty(),
		label+" exactly one integration, native tick and acknowledged serial")

func exercise() -> bool:
	if not check(ui.load_mixed_actor_workshop(),"load mixed workshop"): return false
	if not await until(paused_publication,"paused mixed owner"): return false
	if not check(host.rapier_bridge.production_owner_active()==owned,"selected owner active"): return false
	if not await stays_idle("paused original owner stays idle"): return false
	if not await healthy("original"): return false
	var failures_at := ["response","publication","dispatch"]
	if owned:
		failures_at.push_front("actor")
		failures_at.push_front("integration")
	for boundary: String in failures_at:
		if not await refused_step(boundary): return false
		if not await healthy("restored after "+boundary): return false
	await capture("step-restored")
	return await stays_idle("restored owner stays paused")

func refused_step(boundary: String) -> bool:
	var before := counters()
	host.refuse_at = boundary
	host.omit_integration = boundary=="integration"
	if not check(ui.step_once(),boundary+" Step requested"): return false
	var serial: int = ui.step_serial
	if not await until(func() -> bool: return not host._workbench_frame_error.is_empty(),boundary+" held"): return false
	host.omit_integration = false
	host.refuse_at = ""
	var after := counters()
	evidence.append({"label":boundary,"before":before,"request":serial,"after":after,
		"reason":host._workbench_frame_error,"turn":host.production_physics_turn.duplicate(true)})
	if boundary in ["integration","actor"]:
		var fault := "physical_step_not_completed" if boundary=="integration" else "actor_step_not_completed"
		check(host.production_physics_turn.get("phase","")=="quarantined" \
			and host.production_physics_turn.get("accepted",true)==false \
			and host._production_physics_fault==fault \
			and after.responses==before.responses+1 and after.published==before.published,
			boundary+" refusal changes no published completion")
	# Two injected refusals follow a real physical integration. Its counter
	# remains truthful while the missing native half gets no acknowledgement.
	var completed := int(boundary in ["publication","dispatch"])
	check(after.physical==before.physical+completed and after.manual==before.manual+completed+int(boundary=="actor") \
		and after.public_step==before.public_step+completed and after.generation==before.generation \
		and after.native==before.native and after.worker==before.worker and after.ack==before.ack \
		and after.submitted==before.submitted+int(boundary=="dispatch"),boundary+" only actual completions")
	check(not ui.step_pending and not ui.step_requested and not ui.busy() and ui._native_step_admission.is_empty(),
		boundary+" release busy state without acknowledgement")
	check(not ui.paint(Vector2i(80,80),2) and not ui.apply(ui.applied,true) and not ui.pilot_instance(ui.pilot_id()),
		boundary+" cannot edit, retain or rearm refused actor")
	check(not ui.paint_editor.fill_at(Vector2i(80,80)) and not ui.paint_editor.busy() and not host.simulation_worker.paint_state().queued,
		boundary+" held native editor rejects Fill before submission")

	check(not ui.step_once() and not ui.toggle_pause() and ui.step_serial==serial \
		and host._workbench_frame_error in ui.message,boundary+" Step and Play refuse with reason")
	if not await until(func() -> bool: return ui._status.text.begins_with("HELD") \
		and host._workbench_frame_error in ui._status.text and not ui.pixelboats.gauges.visible,
		boundary+" held reason visible and actor gauges suspended"): return false
	if not await stays_idle(boundary+" removed fault cannot retry incomplete turn"): return false
	if boundary=="integration": await capture("step-refused")
	if not check(ui.restore_start(),boundary+" Restore start"): return false
	if not await until(paused_publication,boundary+" replacement installed"): return false
	return check(host.last_uploaded_world_generation>before.generation \
		and host.rapier_bridge.get_instance_id()!=before.owner and host._workbench_frame_error.is_empty() \
		and host._production_physics_fault.is_empty() and host.tower_context.get("workbench_step_serial",-1)!=serial,
		boundary+" fresh owner clears hold and never acknowledges retired request")
