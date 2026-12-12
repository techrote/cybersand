extends SceneTree

const Capacity = preload("res://scripts/workbench_launch_capacity.gd")
var checks := 0
var failures: Array[String] = []

func require(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message)

func _initialize() -> void:
	var result: Dictionary = Capacity.parse(PackedStringArray(["--workbench"]))
	require(result.accepted and not result.explicit,"absence preserves ordinary capacity default")
	for capacity: int in [1024,2048]:
		result = Capacity.parse(PackedStringArray(["--workbench","--workbench-pressure-gas-capacity=%d" % capacity]))
		require(result.accepted and result.explicit and result.capacity == capacity,"supported explicit capacity %d" % capacity)
	for invalid: String in ["","0","4096","2048.0"," 2048","2048junk","-1024"]:
		result = Capacity.parse(PackedStringArray(["--workbench-pressure-gas-capacity="+invalid]))
		require(not result.accepted and not str(result.error).is_empty(),"invalid capacity refused: "+invalid)
	result = Capacity.parse(PackedStringArray(["--workbench-pressure-gas-capacity=1024","--workbench-pressure-gas-capacity=2048"]))
	require(not result.accepted,"conflicting explicit profiles refused")
	result = Capacity.parse(PackedStringArray(["--workbench-pressure-gas-capacity=2048","--workbench-pressure-gas-capacity=2048"]))
	require(result.accepted and result.capacity == 2048,"repeated identical profile is unambiguous")
	result = Capacity.parse(PackedStringArray(["--unrelated=2048"]))
	require(result.accepted and not result.explicit,"unrelated flags do not select capacity")
	print("WORKBENCH_LAUNCH_CAPACITY_008 ", JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
