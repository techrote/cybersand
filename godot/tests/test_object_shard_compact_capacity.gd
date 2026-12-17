extends "res://tests/test_owner_playthrough_m5.gd"

# One fresh laboratory per run. Use --eight or --sixteen and optional --saturate.
func fail_at(reason: String) -> void:
	push_error("%s at %d: %s" % [reason, workshop._world.get_tick_index(), workshop._notice.text])
	quit(1)


func inventory_matches(count: int, cuts: int, limit: int) -> bool:
	var full := 0
	for shard: Dictionary in workshop._owner.material_snapshot().shards:
		if shard.owns_inventory:
			for material in shard.materials:
				full += int(int(material) == 43)
	var status: Dictionary = workshop._owner.m5_status()
	var compact := 0
	var live := 0
	var resources: Dictionary = {}
	for row: Dictionary in status.microfragments:
		if not row.active:
			continue
		if row.quarantined or row.retirement_pending or not row.physical.get("verified", false):
			return false
		var resource := str(row.observation.resource_id)
		if resources.has(resource):
			return false
		resources[resource] = true
		live += 1
		for atom: Dictionary in row.inventory:
			compact += int(int(atom.material) == 43)
	var world: Dictionary = workshop._world.inspect_material_census(2097152)
	return (world.ok and world.material_counts[43] == 0 and full == count * 19
		and compact == count * 19 - cuts and live == count + cuts
		and int(status.microfragment_count) == live and int(status.held_atoms) == 0
		and int(status.microfragment_capacity_slots) == limit and status.microfragments.size() == limit)


func run() -> void:
	case_name = "compact-capacity"
	var args := OS.get_cmdline_user_args()
	var limit := 16 if args.has("--sixteen") else (8 if args.has("--eight") else 4)
	var saturate := args.has("--saturate")
	var count: int = limit / 2 - (0 if saturate else 1)
	workshop = Workshop.instantiate()
	root.add_child(workshop)
	workshop.set_process(false)
	workshop._scenario = 3
	workshop._jam_mode = 0
	workshop._workers = 4
	workshop._debris_sleep = false
	workshop._capacity_choice.select([4,8,16].find(limit))
	if workshop._active_compact_limit != 4 or workshop._compact_picker.item_count != 4:
		fail_at("capacity changed before reset")
		return
	workshop._replace_world()
	if workshop._stopped or workshop._active_compact_limit != limit or workshop._compact_picker.item_count != limit:
		fail_at("capacity not applied")
		return
	workshop._segments = 4
	await process_frame
	await process_frame
	for i in count:
		var stamp: Dictionary = workshop._stamp_renaissance_recut_module(Vector2i(100 + 20 * i,60))
		if not stamp.accepted or not await drain():
			fail_at("stamp")
			return
	workshop._promote_renaissance_structures()
	var ids: Array[int] = []
	for shard: Dictionary in workshop._owner.material_snapshot().shards:
		if shard.owns_inventory:
			ids.append(int(shard.id))
	if ids.size() != count:
		fail_at("promotion")
		return
	for id: int in ids:
		if not await cut_and_release(id,true):
			fail_at("compact transfer")
			return
	if not intervals(24,"before") or not inventory_matches(count,0,limit):
		fail_at("initial ownership")
		return
	var recuts := 0
	for i in count:
		workshop._present()
		var chosen: Dictionary = {}
		for row: Dictionary in workshop._owner.m5_status().microfragments:
			if row.active and row.inventory.size() == 19:
				chosen = row
				break
		if chosen.is_empty():
			fail_at("missing source")
			return
		var width: int = chosen.bounds[2]
		var neck := compact_neck(chosen)
		if neck < 0:
			fail_at("missing articulation")
			return
		var local := Vector2(float(neck % width) + 0.5,float(neck / width) + 0.5)
		var pose: Array = chosen.observation.pose
		var point := Transform2D(pose[2],Vector2(pose[0],pose[1])) * local
		workshop._inspect_renaissance_cell(workshop._origin + point * workshop._scale)
		if workshop._compact_cut_target.is_empty() or workshop._compact_cut_target.observation != chosen.observation:
			fail_at("selection")
			return
		# Two 3x3 squares joined by one cell have 24 exposed unit edges.
		var outline: PackedVector2Array = workshop._compact_outline
		if outline.size() != 48:
			fail_at("compact outline perimeter")
			return
		for j in range(0,outline.size(),2):
			if outline[j].distance_to(outline[j+1]) != 1.0:
				fail_at("compact outline edge")
				return
		var before: Array = workshop._owner.m5_status().microfragments.duplicate(true)
		workshop._request_selected_cut()
		if not await drain():
			fail_at("drain")
			return
		var receipt: Dictionary = workshop._last_compact_cut_receipt
		if saturate and i == count - 1:
			if receipt.get("accepted",false) or receipt.get("reason","") != "Capacity" or before != workshop._owner.m5_status().microfragments:
				fail_at("reservation refusal or owner preservation")
				return
			break
		if not receipt.get("accepted",false):
			fail_at("recut")
			return
		recuts += 1
		if not intervals(8,"between") or not inventory_matches(count,recuts,limit):
			fail_at("child custody")
			return
	if not intervals(360,"after") or not inventory_matches(count,recuts,limit):
		fail_at("continued ownership")
		return
	print("M5_COMPACT_CAPACITY ",limit," modules ",count," recuts ",recuts," saturated ",saturate," tick ",workshop._world.get_tick_index())
	quit(0)
