extends "res://tests/test_owner_playthrough_m5.gd"

# Bottom module 14 loads the second shelf directly. Module 2 loads it
# through the intervening rigid bodies. The first shelf is a distant control.
func run() -> void:
	for pair in [[14, 0], [14, 1], [2, 1], [2, 0]]:
		workshop = Workshop.instantiate()
		root.add_child(workshop)
		workshop.set_process(false)
		workshop._scenario = Gallery.scenario_for_key("fragmentation-tower")
		workshop._jam_mode = 2
		workshop._replace_world()
		workshop._segments = 2
		await process_frame
		await process_frame
		if not await cut_and_release(pair[0], true) or not intervals(240, "settle"):
			fail_case(pair, "initial setup")
			return
		var before: Dictionary = workshop._owner.m5_status().microfragments[0]
		var group: int = pair[1]
		var cells := Gallery.support_cells(workshop._gallery_recipe, group)
		var changes := []
		for point in cells:
			changes.append({"position":point,"material":0})
		var revision: int = workshop._world.get_revision()
		var ordinary: Dictionary = workshop._owner.request_m5_native_edit(changes)
		if ordinary.get("accepted",false) or workshop._world.get_revision() != revision:
			fail_case(pair, "ordinary painting lost its contact guard")
			return
		workshop._gallery_support_group = group
		var queued: Dictionary = workshop._remove_gallery_supports()
		if not queued.get("accepted",false) or not await drain() or not workshop._cleared_support_groups.has(group):
			fail_case(pair, workshop._notice.text)
			return
		for point in cells:
			if workshop._world.stored_material_at(point.x,point.y) != 0:
				fail_case(pair, "wall still present")
				return
		if not intervals(120, "after withdrawal"):
			fail_case(pair, "motion refused")
			return
		var after: Dictionary = workshop._owner.m5_status().microfragments[0]
		if not after.active or before.observation.component_digest != after.observation.component_digest:
			fail_case(pair, "compact custody")
			return
		var fall := float(after.physical.pose[1]) - float(before.physical.pose[1])
		print("M5_SUPPORT ", pair, " vertical displacement ", fall)
		if (group == 0 and absf(fall) > 1.0) or (group == 1 and fall < 2.0):
			fail_case(pair, "unexpected load response")
			return
		workshop._retire_world()
		workshop.free()
		await process_frame
	quit(0)


func fail_case(pair: Array, detail: String) -> void:
	push_error("M5 support %s %s" % [pair, detail])
	quit(1)
