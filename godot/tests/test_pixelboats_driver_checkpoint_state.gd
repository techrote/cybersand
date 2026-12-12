extends "res://tests/test_pixelboats_checkpoint.gd"

# Focused optional follow-up: same first enable command after a native voyage
# checkpoint. Original checkpoint fixture and its setup remain unchanged.

func observation(world: Variant) -> Dictionary:
	var driver: Dictionary=world.get_water_driver()
	return {"hash":world.get_physical_state_hash(),
		"water":str(world.get_wave_flow_status().water_quantity),
		"phase":int(driver.phase_ticks),"driver_ticks":int(driver.ticks),
		"last_delta_flux":int(driver.last_delta_flux),
		"applied_flux":int(driver.applied_flux),"settings":driver.settings}

func pair_tick(source: Variant,target: Variant,serial: int) -> bool:
	if not check(publish(source,body_sample(serial),true) and publish(target,body_sample(serial),true),"paired unchanged physical sample accepted"):
		return false
	source.water_driver_before_tick()
	target.water_driver_before_tick()
	return check(source.simulation_tick() and target.simulation_tick(),"paired native semantic tick succeeds")

func probe(label: String,dormant: int,configured_disabled: bool,restart: bool) -> Dictionary:
	var source: Variant=ClassDB.instantiate(&"CyberNativeCellWorld")
	var target: Variant=ClassDB.instantiate(&"CyberNativeCellWorld")
	var setup:=options()
	var token:=prepare(source,setup)
	if not check(token>0 and bridge.commit_liquid_world(source,token),label+" source prepared"):
		return {}
	var command: Dictionary={"enabled":true,"region":Rect2i(416,256,8,96),"period_ticks":96,"amplitude":6.0,"current":0.25}
	if configured_disabled:
		var disabled:=command.duplicate(true)
		disabled.enabled=false
		check(source.set_water_driver(disabled).accepted,label+" explicitly configured disabled driver")
	for tick: int in 24:
		source.water_driver_before_tick()
		if not check(source.simulation_tick(),label+" pre-capture dormant tick"):
			return {}
	var before_capture:=observation(source)
	var captured: Dictionary=source.capture_pixelboats_checkpoint()
	if not check(captured.get("ok",false),label+" actual checkpoint captured"):
		return {}
	var restore:=options()
	restore.workbench_checkpoint=captured.capsule
	token=prepare(target,restore)
	if not check(token>0 and bridge.commit_liquid_world(target,token),label+" actual prepared checkpoint reopened"):
		return {}
	check(publish(target,body_sample(),false),label+" initial restored paused owner adopted")
	var reopened_source:=observation(source)
	var reopened_target:=observation(target)
	check(reopened_source.hash==reopened_target.hash and reopened_source.water==reopened_target.water,label+" exact native reopen and Water")
	for tick: int in dormant:
		if not pair_tick(source,target,100+tick):return {}
	var before_enable_source:=observation(source)
	var before_enable_target:=observation(target)
	check(before_enable_source.hash==before_enable_target.hash and before_enable_source.water==before_enable_target.water,label+" stopped native continuation remains exact")
	if restart:command.restart=true
	var accepted_source: Dictionary=source.set_water_driver(command)
	var accepted_target: Dictionary=target.set_water_driver(command)
	check(accepted_source.accepted and accepted_target.accepted,label+" identical first enable command accepted")
	var enabled_source:=observation(source)
	var enabled_target:=observation(target)
	var continued: Array=[]
	for tick: int in 4:
		if not pair_tick(source,target,200+tick):return {}
		continued.append({"step":tick+1,"source":observation(source),"target":observation(target)})
	return {"label":label,"dormant_ticks_after_reopen":dormant,"configured_disabled":configured_disabled,"restart":restart,
		"capture_tick":captured.capsule.completed_tick,"before_capture":before_capture,
		"reopened_source":reopened_source,"reopened_target":reopened_target,
		"before_enable_source":before_enable_source,"before_enable_target":before_enable_target,
		"same_enable_command":command,"enabled_source":enabled_source,"enabled_target":enabled_target,"continued":continued}

func custody_observation(world: Variant) -> Dictionary:
	return {"native":observation(world),"generation":world.get_liquid_policy_session_generation(),
		"native_mask_reserved":world.workbench_coupling_results().get("native_mask_reserved",-1),
		"flooding":world.get_pixelboat_flooding_state()}

