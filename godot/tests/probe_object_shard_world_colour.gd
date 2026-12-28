extends "res://tests/test_owner_playthrough_m5.gd"

func run() -> void:
	workshop = Workshop.instantiate()
	root.add_child(workshop)
	workshop.set_process(false)
	workshop._workers = 4
	for key: String in ["fragmentation-tower","flooded-foundations","timber-workshop","acid-undercut","rubble-press"]:
		workshop._scenario = Gallery.scenario_for_key(key)
		workshop._replace_world()
		await process_frame
		await process_frame
		if workshop._stopped:
			push_error("failed scene")
			quit(1)
			return
		var digest := HashingContext.new()
		digest.start(HashingContext.HASH_SHA256)
		var times: Array[int] = []
		for i in range(144):
			if i%3 == 0 and not workshop._step():
				print("HOLD ",key," ",i)
				quit(1)
				return
			var start := Time.get_ticks_usec()
			workshop._present()
			var d := Time.get_ticks_usec() - start
			if i>=16:
				times.append(d)
			if i%3 == 0:
				var frame: Dictionary = workshop._frame
				digest.update(frame.world_materials.to_byte_array())
				digest.update(frame.world_rgba)
				for shard: Dictionary in frame.shards:
					if shard.has_body:
						digest.update(shard.rgba)
		times.sort()
		print("COLOUR ",key," ",times.size()," ",times[times.size()/2]," ",times[times.size()*95/100]," ",digest.finish().hex_encode()," ",workshop._world.get_physical_state_hash())
	quit(0)
