extends SceneTree

const Pressure = preload("res://scripts/render_pending_pressure.gd")
const Worker = preload("res://scripts/simulation_worker.gd")
const EXTENT := Vector2i(32,17)
var checks: int = 0
var failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("PIXELBOATS_RENDER_PENDING: "+detail)


func _apply(target: PackedByteArray, rects: PackedInt32Array, cells: PackedByteArray, channels: int) -> void:
	for offset: int in range(0,rects.size(),6):
		for y: int in range(rects[offset+3]):
			for x: int in range(rects[offset+2]*channels):
				target[((rects[offset+1]+y)*EXTENT.x+rects[offset])*channels+x] = cells[rects[offset+4]+y*rects[offset+5]+x]


func _packet(serial: int, channels: int, full: bool, rect: Rect2i, value: int) -> Dictionary:
	var cells := PackedByteArray()
	cells.resize(rect.get_area()*channels)
	for index: int in range(cells.size()):
		cells[index] = (value+index*17)%256
	return {"serial":serial,"channels":channels,"full_refresh":full,"cells":cells,
		"rectangles":PackedInt32Array([rect.position.x,rect.position.y,rect.size.x,rect.size.y,0,rect.size.x*channels])}


func _worker(channels: int, with_baseline: bool) -> void:
	# Q9 keeps the finite acknowledged journal and full-snapshot recovery.
	# The rejected donor compactor is not a production worker capability.
	var candidate: CyberSimulationWorker = Worker.new()
	candidate._workbench_extent = EXTENT
	var expected := PackedByteArray()
	expected.resize(EXTENT.x*EXTENT.y*channels)
	expected.fill(0)
	var serial: int = 0
	if with_baseline:
		serial += 1
		var baseline: Dictionary = _packet(serial,channels,true,Rect2i(Vector2i.ZERO,EXTENT),3)
		candidate._append_native_render_packet(baseline)
		_apply(expected,baseline.rectangles,baseline.cells,channels)
	for cycle: int in range(3):
		for index: int in range(256):
			serial += 1
			var rect := Rect2i(1,1,3,2) if index%2 == 0 else Rect2i(2,2,3,2)
			var packet: Dictionary = _packet(serial,channels,false,rect,index+cycle*31)
			candidate._append_native_render_packet(packet)
			_apply(expected,packet.rectangles,packet.cells,channels)
		check(not candidate._pending_render_recovery_required,"finite journal admits all 256 original patches")
		var actual := PackedByteArray()
		actual.resize(expected.size())
		actual.fill(0)
		_apply(actual,candidate._pending_render_patch_rectangles,candidate._pending_render_patch_cells,channels)
		check(actual==expected,"all ordered overlapping material and condition bytes match oracle")
		candidate._refresh_published_render_payload()
		var retained_bytes: PackedByteArray = candidate._published_render_patch_cells
		var retained_rects: PackedInt32Array = candidate._published_render_patch_rectangles
		var original_bytes := retained_bytes.duplicate()
		var original_rects := retained_rects.duplicate()
		var accepted_serial := candidate._pending_render_snapshot_serial
		serial += 1
		var overflow: Dictionary = _packet(serial,channels,false,Rect2i(1,1,3,2),173+cycle)
		candidate._append_native_render_packet(overflow)
		check(candidate._pending_render_recovery_required,"patch 257 explicitly requests native full recovery")
		check(candidate._pending_render_snapshot_serial==accepted_serial,"rejected patch creates no accepted serial")
		check(retained_bytes==original_bytes and retained_rects==original_rects,"published payload remains immutable on capacity refusal")
		check(candidate._acknowledged_render_snapshot_serial==0,"capacity refusal creates no speculative ACK")
		candidate._append_native_render_packet(overflow)
		check(candidate._pending_render_patch_cells==original_bytes and candidate._pending_render_patch_rectangles==original_rects,
			"recovery hold rejects subsequent deltas without mutating the accepted journal")
		_apply(expected,overflow.rectangles,overflow.cells,channels)
		serial += 1
		var full := _packet(serial,channels,true,Rect2i(Vector2i.ZERO,EXTENT),0)
		full.cells = expected.duplicate()
		candidate._append_native_render_packet(full)
		check(not candidate._pending_render_recovery_required and candidate._pending_render_full_refresh,
			"exact complete native snapshot closes each recovery")
		check(candidate._pending_render_patch_cells==expected and candidate._pending_render_patch_rectangles==full.rectangles,
			"recovery includes the refused delta through exact full bytes")
		check(retained_bytes==original_bytes and retained_rects==original_rects,"recovery cannot mutate previously published arrays")
	var offered := CyberSimulationSnapshot.new()
	offered.render_snapshot_serial = serial
	candidate._published_snapshot = offered
	candidate.acknowledge_render_snapshot(serial+1)
	check(candidate._acknowledged_render_snapshot_serial == 0,"future ACK refuses")
	candidate.acknowledge_render_snapshot(serial-2)
	candidate.acknowledge_render_snapshot(serial-3)
	check(candidate._acknowledged_render_snapshot_serial == serial-2,"stale ACK does not retreat")
	check(not candidate._pending_render_patch_cells.is_empty(),"partial ACK has not retired latest bytes")
	candidate.acknowledge_render_snapshot(serial)
	check(candidate._acknowledged_render_snapshot_serial == serial,"latest ACK admitted")
	candidate._clear_pending_render_patches()
	check(candidate._pending_render_patch_cells.is_empty() and candidate._pending_render_patch_rectangles.is_empty(), "existing retirement clears journal")


