extends SceneTree

# DIAGNOSTIC ONLY (megaflora-mature-response-001). Headless synthetic probe of the
# simulation worker's Workbench pacing arithmetic: 16667 us deadlines, 250 us
# CyberNativeCellWorld.precise_delay_usec polls, debt dropped beyond
# MAX_BACKLOG_TICKS intervals. CPU-bound hog threads stand in for software
# rasterizer threads. Not a CyberSand World, renderer or case measurement.
const INTERVAL := 16667
const POLL := 250
var _stop := false
var _hog_threads: Array[Thread] = []

func _hog() -> void:
	var x := 0
	while not _stop:
		for i in 20000: x = (x*1103515245+12345) & 0x7fffffff

func _pacer(backlog: int, seconds: float) -> Dictionary:
	var started := Time.get_ticks_usec()
	var next := started
	var ticks := 0
	var overruns := 0
	var dropped := 0
	var max_gap := 0
	var gaps_over_50 := 0
	var last_turn := started
	while Time.get_ticks_usec()-started < int(seconds*1000000.0):
		var turn := Time.get_ticks_usec()
		var gap := turn-last_turn
		max_gap = maxi(max_gap,gap)
		if gap > 50000: gaps_over_50 += 1
		last_turn = turn
		ticks += 1
		next += INTERVAL
		var now := Time.get_ticks_usec()
		while now < next:
			CyberNativeCellWorld.precise_delay_usec(POLL)
			now = Time.get_ticks_usec()
		if now-next > INTERVAL*backlog:
			overruns += 1
			dropped += (now-next)/INTERVAL
			next = now
	var elapsed := float(Time.get_ticks_usec()-started)/1000000.0
	return {"ticks":ticks,"elapsed_s":elapsed,"tps":float(ticks)/elapsed,"overruns":overruns,
		"dropped_ticks":dropped,"max_gap_ms":float(max_gap)/1000.0,"gaps_over_50ms":gaps_over_50}

func _initialize() -> void:
	var hogs := int(OS.get_environment("PROBE_HOGS"))
	var backlog := int(OS.get_environment("PROBE_BACKLOG")) if not OS.get_environment("PROBE_BACKLOG").is_empty() else 3
	var priority := Thread.PRIORITY_HIGH if OS.get_environment("PROBE_PRIORITY") == "high" else Thread.PRIORITY_NORMAL
	var seconds := float(OS.get_environment("PROBE_SECONDS")) if not OS.get_environment("PROBE_SECONDS").is_empty() else 20.0
	for i in hogs:
		var t := Thread.new()
		t.start(_hog)
		_hog_threads.append(t)
	var pacer := Thread.new()
	pacer.start(_pacer.bind(backlog,seconds),priority)
	var result: Dictionary = pacer.wait_to_finish()
	_stop = true
	for t in _hog_threads: t.wait_to_finish()
	result.merge({"os":OS.get_name(),"hogs":hogs,"backlog":backlog,"priority":"high" if priority==Thread.PRIORITY_HIGH else "normal",
		"processors":OS.get_processor_count(),"diagnostic_only":true})
	print("PACING_PROBE ",JSON.stringify(result))
	quit(0)
