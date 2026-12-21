extends "res://tests/test_object_shard_m5_synthesis.gd"

# Real same-World occupancy, Rapier and native cellular time. No wall-clock
# expectations. A finished job is still unpublished until the lease collects.
func sample(background: bool) -> Array:
	var f := fixture(2,2)
	var rows := []
	if f.valid:
		var commands: Array[Dictionary] = []
		for turn: int in 16:
			var before: int = f.world.get_tick_index()
			var result: Dictionary = f.owner.run_material_interval(4,commands,background)
			if background:
				if not check(result.get("pending",false),"dedicated worker admitted"): break
				var lease: Dictionary = f.owner._lease_request()
				var stale := lease.duplicate()
				stale.interval_id += 1
				check(not f.world.mechanical_async_submit(lease),"single slot")
				check(not f.world.mechanical_interval_complete(stale).accepted,"reject stale collector")
				check(not f.world.diagnostic_reset({"extent":Vector2i(128,128),"workbench":true}),"reject replacement during loan")
				check(not f.world.simulation_tick(),"no second writer")
				check(f.world.object_shard_snapshot(false).is_empty(),"no provisional cells")
				check(not f.world.has_failed() and f.world.get_tick_index()==before,"previous accepted frontier")
				check(f.world.mechanical_interval_status(false).get("structures_pending",false),"slot retained")
				result = f.owner.finish_material_interval()
				check(not f.world.mechanical_async_ready(),"slot collected")
				check(not f.world.mechanical_interval_complete(lease).accepted,"no duplicate completion")
			if not check(result.get("accepted",false) and f.world.get_tick_index()==before+1,"exactly one tick"): break
			var snap: Dictionary = f.owner.material_snapshot(true)
			var row := [snap.tick,snap.world_material_counts,snap.world_materials]
			for shard: Dictionary in snap.shards:
				row.append([shard.id,shard.geometry_revision,shard.material_revision,shard.position_x,
					shard.position_y,shard.rotation,shard.materials,shard.rgba])
			rows.append(row)
	close(f)
	return rows


func run() -> void:
	var reference := sample(false)
	var worker := sample(true)
	check(reference.size()==16 and worker==reference,"exact poses, pixels, revisions and populations")
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"retired all spaces")
	print("STRUCTURES_WORKER ",JSON.stringify({"checks":checks,"failures":failures,"turns":worker.size()}))
	quit(0 if failures.is_empty() else 1)
