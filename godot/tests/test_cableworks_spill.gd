extends "res://tests/test_cableworks_play.gd"

# -- --map=flooded-foundry --lighting --desk --pilot-by-instance
# A side breach avoids the intact bottom plug. All changes come from the
# piloted Seed Pod mount. Read Water occupancy, not a proxy for volume.
const HEADER := Rect2i(16,195,100,71)
const QUAY := Rect2i(128,245,68,45)
const SILL := Rect2i(90,266,16,8)
const LAUNCH := 23
const FINAL_TURN := 225
var initial_header := 0
var final_header := -1
var final_plug := PackedInt32Array()
var wet_peak := 0
var bore := 0
var climbing := false
var dual := false
var x0 := 0.0
var pilot_drift := 0.0

func _initialize() -> void:
	ProjectSettings.set_setting("cybersand/native_worker_threads",6)
	run.call_deferred()

func wet(box: Rect2i) -> int:
	var world: Object = controller.material._world
	var count := 0
	for y in range(box.position.y,box.end.y):
		for x in range(box.position.x,box.end.x):
			if world.stored_material_at(x,y) == 3: count += 1
	return count

func plug() -> PackedInt32Array:
	var world: Object = controller.material._world
	var result := PackedInt32Array()
	for y in range(SILL.position.y,SILL.end.y):
		for x in range(SILL.position.x,SILL.end.x):
			result.append(world.stored_material_at(x,y))
	return result

func exercise() -> void:
	if not check(cargo != null and rig.centre().distance_to(Vector2(164,276)) < 2.0, "Foundry pilot"): return
	bench._select_camera_mode(0)
	bench._set_view(Vector2(8,156),Vector2i(272,158))
	bench.cableworks.refresh()
	for cycle in 3: bench.cableworks._tools.pressed.emit()
	initial_header = wet(HEADER)
	var original := plug()
	check(initial_header > 6500 and wet(QUAY) == 0,"full header, dry quay")
	check(bench.cableworks.tool == 3,"Tunnel Drone selected")
	controller.turn_finished.connect(steer)
	if host.paused: bench.toggle_pause()
	await until(func() -> bool: return turn >= FINAL_TURN or not controller.active(),"breach the pier",70000)
	controller.turn_finished.disconnect(steer)
	if not check(controller.active() and controller.fault.is_empty(),"live owner "+controller.fault): return
	if not check(final_header > 0 and final_plug.size() == SILL.get_area(),"complete spill readback"): return
	var drained := initial_header-final_header
	print("SPILL result ",FINAL_TURN," cuts ",cargo.history," stock ",cargo.stock," bore ",bore," pilot drift ",pilot_drift," header loss ",drained," quay peak ",wet_peak," climbing ",climbing," pending at frame ",controller.material.pending())
	check(dual and pilot_drift < 4,"pilot stayed on the line while steering left")
	check(bore > 0 and not cargo.drone and cargo.stock[3] == 2,"one manual drone and return")
	check(cargo.history.size() == 4 and cargo.history.all(func(hit): return hit.ok and hit.count > 0) \
		and cargo.history[0].radius == 4 and cargo.history[-1].radius == 10 \
		and cargo.history[0].at.x-cargo.history[-1].at.x >= 10,"three notches let the pilot bore through the pier")
	check(original.has(119) and final_plug == original,"sluice sill left intact")
	check(drained > 300 and wet_peak > 75,"Water crosses the newly opened side wall")
	check(climbing,"pilot took up the line above the spill")

func steer() -> void:
	turn += 1
	# The next physics tick can lend the World back to the worker before
	# process_frame resumes exercise(). Read both witnesses on this turn.
	if turn == FINAL_TURN and controller.material._boundary():
		final_header = wet(HEADER)
		final_plug = plug()
	host._actor_input_rearm = false
	var move := Vector2.ZERO
	var fire := turn == LAUNCH
	if fire: x0 = rig.centre().x
	if cargo.drone:
		var pos: Vector2 = cargo.shots[0].at
		dual = dual or rig.rope_attached
		pilot_drift = maxf(pilot_drift,absf(rig.centre().x-x0))
		# Fly up first, then turn west into the narrow pier. Stay on the
		# controls until the nose reaches the wet side of the pier.
		move = Vector2.UP if pos.y > 260 else Vector2.LEFT
		if pos.x <= 118 and bore == 0:
			bore = turn
			fire = true
			capture("spill-bore")
	var take_up := bore > 0 and turn > bore and turn <= bore+39
	host.command = {"primary":turn>=15,"aim":Vector2.UP,"cw_tool":3,"tool":fire,"move":move,"reel":1.0 if take_up else 0.0}
	if bore > 0 and not cargo.drone and rig.rope_attached and rig.centre().y < 255: climbing = true
	if turn in [16,74] or (bore>0 and turn-bore in [15,35,60,85]):
		var wet_now := wet(QUAY)
		wet_peak = maxi(wet_now,wet_peak)
		print("SPILL ",turn," ",rig.centre()," hook ",rig.rope_attached," quay ",wet_now," ",cargo.message)
		if turn in [16,74] or turn-bore in [35,85]: capture("spill-%03d" % turn)
