extends "res://qualification/phase_observation_probe.gd"

var phase_cost_samples: Array = []

func one_tick(index: int) -> void:
	if bridge != null and bridge.has_method("phase_reset"): bridge.phase_reset()
	super.one_tick(index)
	if index < int(config.warmup): return
	var sample: Dictionary = {"tick": index + 1, "instrumented": false}
	if bridge != null and bridge.has_method("phase_snapshot"):
		sample.merge(bridge.phase_snapshot())
		sample.instrumented = true
	phase_cost_samples.append(sample)

func finish(report: Dictionary) -> void:
	report.phase_cost_schema = "cybersand.rapier-production.phase-cost.v1"
	report.phase_cost_samples = phase_cost_samples
	report.phase_cost_scope = "Diagnostic subclass timings include wrapper overhead; nested phase costs overlap. Uninstrumented controls retain the same physical oracle and inclusive transaction clock."
	super.finish(report)
