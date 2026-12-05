extends "res://tests/test_object_shard_m5_compact_ui_pump.gd"

## Exercise recovered visible cancellation against actual native custody and
## selected-backend resources. The original two pump cases remain unchanged.
var cancellation_evidence: Array[Dictionary] = []
var cancellation_captures: Array[Dictionary] = []


func pump_rendering_enabled() -> bool:
	return not OS.get_environment("CYBERSAND_M5_COMPACT_UI_CANCEL_CAPTURE").is_empty() and DisplayServer.get_name()!="headless"


func cancellation_state() -> Dictionary:
	return {"authority":pump_state(),"cancel_label":workshop._cancel_compact_action.text,
		"cancel_disabled":workshop._cancel_compact_action.disabled,"notice":workshop._notice.text,
		"inspector":workshop._detail.text,"pending_message":workshop._compact_pending_message}


func cancellation_phase(target: String, frames: Array) -> bool:
	for index: int in range(12):
		if str(workshop._owner.m5_status().compact_split.phase)==target:
			return true
		if not workshop._compact_cut_pumping:
			break
		frames.append(await pump_once())
	return check(false,"visible cancellation fixture reaches "+target)


func cancellation_complete(frames: Array) -> bool:
	for index: int in range(14):
		if not workshop._compact_cut_pumping:
			break
		frames.append(await pump_once())
	var completed: Dictionary = pump_state()
	return check(not completed.pending and not completed.pumping and completed.split.phase=="Complete"
		and completed.counts[43]==37 and completed.accounting.authored_destroyed[43]==2,
		"visible cancellation case completes the exact retained or fresh cut")


func cancellation_case(phase: String, cleanup_retry: bool = false) -> void:
	if not pump_fixture():
		return
	var selected: Dictionary = ui_select_neck()
	var row: Dictionary = {"case":"cleanup-retry" if cleanup_retry else "cancel-"+phase.to_lower(),
		"requested_phase":phase,"cleanup_retry":cleanup_retry,"selected":selected,
		"before":cancellation_state(),"preparation_frames":[],"completion_frames":[]}
	cancellation_evidence.append(row)
	if not check(not selected.is_empty(),"cancellation uses an actual occupied completed compact cell"):
		return
	workshop._cut_action.pressed.emit()
	row["prepared"] = cancellation_state()
	if not check(row.prepared.authority.pending and row.prepared.authority.pumping
		and row.prepared.authority.split.phase=="Prepared" and not row.prepared.cancel_disabled,
		"visible Cut exposes an enabled cancellation action at Prepared"):
		return
	if not await cancellation_phase(phase,row.preparation_frames):
		return
	row["held"] = cancellation_state()
	var owner: RefCounted = workshop._owner
	var helper: RefCounted = owner._m5_micro_destination
	var prior_binding: WeakRef
	if cleanup_retry:
		# Reproduce the registered native-acknowledged/derived-release boundary.
		# The deliberate detached helper binding is restored before retry.
		row["native_cancelled"] = owner._m5_split_operation("micro_split_cancel")
		if not check(row.native_cancelled.get("accepted",false),"native cancellation acknowledges actual reserved child retirement"):
			return
		prior_binding = helper._owner
		helper._owner = null
		row["test_only_fault"] = {"kind":"detached_helper_owner_binding","prior_live":prior_binding.get_ref()==owner}
	workshop._cancel_compact_action.pressed.emit()
	row["first_cancel"] = cancellation_state()
	check(not workshop._compact_cut_pumping,"visible Cancel always stops automatic forward progression")
	if cleanup_retry:
		check(row.first_cancel.authority.pending and row.first_cancel.authority.split.phase=="Cancelled"
			and not row.first_cancel.authority.receipt.accepted and not row.first_cancel.cancel_disabled,
			"failed helper release keeps Cancelled custody and exposes an explicit retry")
		workshop._complete_action.pressed.emit()
		row["blocked_completion"] = cancellation_state()
		workshop._toggle_pause()
		workshop._single_interval()
		workshop._replace_world()
		row["blocked_controls"] = cancellation_state()
		row["no_automatic_retry"] = await pump_once()
		check(row.first_cancel.authority==row.blocked_completion.authority
			and row.first_cancel.authority==row.blocked_controls.authority
			and row.first_cancel.authority==row.no_automatic_retry.once,
			"Cancelled cleanup cannot continue, advance time, reset or retry implicitly")
		check(row.blocked_controls.pending_message=="Cut cleanup held. Retry Cancel pending cut.",
			"blocked input notices cannot hide the current cleanup retry action")
		await cancellation_capture("cancelled-cleanup-held")
		helper._owner = prior_binding
		row["restored"] = cancellation_state()
		workshop._cancel_compact_action.pressed.emit()
		row["retried_cancel"] = cancellation_state()
	var cancelled: bool = phase in ["Prepared","Reserved"]
	if cancelled:
		row["cancelled"] = cancellation_state()
		check(not row.cancelled.authority.pending and row.cancelled.authority.receipt.accepted
			and row.cancelled.authority.split.phase=="Cancelled" and row.cancelled.cancel_disabled
			and row.cancelled.authority.resources==row.before.authority.resources,
			"visible cancellation preserves original physical source and releases all extra resources")
		check(row.cancelled.authority.counts==row.before.authority.counts
			and row.cancelled.authority.accounting==row.before.authority.accounting,
			"cancelled cut never debits or authors away the selected source cell")
		await cancellation_capture("cancelled-cleanup-completed" if cleanup_retry else phase.to_lower()+"-cancelled")
		row["reselected"] = ui_select_neck()
		workshop._cut_action.pressed.emit()
		row["fresh_request"] = cancellation_state()
		check(row.fresh_request.authority.pending
			and int(row.fresh_request.authority.split.transaction)>int(row.held.authority.split.transaction),
			"only a fresh transaction reuses cancelled reservations")
	else:
		check(row.first_cancel.authority.pending and not row.first_cancel.authority.receipt.accepted
			and row.first_cancel.authority.receipt.reason=="micro_split_cancel_after_freeze"
			and row.first_cancel.authority.split==row.held.authority.split,
			"post-freeze Cancel conservatively refuses without altering committed custody")
		row["no_automatic_retry"] = await pump_once()
		check(row.first_cancel.authority==row.no_automatic_retry.once,
			"post-freeze cancellation refusal does not silently resume forward work")
		await cancellation_capture(phase.to_lower()+"-refusal")
		workshop._complete_action.pressed.emit()
		row["explicit_completion"] = cancellation_state()
		check(row.explicit_completion.authority.pending and row.explicit_completion.authority.pumping,
			"visible Complete explicitly continues the same frozen transaction")
	if not await cancellation_complete(row.completion_frames):
		return
	row["completed"] = cancellation_state()
	if tool_intervals(12):
		row["continued"] = cancellation_state()


