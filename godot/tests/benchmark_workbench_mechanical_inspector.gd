extends SceneTree

# Matched observation-cost control. Both paths inspect the identical completed
# native/Rapier World; only the UI's value extraction differs. These development
# timings are not an owned/legacy simulation-throughput qualification.
const Component = preload("res://scripts/workbench_mechanical_material.gd")
const SAMPLE_PAIRS: int = 61
const CALLS_PER_SAMPLE: int = 32
var failures: Array[String] = []
var records: Array[Dictionary] = []
var _sink: float = 0.0


func _initialize() -> void:
	call_deferred("run")


func check(value: bool, label: String) -> bool:
	if not value:
		failures.append(label)
	return value


func original_inspector(component: RefCounted, id: int) -> Dictionary:
	var frame: Dictionary = component.frame()
	for row: Dictionary in frame.get("shards",[]):
		if int(row.id) == id:
			return row
	return {}


func sample(component: RefCounted, id: int, original: bool) -> float:
	var started: int = Time.get_ticks_usec()
	for call: int in range(CALLS_PER_SAMPLE):
		var value: Dictionary = original_inspector(component,id) if original else component.body_summary(id)
		_sink += float(value.get("mass",0.0)) + float(value.get("inertia",0.0))
	return float(Time.get_ticks_usec() - started) / float(CALLS_PER_SAMPLE)


func quantile(values: Array[float], probability: float) -> float:
	var position: float = probability * float(values.size() - 1)
	var lower: int = floori(position)
	var upper: int = mini(lower + 1,values.size() - 1)
	return lerpf(values[lower],values[upper],position - float(lower))


func summarize(values: Array[float]) -> Dictionary:
	var ordered: Array[float] = values.duplicate()
	ordered.sort()
	return {"p50_usec":quantile(ordered,0.50),"p95_usec":quantile(ordered,0.95),
		"p99_usec":quantile(ordered,0.99),"worst_usec":ordered.back(),"samples_usec":values}


func population(count: int) -> void:
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	if not check(world.diagnostic_reset({"extent":Vector2i(512,512),"workbench":true,"workers":1}),"actual benchmark World"):
		return
	world.set_simulation_window_enabled(false)
	check(world.diagnostic_fill_rect(Vector2i(0,492),Vector2i(512,4),1),"rooted benchmark terrain")
	for index: int in range(count):
		check(world.diagnostic_fill_rect(Vector2i(20 + (index % 4) * 120,20 + (index / 4) * 95),Vector2i(48,16),7),
			"benchmark actual native Wood")
	check(world.simulation_tick(),"benchmark completed admission frontier")
	var host := Node.new()
	root.add_child(host)
	var component: RefCounted = Component.new()
	var initialized: Dictionary = component.initialize(host,world,Rect2i(0,0,512,512),0.0)
	if not check(initialized.get("accepted",false),"benchmark same-World component"):
		host.free()
		return
	check(component.synchronize().get("accepted",false),"benchmark coherent population admission")
	check(int(component.status().body_count) == count,"benchmark exact admitted population")
	var id: int = 0
	for body: Dictionary in component.presentation_bodies():
		id = maxi(id,int(body.id))
	for mode: String in ["paused","running_interleaved"]:
		var old_values: Array[float] = []
		var new_values: Array[float] = []
		var native_interval_usec: Array[float] = []
		for warmup: int in range(8):
			sample(component,id,true)
			sample(component,id,false)
		var tick_before: int = int(world.get_tick_index())
		for pair: int in range(SAMPLE_PAIRS):
			if mode == "running_interleaved":
				var interval_started: int = Time.get_ticks_usec()
				if not check(component.advance(4).get("accepted",false),"running actual native/mechanical interval"):
					break
				native_interval_usec.append(float(Time.get_ticks_usec() - interval_started))
			var actual: Dictionary = original_inspector(component,id)
			var brief: Dictionary = component.body_summary(id)
			for field: String in ["id","generation","structural","mass","inertia","com_x","com_y",
					"material_revision","geometry_revision","applied_physics_revision","pose_serial",
					"position_x","position_y","rotation","vx","vy","sleeping"]:
				check(actual.get(field) == brief.get(field),"scalar observation agrees with original completed frame: " + field)
			var native_tick: int = int(world.get_tick_index())
			var revision: int = int(world.revision)
			if pair % 2 == 0:
				old_values.append(sample(component,id,true))
				new_values.append(sample(component,id,false))
			else:
				new_values.append(sample(component,id,false))
				old_values.append(sample(component,id,true))
			check(int(world.get_tick_index()) == native_tick and int(world.revision) == revision,
				"paired inspector reads change no native time or revision")
		var old_summary: Dictionary = summarize(old_values)
		var new_summary: Dictionary = summarize(new_values)
		records.append({"population":count,"body_area":768,"mode":mode,"paired_samples":old_values.size(),
			"calls_per_sample":CALLS_PER_SAMPLE,"native_tick_before":tick_before,"native_tick_after":world.get_tick_index(),
			"original_full_frame":old_summary,"scalar_body_summary":new_summary,
			"scalar_over_original_p50":float(new_summary.p50_usec) / maxf(float(old_summary.p50_usec),0.000001),
			"intervals":summarize(native_interval_usec) if not native_interval_usec.is_empty() else {}})
	check(component.stop().get("accepted",false),"benchmark natural owner retirement")
	check(component.body_summary(id).is_empty(),"retired inspector has no stale completed body")
	host.free()


func run() -> void:
	for count: int in [0,1,4,8,12,16]:
		population(count)
	print("WORKBENCH_MECHANICAL_INSPECTOR ",JSON.stringify({"ok":failures.is_empty(),"failures":failures,
		"scope":"development matched inspector extraction cost; no complete simulation throughput claim",
		"alternating_order":true,"sample_units":"batch mean microseconds per observer call",
		"native_workers":1,"segments":4,"records":records,"sink":_sink}))
	quit(0 if failures.is_empty() else 1)
