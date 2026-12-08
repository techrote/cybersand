extends "res://tests/test_megaflora002_app.gd"
## Read-only decomposition on the original selected scene and full2048 ticks.
var stage_active := false
var observed_serial := -1
var stage_rows: Array[Dictionary] = []
var stage_windows: Array[Dictionary] = []
var census_rows: Array[Dictionary] = []
var stage_started := 0

func _initialize() -> void:
	ProjectSettings.set_setting("cybersand/pubpres_wave_column_probe", true)
	process_frame.connect(_observe_stage)
	super._initialize()

func _observe_stage() -> void:
	if not stage_active or not is_instance_valid(host) or host.latest_snapshot == null:
		return
	var value = host.latest_snapshot
	if int(value.serial) == observed_serial:
		return
	observed_serial = int(value.serial)
	stage_rows.append({"observed_usec": Time.get_ticks_usec(), "serial": value.serial,
		"tick": value.tick_index, "generation": value.physics_world_generation,
		"simulation_time_ms": value.simulation_time_ms,
		"worker_step_time_ms": value.worker_step_time_ms,
		"snapshot_copy_time_ms": value.snapshot_copy_time_ms,
		"render_exchange_time_ms": value.render_exchange_time_ms,
		"hard_surface_packet_time_ms": value.hard_surface_packet_time_ms,
		"snapshot_publication_time_ms": value.snapshot_publication_time_ms,
		"scanned_last_tick": value.scanned_last_tick,
		"scheduler_jobs_last_tick": value.scheduler_jobs_last_tick,
		"moves_last_tick": value.moves_last_tick,
		"render_full_refresh": value.render_full_refresh,
		"render_pending_patch_count": value.render_pending_patch_count,
		"render_pending_patch_bytes": value.render_pending_patch_bytes,
		"render_channels": value.render_channels,
		"render_snapshot_serial": value.render_snapshot_serial,
		"wave_status": value.lab_context.get("wave_flow", {}).duplicate(true)})

	if stage_rows.size() % 256 == 0:
		print("MEGATRANSECT_WAVE_STAGE_SAMPLE ", JSON.stringify({"tick": value.tick_index, "wave": value.lab_context.get("wave_flow", {})}))

func _flush_stage() -> void:
	var path := OS.get_environment("MEGATRANSECT_STAGE_OUTPUT")
	if path.is_empty():
		return
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"schema": "cybersand.megatransect-existing-stage-observer.v1",
			"source": OS.get_environment("MEGAFLORA_SOURCE_SHA"), "observer_sha256": FileAccess.get_sha256(get_script().resource_path),
			"windows": stage_windows, "active_samples": stage_rows if stage_active else [], "census": census_rows,
			"scope": "Read-only sampled existing timing fields on original scene-selected8192x1024 megatransect2048tick work. Partial observation, not complete application qualification or CPU attribution.",
			"admission": false, "physical_acceptance": false}) + "\n")
		file.close()

func megaflora_play(id: String, start_tick: int) -> bool:
	stage_rows = []
	observed_serial = -1
	stage_started = Time.get_ticks_usec()
	stage_active = true
	var accepted: bool = await super.megaflora_play(id, start_tick)
	_observe_stage()
	check(not stage_rows.is_empty() and not stage_rows.back().wave_status.get("column_probe", {}).is_empty(), "existing owner Wave stage counters published")
	stage_active = false
	stage_windows.append({"scene": id, "start_tick": start_tick,
		"elapsed_usec": Time.get_ticks_usec() - stage_started, "accepted": accepted,
		"original_measurement": measurements.back() if not measurements.is_empty() else {},
		"samples": stage_rows})
	_flush_stage()
	return accepted

func flora_census(extent: Vector2i) -> Dictionary:
	var began := Time.get_ticks_usec()
	var value: Dictionary = await super.flora_census(extent)
	census_rows.append({"extent": [extent.x, extent.y], "elapsed_usec": Time.get_ticks_usec() - began,
		"megaflora_cells": value.get("megaflora_cells", -1), "complete": not value.is_empty()})
	_flush_stage()
	return value
