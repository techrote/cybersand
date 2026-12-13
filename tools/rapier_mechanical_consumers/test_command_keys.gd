extends SceneTree
const Reference = preload("res://scripts/rapier_owned_session.gd")
const Candidate = preload("res://qualification/mechanical_command_key_session.gd")
var checks: int = 0
var failures: Array[String] = []

func check(value: bool, label: String) -> void:
	checks += 1
	if not value: failures.append(label)

func _initialize() -> void:
	var reference = Reference.new()
	var candidate = Candidate.new()
	var schemas: Array = [
		["generation", "sequence", "target_step", "commands"],
		["kind", "body_id", "impulse", "torque"], ["kind", "body_id", "impulse", "offset"],
		["kind", "body_id", "force", "torque"], ["kind", "body_id", "force", "offset"],
		["kind", "body_id", "torque"], ["kind", "body_id", "linear", "angular"],
		["kind", "body_id", "sleeping"],
		["generation", "physics_step", "native_tick", "native_pending", "response_pending", "material_pending", "replacing"]]
	for keys: Array in schemas:
		var exact: Dictionary = {}
		for key: String in keys: exact[key] = 0
		check(reference._exact_keys(exact, keys), "reference exact")
		check(candidate._exact_keys(exact, keys), "candidate exact")
		var reversed: Array = keys.duplicate()
		reversed.reverse()
		check(candidate._exact_keys(exact, reversed), "key order is immaterial")
		for key: String in keys:
			var missing: Dictionary = exact.duplicate()
			missing.erase(key)
			check(not reference._exact_keys(missing, keys), "reference missing field")
			check(not candidate._exact_keys(missing, keys), "candidate missing field")
			missing["unexpected"] = 0
			check(not candidate._exact_keys(missing, keys), "equal size does not admit wrong field")
		var extra: Dictionary = exact.duplicate()
		extra["unexpected"] = 0
		check(not candidate._exact_keys(extra, keys), "extra field refused")
		var name_keys: Dictionary = {}
		for key: String in keys: name_keys[StringName(key)] = null
		check(candidate._exact_keys(name_keys, keys) == reference._exact_keys(name_keys, keys),
			"String and StringName equality preserves existing semantics")
	check(candidate._exact_keys({}, []), "empty internal schema matches")
	check(not candidate._exact_keys({"unrequested":1}, []), "nonempty internal schema refuses")
	print("MECHANICAL_COMMAND_KEYS ", JSON.stringify({"ok":failures.is_empty(), "checks":checks, "failures":failures}))
	quit(0 if failures.is_empty() else 1)
