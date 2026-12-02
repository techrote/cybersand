extends "res://tests/pixelflyers/test_flight_rendered.gd"

# Separate from the eight-frame layout gate: real native Window focus, actual
# Main input dispatch, native World/Rapier, and copied live Lab observations.
# No focus override, simulated snapshot, body pose write or velocity write.
var checks := 0
var observations: Array = []
var history_result: Dictionary = {}
var reset_result: Dictionary = {}
var native_start := ""
var live_started := 0
var input_window_id := DisplayServer.MAIN_WINDOW_ID

func require(value: bool, label: String) -> bool:
	checks += 1
	return super.require(value,label)

func native_path() -> String:
	return "res://addons/cybersand_native/bin/"+("cybersand_native.windows.x86_64.dll" if OS.get_name()=="Windows" else "libcybersand_native.linux.x86_64.so")

func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.window_id = input_window_id
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)

func release_keys() -> void:
	for code: Key in [KEY_CTRL,KEY_SPACE,KEY_F]: key(code,false)

func advance_ticks(count: int, label: String) -> bool:
	var epoch: int = host._physical_epoch
	var start: int = host.physical_actor_session.tick
	return await wait_for(func() -> bool: return ready() and host._physical_epoch==epoch \
		and host.physical_actor_session.tick>=start+count,label,45000)

func paused_boundary() -> bool:
	var ui = host.shared_workbench
	if not host.paused and not require(ui.toggle_pause(),"Pause live observation through Workbench"): return false
	host.update_worker_frame_state()
	var serial: int = host.simulation_worker.workbench_pause_request_serial()
	if not await wait_for(func() -> bool: return ready() and host.latest_snapshot.paused \
		and int(host.latest_snapshot.lab_context.get("workbench_pause_ack_serial",-1))>=serial,
		"Actual native pause acknowledgement",45000): return false
	host.apply_latest_rigid_body_results(host.latest_snapshot)
	return true

func sample(label: String, lab: Window) -> Dictionary:
	var value: Dictionary = host.shared_workbench.pixelflyers_snapshot()
	var observed: Dictionary = value.observation
	var forces: Dictionary = observed.get("pixelflyers",{}).get("forces",{})
	var row := {"phase":label,"physical_tick":int(value.semantic_tick),"native_tick":int(value.native_tick),
		"epoch":int(host._physical_epoch),"main_focus":root.has_focus(),"lab_focus":lab.has_focus(),
		"lab_embedded":lab.is_embedded(),"experiment_running":bool(value.experiment.running),
		"position":xy(observed.position) if observed.get("position") is Vector2 else [],
		"velocity":xy(observed.velocity) if observed.get("velocity") is Vector2 else [],
		"force_valid":bool(forces.get("valid",false)),"thrust":xy(forces.get("thrust",Vector2.ZERO)),
		"assistance_force":xy(forces.get("assistance_force",Vector2.ZERO)),
		"gravity_multiplier":forces.get("gravity_multiplier"),"boost_active":forces.get("boost_active"),
		"mass":observed.get("pixelflyers",{}).get("mass"),"input_rearm":host._actor_input_rearm}
	observations.append(row)
	return value

func check_scripted(value: Dictionary, lab: Window, label: String) -> void:
	var forces: Dictionary = value.observation.get("pixelflyers",{}).get("forces",{})
	require(lab.visible and lab.has_focus() and not root.has_focus(),"Actual native Lab owns focus during "+label)
	require(bool(value.experiment.running),"Experiment remains explicitly running during "+label)
	require(bool(forces.get("valid",false)) and Vector2(forces.get("thrust",Vector2.ZERO)).length()>1.0,
		"Production scripted thrust reaches actual aircraft during "+label)
	require(is_equal_approx(float(forces.get("gravity_multiplier",-1.0)),1.0),"Held Pump/Unweight does not leak into scripted input during "+label)
	require(not bool(forces.get("boost_active",true)),"Held Boost does not leak into scripted input during "+label)