func _retained_compactor_oracle(channels: int, with_baseline: bool) -> void:
	# Retain the historical helper's entire ordered-overwrite population in
	# isolation. This is deliberately not a production capability assertion.
	var rects := PackedInt32Array()
	var cells := PackedByteArray()
	var expected := PackedByteArray()
	expected.resize(EXTENT.x*EXTENT.y*channels)
	expected.fill(0)
	var baseline_bytes := 0
	if with_baseline:
		var baseline := _packet(1,channels,true,Rect2i(Vector2i.ZERO,EXTENT),3)
		rects = baseline.rectangles
		cells = baseline.cells
		baseline_bytes = cells.size()
		_apply(expected,rects,cells,channels)
	for index: int in range(767):
		var packet := _packet(index+2,channels,false,Rect2i(1,1,3,2) if index%2==0 else Rect2i(2,2,3,2),index)
		var old_cells := cells.duplicate()
		var old_rects := rects.duplicate()
		var packed := Pressure.compact(rects,cells,packet.rectangles,packet.cells,EXTENT,channels,baseline_bytes,4096,256)
		check(not packed.is_empty(),"retained isolated helper admits original overlapping packet")
		if packed.is_empty(): return
		check(cells==old_cells and rects==old_rects,"retained helper never mutates either input")
		cells = packed.cells
		rects = packed.rectangles
		_apply(expected,packet.rectangles,packet.cells,channels)
		var actual := PackedByteArray()
		actual.resize(expected.size())
		actual.fill(0)
		_apply(actual,rects,cells,channels)
		check(actual==expected,"every retained helper prefix matches independent exact byte oracle")
	check(rects.size()==(3 if with_baseline else 2)*6,"retained helper remains bounded")


func _refusals() -> void:
	var old_rects := PackedInt32Array([0,0,2,2,1,3])
	var old_cells := PackedByteArray([99,1,2,99,3,4])
	var new_rects := PackedInt32Array([0,0,2,2,0,2])
	var new_cells := PackedByteArray([5,6,7,8])
	var compacted: Dictionary = Pressure.compact(old_rects,old_cells,new_rects,new_cells,EXTENT,1,0,16,4)
	check(not compacted.is_empty() and compacted.cells == new_cells and compacted.removed_rectangles == 1, "padded overwrite exact")
	check(Pressure.compact(old_rects,old_cells,new_rects,PackedByteArray([5]),EXTENT,1,0,16,4).is_empty(),
		"truncated newest packet refuses before mutation")
	check(Pressure.compact(old_rects,old_cells,PackedInt32Array([31,16,2,2,0,2]),new_cells,EXTENT,1,0,16,4).is_empty(),
		"out-of-world packet refuses")
	check(Pressure.compact(old_rects,old_cells,PackedInt32Array([2,2,2,2,0,2]),new_cells,EXTENT,1,0,16,1).is_empty(),
		"unique patch overflow still requires recovery")
	check(old_cells == PackedByteArray([99,1,2,99,3,4]), "input remains immutable")


func _run() -> void:
	for channels: int in [1,2]:
		_worker(channels,false)
		_worker(channels,true)
		_retained_compactor_oracle(channels,false)
		_retained_compactor_oracle(channels,true)
	_refusals()
	print("PIXELBOATS_RENDER_PENDING: %d checks, %d failures" % [checks,failures])
	quit(0 if failures == 0 else 1)
