extends "res://tests/test_workbench_transfer_quay.gd"

# Exercise the End mechanics action directly. Opening the panel first would
# cancel the pilot independently and mask a missing fence on this action.
const WISP_ID := 3

func clocks() -> Array:
	return [host.simulation_worker._world.get_tick_index(), physical_tick(),
		host.physical_actor_session.bridge.manual_step_count(),
		ctl.completed_intervals, ctl.material._owner.manual_step_count()]

func pilot_sample(label: String) -> Dictionary:
	var control: Dictionary = host.physical_actor_session.workbench_control(WISP_ID)
	var forces: Dictionary = control.observation.pixelflyers.forces
	var sample := {"label":label, "clocks":clocks(), "visible":native_tick(), "lease":ctl.lease_id,
		"generation":control.generation, "remaining":control.lease_remaining, "accepted":control.accepted,
		"status":control.status, "held":Input.is_physical_key_pressed(KEY_W),
		"focus":host._actor_window_has_focus(), "modal":ui.modal_input_blocked(), "pilot":ui.pilot_id(),
		"rearm":host._actor_input_rearm, "thrust":forces.thrust}
	evidence.append(sample)
	return sample

func exercise() -> bool:
	# The inherited fixture adds the actual packed Main to the root. Make it
	# the current scene so the confirmed Restore uses the normal reload path.
	current_scene = host
	host.open_workbench_mechanics()
	ctl = host.workbench_mechanics
	ctl._scenario.select(ctl._scenario.item_count-1)
	if not check(ctl.load_selected_scene(),"load Transfer Quay"): return false
	ctl._panel.hide()
	if not await until(paused_publication,"paused quay"): return false
	if not check(ui.pilot_instance(WISP_ID),"pilot Wisp"): return false
	ctl._mixed.button_pressed = true
	var enabled: Dictionary = ctl.enable()
	if enabled.get("pending",false):
		if not await until(func() -> bool: return not ctl._enable_pending,"initial Step"): return false
	if not check(ctl.active(),"mixed enabled / "+str(enabled)+" / "+ui.message): return false
	var cast := identity()
	var world: Object = host.simulation_worker._world
	var session: Node = host.physical_actor_session
	var owner: RefCounted = ctl.material._owner
	var lease: int = ctl.lease_id
	# Return focus to the game after the Structures popup, then let the real
	# keyboard path observe a neutral sample before putting W down.
	if DisplayServer.get_name()!="headless":
		root.grab_focus()
		await process_frame
	if not check(ui.toggle_pause(),"play mixed roster"): return false
	if not await wait_for_turns(6): return false
	var ready := pilot_sample("neutral before W")
	if not check(ready.focus and not ready.modal and ready.pilot==WISP_ID and not ready.rearm
			and not ready.held and ready.accepted>0,"neutral keyboard admission / "+str(ready)): return false
	key(KEY_W,true)
	if not await wait_for_turns(12): return false
	var powered := pilot_sample("powered")
	if not check(powered.held and powered.remaining>0 and powered.thrust.y<0 and not powered.rearm,
			"Wisp consumes held W before the confirmation"): return false

	# No await between requesting, cancelling and resuming. A later physics
	# callback would otherwise suspend actors and hide a missed pause edge.
	var frame := Engine.get_physics_frames()
	var revision: int = world.revision
	var serial: int = ui.step_serial
	var snapshot: CyberSimulationSnapshot = host.latest_snapshot
	var dialog: ConfirmationDialog = ctl._replace_confirmation
	ctl.request_disable()
	var stopped := pilot_sample("confirmation")
	check(dialog.visible and host.paused and session._suspended and stopped.status=="paused"
		and stopped.rearm and stopped.generation>powered.generation and stopped.remaining==0,
		"End mechanics immediately suspends actors and revokes held input")
	dialog.get_cancel_button().pressed.emit()
	check(host.paused and not host._playable_recovery_queued and ui.pilot_id()==WISP_ID,
		"Cancel stays paused with the same pilot and no replacement")
	if not check(ui.toggle_pause(),"resume in the same callback"): return false
	check(Engine.get_physics_frames()==frame and clocks()==powered.clocks and world.revision==revision
		and host.latest_snapshot==snapshot and ui.step_serial==serial and not ui.step_pending and not ui.step_requested,
		"confirmation, Cancel and resume spend no tick or Step and publish no new snapshot")
	check(identity()==cast and ctl.active() and ctl.lease_id==lease and host.simulation_worker._world==world
		and ctl.material._owner==owner and owner._lease_space_id==cast.space and session.bridge._lease_space_id==0,
		"Cancel preserves the native World, actor roster and exclusive Structures space lease")
	if not await wait_for_turns(10): return false
	var neutral := pilot_sample("still held")
	check(not dialog.visible and neutral.held and neutral.rearm and neutral.accepted==powered.accepted
		and neutral.remaining==0 and neutral.thrust==Vector2.ZERO,
		"continued W cannot renew the lease or produce thrust")
	key(KEY_W,false)
	if not await wait_for_turns(6): return false
	var released := pilot_sample("released")
	check(not released.held and not released.rearm and released.thrust==Vector2.ZERO,
		"neutral input rearms without thrust")
	key(KEY_W,true)
	if not await wait_for_turns(10): return false
	var fresh := pilot_sample("fresh press")
	check(fresh.accepted>released.accepted and fresh.remaining>0 and fresh.thrust.y<0,
		"fresh W restores actual pilot thrust")
	key(KEY_W,false)
	if not check(ui.toggle_pause(),"pause after recovery"): return false
	if not await until(paused_publication,"paused after recovery"): return false
	var frozen := clocks()
	for n: int in 4: await physics_frame
	check(clocks()==frozen and native_tick()==frozen[0],"paused clocks and visible tick stay frozen")
	if not check(ui.step_once(),"single Step after cancellation"): return false
	if not await until(paused_publication,"Step acknowledged"): return false
	var stepped := pilot_sample("stepped")
	check(stepped.clocks==[frozen[0]+1,frozen[1]+1,frozen[2]+1,frozen[3]+1,frozen[4]+ctl.updates_a_turn()]
		and native_tick()==frozen[0]+1 and serial+1==ui.step_serial and identity()==cast
		and stepped.remaining==0 and stepped.thrust==Vector2.ZERO,
		"one native and one actor turn with four segments and no stale thrust")
	await capture("cancel-step")

	var old: WeakRef = weakref(session)
	var worker: RefCounted = host.simulation_worker
	ctl.request_disable()
	dialog.get_ok_button().pressed.emit()
	if not check(host._playable_recovery_queued,"confirmed Restore schedules replacement"): return false
	await scene_changed
	host = current_scene
	if not await until(func() -> bool: return host.shared_workbench!=null,"fresh Workbench"): return false
	ui = host.shared_workbench
	if not await until(paused_publication,"restored paused start"): return false
	return check(old.get_ref()==null and not worker._mechanical_lease_active and not worker._running
		and not host.workbench_mechanical_active() and host.simulation_worker._world!=world
		and ui.applied.actors.size()==3 and identity().session!=cast.session,
		"Restore retires the old owner and installs the ordinary three-actor start")
