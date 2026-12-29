extends "res://tests/test_pixelboats_workbench.gd"

# --live streams into a running map. Paused arms also verify the complete
# stored plane byte-for-byte against the source rather than a render hash.
const STRIDE := preload("res://scripts/workbench_material_baseline.gd").STRIDE
const Source = preload("res://scripts/workbench_frontier_source.gd")
const Frontier = preload("res://scripts/workbench_frontier.gd")
const FrontierQueue = preload("res://scripts/workbench_frontier_queue.gd")
var mode := "procedural"
var live := false
var flow: Node
var run_begin := 0
var digest := ""
var census := {}

var gaps: Array[int] = []
var last := 0
var started := 0
var elapsed := 0
var ticks := 0

func run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--frontier="): mode = arg.trim_prefix("--frontier=")
		if arg=="--live": live = true
	root.size = Vector2i(1600,900)
	set_meta("cybersand_feature","shared_workbench")
	set_meta("cybersand_frontier",mode)
	host = load("res://main.tscn").instantiate()
	root.add_child(host)
	var ok := false
	if await until(func() -> bool: return host.shared_workbench!=null,"Workbench opens"):
		ui = host.shared_workbench
		flow = ui.frontier
		if await until(func() -> bool: return flow.raw or flow.queue!=null,"Ridgeline activates"): ok = await exercise_strip()
	check(ok,"Frontier completed / "+str(ui.message if ui!=null else "no host"))
	var result := {"mode":mode,"live":live,"checks":checks,"failures":failures,"passed":failures.is_empty(),
		"started":started,"elapsed":elapsed,"ticks":ticks,"digest":digest,"census":census,"phases":phases,"screenshots":screenshots,
		"native":_native_sha256,"godot":Engine.get_version_info().hash,"platform":OS.get_name(),
		"revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"headless":DisplayServer.get_name()=="headless"}
	print("WB_FRONTIER ",JSON.stringify(result))
	result["records"] = flow.records
	result["discarded"] = flow.discarded_pages
	result["discarded_producer_usec"] = flow.discarded_usec

	result["terminal"] = flow.terminal_receipt
	result["frame_usec"] = gaps
	if not output.is_empty():
		var file := FileAccess.open(output.path_join("frontier.json"),FileAccess.WRITE)
		file.store_string(JSON.stringify(result))
		file.close()
	host.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures.is_empty() else 1)

func _all() -> bool:
	return flow.queue==null or (flow.waiting<0 and flow.in_flight<0 and flow._next()<0)

func _frame() -> void:
	var now := Time.get_ticks_usec()
	if last>0: gaps.append(now-last)
	last = now

func _retirement_cases() -> void:
	# Isolated producer failure. Deliberately withhold worker acknowledgement
	# across two process frames. No World access or simulation writes.
	var probe := Frontier.new()
	probe.queue = FrontierQueue.new(1)
	probe.in_flight = 0
	probe.thread = Thread.new()
	if check(probe.thread.start(Source.produce.bind("unknown",0)) == OK,"start invalid source control"):
		if await until(func() -> bool: return not probe.thread.is_alive(),"source refusal ready"):
			probe._process(0.0)
			probe._process(0.0)
			check(probe.thread==null and probe.in_flight<0 and not probe.queue.state().reason_closed.is_empty()
				and not probe.queue.state().retired,"refusal drains without relaunching")
	probe.close()
	check(probe.terminal_receipt.get("status")=="cancelled" and probe.seen.is_empty(),"no receipt credit on producer failure")
	probe.free()

	# The producer has finished on the opposite shore. The camera is back at
	# the west end before offer. Nothing can be credited, queued or retired.
	probe = Frontier.new()
	probe.wb = ui
	probe.mode = "procedural"
	probe.queue = FrontierQueue.new(host.last_uploaded_world_generation)
	probe.in_flight = Source.COUNT-1
	probe.thread = Thread.new()
	if check(probe.thread.start(Source.produce.bind(probe.mode,probe.in_flight)) == OK,"launch private east page"):
		if await until(func() -> bool: return not probe.thread.is_alive(),"private page ready"):
			probe._process(0.0)
			check(probe.discarded_pages==1 and probe.page.is_empty() and probe.waiting==-1
				and probe.seen.is_empty() and probe.records.is_empty() and not probe.queue.state().busy
				and probe.queue.state().reason_closed.is_empty() and probe._next()==0,"discard unoffered page after reversal")
	probe.close()
	probe.free()

	# Replay a real installation reply with the stop racing receipt consumption,
	# then exercise partial and unclaimed packet accounting independently.
	var record: Dictionary = flow.records[0]
	var reply: Dictionary = record.install.duplicate()
	reply.retired = true
	reply.reason_closed = "Stopped"
	probe = Frontier.new()
	probe.waiting = record.index
	probe.page = record.duplicate()
	probe._record_retirement(reply)
	probe._record_retirement(reply)
	check(probe.seen.has(record.index) and probe.records.size()==1 and probe.terminal_receipt.is_empty(),
		"completed page credited once on retirement")
	probe.waiting = record.index+1
	probe._record_retirement(reply)
	check(probe.terminal_receipt.status=="cancelled" and probe.terminal_receipt.written==0,
		"unclaimed packet never copies preceding receipt")
	probe.free()
	probe = Frontier.new()
	probe.waiting = record.index
	probe.page = record.duplicate()
	reply.merge({"status":"writing","checked":98,"written":96,"skipped":2},true)
	probe._record_retirement(reply)
	var partial := probe.terminal_receipt
	check(partial.status=="partial" and partial.written==96 and partial.checked==98 and partial.skipped==2
		and partial.sha256==record.sha256 and probe.seen.is_empty() and probe.page.is_empty(),
		"partial packet retained without replay or completion")
	probe.free()

