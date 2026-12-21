extends "res://tests/test_workbench_session_lifetime.gd"

# Use a real timed Lab command on Transfer Quay. During Scout / Observer
# control there is deliberately no call to the boat input sampler.
func exercise() -> bool:
	if not check(ui.yard.create("quay"),"open Transfer Quay"): return false
	if not await until(paused_publication,"quay ready"): return false
	var cast := identity()
	var session: Node = host.physical_actor_session
	if not check(ui.select_instance(1),"inspect Inlet Runner"): return false
	var lab: RefCounted = ui.pixelboats.laboratory
	var rig: Variant = ui.pixelboats.selected_rig()
	lab.open()
	lab.preset.select(1) # Pump Oscillation holds Pump between turns 120 and 210.
	lab.start_experiment()
	lab.close()
	if not check(lab.experiment_active and ui.pilot_id()==1,"Lab took the Runner"): return false
	if not await advance("experiment settling",6): return false
	if not check(ui.toggle_pause(),"pause active Lab"): return false
	if not await until(paused_publication,"paused during experiment"): return false
	if not check(ui.step_once() and not ui.pilot_instance(2) and ui.pilot_id()==1 and lab.experiment_active,
			"refused switch during Step preserves the experiment"): return false
	if not await until(paused_publication,"manual step complete"): return false
	if not check(ui.toggle_pause(),"resume active Lab"): return false
	if not await advance("scheduled excitation",134): return false
	if not check(bool(rig._boat_state.get("pump",false)) and rig.pixelboat_state().gravity_multiplier>1.0,
			"scheduled command reaches real hull"): return false
	key(KEY_W,true)
	if not await advance("hold thrust during Pump",2): return false
	var samples_before := int(lab.laboratory.snapshot().observations)
	var pump_load := float(rig.pixelboat_state().gravity_multiplier)

	if not check(samples_before>0 and ui.pilot_instance(2),"switch to Scout mid-Pump"): return false
	if not check(not lab.experiment_active and not lab.laboratory.is_running() and lab.experiment_action.is_empty()
			and session.workbench_control(1).lease_remaining==0,"handoff retires schedule and outgoing lease immediately"): return false
	if not await advance("drive authority away from Lab",8): return false
	if not check(ui.pilot_instance(1),"return to Runner"): return false
	var prior := int(session.workbench_control(1).accepted)
	if not await advance("held W after returning",8): return false
	evidence.append({"held_before":prior,"held_after":session.workbench_control(1).accepted,
		"history_before":samples_before,"history_after":lab.laboratory.snapshot().observations,
		"gravity_before":pump_load,"gravity_after":rig.pixelboat_state().gravity_multiplier,
		"pump":rig._boat_state.get("pump",false),"throttle":ui.actor_observation(1).boat.throttle})

	if not check(session.workbench_control(1).accepted==prior and is_equal_approx(float(rig.pixelboat_state().gravity_multiplier),1.0)
			and int(lab.laboratory.snapshot().observations)==samples_before,
			"old Pump, history and held W stay retired after reacquisition"): return false
	key(KEY_W,false)
	if not await advance("neutral rearm",6): return false
	key(KEY_W,true)
	if not await advance("new manual thrust",12): return false
	key(KEY_W,false)
	if not check(session.workbench_control(1).accepted>prior and ui.actor_observation(1).boat.throttle>0,
			"fresh command drives the Runner"): return false

	# Switch twice in one callback. A check made only at input polling time
	# would let the old scheduled tick-zero ballast change through.
	var before: Dictionary = rig.pixelboat_state().parameters.duplicate(true)
	lab.preset.select(0)
	lab.start_experiment()
	if not check(lab.experiment_active and not is_equal_approx(float(before.ballast),0.75),"ballast command pending"): return false
	ui.release_pilot()
	if not check(ui.pilot_id()==0 and not lab.experiment_active and ui.pilot_instance(1),
			"Observer immediately retires the pending schedule"): return false
	if not await advance("same-frame reclaim",6): return false
	evidence.append({"scenario":"pilot experiment","sealed_samples":samples_before,
		"ballast_before":before.ballast,"ballast_after":rig.pixelboat_state().parameters.ballast})
	return check(rig.pixelboat_state().parameters==before and identity()==cast,
		"no stale parameter edit or world, body or session replacement")
