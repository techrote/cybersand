extends SceneTree
## Exact opt-in and instance isolation; independent probes retain pixel proofs.
const Cache = preload("res://scripts/palette_presentation_cache.gd")
var checks := 0
var failures: Array[String] = []

func check(value: bool, message: String) -> void:
	checks += 1
	if not value: failures.append(message)

func _initialize() -> void:
	var ordinary := Cache.new()
	var experimental := Cache.new()
	check(ordinary.rendering_contract == Cache.RenderingContract.SELECTED_SHADER,
		"ordinary callers preserve their selected shader by default")
	for value: String in ["", "0", "false", "true", "01", "1 ", " 1"]:
		check(Cache.contract_for_environment(value) == Cache.RenderingContract.SELECTED_SHADER,
			"only the documented explicit value opts in: " + value)
	experimental.rendering_contract = Cache.contract_for_environment("1")
	check(experimental.rendering_contract == Cache.RenderingContract.CANONICAL_FULL_HISTORY,
		"explicit value 1 selects canonical full history")
	check(experimental.status().rendering_contract == "canonical_full_history",
		"diagnostics identify the experimental contract")
	check(experimental.status().experimental_full_history,
		"experimental state remains inspectable")
	check(ordinary.status().rendering_contract == "selected_shader"
		and not ordinary.status().experimental_full_history,
		"one caller opting in cannot change another caller's contract")
	print("PALETTE_RENDERING_CONTRACT_TEST ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
