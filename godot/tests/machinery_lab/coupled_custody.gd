extends SceneTree

# Actual evolving native World, production Rapier, and physical continuation.
# Only initial terrain is authored; subsequent motion uses powered actuators.
const Runtime = preload("res://scripts/machinery_lab/machinery_runtime.gd")
const Persistence = preload("res://scripts/pixeltanks/pixeltanks_persistence.gd")
const Equipment = preload("res://scripts/pixeltanks/pixeltanks_equipment.gd")
var checks: int = 0
var failures: Array[String] = []
var data: Dictionary = {}
var actual_ticks: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error(label)


func _step(runtime: Node, input: Dictionary) -> bool:
	var before: int = runtime.tick
	runtime.step(input,true)
	actual_ticks += runtime.tick-before
	return not runtime.failed and runtime.tick==before+1


func _sand(runtime: Node) -> int:
	var snapshot: Dictionary = runtime.world.mechanical_terrain_snapshot(Vector2i.ZERO,Vector2i(512,512))
	return PackedByteArray(snapshot.get("cells",PackedByteArray())).count(2)


func _native_cargo(runtime: Node) -> int:
	var state: Dictionary = runtime.world.mechanical_cargo_state()
	for bank: Dictionary in state.get("buckets",[]):
		if int(bank.get("bucket_id",-1))==1:
			return int(bank.get("remaining",-1))
	return -1


func _mouth(runtime: Node) -> Vector2:
	var bucket: RigidBody2D = runtime.equipment.bodies()[runtime.equipment._bucket_index]
	return Equipment._pose(bucket)*Vector2(3.0,5.0)


func _target_command(runtime: Node, target: Vector3) -> Vector3:
	var observation: Dictionary = runtime.equipment.refresh_observation()
	var result := Vector3.ZERO
	for index: int in range(mini(3,observation.actuators.size())):
		var current: float = float(observation.actuators[index].target)
		result[index] = clampf((target[index]-current)/(1.2/60.0),-0.3,0.3)
	return result


func _run() -> void:
	var start: int = Time.get_ticks_usec()
	var runtime := Runtime.new()
	root.add_child(runtime)
	_check(runtime.configure({"vehicle":"excavator","architecture":"sampled",
		"environment":"articulation","extent":Vector2i(512,512),"workers":1}),"real excavator runtime admitted")
	if not runtime.active():
		runtime.free()
		_finish(start)
		return
	var healthy: bool = true
	for tick: int in range(240):
		if not _step(runtime,{"outriggers":tick==120,"brake":true}):
			healthy = false
			break
	_check(healthy,"coupled chassis and supports settle: "+runtime.last_error)
	if healthy:
		var initial_mouth: Vector2 = _mouth(runtime)
		_check(runtime.paint(Vector2i(initial_mouth+Vector2(0.0,2.0)),2,6),"native cutting bank authored")
		var initial_sand: int = _sand(runtime)
		for tick: int in range(60):
			if not _step(runtime,{"tool":true,"brake":true}):
				healthy = false
				break
		var collected: int = _native_cargo(runtime)
		_check(healthy and collected>0,"actual bucket collects native powder")
		_check(bool(runtime.equipment.refresh_observation().excavation.accounting_verified),"collection receipt audited before the next native and rigid step")
		_check(_sand(runtime)+collected==initial_sand,"capture conserves complete native terrain plus cargo")
		_check(int(runtime.equipment.refresh_observation().bucket_cells)==collected,"equipment receipt agrees with native custody")
		_check(not runtime.equipment.can_retire(),"retirement refuses actual native cargo custody")
		runtime.set_paused(true)
		var saved: Dictionary = Persistence.save(runtime,"user://machinery-tests/coupled-custody.pxt")
		var reopened: Dictionary = Persistence.restore(runtime,"user://machinery-tests/coupled-custody.pxt") if saved.get("ok",false) else {}
		_check(bool(saved.get("ok",false)) and bool(reopened.get("ok",false)),"loaded physical continuation reopens")
		healthy = healthy and bool(reopened.get("ok",false))
		var checkpoint: Dictionary = {"initial_mouth":initial_mouth,"initial_sand":initial_sand,
			"collected":collected,"after_reopen_cargo":_native_cargo(runtime)}
		if healthy:
			var goal := Vector3(-1.35,1.50,-0.80)
			for tick: int in range(240):
				if not _step(runtime,{"brake":true,"equipment_axis":_target_command(runtime,goal)}):
					healthy = false
					break
			var raised_mouth: Vector2 = _mouth(runtime)
			checkpoint["raised_mouth"] = raised_mouth
			checkpoint["raised_equipment"] = runtime.equipment.refresh_observation()
			_check(healthy and raised_mouth.y<initial_mouth.y-10.0,"powered joints lift loaded mouth into clear air")
			var unload_ticks: int = 0
			for tick: int in range(360):
				if not _step(runtime,{"brake":true,"dump":true,"equipment_axis":_target_command(runtime,goal)}):
					healthy = false
					break
				unload_ticks += 1
				if _native_cargo(runtime)==0: break
			checkpoint["unload_ticks"] = unload_ticks
			checkpoint["final_cargo"] = _native_cargo(runtime)
			checkpoint["final_sand"] = _sand(runtime)
			checkpoint["final_equipment"] = runtime.equipment.refresh_observation()
			_check(healthy,"native and Rapier steps remain accepted: "+runtime.last_error)
			_check(_native_cargo(runtime)==0,"every collected grain returns to the evolving native World")
			_check(int(runtime.equipment.refresh_observation().bucket_cells)==0,"equipment retires every deposited cargo cell")
			_check(is_zero_approx(float(runtime.equipment.refresh_observation().bucket_mass_estimate)),"deposited cargo no longer contributes bucket mass")
			_check(runtime.equipment.can_retire(),"empty unhooked machine may retire after complete native deposition")
			_check(_sand(runtime)==initial_sand,"complete collect/lift/unload conserves native Sand")
			_check(int(runtime.world.get_tick_index())==runtime.tick,"native and mechanical clocks agree after continuation")
			var custody: Dictionary = runtime.equipment.refresh_observation().excavation
			_check(bool(custody.accounting_verified) and int(custody.accounting_difference)==0,"reconstructed observer proves initial-carried plus removed equals deposited plus carried")
			_check(int(custody.initial_carried)==collected and int(custody.deposited)==collected,"fresh observer explicitly accounts for imported cargo and complete deposition")
		data = checkpoint
	runtime.close()
	runtime.free()
	await process_frame
	_finish(start)


func _finish(start: int) -> void:
	var encoded: String = JSON.stringify({"suite":"machinery-coupled-custody-v1",
		"checks":checks,"failures":failures,"data":data,"actual_native_rapier_ticks":actual_ticks,
		"wall_ms":(Time.get_ticks_usec()-start)/1000.0,"godot":Engine.get_version_info().string,
		"owner_physically_qualified":false})
	print("MACHINERY_COUPLED_CUSTODY "+encoded)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--pixeltanks-output="):
			var output := FileAccess.open(argument.trim_prefix("--pixeltanks-output="),FileAccess.WRITE)
			if output != null: output.store_string(encoded+"\n")
	quit(0 if failures.is_empty() else 1)
