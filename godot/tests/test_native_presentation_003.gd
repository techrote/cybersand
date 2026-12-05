extends SceneTree

const Policy = preload("res://scripts/adaptive_material_publication.gd")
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
		push_error("NATIVE_PRESENTATION_003: "+detail)


func _policy() -> void:
	var size := Vector2i(512,512)
	var sparse := PackedInt32Array([64,64,1,1,0,2])
	var dense := PackedInt32Array([0,0,512,512,0,1024])
	var policy = Policy.new()
	for index: int in range(Policy.SPARSE_RUN-1):
		check(policy.choose(size,sparse,true,false) == "", "no early promotion")
	check(policy.choose(size,dense,true,false) == "" and policy.sparse_run == 0, "dense resets admission streak")
	for index: int in range(Policy.SPARSE_RUN):
		var action: String = policy.choose(size,sparse,true,false)
		check(action == ("promote" if index == Policy.SPARSE_RUN-1 else ""), "exact promotion boundary")
	policy.complete("promote",true)
	check(policy.choose(size,sparse,true,true) == "", "sparse stays resident")
	check(policy.choose(size,dense,true,true) == "demote", "dense immediately requests compact fallback")
	policy.complete("demote",true)
	for index: int in range(2*Policy.SPARSE_RUN):
		check(policy.choose(size,sparse,true,false) == "", "no reconstruction churn after demotion")
	check(policy.promotions == 1 and policy.demotions == 1, "bounded lifecycle")
	policy.reset()
	check(policy.choose(Vector2i(8192,1024),sparse,true,false) == "" and policy.phase == "compact_locked",
		"large world retains compact fallback")
	policy.reset()
	check(policy.choose(size,sparse,false,false) == "" and policy.phase == "compact_locked", "unsupported driver stays compact")
	policy.reset()
	for index: int in range(Policy.SPARSE_RUN):
		policy.choose(size,sparse,true,false)
	policy.complete("promote",false)
	check(policy.refusals == 1 and policy.phase == "compact_locked", "refused promotion cannot retry indefinitely")
	policy.reset()
	policy.complete("promote",true)
	var middle := PackedInt32Array([0,0,128,256,0,256])
	for index: int in range(Policy.NONSPARSE_RUN):
		var action: String = policy.choose(size,middle,true,true)
		check(action == ("demote" if index == Policy.NONSPARSE_RUN-1 else ""), "sustained intermediate coverage demotes")
	check(not Policy.classify(size,PackedInt32Array([511,511,2,2,0,4])).sparse, "invalid bounds never sparse")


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
	var candidate: CyberSimulationWorker = Worker.new()
	var control: CyberSimulationWorker = Worker.new()
	for instance: CyberSimulationWorker in [candidate,control]:
		instance._workbench_extent = EXTENT
	candidate._render_pending_compact = true
	control._render_pending_compact = false
	var expected := PackedByteArray()
	expected.resize(EXTENT.x*EXTENT.y*channels)
	expected.fill(0)
	var serial: int = 0
	if with_baseline:
		serial += 1
		var baseline: Dictionary = _packet(serial,channels,true,Rect2i(Vector2i.ZERO,EXTENT),3)
		for instance: CyberSimulationWorker in [candidate,control]:
			instance._append_native_render_packet(baseline)
		_apply(expected,baseline.rectangles,baseline.cells,channels)
	var retained_bytes := PackedByteArray()
	var retained_rects := PackedInt32Array()
	var original_bytes := PackedByteArray()
	var original_rects := PackedInt32Array()
	for index: int in range(257):
		serial += 1
		var rect := Rect2i(1,1,3,2) if index%2 == 0 else Rect2i(2,2,3,2)
		var packet: Dictionary = _packet(serial,channels,false,rect,index)
		candidate._append_native_render_packet(packet)
		control._append_native_render_packet(packet)
		_apply(expected,packet.rectangles,packet.cells,channels)
		if index == 255:
			candidate._refresh_published_render_payload()
			retained_bytes = candidate._published_render_patch_cells
			retained_rects = candidate._published_render_patch_rectangles
			original_bytes = retained_bytes.duplicate()
			original_rects = retained_rects.duplicate()
	check(control._pending_render_recovery_required, "baseline requests native full recovery at patch cap")
	check(not candidate._pending_render_recovery_required and candidate._pending_render_snapshot_serial == serial,
		"candidate accepts newest source without speculative ACK")
	check(candidate._render_pending_compactions == 1 and candidate._render_pending_removed_rectangles == 255,
		"exact overwrite removes 255 obsolete rectangles")
	check(candidate._pending_render_patch_rectangles.size() == (3 if with_baseline else 2)*6, "bounded survivors")
	var actual := PackedByteArray()
	actual.resize(expected.size())
	actual.fill(0)
	_apply(actual,candidate._pending_render_patch_rectangles,candidate._pending_render_patch_cells,channels)
	check(actual == expected, "all ordered overlapping material and condition bytes match oracle")
	candidate._refresh_published_render_payload()
	check(retained_bytes == original_bytes and retained_rects == original_rects, "published arrays remain immutable")
	check(candidate._acknowledged_render_snapshot_serial == 0, "compaction creates no ACK")
	check(candidate._pending_render_full_refresh == with_baseline, "baseline identity preserved")
	# Two more pressure cycles, exercising chronological overlap after the
	# first rebuild and actual worker ACK admission (no live worker thread).
	for index: int in range(510):
		serial += 1
		var rect := Rect2i(1,1,3,2) if index%2 == 0 else Rect2i(2,2,3,2)
		var packet: Dictionary = _packet(serial,channels,false,rect,index+31)
		candidate._append_native_render_packet(packet)
		_apply(expected,packet.rectangles,packet.cells,channels)
	check(candidate._render_pending_compactions == 3 and not candidate._pending_render_recovery_required,
		"repeated pressure stays bounded and accepted")
	actual.fill(0)
	_apply(actual,candidate._pending_render_patch_rectangles,candidate._pending_render_patch_cells,channels)
	check(actual == expected,"repeated compactions preserve ordered byte state")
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
	_policy()
	for channels: int in [1,2]:
		_worker(channels,false)
		_worker(channels,true)
	_refusals()
	print("NATIVE_PRESENTATION_003: %d checks, %d failures" % [checks,failures])
	quit(0 if failures == 0 else 1)
