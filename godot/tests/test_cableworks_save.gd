extends "res://tests/test_cableworks_play.gd"

# -- --map=cableworks --lighting
# Walk off the apprentice deck, build a hold on the way down, then hook
# the extension when the original rail has fallen outside casting range.
const FACE := Vector2(178.5,158)
const TIP := Vector2(178.5,181.5)
var fired := false
var cast := false
var caught := false
var lowest_y := 0.0
var returning := false
var standing := 0
var frames := 0
var film := ""

func _initialize() -> void:
	ProjectSettings.set_setting("cybersand/native_worker_threads",6)
	run.call_deferred()

func exercise() -> void:
	if not check(cargo != null and rig.rig_id == &"cw_pure", "Pure Rope start"): return
	bench._select_camera_mode(0)
	bench._set_view(Vector2(65,115),Vector2i(224,189))
	bench.cableworks.swap_banks()
	bench.cableworks.refresh()
	for cycle in 4: bench.cableworks._tools.pressed.emit()
	if not check(controller.material.inspect(Vector2i(TIP)).get("material") == 0, "no authored hold at the tip"): return
	if "--film" in OS.get_cmdline_user_args():
		film = OS.get_environment("CYBERSAND_CUMULATIVE_CAPTURE")
		if not film.is_empty(): RenderingServer.frame_post_draw.connect(photo)
	controller.turn_finished.connect(rescue)
	if host.paused: bench.toggle_pause()
	await until(func() -> bool: return standing >= 8 or turn >= 275 or not controller.active(), "brace and return",90000)
	controller.turn_finished.disconnect(rescue)
	if not film.is_empty(): RenderingServer.frame_post_draw.disconnect(photo)
	if not check(controller.active() and controller.fault.is_empty(),"live owner "+controller.fault): return
	check(fired and cargo.stock[4] == 9 and cargo.history.size() == 1 and cargo.history[0].ok and cargo.history[0].count == 72, "placed one airborne 24 by 3 brace")
	check(caught and lowest_y < 270 and returning, "caught the extension and arrested the fall above the wet deck")
	check(standing >= 8, "released and stood back on the apprentice deck")
	print("SAVE result ",turn," ",cargo.history," low ",lowest_y," home ",rig.centre())

func photo() -> void:
	if turn < 42 or frames >= 250: return
	frames += 1
	root.get_texture().get_image().save_png(film.path_join("brace-%04d.png" % frames))

func rescue() -> void:
	turn += 1
	var view: Dictionary = rig.observation()
	var p: Vector2 = view.centre
	var fire: bool = not fired and not view.grounded and p.y >= 227 and p.x > 169
	if fire:
		fired = true
		print("SAVE fire ",turn," ",p)
	if fired and not cast and p.y - FACE.y > rig.MAX_ROPE_LENGTH:
		cast = true
		check(not view.grounded and view.velocity.y > 0 and controller.material.inspect(Vector2i(TIP)).get("material") == 62,
			"falling below rail range with new steel in reach")
		print("SAVE cast ",turn," ",p," ",view.velocity)
	if cast:
		lowest_y = maxf(lowest_y,p.y)
		if not caught and view.rope_attached and view.tension > 0 and not view.cable.moving and view.anchor.distance_to(TIP) < 2:
			caught = true
			print("SAVE caught ",turn," ",p," ",view.anchor," tension ",view.tension)
			capture("save-catch")
	# The lip catches the shoes if we pump left too soon. Take up the line
	# vertically, then swing past the lip and coast back onto the deck.
	if caught and p.y < 225: returning = true
	if returning and not released and p.y < 216 and view.velocity.x < -40:
		released = true
		print("SAVE release ",turn," ",p," ",view.velocity)
		capture("save-return")
	if released:
		standing = standing + 1 if view.grounded and not view.rope_attached and p.x < 164 and absf(p.y-223) < 4 else 0
	var move := Vector2.ZERO
	if not fired: move = Vector2.RIGHT
	elif returning and not released: move = Vector2.LEFT
	# This witness challenges the original 96-cell reach. Free can now
	# catch the upper rail without spending a brace at this altitude.
	host.command = {"cw_tuning":preload("res://scripts/cableworks_settings.gd").preset("cw_pure","Physical"), "cw_tool":bench.cableworks.tool,"aim":p.direction_to(TIP if cast else FACE),"move":move,
		"tool":fire,"primary":cast and not released,"reel":1.0 if cast and not released else 0.0}