func exercise_strip() -> bool:
	if not check(ui.applied.actors.is_empty() and ui.simulation_scope.mode=="tiles","fresh actor-free tile mode"): return false
	var gen: int = host.last_uploaded_world_generation
	if live and not ui.toggle_pause(): return false
	started = Time.get_ticks_usec()
	process_frame.connect(_frame)
	for i: int in 8:
		if i>0: flow.move(1)
		var begin := Time.get_ticks_usec()
		if not await until(_all,"install district "+str(i)): return false
		if not check(flow.queue!=null and flow.seen.size()==(32 if mode=="whole" else mini(32,i*4+6)),
				"visit "+str(i)+" / "+str(flow.retired)+" n="+str(flow.seen.size())+" / "+str(host.camera_origin)): return false
		phases.append({"district":i,"usec":Time.get_ticks_usec()-begin,"tick":native_tick(),"seen":flow.seen.size()})
	elapsed = Time.get_ticks_usec()-started
	ticks = native_tick()
	process_frame.disconnect(_frame)
	if live and not ui.toggle_pause(): return false
	if not await until(func()->bool: return host.latest_snapshot.paused and not ui.busy(),"paused"): return false
	if not check((ticks>0)==live and flow.records.size()==32,"all tiles in one generation"): return false
	for r: Dictionary in flow.records:
		if not check(r.install.requested==r.install.written+r.install.skipped and r.install.checked==r.install.requested and (live or r.install.skipped==0),"tile receipt "+str(r.index)): return false
	var previous := 7
	for index: int in [3,1,7,0]:
		flow.move(index-previous)
		previous = index
		for frame: int in 4: await process_frame
		if not check(_all() and flow.records.size()==32 and host.last_uploaded_world_generation==gen,"revisit retains installation"): return false
		await capture("district-"+str(index))
	flow.finish()
	if not await until(func() -> bool: return flow.queue==null,"producer stopped"): return false
	if not check("Flatten" in ui._save_block_reason(),"no empty authored save"): return false
	if not live and mode=="procedural":
		await _retirement_cases()
		# Ordinary settings replace the native owner while retaining live terrain.
		# Keep the save fence until the byte-for-byte comparison below.
		if not check(ui.apply_settings(),"apply settings to streamed cells / "+str(ui.message)): return false
		if not await until(func() -> bool: return not ui.busy() and host.last_uploaded_world_generation!=gen,
				"retained terrain installed in new owner"): return false
		if not check(ui.simulation_scope.mode=="tiles" and ui.simulation_scope.generation==host.last_uploaded_world_generation,
				"rebind buffered tiles to retained terrain"): return false

		if not check(flow.raw and flow.queue==null and flow.row.is_visible_in_tree() and "Flatten" in ui._save_block_reason(),
				"retained owner keeps Flatten action and blocks bare start"): return false
		var path := Setup._path(ui._name.text)
		if not check(not FileAccess.file_exists(path),"isolated refusal witness"): return false
		if not check(not ui.save_setup() and "Flatten" in ui.message and not FileAccess.file_exists(path),
				"real Save refused without writing an empty recipe"): return false
	var requested: Dictionary = ui.request_flatten()
	if not check(requested.get("status")!="refused","adopt captured plane / "+str(requested)): return false
	if not await until(func()->bool: return not ui.is_flatten_pending(),"capture completes"): return false
	if not check(not flow.raw and not ui._material_baseline.is_empty(),"flatten completed / "+str(ui.get_flatten_status())): return false
	digest = ui._material_baseline.sha256
	var cells := PackedByteArray()
	cells.resize(4096*512*STRIDE)
	for i: int in 32:
		for r: Array in Source.produce("procedural",i).runs:
			var material := CyberMaterialFinish.material_of(r[4])
			var finish := CyberMaterialFinish.finish_of(r[4])
			for y: int in range(r[1],r[1]+r[3]):
				for x: int in range(r[0],r[0]+r[2]):
					var offset := STRIDE*(4096*y+x)
					cells.encode_u16(offset,material)
					cells[offset+2] = finish
	var actual: PackedByteArray = ui._material_baseline.cells
	if not check(actual.size()==cells.size(),"complete native plane"): return false
	if not live and not check(cells==actual,"exact stored material plane"): return false
	var displaced := 0
	var mismatch := 0
	var before := 0
	for p: int in range(0,actual.size(),STRIDE):
		if cells[p+2]!=actual[p+2]: mismatch+=1
		var original := cells.decode_u16(p)
		var stored := actual.decode_u16(p)
		if original==2: before+=1
		if stored>0: census[stored] = int(census.get(stored,0))+1
		if original!=stored:
			if original in [0,2] and stored in [0,2]: displaced+=1
			else: mismatch+=1
	if not check(mismatch==0 and before==int(census.get(2,0)), "all structural cells exact and every grain accounted for"): return false
	if live and not check(displaced>0,"live sand moved"): return false
	return check(ui._save_block_reason().is_empty() and not host.simulation_worker.has_failed(),"ordinary map available for edits and saving")