func cancellation_capture(label: String) -> void:
	if not pump_rendering_enabled():
		return
	var before: Dictionary = cancellation_state()
	var notice: String = workshop._notice.text
	workshop._set_renaissance_view(4)
	workshop._notice.text = notice
	var started: int = Time.get_ticks_usec()
	var drawn_before: int = Engine.get_frames_drawn()
	await process_frame
	await process_frame
	workshop._present()
	await RenderingServer.frame_post_draw
	var completed: int = Time.get_ticks_usec()
	var rendered: Image = root.get_texture().get_image()
	var directory: String = OS.get_environment("CYBERSAND_M5_COMPACT_UI_CANCEL_CAPTURE")
	DirAccess.make_dir_recursive_absolute(directory)
	var path: String = directory.path_join("m5-compact-ui-cancel-"+label+".png")
	var saved: bool = rendered!=null and rendered.save_png(path)==OK
	var after: Dictionary = cancellation_state()
	var controls: Array[Dictionary] = []
	pump_button_rects(workshop._control_column,controls)
	for control: Dictionary in controls:
		var rect: Array = control.rectangle
		pump_render_check(rect[0]>=0 and rect[1]>=0 and rect[2]>0 and rect[3]>0 and rect[0]+rect[2]<=1920 and rect[1]+rect[3]<=1080,
			"visible cancellation control remains inside logical viewport: "+str(control.label))
	pump_render_check(saved and before==after and workshop._paused and not workshop.is_processing(),
		"capture preserves exact cancellation frontier: "+label)
	pump_render_check(Engine.get_frames_drawn()>drawn_before,"cancellation capture follows actual frame_post_draw")
	cancellation_captures.append({"case":label,"path":path,"saved":saved,
		"width":rendered.get_width() if rendered!=null else 0,"height":rendered.get_height() if rendered!=null else 0,
		"display":workshop._display_observation(true),"before":before,"after":after,
		"started_usec":started,"post_draw_usec":completed,"drawn_frames_before":drawn_before,"drawn_frames_after":Engine.get_frames_drawn(),
		"frame_post_draw_received":true,"process_frame":Engine.get_process_frames(),"controls":controls,
		"boundary":"RenderingServer.frame_post_draw; no physical display scanout claim"})


func run() -> void:
	await cancellation_case("Prepared")
	await cancellation_case("Reserved")
	await cancellation_case("Reserved",true)
	await cancellation_case("Frozen")
	await cancellation_case("Credited")
	var retired: bool = workshop._retire_world() if is_instance_valid(workshop) else false
	check(retired,"cancellation UI witness retires actual final owner")
	if is_instance_valid(workshop):
		workshop.queue_free()
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"cancellation UI releases actual selected-space leases")
	print("M5_RENAISSANCE_COMPACT_UI_CANCEL_RESULT ",JSON.stringify({"schema":"cybersand.m5.compact-ui-cancel.actual-engine.v3",
		"ok":failures.is_empty(),"checks":checks,"failures":failures,"records":cancellation_evidence,"retired":retired,
		"engine":Engine.get_version_info().string,"platform":OS.get_name(),"display":DisplayServer.get_name(),
		"engine_version_info":Engine.get_version_info(),"executable_path":OS.get_executable_path(),
		"project_path":ProjectSettings.globalize_path("res://"),"renderer":RenderingServer.get_current_rendering_method(),
		"rendering_requested":not OS.get_environment("CYBERSAND_M5_COMPACT_UI_CANCEL_CAPTURE").is_empty(),
		"captures":cancellation_captures,"render_checks":pump_render_checks,
		"scope":"Five actual visible-button cancellation and recovery cases; no general trajectory or physical owner acceptance"},"",true,true))
	quit(0 if failures.is_empty() else 1)
