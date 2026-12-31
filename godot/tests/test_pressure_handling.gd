extends "res://tests/test_deckwalker_handling.gd"

# Arrive at the middle of a six-cell ladder at a full sprint. A simulated
# rig can travel out of reach in the first few intervals after grabbing it.
func crossing(profile: String, banks: Dictionary) -> void:
	if not setup(): return
	var field = preload("res://scripts/deckwalker_traversal_field.gd").new()
	field.sync(owner,{"shaft":{"phase":"attached","source":{"traversal":"ladder"},"box":Rect2i(203,100,6,120)}})
	rig.enable_traversal(field)
	rig._traversal.assisted_catch = true
	rig._player_controller.configure(profile,banks[profile])
	settle()
	for i: int in 115:
		step({"move":Vector2.RIGHT})
		if rig.centre().x>=206.0: break
	var grip: Dictionary = rig.observation()
	expect(grip.traversal.can_climb and grip.velocity.x>68,"full-speed contact")
	for i: int in 52: step({"move":Vector2.UP})
	var end: Dictionary = rig.observation()
	print("CATCH ",profile," ",grip.position," ",grip.velocity," -> ",end.position)
	expect(end.traversal.climbing and end.position.y<grip.position.y-27,"brake into a climb at speed")
	field.sync(owner,{})
	await close_fixture()


func run() -> void:
	owner = Node2D.new()
	root.add_child(owner)
	var banks := Handling.stock()
	preload("res://scripts/pressure_campaign.gd").tune(banks)
	expect(Handling.valid(banks),"authored banks are legal")
	for profile: String in Handling.PROFILES:
		await compare_motion(profile,banks)
	expect(metrics.arcade.speed_at_100ms > metrics.physical.speed_at_100ms + 25.0,"Arcade takes off quickly")
	expect(metrics.arcade.reverse_ticks < metrics.physical.reverse_ticks,"Arcade reverses sooner")
	expect(metrics.arcade.coast < metrics.physical.coast,"Physical carries momentum farther")
	expect(metrics.arcade.hold_rise > metrics.physical.hold_rise + 4.0,"Arcade reaches higher decks")
	for profile: String in ["arcade","physical"]: await crossing(profile,banks)
	owner.free()
	print("PRESSURE_HANDLING_METRICS ",JSON.stringify(metrics))
	print("PRESSURE_HANDLING: %d assertions, %d failures" % [assertions, failures])
	quit(0 if failures == 0 else 1)