func refusal_controls() -> Dictionary:
	var source: Variant=ClassDB.instantiate(&"CyberNativeCellWorld")
	var target: Variant=ClassDB.instantiate(&"CyberNativeCellWorld")
	var setup:=options()
	var token:=prepare(source,setup)
	if not check(token>0 and bridge.commit_liquid_world(source,token),"refusal source prepared"):return {}
	for tick: int in 16:
		source.water_driver_before_tick()
		check(source.simulation_tick(),"refusal source reaches completed tick")
	var capture: Dictionary=source.capture_pixelboats_checkpoint()
	if not check(capture.get("ok",false),"canonical unconfigured capture succeeds"):return {}
	check(capture.capsule.get("driver_configured",null)==false,"new capsule explicitly marks unconfigured state")
	var restore:=options()
	restore.workbench_checkpoint=capture.capsule
	token=prepare(target,restore)
	if not check(token>0 and bridge.commit_liquid_world(target,token),"canonical false checkpoint restores"):return {}
	check(publish(target,body_sample(),false),"canonical false owner adopts")
	var before:=custody_observation(target)
	var rows: Array=[]
	for defect: String in ["nonbool_string","nonbool_integer","settings","phase","last_tick","ticks","applied_flux","last_delta","last_result"]:
		var bad:=restore.duplicate(true)
		var capsule: Dictionary=bad.workbench_checkpoint
		match defect:
			"nonbool_string":capsule.driver_configured="false"
			"nonbool_integer":capsule.driver_configured=0
			"settings":capsule.water_driver.settings.current=0.25
			"phase":capsule.water_driver.phase_ticks=1
			"last_tick":capsule.driver_last_tick=0
			"ticks":capsule.water_driver.ticks=1
			"applied_flux":capsule.water_driver.applied_flux=1
			"last_delta":capsule.water_driver.last_delta_flux=1
			"last_result":capsule.water_driver.last.changed_faces=1
		var refused:=prepare(target,bad)
		var reason: String=bridge.get_last_error()
		var after:=custody_observation(target)
		var unchanged: bool=after==before
		check(refused==0,"malformed configured-state capsule refused: "+defect)
		check(unchanged,"malformed configured-state refusal retains complete live observation: "+defect)
		check(not reason.is_empty(),"malformed configured-state refusal has a reason: "+defect)
		rows.append({"defect":defect,"token":refused,"unchanged":unchanged,"reason":reason,"before":before,"after":after})
	check(pair_tick(source,target,900),"ordinary continuation after all malformed refusals")
	check(observation(source).hash==observation(target).hash,"refused capsules leave exact next native tick")
	var next_tick: Dictionary={"source":custody_observation(source),"target":custody_observation(target)}
	# Missing marker retains the historical configured interpretation. It cannot
	# recover an unrecorded never-configured distinction from an older capsule.
	var legacy: Variant=ClassDB.instantiate(&"CyberNativeCellWorld")
	var old:=restore.duplicate(true)
	old.workbench_checkpoint.erase("driver_configured")
	token=prepare(legacy,old)
	check(token>0 and bridge.commit_liquid_world(legacy,token),"legacy capsule without marker remains readable")
	check(publish(legacy,body_sample(),false),"legacy owner adopted")
	var legacy_before:=custody_observation(legacy)
	for tick: int in 2:
		legacy.water_driver_before_tick()
		check(legacy.simulation_tick(),"legacy stopped tick succeeds")
	check(legacy.get_water_driver().phase_ticks==2,"missing marker preserves legacy configured phase semantics")
	return {"rows":rows,"next_tick":next_tick,"legacy":{"token":token,"before":legacy_before,"after":custody_observation(legacy)}}

func run() -> void:
	bridge=ClassDB.instantiate(&"CyberDemoBridge")
	checked=Contract.validate(Contract.parse(FileAccess.get_file_as_string(DAM)).definition)
	var records: Array=[]
	records.append(probe("unconfigured_immediate",0,false,false))
	records.append(probe("unconfigured_delayed",7,false,false))
	records.append(probe("configured_disabled_delayed",7,true,false))
	records.append(probe("unconfigured_delayed_restart",7,false,true))
	for row: Dictionary in records:
		if row.is_empty():continue
		check(row.before_enable_source.phase==row.before_enable_target.phase,row.label+" stopped phase preserved")
		check(row.enabled_source.phase==row.enabled_target.phase,row.label+" first enable preserves phase")
		for continued: Dictionary in row.continued:
			check(continued.source.hash==continued.target.hash,row.label+" exact continued native hash")
			check(continued.source.water==continued.target.water,row.label+" exact continued Water quantity")
			check(continued.source.phase==continued.target.phase and continued.source.last_delta_flux==continued.target.last_delta_flux,row.label+" exact continued actuator phase/input")
	var refusals:=refusal_controls()
	print("PIXELBOATS_DRIVER_CHECKPOINT_STATE ",JSON.stringify({"checks":checks,"failures":failures,"records":records,"refusals":refusals,"legacy_missing_marker":"configured semantics retained"}))
	quit(0 if failures.is_empty() else 1)
