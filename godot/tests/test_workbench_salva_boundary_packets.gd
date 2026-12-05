extends SceneTree

const Boundary = preload("res://scripts/workbench_salva_boundary.gd")
var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures.append(reason)
		push_error("SALVA_BOUNDARY_PACKETS: "+reason)

func _run() -> void:
	var space := PhysicsServer2D.space_create()
	var boundary := Boundary.new()
	boundary.columns = 2
	boundary.rows = 1
	boundary.bind(space)
	# Empty tiles need neither body nor shape resources.
	_check(boundary.queue(PackedInt32Array([2,4,4,4])) and boundary.ready(),"empty packet")
	_check(boundary.live_bodies == 0 and boundary.shape_count == 0,"empty resource roster")
	var first := PackedInt32Array([2,4,8,12, 0,10,4,4, 64,10,4,4])
	_check(boundary.queue(first) and boundary.pending_chunks() == 2,"two dirty tiles")
	_check(boundary.process(1,0) == 1 and not boundary.ready(),"budgeted partial install")
	_check(boundary.blocks(Vector2(40,40),1.0),"pending admission must refuse")
	# New packet supersedes the unapplied second tile; only actual differences count.
	var supersede := PackedInt32Array([2,4,8,12, 0,10,4,4, 68,10,4,4])
	_check(boundary.queue(supersede) and boundary.pending_chunks() == 1,"supersession")
	_check(boundary.process(1,0) == 1 and boundary.ready(),"superseded packet commits")
	var stats: Dictionary = boundary.telemetry()
	_check(stats.bodies == 2 and stats.shapes == 2 and stats.shape_resources == 1,"shared immutable dimensions")
	_check(boundary.blocks(Vector2(70,12),1.0) and not boundary.blocks(Vector2(65,12),1.0),"latest geometry only")
	boundary.added.clear()
	# Identical occupancy but different rectangle decomposition.
	var repartition := PackedInt32Array([2,4,12,16, 0,10,2,4, 2,10,2,4, 68,10,4,4])
	_check(boundary.queue(repartition) and boundary.process(1,0) == 1,"repartition")
	_check(boundary.added.is_empty(),"no displacement for unchanged coverage")
	_check(boundary.telemetry().shape_resources == 2,"two live dimensions")
	# Extend one wall by a single column; old coverage must not appear in added.
	var extension := PackedInt32Array([2,4,8,12, 0,10,5,4, 68,10,4,4])
	_check(boundary.queue(extension) and boundary.process(1,0) == 1,"extension")
	_check(boundary.added.size() == 1 and boundary.added[0] == Rect2(4,10,1,4),"exact added coverage")
	boundary.added.clear()
	_check(not boundary.queue(PackedInt32Array([2,4,8,12, 63,10,4,4, 68,10,4,4])),"cross-tile rectangle refused")
	_check(not boundary.queue(PackedInt32Array([2,4,12,8, 1,1,1,1])),"malformed offsets refused")
	_check(boundary.ready() and boundary.shape_count == 2,"invalid packet did not mutate installed roster")
	_check(boundary.queue(PackedInt32Array([2,4,4,4])) and boundary.process(2,0) == 2,"retire all")
	stats = boundary.telemetry()
	_check(stats.bodies == 0 and stats.shape_resources == 0 and stats.shapes_created == stats.shapes_freed,"resource lifetime closed")
	boundary.clear()
	PhysicsServer2D.free_rid(space)
	print("SALVA_BOUNDARY_PACKETS failures=",failures.size())
	quit(0 if failures.is_empty() else 1)
