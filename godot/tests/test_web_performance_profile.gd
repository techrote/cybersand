extends SceneTree
## Exercise both runtime policy branches on the pinned desktop engine without
## constructing a World. Compatibility was previously reachable only in Web.
const Probe = preload("res://scripts/web_performance_probe.gd")

var checks := 0
var failures: Array[String] = []


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		push_error(message)


func _initialize() -> void:
	var compatibility: Array[int] = Probe.worker_requests(false)
	var threaded: Array[int] = Probe.worker_requests(true)
	_check(compatibility == [1], "Compatibility reaches a single native owner request")
	_check(compatibility.get_typed_builtin() == TYPE_INT,
		"Compatibility returns a typed array instead of a ternary literal")
	_check(threaded == [1,2,4,6,0], "Threaded reference keeps every declared request including automatic")
	_check(threaded.get_typed_builtin() == TYPE_INT, "Threaded requests retain their element type")
	compatibility[0] = 9
	threaded.clear()
	_check(Probe.worker_requests(false) == [1],
		"Each compatibility experiment receives independent policy storage")
	_check(Probe.worker_requests(true) == [1,2,4,6,0],
		"Each threaded experiment preserves the original constant policy")
	print("Web performance profile: %d checks, %d failures" % [checks,failures.size()])
	quit(0 if failures.is_empty() else 1)
