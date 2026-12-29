extends "res://tests/test_cableworks_play.gd"

# -- --map=flooded-foundry --lighting
# The ordinary pilot fires Split Charge across the water. Only the separate
# pump and header cuts use the Workbench blast brush. Optional stills use
# CYBERSAND_CUMULATIVE_CAPTURE. Counts are Water-occupied cells, not volume.
const HEADER := Rect2i(16,195,100,71)
const TRAY := Rect2i(490,320,136,90)
var crossing := Vector2i(-1,-1)
var seated := false
var ram_fell := false
var head_start := 0
var tray_start := 0

func _initialize() -> void:
	ProjectSettings.set_setting("cybersand/native_worker_threads",6)
	run.call_deferred()

func water(box: Rect2i) -> int:
	var world: Object = controller.material._world
	var count := 0
	for y in range(box.position.y,box.end.y):
		for x in range(box.position.x,box.end.x):
			if int(world.stored_material_at(x,y)) == 3: count += 1
	return count

func exercise() -> void:
	if not check(cargo != null and rig.centre().distance_to(Vector2(164,276)) < 2.0, "Foundry launch and pilot"): return
	bench._select_camera_mode(0)
	bench._set_view(Vector2(16,163),Vector2i(346,218))
	bench.cableworks.refresh()
	for cycle in 2: bench.cableworks._tools.pressed.emit()
	var radii: Array[Node] = bench.breakable.find_children("*","SpinBox",true,false)
	if not check(radii.size() == 1, "Breakable blast radius control"): return
	radii[0].value = 8
	if not check(bench.breakable.radius == 8 and bench.cableworks.tool == 2, "eight-cell blast and Split Charge selected"): return
	check(host.latest_snapshot.native_worker_request == 6, "six native workers requested")
	head_start = water(HEADER)
	tray_start = water(TRAY)
	check(head_start > 6000 and tray_start == 0, "full header above a dry receiving tray")
	print("FOUNDRY workers ",host.latest_snapshot.native_worker_request," header ",head_start," tray ",tray_start)
	controller.turn_finished.connect(pilot)
	if host.paused: bench.toggle_pause()
	await until(func() -> bool: return turn >= 245 or not controller.active(), "crossing, sluice and ram",120000)
	controller.turn_finished.disconnect(pilot)
	if not check(controller.active() and controller.fault.is_empty(),"live owner "+controller.fault): return
	check(cargo.stock[2] == 5 and cargo.history.any(func(entry): return entry.ok and entry.at.distance_to(Vector2i(244,214)) <= 9), "one Split Charge severed the upper neck")
	check(seated, "the same casting dropped across both seats")
	check(ram_fell, "the piston reached the bottom of its cylinder")
	print("FOUNDRY result ",turn," impacts ",cargo.history," stock ",cargo.stock," bridge ",seated," ram ",ram_fell)

func pilot() -> void:
	turn += 1
	# Account for the carrier arc. The straight pointer-to-collar line
	# intercepts the underside of the wide casting before reaching the pin.
	host.command = {"cw_tool":bench.cableworks.tool,"aim":Vector2(1,-1.63).normalized(),"tool":turn == 22}
	if turn == 23: print("FOUNDRY launch ",rig.centre()," ",cargo.shots)
	if turn == 98:
		check(bench.breakable.blast(Vector2i(90,270)), "open the western sluice")
	if turn == 132:
		bench._set_view(Vector2(154,160),Vector2i(483,278))
	if turn == 144:
		check(bench.breakable.blast(Vector2i(435,209)), "release the separate ram")
	var still := turn in [12,53,98,125,146,194,235]
	if not still and (turn < 100 or turn % 6 != 0): return
	var bodies: Array[Dictionary] = controller.material.presentation_bodies()
	for body: Dictionary in bodies:
		if body.width == 98 and body.height == 40 and absf(body.position.x-195.0) < 4.0:
			var key := Vector2i(body.id,body.generation)
			var bottom: float = body.position.y + body.height - 1
			if bottom < 270: crossing = key
			if turn >= 220 and key == crossing and absf(bottom-290.0) < 3.0 and absf(body.rotation) < 0.05:
				seated = true
		if body.width == 58 and absf(body.position.x-406.0) < 6 and body.position.y > 330:
			ram_fell = true
	if still:
		print("FOUNDRY ",turn," ",bodies.map(func(b): return [b.id,b.position,b.width,b.height,b.rotation]).slice(0,4))
		capture("foundry-%03d" % turn)
	if turn == 240:
		var head := water(HEADER)
		var tray := water(TRAY)
		print("FOUNDRY wet cells ",turn," header ",head," tray ",tray)
		check(head < head_start - 1000 and tray > tray_start + 500, "the sluice drains and the ram fills the dry tray")
