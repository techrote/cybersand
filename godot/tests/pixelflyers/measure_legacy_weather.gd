extends SceneTree
# Focused diagnostic, not a wall-time pass/fail threshold. Run with the pinned
# engine --headless --path godot --script res://tests/pixelflyers/measure_legacy_weather.gd.
# On a pre-correction source the absent transport dictionary activates clouds;
# current source keeps it analytical-only. The explicit-disabled arm is retained
# as an admission/control comparison; this does not disable ordinary physics.
const Air = preload("res://scripts/pixelflyers/atmosphere.gd")
const Runtime = preload("res://scripts/pixelflyers/atmosphere_runtime.gd")
const View = preload("res://scripts/pixelflyers/atmosphere_view.gd")
func _initialize() -> void: run.call_deferred()
func stats(values: Array[int]) -> Dictionary:
	values.sort()
	var sum: int = 0
	for value: int in values: sum += value
	return {"mean":float(sum)/values.size(),"p50":values[values.size()/2],"p95":values[int(values.size()*0.95)],"p99":values[int(values.size()*0.99)],"maximum":values[-1],"calls":values.size()}
func run() -> void:
	var results: Array = []
	for enabled: bool in [false,true]:
		var config: Dictionary = Air.preset("gusts",Vector2(512,512))
		config.seed = 713
		if not enabled: config.transport = {"enabled":false}
		var weather = Runtime.new()
		var air = Air.new()
		assert(weather.configure(config,Vector2(512,512),Vector2(240,200)))
		assert(air.configure(config))
		var view = View.new()
		root.add_child(view)
		var updates: Array[int] = []
		var samples: Array[int] = []
		var legacy: Array[int] = []
		var presentation: Array[int] = []
		var parity: bool = true
		for tick: int in 600:
			var position := Vector2(240+120*sin(tick*0.012),220+75*cos(tick*0.009))
			var started: int = Time.get_ticks_usec()
			weather.advance(1.0/60.0,position)
			updates.append(Time.get_ticks_usec()-started)
			started = Time.get_ticks_usec()
			for index: int in 12: weather.sample(position+Vector2(index*4-24,-2)).duplicate(true)
			samples.append(Time.get_ticks_usec()-started)
			started = Time.get_ticks_usec()
			for index: int in 12: air.sample(position+Vector2(index*4-24,-2),weather.seconds)
			legacy.append(Time.get_ticks_usec()-started)
			parity = parity and weather.sample(position).wind==air.sample(position,weather.seconds).wind
			started = Time.get_ticks_usec()
			view.present(weather,Rect2(position-Vector2(240,135),Vector2(480,270)),Rect2(0,0,1726,971))
			presentation.append(Time.get_ticks_usec()-started)
		results.append({"configuration_case":"implicit_legacy" if enabled else "explicit_disabled","transport_enabled":weather.transport_enabled,"analytical_parity":parity,"updates_usec":stats(updates),"twelve_sample_and_copy_usec":stats(samples),"twelve_bare_analytical_samples_usec":stats(legacy),"present_usec":stats(presentation),"view":view.diagnostics(),"weather":weather.diagnostics()})
		view.clear()
		view.free()
	var source_hashes: Dictionary = {}
	for path: String in ["res://scripts/pixelflyers/atmosphere.gd","res://scripts/pixelflyers/atmosphere_runtime.gd","res://scripts/pixelflyers/atmosphere_view.gd"]:
		source_hashes[path] = FileAccess.get_sha256(path)
	print("LEGACY_WEATHER_ATTRIBUTION "+JSON.stringify({"scope":"Focused headless component timings on concurrent shared host. Render preparation only, no GPU/native/Rapier; not clean end-to-end comparative performance.",
		"source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"source_sha256":source_hashes,
		"fixture_sha256":str(get_script().source_code).sha256_text(),"engine_sha256":FileAccess.get_sha256(OS.get_executable_path()),
		"workload":{"preset":"gusts","seed":713,"extent":[512,512],"host_steps_per_arm":600,"delta":1.0/60.0,
			"samples_per_step":12,"camera_cells":[480,270],"content_pixels":[1726,971]},
		"default_transport":Air.transport_config(Air.preset("gusts",Vector2(512,512))),"results":results},"",true,true))
	quit()
