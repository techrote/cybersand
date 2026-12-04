extends "res://tests/test_object_shard_m5_synthesis.gd"

# Supplementary physical worker/segment and ordinary-roster envelope. Each case
# uses the exact original transfer helper and source-bound owner operations.
var worker_observations: Array[Dictionary] = []


func close(value: Dictionary) -> void:
	if value.get("valid",false):
		var worker_status: Dictionary = value.world.get_wave_flow_status()
		worker_observations.append({"configured_workers":value.world.get_worker_threads(),
			"last_native_interval_workers_observed":worker_status.get("workers_observed",-1),
			"completed_native_tick":value.world.get_tick_index(),
			"full_bodies":value.owner.roster_status().body_ids.size(),
			"scope":"last completed native interval readback; not all configured workers necessarily participated"})
	super.close(value)


func run() -> void:
	for workers: int in [1,2,4,6]:
		for segments: int in [1,2,4,8,16]:
			specimen(1,true,"",workers,segments)
	for count: int in [4,8,16]:
		specimen(count,false,"",1,4)
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),
		"bounded population mechanical leases retired")
	print("M5_SYNTHESIS_BOUNDED ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"worker_observations":worker_observations,
		"scope":"20 one-parent dynamic worker/segment combinations and full-body populations4/8/16",
		"population_timing_scope":"whole owner intervals; diagnostic census and presentation excluded",
		"canonical_405_matched_cases":"NOT_RUN","disposition":"EXPERIMENTAL_DRAFT_HOLD"}))
	quit(0 if failures.is_empty() else 1)
