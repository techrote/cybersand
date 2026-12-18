extends "res://tests/test_owner_playthrough_m5.gd"

func run() -> void:
	workshop = Workshop.instantiate()
	root.add_child(workshop)
	workshop.set_process(false)
	workshop._scenario = Gallery.scenario_for_key("fragmentation-tower")
	workshop._workers = 4
	workshop._jam_mode = 1
	workshop._debris_sleep = false
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not args[0].is_valid_int() or int(args[0]) not in workshop.MOTION_RATES:
		push_error("Provide a view rate of 10, 20, 30 or 60 after --")
		quit(2)
		return
	var hz := int(args[0])
	if workshop._motion_rate != 30:
		push_error("Expected 30 Hz default")
		quit(1)
		return
	var choice: int = workshop.MOTION_RATES.find(hz)
	workshop._motion_picker.select(choice)
	workshop._motion_picker.item_selected.emit(choice)
	workshop._replace_world()
	workshop._segments = 4
	await process_frame
	await process_frame
	for id: int in [1,2,3,4]:
		if not await cut_and_release(id,id%2==1):
			print("REFUSED ",id)
			quit(1)
			return
	workshop._present()
	workshop._toggle_pause()
	if args.has("--live"):
		await live(hz)
		return
	fixed(hz)


func fixed(hz: int) -> void:
	var count := 0
	var previous: int = workshop._frame.tick
	var first_tick: int = workshop._world.get_tick_index()
	for frame in range(600):
		workshop._process(1.0/60.0)
		if workshop._world.get_tick_index() != first_tick+frame+1 or workshop._stopped:
			push_error("Stopped advancing at %d" % frame)
			quit(1)
			return
		if workshop._frame.tick != previous:
			previous = workshop._frame.tick
			count += 1
		if frame%60 == 59:
			print("HASH ",frame+1," ",workshop._world.get_physical_state_hash())
	var before: int = workshop._world.get_tick_index()
	workshop._toggle_pause()
	for index in range(20):
		workshop._process(1.0/60.0)
	print("FIXED ",hz," ",count," ",before," ",workshop._frame.tick)
	if count <= 0 or (hz == 10 and count > 100) or workshop._frame.tick != before or workshop._world.get_tick_index() != before or (hz != 10 and count != hz*10):
		quit(2)
		return
	quit(0)


# Measures distinct Workshop publications seen by the scene tree.
# A callback is not a GPU fence or a display scanout.
func live(hz: int) -> void:
	workshop.set_process(true)
	var start := Time.get_ticks_usec()
	var last := start
	var gaps: Array[int] = []
	var previous: int = workshop._frame.tick
	var count := 0
	var first_tick: int = workshop._world.get_tick_index()
	while workshop._world.get_tick_index() < 601 and Time.get_ticks_usec()-start < 40000000:
		await process_frame
		count += 1
		if workshop._stopped:
			break
		if workshop._frame.tick != previous:
			previous = workshop._frame.tick
			var stamp := Time.get_ticks_usec()
			gaps.append(stamp-last)
			last = stamp
	workshop.set_process(false)
	var elapsed := float(Time.get_ticks_usec()-start)/1000000.0
	gaps.sort()
	var n := gaps.size()
	if n == 0 or workshop._stopped or workshop._world.get_tick_index() < 601:
		push_error("Incomplete live route")
		quit(1)
		return
	print("CADENCE ",JSON.stringify({"target":hz,"ticks":workshop._world.get_tick_index()-first_tick,"frames":count,"changes":n,"seconds":elapsed,"median_gap":gaps[n/2],"p95_gap":gaps[n*95/100],"max_gap":gaps.back(),"last_view":previous,"hash":workshop._world.get_physical_state_hash(),"held":workshop._stopped}))
	quit(0)
