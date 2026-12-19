extends "res://tests/test_water_dynamics_profiles.gd"

# DISCHARGE-005: the opt-in Hybrid drain slot through the ordinary Water Lab.
# Profile 13 stages the slot and native reads it back on the 1024 showcase;
# profile 12 and Raw Wave return to slot 0 (the #1015 law exactly); the Drain
# slot spin travels only with the hybrid; a short run conserves Water.

func applied_wave() -> Dictionary:
	return main.tower_context.get("wave_flow",{})

func load_showcase(label: String) -> bool:
	var before := generation()
	if not require(panel.load_water_comparison("wave-hybrid-eval"),"load showcase "+label+" / "+str(panel.message)): return false
	return await until(func() -> bool: return installed() and generation() != before,"installed "+label)

func _run() -> void:
	root.size = Vector2i(1280,720)
	change_scene_to_file("res://feature_launcher.tscn")
	await scene_changed
	current_scene.launch("shared_workbench")
	await scene_changed
	main = current_scene
	panel = main.shared_workbench
	if not await until(installed,"initial workbench"):
		quit(1); return
	var spray: Object = panel.water_spray
	var key: String = ProfilePanel.HYBRID_SLOT_KEY
	require(ProfilePanel.WATER_PROFILES.size() == 14 and str(ProfilePanel.WATER_PROFILES[13][0]).contains("smooth drains"),"profile 13 is the smooth-drain hybrid")
	# Profile 13: staged slot, native readback, conserved run.
	require(spray.stage_water_profile(13),"stage 13")
	require(int(main.workbench_water_options.get(key,0)) == ProfilePanel.HYBRID_SMOOTH_SLOT,"profile 13 stages the drain slot")
	if await load_showcase("13"):
		var w := applied_wave()
		require(int(w.get("hybrid",{}).get("enabled",0)) == 1 and int(w.get("hybrid",{}).get("slot",-1)) == ProfilePanel.HYBRID_SMOOTH_SLOT,
			"native reads back hybrid slot 8: "+JSON.stringify(w.get("hybrid",{})))
		require(int(w.get("spill",{}).get("launch_budget",-1)) == 0 and not bool(w.get("spill",{}).get("parcels",true)),"no parcel release")
		var quantity: String = str(w.get("water_quantity"))
		main.paused = false
		var first := int(main.latest_snapshot.tick_index)
		await until(func() -> bool: return int(main.latest_snapshot.tick_index) >= first+120,"120 ticks on profile 13")
		main.paused = true
		await process_frame
		require(bool(applied_wave().get("healthy",false)) and str(applied_wave().get("water_quantity")) == quantity,"profile 13 conserves Water")
		require(spray._hybrid_slot.value == ProfilePanel.HYBRID_SMOOTH_SLOT,"spin shows the staged slot")
		await until(func() -> bool: return spray._hybrid_slot_applied.text == "native 8","spin readback shows native slot 8")
		var stable_generation := generation()
		var stable_tick := int(main.latest_snapshot.tick_index)
		spray._hybrid_slot.value = 5
		require(int(main.workbench_water_options.get(key,0)) == 5 and int(applied_wave().hybrid.slot) == 8,"slot edit remains staged until Apply")
		spray._revert_wave()
		require(int(main.workbench_water_options.get(key,0)) == 8 and spray._hybrid_slot.value == 8,"Revert restores the applied slot rather than zero")
		# Reset Wave defaults affects base Wave tuning only, not spill/Hybrid.
		spray._reset_wave_defaults()
		require(int(main.workbench_water_options.get(key,0)) == 8,"Reset Wave defaults retains the separately selected drain slot")
		spray._revert_wave()
		require(generation() == stable_generation and int(main.latest_snapshot.tick_index) == stable_tick,"staging, Reset and Revert do not replace or tick the paused World")
		# Presentation-only incomplete readback models an older enabled-Hybrid
		# runtime. No native state is changed; Revert must refuse atomically.
		var accepted_context: Dictionary = main.tower_context
		main.tower_context = accepted_context.duplicate(true)
		main.tower_context.wave_flow.hybrid.erase("slot")
		var requested_before: Dictionary = main.workbench_water_options.duplicate(true)
		spray._revert_wave()
		require(main.workbench_water_options == requested_before and spray._wave_notice.text.contains("incomplete"),"missing slot readback refuses Revert without changing any request")
		main.tower_context = accepted_context
	# Profile 12 returns to slot 0.
	require(spray.stage_water_profile(12),"stage 12")
	require(not main.workbench_water_options.has(key) and spray._hybrid_slot.value == 0,"profile 12 removes the slot request")
	if await load_showcase("12"):
		require(int(applied_wave().get("hybrid",{}).get("slot",-1)) == 0 and int(applied_wave().get("hybrid",{}).get("enabled",0)) == 1,"profile 12 is the #1015 law (slot 0)")
	# The spin stages only with the hybrid, and turning the hybrid off clears it.
	spray._hybrid_slot.value = 5
	require(int(main.workbench_water_options.get(key,0)) == 5,"spin stages a slot on the hybrid")
	spray._set_spill("workbench_wave_hybrid",false)
	require(not main.workbench_water_options.has(key) and spray._hybrid_slot.value == 0,"hybrid off clears the slot")
	spray._hybrid_slot.value = 6
	require(not main.workbench_water_options.has(key),"no slot request without the hybrid")
	# Raw Wave leaves no slot behind.
	require(spray.stage_water_profile(13) and spray.stage_water_profile(11),"stage 13 then raw")
	require(not main.workbench_water_options.has(key) and not bool(main.workbench_water_options.get("workbench_wave_hybrid",false)),"raw Wave clears hybrid and slot")
	if await load_showcase("11"):
		require(int(applied_wave().get("hybrid",{}).get("enabled",-1)) == 0,"raw Wave has the hybrid off")
	# A complete Fast Lip profile must clear both Hybrid and its slot, including
	# a detour through a non-Wave profile. Keep the original 16-profile test tape.
	var before_fast := generation()
	require(spray.stage_water_profile(13) and spray.stage_water_profile(6),"stage smooth Hybrid then Fast Lip")
	require(not main.workbench_water_options.has(key) and not bool(main.workbench_water_options.get("workbench_wave_hybrid",true)) \
		and not spray._spill_toggles.workbench_wave_hybrid.button_pressed and spray._hybrid_slot.value == 0,"Fast Lip clears Hybrid, slot and both visible controls")
	if await load_showcase("6"):
		require(matches_profile(6,before_fast),"Fast Lip actually applies its original non-Hybrid law")
	for non_wave: int in [0,1]:
		var before := generation()
		require(spray.stage_water_profile(13) and spray.stage_water_profile(non_wave),"stage Hybrid then non-Wave "+str(non_wave))
		require(not main.workbench_water_options.has(key) and not bool(main.workbench_water_options.get("workbench_wave_hybrid",true)),"non-Wave profile clears dormant Hybrid and slot")
		require(spray.stage_water_profile(6),"Fast Lip after non-Wave "+str(non_wave))
		require(not main.workbench_water_options.has(key) and not bool(main.workbench_water_options.get("workbench_wave_hybrid",true)) \
			and generation() == before,"return to Fast Lip cannot revive a slot or replace the live World during staging")
	# The optional anti-spike button leaves the existing profile list and live World alone until Apply.
	var cap_key: String = ProfilePanel.HYBRID_DEEP_CAP_KEY
	var trial_generation := generation()
	var trial_tick := int(main.latest_snapshot.tick_index)
	require(spray.stage_hybrid_anti_spike(),"stage the anti-spike trial")
	require(int(main.workbench_water_options.get(cap_key,-1)) == 4,"stage cap4")
	require(generation() == trial_generation and int(main.latest_snapshot.tick_index) == trial_tick,"staging does not replace or tick the World")
	if await load_showcase("anti-spike"):
		var trial := applied_wave()
		require(int(trial.hybrid.enabled) == 1 and int(trial.hybrid.slot) == 8 and int(trial.hybrid.compress_deep) == 4,"native Hybrid slot8 and cap4")
		require(bool(trial.spill.enabled) and not bool(trial.spill.parcels),"spill still uses grid, not parcels")
		var water_before := str(trial.water_quantity)
		main.paused = false
		var start := int(main.latest_snapshot.tick_index)
		await until(func() -> bool: return int(main.latest_snapshot.tick_index) >= start+120,"120 ticks on anti-spike")
		main.paused = true
		await process_frame
		require(bool(applied_wave().healthy) and str(applied_wave().water_quantity) == water_before,"anti-spike conserves showcase Water")
		require(spray.stage_water_profile(13) and not main.workbench_water_options.has(cap_key),"ordinary Smooth Drains stages stock cap")
		spray._revert_wave()
		require(int(main.workbench_water_options.get(cap_key,-1)) == 4,"Revert restores live trial cap")
		var accepted: Dictionary = main.tower_context
		main.tower_context = accepted.duplicate(true)
		main.tower_context.wave_flow.hybrid.erase("compress_deep")
		var before_options: Dictionary = main.workbench_water_options.duplicate(true)
		spray._revert_wave()
		require(main.workbench_water_options == before_options and spray._wave_notice.text.contains("incomplete"),"incomplete cap readback refuses Revert")
		main.tower_context = accepted
	if require(spray.stage_water_profile(13),"stage ordinary Smooth Drains after trial") and await load_showcase("stock after trial"):
		require(int(applied_wave().hybrid.slot) == 8 and int(applied_wave().hybrid.compress_deep) == 65535,"native stock restored")
	for index: int in [0,5,6,11,12,13]:
		require(spray.stage_hybrid_anti_spike() and spray.stage_water_profile(index) and not main.workbench_water_options.has(cap_key),"profile %d clears the trial cap" % index)
	require(spray.stage_hybrid_anti_spike(),"restage before disabling spill")
	spray._set_spill("workbench_wave_spill",false)
	require(not main.workbench_water_options.has(cap_key),"disabling spill clears trial cap")
	main.queue_free()
	await process_frame
	await process_frame
	print("WAVE_HYBRID_DRAIN_SLOT_RESULT ",JSON.stringify({"failures":failures}))
	quit(0 if failures.is_empty() else 1)
