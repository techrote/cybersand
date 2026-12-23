extends Node

const Source = preload("res://scripts/workbench_frontier_source.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Format = preload("res://scripts/workbench_frontier_format.gd")
const MODES := Source.PROFILES
var interest := preload("res://scripts/workbench_frontier_interest.gd").new()
var discarded_pages := 0
var discarded_usec := 0
const STOPPING := "Stopping after this slice. Wait for the worker before flattening."
var wb: Control
var mode := ""
var pending := 0
var queue: RefCounted
var seen := {}
var records: Array[Dictionary] = []
var terminal_receipt := {}
var raw := false
var retired := ""
var row: HFlowContainer
var label: Label
var progress: ProgressBar
var thread: Thread
var page := {}
var in_flight := -1
var begin_usec := 0
var waiting := -1
var generation := -1
var _installed := false
var _prefetch := 256
var _last_text := ""

func mount(bench: Control) -> void:
	wb = bench
	wb.add_child(self)
	set_process(false)

func create(value: String) -> bool:
	# Only used as an explicit new map launcher, never a command on a loaded save.
	if value not in MODES or not wb.applied.is_empty(): return false
	mode = value
	var data := Setup.fresh(wb._liquids.bridge.default_liquid_policy(),Format.EXTENT)
	if not wb.apply(data,false,0,false,false,{},{},false): return false
	pending = wb._pending_request_serial
	return true

func installed(serial: int, retained_cells: bool) -> void:
	close()
	# Retained actor/settings changes replace the owner but carry forward the
	# streamed cells. They still have no authored recipe until Flatten succeeds.
	if raw and retained_cells:
		retired = "Retained terrain"
		_say("Streaming stopped · Flatten before saving")
		return
	if is_instance_valid(row): row.hide()
	raw = false
	if pending<=0 or pending!=serial: return
	pending = 0
	_installed = true
	set_process(true)

func _bar() -> void:
	row = wb._row(wb)
	row.name = "Frontier"
	var badge := Label.new()
	badge.text = "RIDGELINE    "+MODES[mode].title
	badge.add_theme_color_override("font_color",Color("79e5d0"))
	row.add_child(badge)
	wb._button(row,"‹",move.bind(-1)).tooltip_text = "West 512 cells"
	wb._button(row,"›",move.bind(1)).tooltip_text = "East 512 cells"
	var pad := SpinBox.new()
	wb._spin(row,"Ahead ±",pad,0,1024,64,256)
	pad.value_changed.connect(func(v: float) -> void: _prefetch = int(v))
	pad.editable = not MODES[mode].all_pages
	progress = ProgressBar.new()
	progress.max_value = Source.COUNT
	progress.custom_minimum_size.x = 80
	progress.show_percentage = false
	row.add_child(progress)
	label = Label.new()
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.custom_minimum_size.x = 206
	label.clip_text = true
	row.add_child(label)
	wb._button(row,"Finish",finish).tooltip_text = "Stop after this slice. Flatten captures visited terrain into your authored map."
	wb._button(row,"Flatten…",wb._flatten_pressed)

func move(direction: int) -> void:
	var x := clampi(int(wb.host.camera_origin.x)+512*direction,0,Format.EXTENT.x-512)
	wb.camera_navigation._restore({"origin":Vector2(x,88),"size":Vector2i(512,320)})

func _say(text: String) -> void:
	if _last_text == text: return
	_last_text = text
	label.text = text
	label.tooltip_text = text
	progress.value = seen.size()

func finish() -> void:
	if queue!=null:
		queue.stop("Finished by player")
		wb.message = STOPPING
	if is_instance_valid(row) and not raw: row.hide()

func _join_producer() -> void:
	waiting = in_flight
	in_flight = -1
	var result: Variant = thread.wait_to_finish()
	thread = null
	page = result if result is Dictionary else {}

func _record_complete(state: Dictionary) -> bool:
	if waiting<0 or state.busy or state.index!=waiting or state.get("status","")!="complete": return false
	seen[waiting] = true
	page.erase("runs")
	page["elapsed_usec"] = Time.get_ticks_usec()-begin_usec
	page["install"] = state
	records.append(page)
	page = {}
	waiting = -1
	if is_instance_valid(progress): progress.value = seen.size()
	return true

func _record_retirement(state: Dictionary) -> void:
	# Finish can overtake acknowledgement of the last completed tile. Attribute
	# writes only to the matching packet, never to its predecessor in the mailbox.
	if waiting<0 or _record_complete(state): return
	var reply: Dictionary = state if state.index == waiting else {}
	var outcome := str(reply.get("status","cancelled"))
	if state.busy: outcome = "unconfirmed" # External teardown before a final worker receipt.
	elif outcome == "writing": outcome = "partial"
	terminal_receipt = {"index":waiting,"generation":generation,"status":outcome,
		"sha256":page.get("sha256","") if page.get("index",-1)==waiting else "",
		"reason":state.reason_closed,"requested":reply.get("requested",0),
		"checked":reply.get("checked",0),"written":reply.get("written",0),"skipped":reply.get("skipped",0)}
	page = {}
	waiting = -1

func close() -> void:
	if queue!=null: queue.stop("Closed")
	if thread!=null and thread.is_started(): _join_producer()
	if queue!=null: _record_retirement(queue.state())
	thread = null
	queue = null
	_installed = false
	set_process(false)

func _exit_tree() -> void:
	close()

func _next() -> int:
	_observe_view()
	return interest.select(seen)

func _observe_view() -> void:
	interest.observe(wb.host.camera_origin.x,wb.host.current_view_size.x,_prefetch,MODES[mode].all_pages)

func _process(_delta: float) -> void:
	if _installed:
		if wb.busy() or wb.host.latest_snapshot==null or not wb.host.latest_snapshot.paused or wb.host.last_uploaded_world_generation!=wb.host.latest_snapshot.physics_world_generation: return
		_installed = false
		generation = wb.host.last_uploaded_world_generation
		queue = wb.host.simulation_worker.bind_frontier(generation)
		if queue==null:
			wb.refuse("Frontier needs its fresh, paused, actor-free canvas.")
			set_process(false)
			return
		raw = true
		wb._name.text = "ridge-"+str(int(Time.get_unix_time_from_system()))
		wb.set_simulation_scope("tiles",Vector2i(128,128))
		_bar()
		move(0)
		wb.message = "Pan to build. P plays. Editing stops streaming. Finish then Flatten before saving."
	var state: Dictionary = queue.state()
	if state.retired:
		retired = str(state.reason_closed)
		close()
		var partial := ""
		if terminal_receipt.get("status","")=="partial":
			partial = " · partial tile %02d (%d writes)" % [terminal_receipt.index+1,terminal_receipt.written]
		_say("%s%s · %d/%d · Flatten before saving" % [retired,partial,seen.size(),Source.COUNT])
		if retired == "Finished by player" and wb.message == STOPPING:
			wb.message = "Streaming stopped. Pause and use Flatten to keep the current material plane."
		return
	# A stop is asynchronous. No further offers or producer launches while
	# the worker finishes its slice and publishes the final receipt.
	if not state.reason_closed.is_empty(): return
	if waiting>=0:
		if state.busy or state.index != waiting: return
		if not _record_complete(state):
			queue.stop(str(state.get("reason","Tile refused")))
			return
	if in_flight>=0:
		if thread.is_alive(): return
		_join_producer()
		if page.get("index",-1)!=waiting or not page.get("runs") is Array:
			queue.stop("Page missing or refused at %d" % waiting)
			return
		_observe_view()
		if not interest.wants(waiting):
			# As with a cancelled private GEN006 preparation, only unadopted
			# values can be discarded. No native tick or resident-page credit.
			discarded_pages += 1
			discarded_usec += int(page.producer_usec)
			waiting = -1
			page = {}
		elif not queue.offer(waiting,page.runs):
			queue.stop("Page refused at %d" % waiting)
			return
		return
	in_flight = _next()
	if in_flight<0:
		_say("%d/%d ready · %s" % [seen.size(),Source.COUNT,"pan for more" if seen.size()<Source.COUNT else "all resident"])
		return
	_say("%d/%d · preparing %02d" % [seen.size(),Source.COUNT,in_flight+1])
	begin_usec = Time.get_ticks_usec()
	thread = Thread.new()
	if thread.start(Source.produce.bind(mode,in_flight))!=OK:
		thread = null
		waiting = in_flight
		in_flight = -1
		queue.stop("Producer unavailable")
