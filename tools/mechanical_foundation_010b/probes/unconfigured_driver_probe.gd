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

func run() -> void:
	bridge=ClassDB.instantiate(&"CyberDemoBridge")
	checked=Contract.validate(Contract.parse(FileAccess.get_file_as_string(DAM)).definition)
	var records: Array=[]
	records.append(probe("unconfigured_immediate",0,false,false))
	records.append(probe("unconfigured_delayed",7,false,false))
	records.append(probe("configured_disabled_delayed",7,true,false))
	records.append(probe("unconfigured_delayed_restart",7,false,true))
	print("UNCONFIGURED_BOAT_DRIVER_PROBE ",JSON.stringify({"checks":checks,"failures":failures,"records":records}))
	quit(0 if failures.is_empty() else 1)
