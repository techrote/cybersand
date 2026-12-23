extends RefCounted
# One producer packet in transit. The writer and native state are touched
# exclusively by the worker. Main may request cancellation between slices.
const Writer = preload("res://scripts/workbench_frontier_writer.gd")
const Format = preload("res://scripts/workbench_frontier_format.gd")
const SIZE := Format.EXTENT
var _mutex := Mutex.new()
var _generation := -1
var _writer: RefCounted
var _mail := {}
var _reply := {}
var _index := -1
var _stop := ""
var _retired := false
var _working := false
var _peak_us := 0
var _turns := 0


func _init(generation: int) -> void:
	_generation = generation

func offer(index: int, runs: Array) -> bool:
	_mutex.lock()
	var ready := _stop.is_empty() and not _retired and not _working and _mail.is_empty() and index>=0 and index<Format.COUNT and runs.size()<=Format.LIMIT
	if ready: _mail = {"index":index,"runs":runs.duplicate(true)}
	_mutex.unlock()
	return ready

func stop(reason: String) -> void:
	_mutex.lock()
	if _stop.is_empty(): _stop = reason
	_mutex.unlock()

func state() -> Dictionary:
	_mutex.lock()
	var row := _reply.duplicate()
	row["index"] = _index
	row["retired"] = _retired
	row["reason_closed"] = _stop
	row["busy"] = _working or not _mail.is_empty()
	_mutex.unlock()
	return row

func owner_pump(world: Object, generation: int, permitted: bool) -> void:
	_mutex.lock()
	if not permitted or generation!=_generation: _stop = "World or owner changed"
	if _retired or not _stop.is_empty():
		_retired = true
		_mail = {}
		_working = false
		_writer = null
		_mutex.unlock()
		return
	if not _working and _mail.is_empty():
		_mutex.unlock()
		return
	var command := _mail
	_mail = {}
	if not command.is_empty():
		_index = command.index
		_reply = {}
	_working = true
	_mutex.unlock()
	var started := Time.get_ticks_usec()
	var result := {}
	if _writer == null:
		_writer = Writer.new()
		result = _writer.bind(world,generation,SIZE)
	if not command.is_empty() and result.get("ok",true):
		_peak_us = 0
		_turns = 0
		result = _writer.begin(Rect2i(Vector2i(_index*Format.WIDTH,0),Format.TILE),command.runs)
	# Fixed slice cap and a soft elapsed budget. Preserve one publication
	# boundary and stop between slices when a manual edit is queued.
	for slice: int in 4:
		if result.get("status","writing")!="writing": break
		if slice>0:
			if Time.get_ticks_usec()-started>=1800: break
			_mutex.lock()
			var stopping := not _stop.is_empty()
			_mutex.unlock()
			if stopping: break
		result = _writer.pump(world,generation)
	_peak_us = maxi(_peak_us,Time.get_ticks_usec()-started)
	_turns += 1
	result["turn_peak_usec"] = _peak_us
	result["turns"] = _turns
	_mutex.lock()
	_reply = result
	_working = result.get("status","") == "writing"
	if not result.get("ok",false):
		_stop = str(result.get("reason","Streaming failed"))
		_retired = true
		_writer = null
	_mutex.unlock()
