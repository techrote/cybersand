extends "res://tests/test_owner_playthrough_m5.gd"

func fail_route(why:String) -> void:
	print("FAILED ",why," ",workshop._world.get_tick_index()," ",workshop._notice.text)
	quit(1)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var parsed: Variant = JSON.parse_string(args[0]) if args.size() == 1 else null
	if not parsed is Dictionary or parsed.get("jam",-1) not in [0.0,1.0,2.0]:
		push_error("Pass a JSON object with jam set to 0, 1 or 2.")
		quit(2)
		return
	var opts: Dictionary = parsed
	workshop=Workshop.instantiate()
	root.add_child(workshop)
	workshop.set_process(false)
	workshop._scenario=Gallery.scenario_for_key("fragmentation-tower")
	workshop._workers=4
	workshop._jam_mode=int(opts.get("jam",0))
	workshop._debris_sleep=opts.get("sleep",false)
	workshop._replace_world()
	workshop._segments=4
	await process_frame
	await process_frame
	var start:int=Time.get_ticks_usec()
	var times:Array[int]=[]
	var pulses:=0
	var ids:Array=[6,3,1,4,2]
	print("OPTIONS ",opts)
	for id:int in [1,2]:
		if not await cut_and_release(id,id==1):
			fail_route("initial")
			return
	while workshop._world.get_tick_index() <= 72000:
		var t:int=workshop._world.get_tick_index()
		if t in [319,713]:
			workshop._gallery_support_group=0 if t==319 else 1
			var req:Dictionary=workshop._remove_gallery_supports()
			if not req.get("accepted",false) or not await drain() or workshop._cleared_support_groups.size()!=(1 if t==319 else 2):
				fail_route("support")
				return
			if t==713 and not await cut_and_release(6,true):
				fail_route("recut")
				return
		var wall:=Time.get_ticks_usec()
		if t>=2144 and (t-2144)%600==0:
			workshop._selected=ids[pulses%ids.size()]
			workshop._present()
			workshop._impulse_direction=[1,3,0,4,5,0][pulses%6]
			workshop._impulse_speed=[60,18,36,8][pulses%4]
			workshop._pulse_selected()
			if workshop._world.get_tick_index()!=t+1 or workshop._stopped:
				fail_route("pulse "+str(workshop._selected))
				return
			pulses+=1
			print("PULSE ",t," ",workshop._selected," ",workshop._impulse_direction," ",workshop._impulse_speed)
		elif not workshop._step() or workshop._world.get_tick_index()!=t+1:
			fail_route("step")
			return
		times.append(Time.get_ticks_usec()-wall)
		if t%600==0:
			times.sort()
			print("STEP ",t," ",pulses," ",times[times.size()/2]," ",times[int(times.size()*0.95)]," ",times.back()," ",workshop._world.get_physical_state_hash()," ",Time.get_ticks_usec()-start)
			times.clear()
			await process_frame
	print("END ",workshop._world.get_tick_index()," ",pulses)
	quit(0)