func live_case() -> void:
	var ui = host.shared_workbench
	if not await paused_boundary(): return
	var epoch: int = host._physical_epoch
	if not require(ui.pixelflyers_experiment("thrust_response","prepare"),"Prepare actual thrust-response experiment"): return
	if not await wait_for(func() -> bool: return ready() and host._physical_epoch>epoch \
		and ui.pixel_flight.experiment.id=="thrust_response","Prepared actual flight experiment",90000): return
	ui.pixel_flight.open()
	var lab: Window = ui.pixel_flight.panel
	lab.tabs.current_tab = 4
	lab._select_value("experiment","thrust_response")
	lab.grab_focus()
	if not await wait_for(func() -> bool: return lab.visible and lab.has_focus() and not root.has_focus(),
		"Real native Lab focus, without a focus-predicate override",10000): return
	require(not lab.is_embedded(),"Safe rendering uses an actual native child Window")
	if not require(ui.pixelflyers_edit("assistance",{"value":"hover"}),"Set actual hover assistance through paused Workbench transaction"): return
	if not await wait_for(func() -> bool: return ready() and ui.pixelflyers_snapshot().state.get("assistance","")=="hover",
		"Live assistance edit acknowledged",45000): return
	lab.refresh()
	lab.start_recording()
	# Remove widget keyboard activation without changing actual Window focus.
	# Held Space must test the vehicle input boundary, not press a focused button.
	var focused_control: Control = lab.gui_get_focus_owner()
	if focused_control!=null: focused_control.release_focus()
	input_window_id = lab.get_window_id()
	var initial: Dictionary = sample("prepared",lab)
	var initial_position: Vector2 = initial.observation.position
	key(KEY_CTRL,true)
	key(KEY_F,true)
	lab._experiment("run")
	if not await advance_ticks(18,"Actual flight with Lab focused and Ctrl/F held"): return
	var first: Dictionary = sample("scripted_ctrl",lab)
	check_scripted(first,lab,"Ctrl/F phase")
	key(KEY_CTRL,false)
	key(KEY_SPACE,true)
	if not await advance_ticks(18,"Actual flight with Lab focused and Space/F held"): return
	var second: Dictionary = sample("scripted_space",lab)
	check_scripted(second,lab,"Space/F phase")
	require(Vector2(second.observation.position).distance_to(initial_position)>1.0 \
		and Vector2(second.observation.position).y<initial_position.y,"Actual submitted aircraft moves upward under the scripted thrust")
	if not await paused_boundary(): return
	lab.refresh()
	var observed: Dictionary = lab._snapshot.observation
	var forces: Dictionary = observed.get("pixelflyers",{}).get("forces",{})
	require(lab._vectors.enabled and lab._vectors.is_visible_in_tree(),"Force diagram is actually enabled and visible")
	require(lab._vectors.values==forces,"Force view receives the copied actual aircraft receipt")
	require(Vector2(forces.get("assistance_force",Vector2.ZERO)).length()>0.001,"Actual assistance receipt is mechanically nonzero")
	if require(lab._vectors.has_method("diagram_vectors"),"Force diagram exposes the actual common-scale geometry"):
		await completed_draw()
		var arrows: Dictionary = lab._vectors.diagram_vectors()
		var largest := 1.0
		for name: String in ["thrust","lift","drag","effective_weight","assistance_force"]:
			largest = maxf(largest,Vector2(forces.get(name,Vector2.ZERO)).length())
		var expected: Vector2 = Vector2(forces.get("assistance_force",Vector2.ZERO))/largest \
			*minf(lab._vectors.size.x,lab._vectors.size.y)*0.36
		require(arrows.get("assistance_force") is Vector2 and Vector2(arrows.get("assistance_force",Vector2.ZERO)).is_equal_approx(expected),
			"Rendered assistance arrow has the actual force direction and shared scale")
		history_result["assistance_arrow"] = xy(arrows.get("assistance_force",Vector2.ZERO))
		history_result["expected_assistance_arrow"] = xy(expected)
	require("hover" in lab._telemetry.text.to_lower(),"Telemetry reports the actual assistance mode")
	var rows: Array = lab._recorder.samples()
	require(rows.size()>=2,"Live history contains multiple actual physical observations")
	var previous := -1
	for row: Dictionary in rows:
		require(int(row.tick)>previous,"History retains strictly increasing semantic tick identities")
		previous = int(row.tick)
		require(row.get("assistance_force") is Array and row.has("assistance_force_magnitude"),"History exports measured assistance force")
	var retained := rows.size()
	for index: int in range(4): lab.refresh(); await process_frame
	require(lab._recorder.samples().size()==retained,"Paused refresh does not invent duplicate observations")
	history_result.merge({"rows":rows,"summary":lab._recorder.summary(),"paused_tick":int(lab._snapshot.semantic_tick),
		"recording_before_reset":lab._recording,"retained_after_paused_refresh":lab._recorder.samples().size()})
	await capture(lab,"live-telemetry")
	lab.tabs.current_tab = 3
	lab._select_value("history_metric","assistance_force_magnitude")
	lab._refresh_history()
	require(lab._history.rows==lab._recorder.samples() and lab._history.metric=="assistance_force_magnitude",
		"History plot renders the measured assistance samples")
	await capture(lab,"live-history")
	lab._experiment("stop")
	require(not bool(ui.pixel_flight.experiment.running),"Stop cancels actual repeatable input")
	lab._close()
	root.grab_focus()
	if not await wait_for(func() -> bool: return root.has_focus(),"Return actual keyboard focus to pilot",10000): return
	# Native focus transitions may release Input state; reassert the held-key
	# condition while paused, then demand the ordinary release-to-rearm fence.
	input_window_id = root.get_window_id()
	var pilot_focus: Control = root.gui_get_focus_owner()
	if pilot_focus!=null: pilot_focus.release_focus()
	key(KEY_SPACE,true)
	key(KEY_F,true)
	if not require(ui.toggle_pause(),"Resume manual pilot with Space/F held"): return
	if not await advance_ticks(4,"Held controls remain disarmed after experiment Stop"): return
	var held: Dictionary = sample("manual_held_after_stop",lab)
	var held_force: Dictionary = held.observation.pixelflyers.forces
	require(host._actor_input_rearm and is_equal_approx(float(held_force.get("gravity_multiplier",-1.0)),1.0) \
		and not bool(held_force.get("boost_active",true)),"Stop requires held-key release before manual Pump/Unweight/Boost")
	release_keys()
	if not await advance_ticks(3,"Manual neutral release boundary"): return
	key(KEY_CTRL,true)
	if not await advance_ticks(4,"Fresh manual Pump after release"): return
	var manual: Dictionary = sample("fresh_manual_pump",lab)
	require(is_equal_approx(float(manual.observation.pixelflyers.forces.gravity_multiplier),2.0),"Fresh manual Pump is admitted after complete release")
	release_keys()
	if not await paused_boundary(): return
	ui.pixel_flight.open()
	lab.refresh()
	var old_identity: String = lab._record_identity
	var old_rows: Array = lab._recorder.samples()
	epoch = host._physical_epoch
	if not require(ui.pixelflyers_edit("replace",{"model":"pxf_wisp"}),"Replace actual aircraft through retained World boundary"): return
	if not await wait_for(func() -> bool: return ready() and host._physical_epoch>epoch,"Actual aircraft reconstruction",45000): return
	lab.refresh()
	var replacement: Dictionary = lab._snapshot.observation
	var identity := "%s:%s:%s" % [str(replacement.get("run_id","")),str(replacement.get("epoch","")),str(replacement.get("instance_id",""))]
	require(identity!=old_identity,"Actual aircraft reconstruction changes observation identity")
	require(not lab._recording and lab._recorder.samples()==old_rows,"Reconstruction stops recording and preserves the prior bounded segment")
	require(lab._vectors.values.is_empty(),"Reconstructed aircraft does not display previous aircraft force receipt")
	reset_result = {"old_identity":old_identity,"new_identity":identity,"recording":lab._recording,
		"retained_samples":old_rows.size(),"new_forces_empty":lab._vectors.values.is_empty(),"new_tick":int(lab._snapshot.semantic_tick)}
	lab.tabs.current_tab = 4
	await capture(lab,"reset-telemetry")
	lab.start_recording()
	require(lab._recording and lab._recorder.samples().is_empty() and lab._record_identity==identity,
		"Explicit new recording starts a separate empty segment for the new aircraft")
	lab.stop_recording()
	lab._close()

