extends "res://tests/test_owner_playthrough_m5.gd"

# A held native interval must never be sampled to redraw the viewport.
var errors: Array[String] = []


func expect(ok: bool, label: String) -> void:
	if not ok:
		errors.append(label)


func impulse_route() -> void:
	if not await cut_and_release(1, true) or not await cut_and_release(2, false):
		quit(2)
		return
	while workshop._world.get_tick_index() < 2144:
		var tick: int = workshop._world.get_tick_index()
		if tick == 319 or tick == 713:
			workshop._gallery_support_group = 0 if tick == 319 else 1
			var req: Dictionary = workshop._remove_gallery_supports()
			if not req.get("accepted", false) or not await drain():
				quit(3)
				return
			if tick == 713 and not await cut_and_release(6, true):
				quit(4)
				return
		if not workshop._step():
			quit(5)
			return
	workshop._selected = 6
	workshop._present()
	workshop._impulse_direction = 1
	workshop._impulse_speed = 60
	workshop._pulse_selected()
	expect(workshop._world.get_tick_index() == 2145, "one impulse interval")
	for i in range(55):
		if not workshop._step():
			break
		workshop._present()
	var stats: Dictionary = workshop._world.object_shard_m5_status()
	expect(not workshop._stopped and workshop._world.get_tick_index() == 2200, "continued past both prior holds")
	expect(int(stats.native_contact.get("lifetime_corner_contacts", 0)) > 0, "energy-safe corner used")
	expect(int(stats.debris_stats.get("peer_extra_passes", 0)) > 0, "small population continuation used")
	expect(int(stats.debris_stats.owner_contact_holds) == 0 and int(stats.debris_stats.peer_sweep_holds) == 0, "no contact holds")
	print("M5_IMPULSE_ROUTE ", workshop._world.get_tick_index(), " ", errors)
	quit(0 if errors.is_empty() else 1)


func run() -> void:
	workshop = Workshop.instantiate()
	root.add_child(workshop)
	workshop.set_process(false)
	workshop._scenario = Gallery.scenario_for_key("fragmentation-tower")
	workshop._replace_world()
	workshop._segments = 4
	await process_frame
	await process_frame
	if OS.get_cmdline_user_args().has("--pulse"):
		await impulse_route()
		return
	if not await cut_and_release(2, true) or not await cut_and_release(6, false):
		quit(2)
		return
	for i in range(120):
		if not workshop._step():
			break
		workshop._present()
	expect(workshop._stopped and workshop._paused, "held")
	expect(workshop._pause_button.disabled and workshop._interval_button.disabled, "held controls")
	expect(workshop._status.text.begins_with("Held") and not workshop._status.text.contains("ticks/s"), "no stale rate")
	var published: int = workshop._frame.tick
	var attempted: int = workshop._world.get_tick_index()
	var failed: Dictionary = workshop._terminal_interval_failure.duplicate(true)
	workshop._export_renaissance_diagnostics()
	await process_frame
	await process_frame
	for zoom in [2, 4, 1]:
		workshop._set_renaissance_view(zoom)
		await process_frame
		var bodies := 0
		for shard: Dictionary in workshop._frame.shards:
			if not shard.has_body:
				continue
			bodies += 1
			var sprite: Sprite2D = workshop._sprites[int(shard.id)]
			var point := Vector2(shard.position_x, shard.position_y)
			expect(sprite.position.is_equal_approx(workshop._world_sprite.position + point * workshop._world_sprite.scale), "body origin")
			expect(sprite.scale.is_equal_approx(workshop._world_sprite.scale), "body scale")
		expect(bodies > 0, "visible bodies")
		expect(workshop._frame.tick == published and workshop._world.get_tick_index() == attempted, "unchanged ticks")
		expect(workshop._terminal_interval_failure == failed, "retained failure")
	workshop._jam_picker.select(1)
	workshop._jam_picker.item_selected.emit(1)
	expect(workshop._notice.text.contains("staged") and not workshop._owner._contact_arrest_enabled, "held change staged only")
	expect(workshop._terminal_interval_failure == failed and workshop._world.get_tick_index() == attempted, "staging preserves failed interval")
	workshop._replace_world()
	expect(workshop._owner._contact_arrest_enabled and workshop._jam_picker.selected == 1, "applied on reset")
	workshop._jam_picker.select(0)
	workshop._jam_picker.item_selected.emit(0)
	expect(not workshop._owner._contact_arrest_enabled and workshop._jam_mode == 0, "live toggle")
	expect(not workshop._stopped and not workshop._pause_button.disabled and not workshop._interval_button.disabled, "reset")
	print("M5_HELD_FRAME ", published, " ", errors)
	quit(0 if errors.is_empty() else 1)
