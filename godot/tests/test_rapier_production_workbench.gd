extends "res://tests/test_workbench_actor_composition.gd"

# Reuse the actual ordinary Workbench fixture and native scheduling observers.
class TurnHost extends "res://scripts/main.gd":
	var refuse_admission := false
	var omit_integration := false
	var response_calls := 0
	var publication_calls := 0
	func _actor_window_has_focus() -> bool:
		return DisplayServer.get_name() == "headless" or super._actor_window_has_focus()
	func _production_physics_admission() -> Dictionary:
		if refuse_admission: return {"accepted":false,"reason":"qualification_refusal"}
		return super._production_physics_admission()
	func _advance_production_physics() -> void:
		if not omit_integration: super._advance_production_physics()
	func apply_latest_rigid_body_results(snapshot: CyberSimulationSnapshot = null) -> void:
		response_calls += 1
		super.apply_latest_rigid_body_results(snapshot)
	func _publish_physical_body_state() -> void:
		publication_calls += 1
		super._publish_physical_body_state()

var owned := false
var controls: Array[Dictionary] = []

func run() -> void:
	owned = OS.get_cmdline_user_args().has("--rapier-production-owned")
	root.size = Vector2i(1920,1080)
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	host.set_script(TurnHost)
	root.add_child(host)
	if not await until(func() -> bool: return host.shared_workbench != null,"Workbench opens"):
		await finish()
		return
	ui = host.shared_workbench
	if not await until(installed,"initial native owner"):
		await finish()
		return
	var ready_path: String = "user://production-launch-ready-%d.json" % Time.get_ticks_usec()
	host._launcher_ready_receipt = ready_path
	if await until(func() -> bool: return FileAccess.file_exists(ready_path),"actual Workbench readiness receipt"):
		var ready: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ready_path))
		check(ready.get("ok",false) and ready.get("workbench_installed",false),"readiness explicitly affirms completed admission")
		check(ready.get("production_owned_requested") == owned and ready.get("scene_path")=="res://main.tscn",
			"readiness binds the actual scene and requested route")
		check(ready.get("executable_path")==OS.get_executable_path() and ready.get("project_path")==ProjectSettings.globalize_path("res://"),
			"readiness binds the actual engine and project")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ready_path))
	var recorded_native: Dictionary = host.recording_runtime_identity().get("native_runtime",{})
	check(str(recorded_native.get("platform","")).to_lower().get_slice(" ",0) == OS.get_name().to_lower(),"recorded native platform matches actual OS")
	check(ui.load_mixed_actor_workshop(),"ordinary mixed actor workshop requested")
	if not await until(func() -> bool: return installed() and host.physical_actor_session != null,"native and Rapier admitted"):
		await finish()
		return
	var session = host.physical_actor_session
	var bridge = session.bridge
	check(bridge.production_owner_active() == owned,"explicit compatibility/owned selection")
	check(host.rigid_bodies.size() > 6 and ui.applied.actors.size() == 6,"actual heterogeneous articulated cohort")
	var tick: int = session.tick
	session.complete_step()
	check(session.tick == tick,"completion cannot invent an integration")
	check(ui.toggle_pause(),"ordinary controls start both owners")
	if not await phase("coupled progression",36):
		await finish()
		return
	check(bridge.manual_step_count() == session.tick,"actor tick matches physical integration")
	check(not host.simulation_worker.has_failed() and host._workbench_frame_error.is_empty(),"native ownership healthy")
	if owned: await owner_controls(session,bridge)
	else: check(host.production_physics_turn.is_empty(),"compatibility avoids owned-turn state")
	var previous: int = bridge.get_instance_id()
	var generation: int = bridge.generation() if owned else 0
	check(ui.load_mixed_actor_workshop(),"ordinary World replacement requested")
	if await until(func() -> bool: return installed() and host.physical_actor_session != null and host.physical_actor_session.bridge.get_instance_id() != previous,"fresh owner activated"):
		session = host.physical_actor_session
		if owned: check(session.bridge.generation() > generation,"replacement fences old generation")
		check(host._production_physics_fault.is_empty(),"new owner clears retired fault")
		check(ui.toggle_pause(),"replacement resumes")
		await phase("replacement progression",12)
	await finish()

