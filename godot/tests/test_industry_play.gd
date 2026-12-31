extends "res://tests/test_deckwalker_play.gd"


func equipment() -> Dictionary:
	return bench.actor_observation(1).get("equipment",{})


func report(stage: String) -> void:
	var gear := equipment()
	var machine_info := []
	for u: Dictionary in gear.get("machines",{}).get("units",[]):
		machine_info.append("%d %s x%d (%d)" % [u.id,u.state,u.cycles,u.stored])
	print("INDUSTRY ",stage," ",bench.goal.accepted_root(1)," ",gear.get("name")," ",gear.get("last_result")," ",machine_info)


func exercise() -> void:
	var strip: Control = bench.deckwalker
	if not check(bench.applied.get("deckwalker",{}).has("industry"),"Industry installed"): return
	var lab_start := "--map=equipment-lab" in OS.get_cmdline_user_args()
	var start: Dictionary = bench.authored_start().duplicate(true)
	var layer: Dictionary = bench.strata.document()
	var cells: PackedByteArray = bench._material_baseline.cells
	var label := "Industry-check-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	var why := Doc.write_named(label,start,{},bench._material_baseline,layer,false)
	if not check(why.is_empty(),"save "+why): return
	var restored := Doc.read_named(label)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Setup._path(label)))
	if not check(restored.get("layered",false),"saved district decoded"): return
	check(restored.document==layer and restored.baseline.cells==cells,"every Play and layer byte")
	check(restored.setup==Setup.canonical_start(JSON.parse_string(JSON.stringify(start,"",true,true))),"round trip")
	await capture("lab-start" if lab_start else "industry-start")
	if not check(bench.toggle_pause(),"play"): return
	controller.turn_finished.connect(record)
	if not await turns(22): return
	report("settled")
	await capture("lab-run" if lab_start else "industry-run")
	if not lab_start:
		tap(KEY_I)
		await turns(5)
		report("selector")
	key(KEY_SPACE,true)
	key(KEY_D,true)
	await turns(13)
	key(KEY_SPACE,false)
	key(KEY_D,false)
	tap(KEY_COMMA)
	await turns(6)
	key(KEY_M,true)
	await turns(19)
	key(KEY_M,false)
	await turns(35)
	report("after use")
	await capture("lab-live" if lab_start else "industry-live")
	check(bench.toggle_pause(),"pause")
	times.sort()
	if times.size()>0:
		var perf := {"turns":times.size(),"median_us":times[times.size()/2],"p95_us":times[int(times.size()*0.95)],"max_us":times[-1]}
		records.append(perf)
		print("PERF ",perf)
	if not check(strip.open_lab(),"open Equipment Lab"): return
	var lab: Window = strip.lab
	for i: int in 5:
		lab.tabs.current_tab = i
		if i==1:
			lab.editor._mode.select(2)
			lab.editor._mode.item_selected.emit(2)
		await process_frame
		await process_frame
		await capture("industry-tab%d" % i,lab)
		print("PANEL ",i," ",lab.size," ",lab.tabs.get_child(i).get_child(0).get_combined_minimum_size())
	lab.editor._load_preset(1)
	lab.editor._equip()
	lab._job.select(4)
	lab._job.item_selected.emit(4)
	var previous: int = host.get_instance_id()
	if not check(lab.apply_start(),"apply "+lab._message.text): return
	if not await replacement(previous): return
	check(bench.applied.deckwalker.industry.tools.mode=="finite","finite restart")
	check(bench.applied.deckwalker.kit.items.front()=="sand_scatter","preset equipped")
	if not check(bench.route._rows.size()==1 and bench.route._rows[0].action=="produce","authored contract"): return
	check(bench.route._rows[0].region==[1220,657,5,3],"contract follows selected grinder footprint")
	if host.paused and not check(bench.toggle_pause(),"play edited start"): return
	if not await turns(52): return
	check(bench.route.progress==1 and bench.route.receipts.size()==1,"new accepted mill batch completes contract")
	var item := equipment()
	check(item.stock.mode=="finite" and item.stock.amounts.get(2)==32 and item.name=="Scree curtain","starting supplies installed")
	key(KEY_M,true)
	await turns(21)
	key(KEY_M,false)
	await turns(5)
	var after := equipment()
	print("FINITE ",after.stock," ",after.last_receipt)
	check(after.charge<item.charge and after.stock.amounts.get(2)<32,"real accepted scatter consumes Sand and charge")
	check(bench.applied.deckwalker.industry.tools.stock.start["2"]==32,"play cannot rewrite authored bins")
	await capture("industry-finite")
	previous = host.get_instance_id()
	if not check(bench.deckwalker.retry(),"restart after consumption"): return
	if not await replacement(previous): return
	check(bench.route.progress==0 and bench.route.receipts.is_empty(),"no completion retained")
	if host.paused and not check(bench.toggle_pause(),"fresh play"): return
	if not await turns(7): return
	check(equipment().stock.amounts.get(2)==32,"retry rebuilds authored stock")