func run() -> void:
	directory = OS.get_environment("PIXELFLYERS_LIVE_RENDERED_EVIDENCE")
	if directory.is_empty() or DisplayServer.get_name()=="headless":
		push_error("Live rendered Lab qualification requires a real display and explicit output directory.")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(directory)
	native_start = FileAccess.get_sha256(native_path())
	live_started = Time.get_ticks_usec()
	root.size = Vector2i(1920,1080)
	root.gui_embed_subwindows = true
	if not require(change_scene_to_file("res://feature_launcher.tscn")==OK,"Production launcher loads"):
		await finish()
		return
	if await wait_for(func() -> bool:
		host = root.get_node_or_null("Main")
		return ready(),"Production compact PixelFlyers World installation",90000):
		await live_case()
	await finish()

func finish() -> void:
	release_keys()
	var context := {"display":DisplayServer.get_name(),"adapter":RenderingServer.get_video_adapter_name(),
		"vendor":RenderingServer.get_video_adapter_vendor(),"engine":Engine.get_version_info().string,
		"version":Engine.get_version_info()}
	if is_instance_valid(host):
		var worker = host.simulation_worker
		host.queue_free()
		await process_frame
		await process_frame
		require(not worker._thread.is_started(),"Native worker joins after live Lab teardown")
	var native_end := FileAccess.get_sha256(native_path())
	require(not native_start.is_empty() and native_start==native_end,"Native library remains identical throughout live rendered witness")
	var result := {"schema":"pixelflyers-live-lab-rendered-v1","source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"native_sha256":native_end,"native_sha256_start":native_start,"context":context,"checks":checks,
		"passed":failures.is_empty() and captures.size()==3,"failures":failures,"captures":captures,
		"observations":observations,"history":history_result,"reset":reset_result,
		"wall_seconds":float(Time.get_ticks_usec()-live_started)/1000000.0,
		"scope":"Actual native Lab Window focus and production Main dispatch, force-driven compact World flight, copied assistance vectors/history, pause/rearm and reconstruction. Captures pause completed observations for readability. No owner-hardware or full-world rendered throughput claim."}
	var file := FileAccess.open(directory.path_join("receipt.json"),FileAccess.WRITE)
	if file!=null: file.store_string(JSON.stringify(result,"\t")); file.close()
	print("PIXELFLYERS_LIVE_LAB_RESULT "+JSON.stringify(result))
	quit(0 if bool(result.passed) else 1)