func owner_controls(session: Node, bridge: RefCounted) -> void:
	host.set_physics_process(false)
	host.refuse_admission = true
	var before := {"step":bridge.manual_step_count(),"tick":session.tick,
		"responses":host.response_calls,"publications":host.publication_calls}
	var sequence: int = int(bridge.command_status().accepted_sequence) + 1
	var receipt: Dictionary = bridge.submit_commands({"generation":bridge.generation(),
		"sequence":sequence,"target_step":bridge.manual_step_count()+1,
		"commands":[{"kind":"impulse","body_id":1,"impulse":Vector2(2,-1),"torque":0.0}]})
	check(receipt.get("accepted",false),"command retained before refusal control")
	# Deliberately invoke the real inner transaction while the normal physics
	# callback is disabled. Only the refusal is injected; no fake World or body.
	host._complete_physics_callback(1.0/60.0,false,host.latest_snapshot)
	check(host.production_physics_turn.get("reason","")=="qualification_refusal","refusal reaches actual Main transaction")
	check(bridge.manual_step_count()==before.step and session.tick==before.tick,"refusal does not step or complete")
	check(host.response_calls==before.responses and host.publication_calls==before.publications,"refusal precedes native-response consumption and publication")
	check(bridge.command_status().retained_count==1,"refusal retains accepted commands")
	controls.append({"kind":"preflight_refusal","before":before,"turn":host.production_physics_turn.duplicate(true),
		"commands":bridge.command_status()})
	host.refuse_admission = false
	host.set_physics_process(true)
	await until(func() -> bool: return session.tick>int(before.tick),"normal native fence resumes refused turn")
	check(bridge.command_status().published_sequence==sequence,"retained command reaches completed publication")
	host.set_physics_process(false)
	host.omit_integration = true
	before = {"step":bridge.manual_step_count(),"tick":session.tick,
		"responses":host.response_calls,"publications":host.publication_calls}
	host._complete_physics_callback(1.0/60.0,false,host.latest_snapshot)
	check(host.production_physics_turn.get("phase","")=="quarantined","omitted integration is quarantined")
	check(host._production_physics_fault=="physical_step_not_completed" and host.paused,"incomplete admitted turn pauses with persistent fault")
	check(bridge.manual_step_count()==before.step and session.tick==before.tick,"omission cannot invent completed state")
	check(host.publication_calls==before.publications,"omission publishes no false physical completion")
	controls.append({"kind":"integration_omission","before":before,"turn":host.production_physics_turn.duplicate(true)})
	host.omit_integration = false
	host.paused = false
	session.set_suspended(false)
	var responses: int = host.response_calls
	host._complete_physics_callback(1.0/60.0,false,host.latest_snapshot)
	check(host.production_physics_turn.get("reason","")=="physical_step_not_completed","ordinary resume cannot bypass quarantine")
	check(host.response_calls==responses and bridge.manual_step_count()==before.step,"quarantine prevents repeated partial delivery")
	host.paused = true
	session.set_suspended(true)
	host.set_physics_process(true)

func finish() -> void:
	if host != null:
		host.queue_free()
		await process_frame
		await process_frame
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"all owned leases retired at shutdown")
	print("RAPIER_PRODUCTION_WORKBENCH_TEST ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures,
		"owned":owned,"controls":controls,"phases":phases,"elapsed_msec":Time.get_ticks_msec()-started_msec,
		"scope":"actual ordinary Workbench native worker, articulated owners, replacement and shutdown"}))
	quit(0 if failures.is_empty() else 1)
