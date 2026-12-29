extends "res://tests/test_workbench_paced_relay.gd"

# The normal Relay route changes the active controller and inspector. Neither
# should silently become the authored start on the next Save or Restore.
var original: Dictionary
var start_owner: Dictionary


func _run_relay(quiet: bool, miss: bool, cast: Dictionary) -> bool:
	original = ui.applied.duplicate(true)
	start_owner = identity()
	return await super._run_relay(quiet,miss,cast)


func exercise() -> bool:
	if not await super.exercise(): return false
	if not check(ui.pilot_id()==1 and original.selected==2 and original.actors[0].control.source=="passive",
			"Ferry taken over from passive control"): return false
	ui._name.text = "relay-after"
	if not check(not FileAccess.file_exists(Setup._path(ui._name.text)),"Unused save name"): return false
	if not check(ui.save_setup(),"Save after course · "+ui.message): return false
	var saved: Dictionary = Setup.read_named("relay-after")
	if not check(saved.has("setup"),"Read saved setup"): return false
	check(saved.setup==original,"Saved recipe matches the authored one")
	evidence.append({"saved":saved.setup.selected,"ferry":saved.setup.actors[0].control,"live":ui.pilot_id()})
	check(ui.pilot_id()==1 and ui.applied.actors[0].control.source=="human","Saving did not change the live controller")
	if not check(ui.restore_start(),"Ordinary Restore start") or not await until(func() -> bool:
			return paused_publication() and identity().generation!=start_owner.generation,"Restored Relay"): return false
	evidence.append({"pilot":ui.pilot_id(),"selected":ui.selected_id(),"ferry":ui.applied.actors[0].control,
		"progress":ui.route.progress,"native":native_tick(),"physical":physical_tick()})
	check(ui.route.receipts.is_empty() and ui.route.progress==0 and physical_tick()==0 and native_tick()==0,
		"No running state or course credit")
	check(ui.pilot_id()==2 and ui.selected_id()==2,"Scout owns the restored start")
	check(ui.applied==original,"Original controls and edits restored")
	# A deliberate reassignment of the borrowed ferry is an edit to keep.
	if not check(ui.pilot_instance(1),"Retake the restored ferry"): return false
	var explicit: Dictionary = ui.applied.actors[0].control.duplicate(true)
	if not check(ui.set_actor_control(1,explicit),"Assign a human explicitly"): return false
	check(ui.authored_start().actors[0].control==explicit,"An explicit controller survives")
	return failures.is_empty()
