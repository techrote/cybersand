extends SceneTree

# Combined raycast + native soil + machinery witness derived from the donor's
# coupled_custody test. No synthetic contacts, direct collect/release calls,
# additional physics step or post-admission body teleports.
const Runtime = preload("res://scripts/machinery_lab/machinery_runtime.gd")
const Persistence = preload("res://scripts/pixeltanks/pixeltanks_persistence.gd")
const Equipment = preload("res://scripts/pixeltanks/pixeltanks_equipment.gd")
var checks: int = 0
var failures: Array[String] = []
var data: Dictionary = {}
var actual_ticks: int = 0
var projected_ticks: int = 0
var relocated: int = 0
var maximum_examined: int = 0
var maximum_stations: int = 0
var max_history: int = 0
var incomplete_ticks: int = 0
var saw_signed_slip: bool = false
var recovery_ticks: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error(label)


func _step(runtime: Node, input: Dictionary) -> bool:
	var before: int = runtime.tick
	var observation: Dictionary = runtime.step(input,true)
	actual_ticks += runtime.tick-before
	if runtime.failed or runtime.tick != before+1: return false
	var receipt: Dictionary = observation.material.get("terramechanics",{})
	if not bool(receipt.get("ok",false)) or int(receipt.get("tick",-1)) != before:
		_check(false,"missing exact tick native terrain receipt")
		return false
	var count: int = int(receipt.projected_contacts)
	var removed: int = int(receipt.removed_cells)
	var examined: int = int(receipt.examined_cells)
	if count > int(runtime.config.definition.wheel_count) or count < 0 or removed < 0 or removed > 48 or examined > 24576 or int(receipt.lost_cells) != 0 or removed != int(receipt.deposited_cells):
		_check(false,"paired conservation/work budget refused")
		return false
	if not _valid_recovery(receipt):
		_check(false,"localized recovery touched loaded ground or lost its move witness")
		return false
	if bool(receipt.recovery_applied): recovery_ticks += 1
	if count > 0: projected_ticks += 1
	if not bool(receipt.metrics_complete): incomplete_ticks += 1
	for row: Dictionary in receipt.contacts:
		if int(row.slip_q8) != 0: saw_signed_slip = true
	maximum_examined = maxi(maximum_examined,examined)
	maximum_stations = maxi(maximum_stations,count)
	max_history = maxi(max_history,int(receipt.history_count))
	relocated += removed
	return true


