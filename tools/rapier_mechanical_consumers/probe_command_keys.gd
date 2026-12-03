extends SceneTree
# Alternating exact-function timings in one pinned engine process reduce the
# changing host-load confound of separate-process application measurements.
# This is a predicate microbenchmark, never a semantic-throughput admission.
const Reference = preload("res://scripts/rapier_owned_session.gd")
const Candidate = preload("res://qualification/mechanical_command_key_session.gd")
const BATCH: int = 20000
const BLOCKS: int = 12

func _initialize() -> void:
	var reference = Reference.new()
	var candidate = Candidate.new()
	var values: Array[Dictionary] = [
		{"generation":1, "sequence":1, "target_step":1, "commands":[]},
		{"kind":"impulse", "body_id":1, "impulse":Vector2.ONE, "torque":0.0},
		{"kind":"impulse_at", "body_id":1, "impulse":Vector2.ONE, "offset":Vector2.ZERO},
		{"kind":"force", "body_id":1, "force":Vector2.ONE, "torque":0.0},
		{"kind":"force_at", "body_id":1, "force":Vector2.ONE, "offset":Vector2.ZERO},
		{"kind":"torque", "body_id":1, "torque":1.0},
		{"kind":"velocity", "body_id":1, "linear":Vector2.ONE, "angular":0.0},
		{"kind":"sleep", "body_id":1, "sleeping":true}]
	var reference_call: Callable = reference._exact_keys
	var candidate_call: Callable = candidate._exact_keys
	var rows: Array = []
	var failures: Array = []
	for value: Dictionary in values:
		var keys: Array = value.keys()
		for warmup: int in range(2000):
			reference_call.call(value, keys)
			candidate_call.call(value, keys)
		for block: int in range(BLOCKS):
			var order: Array = [reference_call, candidate_call] if block % 2 == 0 else [candidate_call, reference_call]
			for operation: Callable in order:
				var successes: int = 0
				var started: int = Time.get_ticks_usec()
				for index: int in range(BATCH):
					if operation.call(value, keys): successes += 1
				var elapsed: int = Time.get_ticks_usec() - started
				if successes != BATCH: failures.append("exact predicate lost successful records")
				rows.append({"kind":str(value.get("kind", "envelope")), "block":block,
					"variant":"reference" if operation == reference_call else "candidate",
					"calls":BATCH, "elapsed_us":elapsed, "successes":successes})
	print("MECHANICAL_COMMAND_KEY_COST ", JSON.stringify({"ok":failures.is_empty(), "failures":failures,
		"rows":rows, "scope":"Alternating predicate-only CPU timing; no World, solver or rendering throughput claim"}))
	quit(0 if failures.is_empty() else 1)
