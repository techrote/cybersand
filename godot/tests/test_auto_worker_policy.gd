extends SceneTree

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	# Short stalls can retain debt only at ordinary cadence on an eligible canvas.
	for row in [[50002,16667,true,50001], [200000,16667,true,50001],
			[200001,16667,true,0], [90000,16667,false,0], [90000,8333,true,0],
			[150000,33333,true,0], [0,16667,true,0], [40000,16667,true,40000]]:
		if CyberSimulationWorker.retained_overrun_usec(row[0], row[1], row[2]) != row[3]:
			push_error("Unexpected scheduling debt for %s" % [row])
			quit(1)
			return
	# Logical processors, physical cores (0: not reported), Auto workers.
	for row: Array in [[0,0,2], [1,1,2], [3,3,2], [4,2,4], [8,8,4], [11,0,4], [12,6,8], [12,0,8],
			[12,12,10], [16,8,10], [20,12,16], [24,12,16], [32,16,21], [36,18,24], [48,24,24], [64,32,24], [256,128,24]]:
		var actual: int = int(ClassDB.class_call_static(&"CyberNativeCellWorld", &"auto_worker_threads", row[0], row[1]))
		# Threaded Web shares 32 prewarmed threads between Worlds and stays at six.
		var expected_row: int = mini(row[2], 6) if OS.has_feature("web") else row[2]
		if actual != expected_row:
			push_error("Auto boundary failed: %s -> %d" % [row, actual])
			quit(1)
			return
	ProjectSettings.set_setting("cybersand/native_worker_threads", 0)
	var world: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
	var logical: int = int(ClassDB.class_call_static(&"CyberNativeCellWorld", &"logical_processor_count"))
	var physical: int = int(ClassDB.class_call_static(&"CyberNativeCellWorld", &"physical_core_count"))
	var expected: int = int(ClassDB.class_call_static(&"CyberNativeCellWorld", &"auto_worker_threads", logical, physical))
	if int(world.get_worker_threads()) != expected:
		push_error("Created world ignored Auto")
		quit(1)
		return
	print("Auto boundaries passed; logical=%d physical=%d actual=%d" % [logical, physical, expected])
	quit(0)
