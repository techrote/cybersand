extends "res://tests/test_owner_playthrough_m5.gd"

# Compare the same feeders and removable supports in fresh processes.
func plate_y() -> float:
	for shard: Dictionary in workshop._owner.material_snapshot().shards:
		if shard.has_body and shard.mass == 128:
			return shard.position_y
	return -1.0


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var compact := args.has("--compact")
	var wake := args.has("--wake")
	var early := args.has("--early")
	case_name = "rubble-press"
	workshop = Workshop.instantiate()
	root.add_child(workshop)
	workshop.set_process(false)
	workshop._scenario = Gallery.scenario_for_key(case_name)
	workshop._workers = 4
	workshop._jam_mode = (2 if args.has("--bounce") else 1) if wake else 0
	workshop._debris_sleep = false
	workshop._replace_world()
	workshop._segments = 4
	await process_frame
	await process_frame
	var ids: Array[int] = []
	for shard: Dictionary in workshop._owner.material_snapshot().shards:
		if shard.has_body and shard.mass == 106:
			ids.append(shard.id)
	if workshop._stopped or ids.size() != 2 or absf(plate_y()-78.0) > 0.1:
		push_error("Expected two feeders and an intact plate")
		quit(1)
		return
	for id: int in ids:
		if not await cut_and_release(id,compact):
			push_error(str(report.get("route_refusal",{})))
			quit(1)
			return
	for stage: int in range(3):
		var ticks: int = 240 if stage == 2 else (1 if early else 180)
		if not intervals(ticks,"press stage %d" % stage):
			push_error("Unexpected hold at %d" % workshop._world.get_tick_index())
			quit(1)
			return
		var status: Dictionary = workshop._owner.m5_status()
		var count := int(status.get("microfragment_count",0))
		var debris: Dictionary = status.get("debris",{})
		var deposited := int(debris.get("deposited",0))
		var active := int(debris.get("active",0))
		var height := plate_y()
		print("PRESS ",stage," ",workshop._world.get_tick_index()," ",height," ",count," ",active," ",deposited)
		var inventory_ok := count == 0 and active + deposited == 98
		if compact:
			inventory_ok = count == 2 and active + deposited == 0
			var occupied := 0
			for block: Dictionary in status.microfragments:
				inventory_ok = inventory_ok and not block.quarantined
				if block.active:
					occupied += 1
					inventory_ok = inventory_ok and block.inventory.size() == 49
			inventory_ok = inventory_ok and occupied == 2
		elif stage == 2 or not early:
			var expected_deposits := 196 if stage == 2 and wake else 98
			inventory_ok = count == 0 and deposited == expected_deposits and active == 0
		var expected := 79.0 if stage == 0 or early else 150.0
		if stage == 2:
			expected = 208.0 if compact or early or wake else 150.0
		if not inventory_ok or absf(height-expected) > 2.0:
			push_error("Unexpected inventory or plate travel")
			quit(1)
			return
		if stage < 2:
			workshop._gallery_support_group = stage
			var request: Dictionary = workshop._remove_gallery_supports()
			if not request.get("accepted",false) or not await drain() or not workshop._cleared_support_groups.has(stage):
				push_error("Support group %d did not clear" % stage)
				quit(1)
				return
		if stage == 1 and wake:
			var now: int = workshop._world.get_tick_index()
			var before: String = str(workshop._world.get_physical_state_hash())
			var first := Vector2i(244,157)
			var last := Vector2i(267,165)
			if workshop._wake_brick_region(first,last+Vector2i(0,2)).reason != "area" or workshop._wake_brick_region(Vector2i.ZERO,Vector2i.ZERO).reason != "empty":
				push_error("Invalid region controls")
				quit(1)
				return
			var ack: Dictionary = workshop._wake_brick_region(last,first)
			var duplicate: Dictionary = workshop._wake_brick_region(first,last)
			var current: Dictionary = workshop._owner.m5_status()
			if not ack.get("accepted",false) or duplicate.get("accepted",false) or int(current.debris.active) != 98 or workshop._world.get_tick_index() != now or str(workshop._world.get_physical_state_hash()) != before:
				push_error("Wake must claim once without changing World or time")
				quit(1)
				return
	print("PRESS PASS ",args)
	quit(0)
