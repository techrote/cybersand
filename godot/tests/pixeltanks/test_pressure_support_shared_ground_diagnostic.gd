extends "res://tests/pixeltanks/test_pressure_support_product_proofs.gd"
# Diagnostic-only isolated two-heavy native/Rapier case. Retains all physical
# assertions from the full product proof but does not turn a known failure into
# a pass. Exact-qualified V3 runtime and current GDScript receipt are reported.
func _run() -> void:
	var before: int = root.get_child_count()
	await _shared_ground_case()
	check(root.get_child_count()==before,"shared-ground diagnostic retires runtime")
	print("PRESSURE_SUPPORT_SHARED_GROUND_DIAGNOSTIC "+JSON.stringify({
		"schema":1,
		"source":OS.get_environment("MECHANOGENESIS_SOURCE_SHA"),
		"checks":checks,
		"failures":failures,
		"steps":total_steps,
		"evidence":evidence,
		"mechanical_admission":failures.is_empty(),
	}))
	# Exit zero as a diagnostic-only workflow; negative predicates remain raw.
	quit(0)
