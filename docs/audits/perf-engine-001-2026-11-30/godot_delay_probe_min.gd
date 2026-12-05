extends SceneTree
# Minimise the window, then sample OS.delay_usec(250) once per second for 12 s.
var _t0 := 0
var _next := 0
func _measure(label: String) -> void:
	var v: Array[int] = []
	for i in 100:
		var a := Time.get_ticks_usec()
		OS.delay_usec(250)
		v.append(Time.get_ticks_usec() - a)
	v.sort()
	print("DELAY %s p50 %.2f p95 %.2f ms" % [label, v[50] / 1000.0, v[95] / 1000.0])

func _initialize() -> void:
	_t0 = Time.get_ticks_msec()
	_measure("before")
	if OS.get_environment("PROBE_MIN") == "1":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MINIMIZED)

func _process(_d: float) -> bool:
	var s := (Time.get_ticks_msec() - _t0) / 1000
	if s >= _next:
		_measure("t=%ds mode=%d" % [s, DisplayServer.window_get_mode()])
		_next += 2
	return s >= 12
