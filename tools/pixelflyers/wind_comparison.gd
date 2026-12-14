extends SceneTree

# Same query population, identical configuration, alternating A/B/B/A order.
# Measures pure Wind Lab queries, never coupled World or renderer throughput.
const Baseline = preload("res://scripts/atmosphere_lab/baseline.gd")
const Candidate = preload("res://scripts/atmosphere_lab/candidate.gd")
const COUNT := 8192
const BATCH := 64
var points := PackedVector2Array()
var ticks := PackedInt32Array()
var failures: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func setup(field: RefCounted) -> bool:
	var sources: Array = []
	for i: int in 8:
		var center := Vector2(400.0+980.0*i,500.0)
		sources.append(Baseline.make_primitive("thermal",center,Vector2(180,300),45.0,"thermal-"+str(i)))
		sources.append(Baseline.make_primitive("ridge",center+Vector2(320,320),Vector2(360,340),32.0,"ridge-"+str(i)))
	var config: Dictionary = Baseline.default_config()
	config.primitives = sources
	config.turbulence = 18.0
	if not field.configure(config): return false
	var gust: Dictionary = Baseline.make_primitive("gust",Vector2(2000,500),Vector2(450,300),35.0,"moving-gust")
	gust.propagation = [20.0,0.0]
	gust.lifetime_ticks = 10000
	return field.emit(gust,0)

func quantile(sorted: Array[int], fraction: float) -> float:
	return float(sorted[clampi(ceili(sorted.size()*fraction)-1,0,sorted.size()-1)]) / BATCH

func timed(field: RefCounted, full: bool) -> Dictionary:
	var durations: Array[int] = []
	var total: int = 0
	for start: int in range(0,COUNT,BATCH):
		var begun: int = Time.get_ticks_usec()
		for i: int in range(start,start+BATCH):
			if full: field.sample(points[i],ticks[i])
			else: field.velocity(points[i],ticks[i])
		var elapsed: int = Time.get_ticks_usec()-begun
		total += elapsed
		durations.append(elapsed)
	durations.sort()
	return {"queries":COUNT,"batch_size":BATCH,"total_usec":total,"queries_per_second":COUNT*1000000.0/maxi(1,total),
		"p50_batch_mean_usec":quantile(durations,0.50),"p95_batch_mean_usec":quantile(durations,0.95),
		"p99_batch_mean_usec":quantile(durations,0.99),"max_batch_mean_usec":float(durations[-1])/BATCH}

func run() -> void:
	var old = Baseline.new()
	var new_field = Candidate.new()
	if not setup(old) or not setup(new_field):
		failures.append("Matched configuration refused")
	else:
		for i: int in COUNT:
			points.append(Vector2(float((i*193)%8192),float((i*41)%1024)))
			ticks.append((i*19)%6000)
		for i: int in COUNT:
			var before: Dictionary = old.sample(points[i],ticks[i])
			var after: Dictionary = new_field.sample(points[i],ticks[i])
			if before!=after or not bool(after.valid) or old.velocity(points[i],ticks[i])!=new_field.velocity(points[i],ticks[i]):
				failures.append("Exact output mismatch at "+str(i))
				break
	var rows: Array[Dictionary] = []
	if failures.is_empty():
		for full: bool in [true,false]:
			timed(old,full)
			timed(new_field,full)
			for label: String in ["baseline","candidate","candidate","baseline","candidate","baseline","baseline","candidate"]:
				var row := timed(old if label=="baseline" else new_field,full)
				row.variant = label
				row.mode = "full_sample" if full else "velocity_only"
				rows.append(row)
	var result := {"passed":failures.is_empty(),"failures":failures,"matched_queries":COUNT if failures.is_empty() else 0,
		"rows":rows,"scope":"Pure Wind Lab queries; quantiles of batch-average microseconds, not per-query tails or coupled throughput",
		"engine":Engine.get_version_info().string}
	print("PIXELFLYERS_WIND_COMPARISON "+JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)
