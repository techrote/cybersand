extends "res://scripts/rapier_owned_session.gd"
# Isolated measurement candidate; no production selection is implied.
# Dictionary.has_all performs the same membership predicate inside the engine.
func _exact_keys(value: Dictionary, keys: Array) -> bool:
	return value.size() == keys.size() and value.has_all(keys)
