extends "res://tests/probe_foundation_main_frames.gd"
## Supplemental physical-output population. Original1280 and Mature remain separate.
## Reuses the complete original producer-authored World, Midge and leased policy.

var observer_call_usec: Array[int] = []
var observer_drops := 0

func _initialize() -> void:
	sample_count = 600
	warmup_count = 24
	super._initialize()

func start_host() -> bool:
	root.size = Vector2i(1920, 1080)
	set_meta("cybersand_feature", "shared_workbench")
	host = load("res://main.tscn").instantiate()
	host.set_script(MeasuredHost)
	root.add_child(host)
	if not await until(func() -> bool: return host.shared_workbench != null, "ordinary Workbench opens at1080p"): return false
	wb = host.shared_workbench
	return await until(installed, "native Workbench owner installed at1080p")

func observe() -> Dictionary:
	var began: int = Time.get_ticks_usec()
	var value: Dictionary = super.observe()
	var elapsed: int = Time.get_ticks_usec() - began
	value.observer_call_usec = elapsed
	if observer_call_usec.size() < 16384: observer_call_usec.append(elapsed)
	else: observer_drops += 1
	return value

func finish_probe() -> void:
	output.parent_probe_sha256 = output.get("probe_sha256", "")
	output.probe_sha256 = FileAccess.get_sha256(get_script().resource_path)
	output.schema = "cybersand.admission003.owner-main1080.v1"
	output.requested_samples_per_window = 600
	output.rectangle_cap = Setup.MAX_RUNS
	output.adapter = RenderingServer.get_video_adapter_name()
	output.vendor = RenderingServer.get_video_adapter_vendor()
	output.driver = RenderingServer.get_current_rendering_driver_name()
	output.vsync_mode = DisplayServer.window_get_vsync_mode()
	output.root_hdr_2d = root.use_hdr_2d
	output.observer_call_usec = observer_call_usec
	output.observer_drops = observer_drops
	output.gpu_times = "unavailable; no GPU-query result is fabricated"
	output.cpu_times = "unavailable; callback observations are elapsed calls including waits and scheduling"
	output.driver_cache_coldness = "unverified"
	output.scope = "Actual1920x1080 ordinary Main output over unchanged original producer-authored orbital World and leased Midge workload.600 retained natural intervals per paused/active block, ON/OFF/OFF/ON. Authored view is recorded, not relabelled as whole-world Mature. Original1280, Mature1200 and full-history experiments remain separate. No forced draw, synchronization or readback occurs inside timed windows."
	if not evidence.is_empty() and is_instance_valid(host) and probe_rows.size() == 8:
		# This witness is taken only after the final timed interval and Pause ACK.
		await RenderingServer.frame_post_draw
		var picture: Image = root.get_texture().get_image()
		var capture_path: String = evidence.path_join("owner-main1080-after-timing.png")
		var saved: bool = picture != null and picture.save_png(capture_path) == OK
		output.capture = {"path": capture_path, "saved": saved,
			"width": picture.get_width() if picture != null else 0,
			"height": picture.get_height() if picture != null else 0,
			"scope": "after final timed window and Pause acknowledgement"}
		check(saved and picture.get_size() == Vector2i(1920, 1080), "actual1080p output witness")
	await super.finish_probe()
