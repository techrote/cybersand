extends "res://tests/probe_native_step_quiescence_application.gd"

func run_step_phase(label: String, moving: bool, count: int, workers: int, render_hz: int) -> bool:
	var passed: bool = await super.run_step_phase(label,moving,count,workers,render_hz)
	if step_phases.is_empty(): return false
	var costs: Dictionary = step_worker.quiescence_helper_costs()
	step_phases.back()["quiescence_helper_costs"] = costs
	require(costs.errors.is_empty() and costs.rows.size()==count,label+" actual helper costs cover every original Step")
	return passed and failures.is_empty()
