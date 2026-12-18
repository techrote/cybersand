extends "res://tests/test_owner_playthrough_m5.gd"

# One fresh Workshop per process. The defaults exercise the four-segment
# compact sweep. The two-segment routes exercise different contact geometry.
var segments: int = 4
var cut_tick: int = 1169
var all_sources: bool = false


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		match arg:
			"--pair-693", "--pair-699", "--pair-702":
				segments = 8
				cut_tick = int(arg.trim_prefix("--pair-"))
			"--shallow", "--shallow-all":
				cut_tick = 702
				all_sources = arg == "--shallow-all"
			"--two":
				segments = 2
				cut_tick = 900
			"--all":
				segments = 2
				cut_tick = 695
				all_sources = true
	run.call_deferred()


func fail_route(reason: String) -> void:
	push_error("Tower tick %d: %s" % [workshop._world.get_tick_index(), reason])
	quit(1)


func run() -> void:
	workshop = Workshop.instantiate()
	root.add_child(workshop)
	workshop.set_process(false)
	workshop._scenario = Gallery.scenario_for_key("fragmentation-tower")
	workshop._jam_mode = 0
	workshop._workers = 4
	workshop._debris_sleep = false
	workshop._replace_world()
	workshop._segments = segments
	await process_frame
	await process_frame
	for id in range(1, 5 if all_sources else 3):
		if not await cut_and_release(id, id == 1 or id == 3):
			fail_route("initial cut %d refused" % id)
			return
	var start: int = workshop._world.get_tick_index()
	var cuts: int = 0
	for step in range(2200):
		var tick: int = workshop._world.get_tick_index()
		if tick == 700 or tick == cut_tick:
			var group: int = 0 if tick == 700 else 1
			workshop._gallery_support_group = group
			var request: Dictionary = workshop._remove_gallery_supports()
			if not request.get("accepted", false) or not await drain() or not workshop._cleared_support_groups.has(group):
				fail_route("support removal %d failed" % group)
				return
			if tick == cut_tick:
				if not await cut_and_release(6, true):
					fail_route("compact recut refused")
					return
				cuts += 1
		if not workshop._step() or workshop._world.get_tick_index() != start + step + 1:
			fail_route("interval did not complete, " + workshop._notice.text)
			return
	var status: Dictionary = workshop._world.object_shard_status()
	var expected_embeds := 2 if segments == 4 and cut_tick == 702 else 0
	if int(status.get("contact_embed_admissions_total", -1)) != expected_embeds:
		fail_route("unexpected start overlap count")
		return
	for key in ["contact_arrests_total", "contact_touch_admissions_total"]:
		if int(status.get(key, -1)) != 0:
			fail_route("unexpected or missing counter " + key)
			return
	if cuts != 1 or workshop._cleared_support_groups.size() != 2:
		fail_route("incomplete intervention sequence")
		return
	print("M5_GRAZING_CONTINUITY ", segments, " ", cut_tick, " ", workshop._world.get_physical_state_hash())
	quit(0)
