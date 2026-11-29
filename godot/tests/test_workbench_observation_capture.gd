extends SceneTree

const Capture = preload("res://scripts/workbench_observation_capture.gd")
var checks: int = 0
var failures: Array[String] = []

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error(label)

func _initialize() -> void:
	var capture = Capture.new()
	var identity := {"source_revision":"fixture", "world_generation":3, "settings":{"fps":60}}
	var before := {"native_ticks":100, "rapier_steps":20, "render_uploaded_serial":40, "process_frames":200}
	var after := {"native_ticks":102, "rapier_steps":21, "render_uploaded_serial":41, "process_frames":204}
	check(not capture.begin(0,{"world_generation":-1},before),"Unavailable World refused")
	check(not capture.begin(0,identity,before,NAN),"Nonfinite duration refused")
	check(capture.begin(1000000,identity,before,1.0),"Passive capture starts")
	check(not capture.begin(1000000,identity,before),"Duplicate start refuses without replacing active capture")
	identity.settings.fps = 30
	identity.settings.fps = 60
	capture.observe(1000000)
	check(not capture.observe(1250000),"Window remains active before deadline")
	capture.observe(1500000)
	capture.observe(1750000)
	check(capture.observe(2000000),"Monotonic deadline completes")
	capture.mark(1900000,"A retained event")
	var report: Dictionary = capture.finish(2000000,identity,after)
	check(report.status == "completed" and report.frame_distribution.count == 4,"Complete bounded interval count")
	check(report.frame_distribution.p50_ms == 250.0 and report.frame_distribution.p99_ms == 250.0,"Measured intervals in milliseconds")
	check(report.rates_per_second.native_ticks == 2.0 and report.rates_per_second.rapier_steps == 1.0,"Native and Rapier clocks remain distinct")
	check(report.markers.size() == 1 and report.no_input_observed,"Marker and input disclosure retained")
	check(not capture.active and capture.finish(2100000,identity,after).is_empty(),"Completion cannot be emitted twice")
	check(Capture.compare(report,report).ok and not Capture.compare(report,report).causal_or_equivalence_claim,"Comparison cannot turn live windows into a causal claim")
	var changed: Dictionary = report.duplicate(true)
	changed.identity_before.world_generation = 4
	check(not Capture.compare(report,changed).ok,"Different World refuses comparison")
	capture.begin(3000000,identity,before,1.0)
	capture.observe(3500000)
	capture.observe(4000000)
	var replaced: Dictionary = identity.duplicate(true)
	replaced.world_generation = 4
	check(capture.finish(4000000,replaced,after).status == "invalid_source_or_configuration_changed","World replacement invalidates capture")
	capture.begin(5000000,identity,before,1.0)
	capture.observe(5500000)
	check(capture.finish(5500000,identity,after).status == "incomplete_window","Early completion is not accepted")
	capture.begin(6000000,identity,before,1.0)
	check(capture.finish(6100000,identity,after,"cancelled_by_user").status == "cancelled_by_user","Cancellation remains explicit")
	capture.begin(7000000,identity,before,1.0)
	capture.observe(7000000)
	for index: int in range(Capture.CAPACITY + 3): capture.observe(7000001 + index)
	for index: int in range(Capture.MAX_MARKERS + 2): capture.mark(7100000,str(index))
	var full: Dictionary = capture.finish(8000000,identity,after)
	check(full.status == "incomplete_capacity" and full.dropped_intervals == 3,"Overflow remains visible and cannot pass")
	check(full.frame_intervals_ms.size() == Capture.CAPACITY and full.markers.size() == Capture.MAX_MARKERS,"All storage remains bounded")
	var spread: Dictionary = Capture.distribution(PackedFloat64Array([10.0,20.0,30.0,100.0]))
	check(spread.p50_ms == 25.0 and is_equal_approx(spread.p95_ms,89.5),"Tail percentiles use explicit linear interpolation")
	check(Capture.distribution(PackedFloat64Array()).p50_ms == null,"Unavailable distributions are not zero")
	print("WB_OBSERVATION_CAPTURE checks=%d failures=%d" % [checks,failures.size()])
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--wb-evidence="):
			var directory: String = argument.trim_prefix("--wb-evidence=")
			DirAccess.make_dir_recursive_absolute(directory)
			var file := FileAccess.open(directory.path_join("observation-capture.json"),FileAccess.WRITE)
			file.store_string(JSON.stringify({"checks":checks,"failures":failures,"example":report},"  ")+"\n")
			file.close()
	quit(0 if failures.is_empty() else 1)
