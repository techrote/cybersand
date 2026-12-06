extends SceneTree

const Specimen = preload("res://scripts/mechanical_material_flight_specimen.gd")
var failures: Array[String] = []
var rows: Array[Dictionary] = []

func _initialize() -> void:
	run.call_deferred()

func distribution(samples: Array) -> Dictionary:
	var values: Array = samples.duplicate()
	values.sort()
	var count: int = values.size()
	if count == 0:
		return {}
	return {"count":count,"p50":values[maxi(0,ceili(count * 0.50) - 1)],
		"p95":values[maxi(0,ceili(count * 0.95) - 1)],
		"p99":values[maxi(0,ceili(count * 0.99) - 1)],"worst":values[-1],
		"sum":values.reduce(func(a, b): return a + b,0)}

func run() -> void:
	var specimen: RefCounted = Specimen.new()
	var admission: Dictionary = specimen.initialize(self,1,4)
	if not admission.get("ok",false):
		failures.append("actual specimen admission: " + str(admission))
	var native_start: int = specimen.native.get_tick_index() if admission.get("ok",false) else 0
	var damage: Array[Dictionary] = []
	for interval: int in range(600 if admission.get("ok",false) else 0):
		if interval in [60,90,120]:
			var started: int = Time.get_ticks_usec()
			var changed: Dictionary = specimen.damage("sever_tail" if interval == 120 else "erode_wing")
			damage.append({"interval":interval,"call_usec":Time.get_ticks_usec() - started,
				"ok":changed.get("ok",false),"removed":changed.get("removed",-1)})
			if not changed.get("ok",false):
				failures.append("damage refused: " + str(changed))
				break
		var started: int = Time.get_ticks_usec()
		var result: Dictionary = specimen.turn({"drive":0.0,"steer":0.0,"brake":false})
		var call_usec: int = Time.get_ticks_usec() - started
		if not result.get("ok",false):
			failures.append("actual interval refused: " + str(result))
			break
		if int(result.mechanical_steps) != (interval + 1) * 4 or int(result.native_tick) - native_start != interval + 1:
			failures.append("native/solver clock mismatch")
			break
		var phase: String = "intact" if interval < 60 else ("eroded" if interval < 120 else ("fragments_airborne" if interval < 361 else "landing_and_settling"))
		rows.append({"interval":interval,"phase":phase,"call_usec":call_usec,
			"reported_turn_usec":result.turn_usec,"bodies":result.active_bodies,
			"terrain_response_observations":result.terrain_response_observations})
	var summaries: Array[Dictionary] = []
	for phase: String in ["all","intact","eroded","fragments_airborne","landing_and_settling"]:
		var calls: Array = []
		var internal: Array = []
		for row: Dictionary in rows:
			if phase == "all" or row.phase == phase:
				calls.append(row.call_usec)
				internal.append(row.reported_turn_usec)
		summaries.append({"phase":phase,"public_turn_call_usec":distribution(calls),
			"reported_turn_usec":distribution(internal)})
	var final: Dictionary = specimen.material_snapshot(false) if admission.get("ok",false) else {}
	var wood: int = 0
	for shard: Dictionary in final.get("shards",[]):
		if shard.get("owns_inventory",false):
			for material: int in shard.materials:
				wood += int(material == 7)
	if rows.size() != 600 or wood != 269:
		failures.append("original interval count or surviving Wood differs")
	var retired: Dictionary = specimen.retire()
	if not retired.get("complete",false):
		failures.append("natural retirement incomplete")
	print("MECHANICAL_GLIDER_TURN_LATENCY ",JSON.stringify({
		"ok":failures.is_empty(),"failures":failures,"native_workers":1,"segments_per_interval":4,
		"completed_intervals":rows.size(),"remaining_wood":wood,"damage":damage,"rows":rows,"summaries":summaries,
		"percentile_definition":"nearest rank ceil(p*n); all values microseconds",
		"scope":"one unchanged public glider sequence, shared-host headless process; per-turn consumer cost only, no graphical FPS, legacy equivalence or cross-machine throughput claim",
		"engine":Engine.get_version_info(),"physics_server":PhysicsServer2D.get_class()}))
	quit(0 if failures.is_empty() else 1)
