extends SceneTree
## Every World turn that is paced at the picture's own rate must reach the
## screen, however unevenly the turns arrive, and a faster World must not push
## pictures beyond the chosen rate.
const Worker = preload("res://scripts/simulation_worker.gd")
const SECOND := 1000000.0

func _initialize() -> void:
	var failures: Array[String] = []
	var random := RandomNumberGenerator.new()
	random.seed = 7
	for hz: float in [30.0,60.0,90.0,240.0]:
		for jitter: float in [0.0,300.0,2000.0]:
			var last := -Worker.DEFAULT_RENDER_SNAPSHOT_INTERVAL_USEC
			var shown := 0
			var naive := 0
			var naive_last := last
			var turns := int(hz*20.0)
			for turn: int in turns:
				var now := roundi(turn*SECOND/hz+random.randf_range(-jitter,jitter))+5000
				if now-last >= Worker.DEFAULT_RENDER_SNAPSHOT_INTERVAL_USEC:
					shown += 1
					last = Worker.render_beat(last,now,Worker.DEFAULT_RENDER_SNAPSHOT_INTERVAL_USEC)
				if now-naive_last >= Worker.DEFAULT_RENDER_SNAPSHOT_INTERVAL_USEC:
					naive += 1
					naive_last = now
			var wanted := minf(hz,60.0)*20.0
			print("%3d turns/s, +-%4d us: %.1f pictures/s (%.1f measured from arrival)" % [hz,jitter,shown/20.0,naive/20.0])
			if shown < wanted-3 or shown > wanted+2:
				failures.append("%d turns/s with %d us jitter showed %d of %d pictures" % [hz,jitter,shown,wanted])
	for failure: String in failures: push_error("RENDER_PICTURE_BEAT: "+failure)
	print("RENDER_PICTURE_BEAT ",failures.size()," failures")
	quit(0 if failures.is_empty() else 1)
