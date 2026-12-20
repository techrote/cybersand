extends Node

const Source = preload("res://scripts/workbench_frontier_source.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Format = preload("res://scripts/workbench_frontier_format.gd")
const MODES := ["procedural","canvas","tiles","whole"]
const DESCRIPTIONS := ["Generate ahead","Read canvas","Read tiles","Install all"]
var wb: Control
var mode := ""
var pending := 0
var queue: RefCounted
var seen := {}
var records: Array[Dictionary] = []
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

func installed(serial: int) -> void:
	close()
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
	badge.text = "RIDGELINE    "+DESCRIPTIONS[MODES.find(mode)]
	badge.add_theme_color_override("font_color",Color("79e5d0"))
	row.add_child(badge)
	wb._button(row,"‹",move.bind(-1)).tooltip_text = "West 512 cells"
	wb._button(row,"›",move.bind(1)).tooltip_text = "East 512 cells"
	var pad := SpinBox.new()
	wb._spin(row,"Ahead ±",pad,0,1024,64,256)
	pad.value_changed.connect(func(v: float) -> void: _prefetch = int(v))
	pad.editable = mode!="whole"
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
		wb.message = "Streaming stopped. Pause and use Flatten to keep the current material plane."
	if is_instance_valid(row) and not raw: row.hide()

func close() -> void:
	if queue!=null: queue.stop("Closed")
	if thread!=null and thread.is_started(): thread.wait_to_finish()
	thread = null
	queue = null
	_installed = false
	set_process(false)

func _exit_tree() -> void:
	close()

func _next() -> int:
	var lo := 0
	var hi := Source.COUNT-1
	if mode!="whole":
		var x := floori(wb.host.camera_origin.x)
		lo = maxi(0,floori(float(x-_prefetch)/Source.WIDTH))
		hi = mini(Source.COUNT-1,floori(float(x+wb.host.current_view_size.x+_prefetch-1)/Source.WIDTH))
	for i: int in range(lo,hi+1):
		if not seen.has(i): return i
	return -1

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
		var partial := " · partial tile %02d (%d writes)" % [state.index+1,int(state.get("written",0))] if state.get("status","") in ["writing","partial"] else ""
		_say("%s%s · %d/%d · flatten before saving" % [retired,partial,seen.size(),Source.COUNT])
		close()
		return
	if waiting>=0:
		if state.busy or state.index != waiting: return
		if state.get("status","")!="complete":
			queue.stop(str(state.get("reason","Tile refused")))
			return
		seen[waiting] = true
		page.erase("runs")
		page["elapsed_usec"] = Time.get_ticks_usec()-begin_usec
		page["install"] = state
		records.append(page)
		page = {}
		waiting = -1
		progress.value = seen.size()
	if in_flight>=0:
		if thread.is_alive(): return
		page = thread.wait_to_finish()
		thread = null
		if page.get("index",-1)!=in_flight or not queue.offer(in_flight,page.runs):
			queue.stop("Page missing or refused at %d" % in_flight)
			return
		waiting = in_flight
		in_flight = -1
		return
	in_flight = _next()
	if in_flight<0:
		_say("%d/32 ready · %s" % [seen.size(),"pan for more" if seen.size()<32 else "all resident"])
		return
	_say("%d/32 · preparing %02d" % [seen.size(),in_flight+1])
	begin_usec = Time.get_ticks_usec()
	thread = Thread.new()
	if thread.start(Source.produce.bind(mode,in_flight))!=OK:
		queue.stop("Producer unavailable")
