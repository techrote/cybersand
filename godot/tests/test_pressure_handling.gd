extends "res://tests/test_deckwalker_handling.gd"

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
	owner.free()
	print("PRESSURE_HANDLING_METRICS ",JSON.stringify(metrics))
	print("PRESSURE_HANDLING: %d assertions, %d failures" % [assertions, failures])
	quit(0 if failures == 0 else 1)
