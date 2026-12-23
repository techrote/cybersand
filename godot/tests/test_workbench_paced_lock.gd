extends "res://tests/test_workbench_lockflight.gd"

# Inherit the real cut, helm, throttle, pilot switches and Restore; the
# ordinary screenshot suite is separate so there is no readback during play.
var meter := preload("res://tests/workbench_pace_meter.gd").new()
var intervals := 0

func _advance(count: int) -> bool:
	if intervals==0 and not await meter.start(host,bench,"lockflight"): return false
	meter.mark("settling" if intervals==0 else "breach")
	intervals += 1
	var ok := await super._advance(count)
	meter.mark("paused")
	return ok

func _take(label: String) -> Dictionary:
	if label in ["docked","crossing","airborne"]: meter.mark("paused")
	var row := super._take(label)
	if label == "start":
		for arg: String in OS.get_cmdline_user_args():
			if arg.begins_with("--yard-workers="):
				check(host.latest_snapshot.native_worker_request==int(arg.get_slice("=",1)),
					"Requested native pool on the leased World")
	if label == "before power": meter.mark("transit")
	return row

func _depart(id: int, button: Key, label: String, stage: int) -> bool:
	meter.mark(label)
	return await super._depart(id,button,label,stage)

func _cross() -> bool:
	if "--intact-control" in OS.get_cmdline_user_args():
		return await _intact_control()
	var result := await super._cross()
	if meter.tree != null and not meter.info.is_empty(): meter.stop()
	return result

# Same paused document, actors and camera as the intact control. Never use an
# ordinary (unleased) turn to score the destruction route.
func _intact_control() -> bool:
	for n: int in 5: await process_frame
	bench.workspace_layout.open_scene(true)
	drive = bench.scene_composer.live
	if "--share" in OS.get_cmdline_user_args():
		drive.share.pressed.emit()
		controller = host.workbench_mechanics
		if not await until(func() -> bool: return controller.active(),"Share Structures"): return false
	bench.set_camera(0)
	bench._set_view(Vector2(Canal.VIEW.position),Canal.VIEW.size)
	if not await meter.start(host,bench,"lockflight"): return false
	var first: int = host.physical_actor_session.tick
	meter.mark("intact")
	if not bench.toggle_pause(): return false
	var ok := await until(func() -> bool: return host.physical_actor_session.tick>=first+300 or host.paused,"300 uncommanded steps")
	if not host.paused: bench.toggle_pause()
	meter.stop()
	return check(ok and host.physical_actor_session.tick>=first+300 and bench.route.progress==1,
		"Same loaded crew, uncut timber and no player throttle")
