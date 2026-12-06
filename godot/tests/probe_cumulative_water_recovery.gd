extends "res://tests/test_workbench_water_composition_native.gd"

# Observation-only host for the complete inherited Water fixture. Original
# predicates, awaits, inputs, history population and deadlines are intact.
const OriginalFixture = preload("res://tests/test_workbench_water_composition_native.gd")

class ClockHost extends OriginalFixture.FocusHost:
	const REPORT_INTERVAL_USEC := 10000000
	const MAX_REPORTS := 256
	var _clock_callbacks: Dictionary = {}
	var _clock_callback_window: Dictionary = {}
	var _clock_frames: Dictionary = {}
	var _clock_frame_window: Dictionary = {}
	var _clock_next_report_usec := 0
	var _clock_reports := 0
	var _clock_last_stage := ""
	var _clock_pre_usec := -1
	var _clock_previous_pre_usec := -1
	var _clock_post_usec := -1
	var _clock_window_started_usec := 0
	var _clock_unmatched_pre_draws := 0
	var _clock_unmatched_post_draws := 0

	func _clock_add(target: Dictionary, label: String, duration_usec: int) -> void:
		var value: Dictionary = target.get(label, {"count":0,"total":0,"maximum":0})
		value.count = int(value.count)+1
		value.total = int(value.total)+duration_usec
		value.maximum = maxi(int(value.maximum),duration_usec)
		target[label] = value

	func _clock_callback(label: String, started_usec: int) -> void:
		var duration_usec := Time.get_ticks_usec()-started_usec
		_clock_add(_clock_callbacks,label,duration_usec)
		_clock_add(_clock_callback_window,label,duration_usec)

	func _clock_frame(label: String, duration_usec: int) -> void:
		_clock_add(_clock_frames,label,duration_usec)
		_clock_add(_clock_frame_window,label,duration_usec)

	func _clock_report(origin: String, force: bool = false) -> void:
		if _clock_reports>=MAX_REPORTS or get_tree()==null: return
		var now := Time.get_ticks_usec()
		var current_stage := str(get_tree().get("stage"))
		if not force and current_stage==_clock_last_stage and now<_clock_next_report_usec: return
		var previous_stage := _clock_last_stage
		_clock_reports += 1
		_clock_next_report_usec = now+REPORT_INTERVAL_USEC
		_clock_last_stage = current_stage
		var observed_snapshot: Variant = latest_snapshot
		var snapshot_row: Dictionary = {}
		if observed_snapshot!=null:
			snapshot_row = {"tick":observed_snapshot.tick_index,"serial":observed_snapshot.serial,
				"world_generation":observed_snapshot.render_world_generation,
				"native_tick_wall_ms":observed_snapshot.simulation_time_ms,
				"visited_cells":observed_snapshot.scanned_last_tick,
				"scheduled_jobs":observed_snapshot.scheduler_jobs_last_tick,
				"eligible_cores":observed_snapshot.eligible_blocks_last_tick,"moves":observed_snapshot.moves_last_tick}
		var row := {"schema":"cybersand.cumulative-recovery.water-callback-clocks.v1",
			"sequence":_clock_reports,"origin":origin,"stage":current_stage,
			"engine_elapsed_usec":now,"host_unix_seconds":Time.get_unix_time_from_system(),
			"window_start_engine_elapsed_usec":_clock_window_started_usec,
			"window_start_stage":previous_stage,"window_crosses_stage_transition":previous_stage!=current_stage,
			"process_frames":Engine.get_process_frames(),"physics_frames":Engine.get_physics_frames(),
			"drawn_frames":Engine.get_frames_drawn(),"paused":paused,
			"physical_tick":physical_actor_session.tick if physical_actor_session!=null else -1,
			"body_sample":physical_actor_session.bridge._serial if physical_actor_session!=null else -1,
			"presentation_valid":workbench_presentation_frame.get("valid",false),
			"water_proofs":workbench_presentation_frame.get("water_proofs",{}).size(),
			"snapshot":snapshot_row,"callback_wall_usec":_clock_callbacks,
			"callback_window_wall_usec":_clock_callback_window,
			"frame_interval_wall_usec":_clock_frames,"frame_window_interval_wall_usec":_clock_frame_window,
			"unmatched_pre_draws":_clock_unmatched_pre_draws,"unmatched_post_draws":_clock_unmatched_post_draws,
			"scope":"Inclusive callback wall durations and signal-to-signal wall intervals; overlapping categories, no CPU-time, GPU-fence or scanout measurement"}
		print("RECOVERY_WATER_CALLBACK_CLOCKS ",JSON.stringify(row))
		_clock_callback_window.clear()
		_clock_frame_window.clear()
		_clock_window_started_usec = Time.get_ticks_usec()

	func _ready() -> void:
		var started := Time.get_ticks_usec()
		super._ready()
		_clock_callback("main_ready",started)
		if DisplayServer.get_name()!="headless":
			RenderingServer.frame_pre_draw.connect(_clock_pre_draw)
			RenderingServer.frame_post_draw.connect(_clock_post_draw)
		_clock_report("ready_returned",true)

	func _process(delta: float) -> void:
		var started := Time.get_ticks_usec()
		super._process(delta)
		_clock_callback("main_process",started)
		_clock_report("process_returned")

	func _physics_process(delta: float) -> void:
		var started := Time.get_ticks_usec()
		super._physics_process(delta)
		_clock_callback("main_physics_process",started)

	func _publish_physical_body_state() -> void:
		var started := Time.get_ticks_usec()
		super._publish_physical_body_state()
		_clock_callback("body_publication",started)

	func _clock_pre_draw() -> void:
		var now := Time.get_ticks_usec()
		if _clock_pre_usec>=0: _clock_unmatched_pre_draws += 1
		if _clock_previous_pre_usec>=0:
			_clock_frame("pre_draw_to_next_pre_draw",now-_clock_previous_pre_usec)
		if _clock_post_usec>=0:
			_clock_frame("post_draw_to_next_pre_draw",now-_clock_post_usec)
		_clock_previous_pre_usec = now
		_clock_pre_usec = now

	func _clock_post_draw() -> void:
		var now := Time.get_ticks_usec()
		if _clock_pre_usec>=0:
			_clock_frame("pre_draw_to_post_draw",now-_clock_pre_usec)
		else:
			_clock_unmatched_post_draws += 1
		_clock_pre_usec = -1
		_clock_post_usec = now

	func _exit_tree() -> void:
		_clock_report("host_exiting",true)
		if RenderingServer.frame_pre_draw.is_connected(_clock_pre_draw):
			RenderingServer.frame_pre_draw.disconnect(_clock_pre_draw)
		if RenderingServer.frame_post_draw.is_connected(_clock_post_draw):
			RenderingServer.frame_post_draw.disconnect(_clock_post_draw)
		super._exit_tree()

func mounted_host_script() -> Script:
	return ClockHost
