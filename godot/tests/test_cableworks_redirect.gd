extends "res://tests/test_cableworks_play.gd"

# Same late release, one optional left burst. The controls use the real
# pilot lease and preset resolver. Neither the pose nor the map is edited.
# -- --map=cableworks --ride=cw_sidejet [--coast | --overdrive]
const Handling = preload("res://scripts/cableworks_settings.gd")
const LAUNCH := Vector2(165,158)
const DROP := 23
const TAP := DROP + 4
var coast := "--coast" in OS.get_cmdline_user_args()
var bank := "Overdrive" if "--overdrive" in OS.get_cmdline_user_args() else "Jet only"
var settings: Dictionary
var before := Vector2.ZERO
var after := Vector2.ZERO
var reserve := 0.0
var planted := 0

func exercise() -> void:
	if not check(rig.rig_id == &"cw_sidejet", "Sidejet launch"): return
	settings = Handling.preset("cw_sidejet",bank)
	bench.cableworks.tuning.cw_sidejet = settings
	controller.turn_finished.connect(redirect)
	if host.paused: bench.toggle_pause()
	await until(func() -> bool: return turn >= 145 or planted >= 8 or not controller.active(),"redirect",45000)
	controller.turn_finished.disconnect(redirect)
	check(controller.active(),controller.fault)
	check(planted >= 8,"regained support")
	var landing: Vector2 = rig.centre()
	if coast:
		check(landing.y > 270 and landing.x > 166,"coast falls through the gap onto the lower deck")
	else:
		check(landing.y < 230 and landing.x < 166,"one burst recovers the original deck")
		check(landing.x < 142 if bank == "Overdrive" else landing.x > 146,"Overdrive reaches the throat side")
	print("REDIRECT bank=",bank," coast=",coast," t=",turn," before=",before," after=",after,
		" reserve=",reserve," landed=",landing)

func redirect() -> void:
	turn += 1
	var view: Dictionary = rig.observation()
	if turn == DROP:
		check(view.rope_attached and view.tension > 0,"reeling onto beam")
		print("REDIRECT release ",turn," ",view.centre," ",view.velocity," ",view.anchor)
	if turn == TAP:
		before = view.velocity
		check(not view.grounded and not view.rope_attached and before.x > 0,"airborne and drifting right")
		check(view.cable.reserve == view.cable.capacity,"full tank before tap")
	if turn == TAP + 1:
		after = view.velocity
		reserve = view.cable.reserve
		check(view.cable.jet == (0 if coast else -1),"requested burst only")
		check(is_equal_approx(reserve,view.cable.capacity - (0.0 if coast else 1.0)),"one burst cost")
		check(absf(before.x - after.x - (0.0 if coast else settings.jet)) < 2.0,"horizontal speed change")
		check(after.y >= before.y and after.y - before.y < 6.0,"no jet lift")
		capture("redirect-coast" if coast else "redirect-burst")
	if turn > TAP:
		planted = planted + 1 if view.grounded else 0
		if planted == 8: capture("redirect-touchdown")
	var casting := turn >= 2 and turn < DROP
	host.command = {"aim":rig.centre().direction_to(LAUNCH),"primary":casting,
		"reel":1.0 if casting else 0.0,"cw_tuning":settings,"cw_jet":-1 if turn == TAP and not coast else 0}
