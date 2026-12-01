extends SceneTree
# Development sensitivity experiment. Changed geometry/configuration specimens
# must not be mixed into the matched architecture ranking as equal fixtures.
const Fixture = preload("res://track_lab/fixture.gd")
var rows: Array[Dictionary] = []

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var variants: Array[Dictionary] = [
		{"id":"baseline", "config":{}, "courses":["flat","bumps","drop","step"]},
		{"id":"soft_spring", "config":{"spring_rate":55.0}, "courses":["flat","bumps"]},
		{"id":"stiff_spring", "config":{"spring_rate":220.0}, "courses":["flat","bumps"]},
		{"id":"low_damping", "config":{"damping":4.0}, "courses":["flat","bumps"]},
		{"id":"high_damping", "config":{"damping":40.0}, "courses":["flat","bumps"]},
		{"id":"short_travel", "config":{"rest_length":4.0,"travel":6.0}, "courses":["flat","bumps"]},
		{"id":"long_travel", "config":{"rest_length":11.0,"travel":16.0}, "courses":["flat","bumps"]},
		{"id":"preload", "config":{"preload":40.0}, "courses":["flat","bumps"]},
		{"id":"two_wheels", "config":{"wheel_count":2,"spring_rate":220.0,"damping":32.0}, "courses":["flat","bumps"]},
		{"id":"six_small_wheels", "config":{"wheel_count":6,"radius":2.8,"spring_rate":73.333333,"damping":10.666667}, "courses":["flat","bumps"]},
		{"id":"high_speed", "config":{"max_speed":92.0}, "courses":["flat","drop"]}]
	for architecture: String in ["wheels","bogie"]:
		for variant: Dictionary in variants:
			for course: String in variant.courses:
				await _trial(architecture, course, variant)
	var result: Dictionary = {"schema":"track-lab-wheel-sensitivity-v1", "rows":rows,
		"engine":Engine.get_version_info(), "scope":"development sensitivity, no equal-config ranking"}
	var output: String = "/tmp/track-lab-wheel-sweep.json"
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output="): output = argument.trim_prefix("--output=")
	var file := FileAccess.open(output, FileAccess.WRITE)
	if file != null: file.store_string(JSON.stringify(result, "  "))
	print("TRACK_WHEEL_SWEEP " + JSON.stringify(result))
	quit(0)

func _trial(architecture: String, course: String, variant: Dictionary) -> void:
	var fixture: Node2D = Fixture.new()
	root.add_child(fixture)
	var error: Error = fixture.configure(architecture, course, "rock", variant.config)
	if error != OK:
		rows.append({"architecture":architecture,"course":course,"variant":variant.id,"fault":"configure:"+str(error)})
		fixture.shutdown()
		fixture.free()
		await process_frame
		return
	await process_frame
	var tick_us: Array[int] = []
	var model_us: Array[int] = []
	var solver_us: Array[float] = []
	var max_speed: float = 0.0
	var max_pitch: float = 0.0
	var max_omega: float = 0.0
	var max_power: float = 0.0
	var saturated: int = 0
	var contact_ticks: int = 0
	var slip_sum: float = 0.0
	var final: Dictionary = {}
	var trace: Array[Dictionary] = []
	var initial_x: float = float(fixture.course.spawn.x)
	for tick: int in range(900):
		var command: Dictionary = {} if tick < 240 else {"left":1.0,"right":1.0} if tick < 780 else {"brake":true}
		final = fixture.advance(command)
		tick_us.append(int(final.total_tick_us))
		model_us.append(int(final.mechanics_us))
		solver_us.append(float(final.solver_us))
		max_speed = maxf(max_speed,float(final.max_body_speed))
		max_pitch = maxf(max_pitch,absf(float(final.pitch)))
		max_omega = maxf(max_omega,float(final.max_body_angular_speed))
		max_power = maxf(max_power,float(final.diagnostics.engine_power))
		contact_ticks += int(int(final.footprint_contacts) > 0)
		slip_sum += float(final.slip_abs_mean)
		for spring: Dictionary in final.diagnostics.spring_rows:
			if bool(spring.get("saturation",false)):
				saturated += 1
				break
		if tick % 90 == 0 or tick == 899:
			trace.append({"tick":tick+1,"x":final.position.x,"y":final.position.y,
				"vx":final.velocity.x,"vy":final.velocity.y,"pitch":final.pitch,"contacts":final.footprint_contacts})
		if not str(final.fault).is_empty(): break
	tick_us.sort()
	model_us.sort()
	solver_us.sort()
	var n: int = tick_us.size()
	rows.append({"architecture":architecture,"variant":variant.id,"course":course,
		"overrides":variant.config,"initial_assembly":fixture.initial_assembly,
		"ticks":n,"distance":float(final.position.x)-initial_x,"max_pitch":max_pitch,
		"max_body_speed":max_speed,"max_body_omega":max_omega,"max_power":max_power,
		"saturated_ticks":saturated,"contact_ticks":contact_ticks,"slip_abs_mean":slip_sum/maxi(n,1),
		"tick_us_p50":tick_us[n/2],"tick_us_p95":tick_us[mini(n-1,int(n*0.95))],
		"model_us_p50":model_us[n/2],"solver_us_p50":solver_us[n/2],
		"end_vx":final.velocity.x,"end_vy":final.velocity.y,
		"fault":final.fault,"trace":trace})
	fixture.shutdown()
	fixture.free()
	await process_frame
