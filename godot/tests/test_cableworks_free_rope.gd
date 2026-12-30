extends "res://tests/test_cableworks_play.gd"

# Compare a single late catch under two real handling banks. There is no
# emergency hold in the level, and no forced pose, handover or velocity.
# -- --map=cableworks [--physical]
const Handling = preload("res://scripts/cableworks_settings.gd")
const RAIL := Vector2(178.5,158)
var physical := "--physical" in OS.get_cmdline_user_args()
var settings: Dictionary
var left_deck := false
var start_turn := 0
var caught := false
var missed := false
var peak_y := 0.0
var reversed := false
var rehooked := false
var release_turn := 0

func exercise() -> void:
	if not check(rig.rig_id == &"cw_pure", "Pure Rope start"): return
	settings = Handling.preset("cw_pure", "Physical" if physical else "Free")
	if physical: bench.cableworks.swap_banks()
	controller.turn_finished.connect(late_catch)
	if host.paused: bench.toggle_pause()
	await until(func() -> bool: return turn >= 194 or not controller.active(), "late catch",45000)
	controller.turn_finished.disconnect(late_catch)
	check(controller.active(),controller.fault)
	check(start_turn > 0, "fall past the old 96-cell horizon")
	if physical:
		check(missed and not caught and peak_y > 270, "unassisted reference misses and drops to the wet deck")
	else:
		check(caught and peak_y < 270, "Free catches the exposed rail beyond 96")
		check(reversed and released and rehooked, "A/D reversal, release and fresh rehook while moving")
	print("FREE_FALL physical=",physical," cast=",start_turn," peak=",peak_y," release=",release_turn," rehook=",rehooked)

func late_catch() -> void:
	turn += 1
	var view: Dictionary = rig.observation()
	var p: Vector2 = view.centre
	if not left_deck and not view.grounded and p.y >= 227 and p.x > 169: left_deck = true
	if left_deck and start_turn == 0 and p.y - RAIL.y > 96.0:
		start_turn = turn
		check(view.velocity.y > 60 and not view.grounded,"committed fall")
		print("FREE_CAST ",turn," ",p," ",view.velocity)
	var move := Vector2.ZERO if left_deck else Vector2.RIGHT
	var key := start_turn > 0
	if key:
		if not released: peak_y = maxf(peak_y,p.y)
		if view.cable.event == "miss": missed = true
		if not caught and view.rope_attached and view.tension > 0:
			caught = true
			check(view.anchor.distance_to(RAIL) < 1.0, "caught intended point")
			capture("free-catch")
		if caught and not released:
			move = Vector2.LEFT
			if view.velocity.x < -28.0:
				reversed = true
				release_turn = turn
				released = true
				key = false
				move = Vector2.ZERO
				print("FREE_RELEASE ",turn," ",p," ",view.velocity)
		if released and not rehooked:
			if turn == release_turn + 1:
				check(not view.rope_attached and view.cable.pull == Vector2.ZERO,"clean release")
			if turn == release_turn + 2:
				check(view.rope_attached and view.anchor.distance_to(Vector2(134,158)) < 1.0,
					"next-tick rehook reached the new point")
				rehooked = true
				print("FREE_REHOOK ",turn," ",view.anchor," ",view.velocity)
				capture("free-transfer")
	var target := Vector2(134,158) if released else RAIL
	host.command = {"aim":p.direction_to(target),"move":move,"primary":key,
		"reel":1.0 if key and not released else 0.0,"cw_tuning":settings}