func _valid_recovery(receipt: Dictionary) -> bool:
	# Global deferral has been replaced by local exclusion. Inspect actual move
	# endpoints independently rather than trusting the summary violation count.
	if not receipt.has("recovery_moves") or not receipt.has("recovery_protected_regions"): return false
	var moves: PackedInt32Array = receipt.recovery_moves
	var regions: PackedInt32Array = receipt.recovery_protected_regions
	if moves.size()%5!=0 or regions.size()%4!=0: return false
	if moves.size()/5!=int(receipt.get("recovery_moved_cells",-1)): return false
	if int(receipt.get("recovery_protection_violations",-1))!=0: return false
	if not bool(receipt.get("tools_idle",false)) and not moves.is_empty(): return false
	for i: int in range(0,moves.size(),5):
		var source := Vector2i(moves[i],moves[i+1])
		var destination := Vector2i(moves[i+2],moves[i+3])
		if source==destination: return false
		for j: int in range(0,regions.size(),4):
			var protected := Rect2i(regions[j],regions[j+1],regions[j+2],regions[j+3])
			if protected.has_point(source) or protected.has_point(destination): return false
	return true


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
	_check(runtime.configure({"vehicle":"excavator","architecture":"raycast_virtual",
		"environment":"mechanogenesis","extent":Vector2i(512,512),"workers":1}),"real excavator runtime admitted")
	if not runtime.active():
		runtime.free()
		_finish(start)
		return
	var initial_bed: int = _sand(runtime)
	var healthy: bool = true
	for tick: int in range(120):
		if not _step(runtime,{"brake":true}):
			healthy = false
			break
	_check(healthy,"coupled chassis and supports settle: "+runtime.last_error)
	if healthy:
		var drive_start: Vector2 = runtime.observation().position
		for tick: int in range(90):
			if not _step(runtime,{"drive":0.65}):
				healthy = false
				break
		var drive_end: Vector2 = runtime.observation().position
		_check(healthy and drive_end.x > drive_start.x+1.0,"finite virtual traction produces actual forward movement")
		_check(projected_ticks>0 and max_history>0 and saw_signed_slip,"runtime rays generate paired native soil history and signed slip")
		_check(relocated>0,"native soil model actually relocates grains")
		_check(_sand(runtime)==initial_bed,"coupled track deformation conserves initial bed")
		# Stop and brace the actual excavator before cutting. A fully loaded
		# boom on the unbraced, pitched chassis is a retained unstable case;
		# support deployment is an operator action, not a pose correction.
		for tick: int in range(120 if healthy else 0):
			if not _step(runtime,{"brake":true,"outriggers":tick==0}):
				healthy = false
				break
		_check(bool(runtime.equipment.refresh_observation().outriggers_deployed),"physical supports deployed before native excavation")
	if healthy:
		var initial_mouth: Vector2 = _mouth(runtime)
		# Author a small cutting face at the actual settled tool, as in the
		# donor custody witness. From here, only the powered tool changes cargo.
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
		runtime.set_paused(true)
		var snapshot: Dictionary = runtime.capture_state()
		_check(bool(snapshot.get("ok",false)) and not PackedByteArray(snapshot.get("terramechanics",PackedByteArray())).is_empty(),"native soil companion captured")
		if bool(snapshot.get("ok",false)):
			var broken: Dictionary = snapshot.duplicate(true)
			var corrupted: PackedByteArray = broken.terramechanics
			if not corrupted.is_empty():
				corrupted[corrupted.size()-1] ^= 1
				broken["terramechanics"] = corrupted
				var prior_world: Object = runtime.world
				_check(not runtime.restore_state(broken) and runtime.world==prior_world,"wrong soil companion retains running World")
		var saved: Dictionary = Persistence.save(runtime,"user://machinery-tests/mechanogenesis.pxt")
		var reopened: Dictionary = Persistence.restore(runtime,"user://machinery-tests/mechanogenesis.pxt") if saved.get("ok",false) else {}
		_check(bool(saved.get("ok",false)) and bool(reopened.get("ok",false)),
			"loaded physical continuation reopens: "+str(saved.get("reason",reopened.get("reason","admitted"))))
		healthy = healthy and bool(reopened.get("ok",false))
		if healthy:
			var reopened_state: Dictionary = runtime.capture_state()
			_check(reopened_state.get("terramechanics") == snapshot.get("terramechanics"),"exact native soil companion survives reconstructed World")
			_check(bool(runtime.equipment.refresh_observation().outriggers_deployed),"physical support deployment survives loaded continuation")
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
	var encoded: String = JSON.stringify({"suite":"pixeltanks-mechanogenesis-v1",
		"checks":checks,"failures":failures,"data":data,"actual_native_rapier_ticks":actual_ticks,
		"projected_ticks":projected_ticks,"track_relocated":relocated,"maximum_stations":maximum_stations,
		"maximum_examined":maximum_examined,"max_history":max_history,"incomplete_ticks":incomplete_ticks,
		"saw_signed_slip":saw_signed_slip,"recovery_ticks":recovery_ticks,
		"wall_ms":(Time.get_ticks_usec()-start)/1000.0,"godot":Engine.get_version_info().string,
		"owner_physically_qualified":false})
	print("PIXELTANKS_MECHANOGENESIS "+encoded)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--pixeltanks-output="):
			var output := FileAccess.open(argument.trim_prefix("--pixeltanks-output="),FileAccess.WRITE)
			if output != null: output.store_string(encoded+"\n")
	quit(0 if failures.is_empty() else 1)
