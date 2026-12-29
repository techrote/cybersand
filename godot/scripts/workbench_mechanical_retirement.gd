extends RefCounted

# Resource custody after Main disappears during a physical query. This object
# never advances a solver or accepts edits. The existing owner completes first;
# only then may its joined native worker lease be released and stopped.
const RETIREMENT_META: StringName = &"_cybersand_physics_retirement_custody_v1"
var _material: RefCounted
var _worker: RefCounted
var _lease_id: int
var _tree: SceneTree
var _native_release: Dictionary = {}
var _material_rows: Dictionary = {}
var _shared_actors: RefCounted
var _actor_rows: Dictionary = {}
var _retrying: bool = false
var _reported_failure: bool = false

func _init(material_custody: RefCounted, worker: RefCounted, lease: int, tree: SceneTree) -> void:
	_material = material_custody
	_worker = worker
	_lease_id = lease
	_tree = tree
	_material_rows = _material.rows()
	_tree.process_frame.connect(_retry_on_frame)

func retain_shared_actors(candidate: RefCounted) -> void:
	if _shared_actors != null or _material == null: return
	_shared_actors = candidate
	_shared_actors.hold_shared_retirement(self)
	_actor_rows = {"complete":false,"reason":"material_retirement_pending"}

func rows() -> Dictionary:
	var result: Dictionary = _material_rows.duplicate(true)
	if not _actor_rows.is_empty():
		result["shared_actors"] = _actor_rows.duplicate(true)
		result["retained_actor_graph"] = _shared_actors != null
	result["complete"] = _worker == null and bool(_native_release.get("accepted",false))
	result["native_lease_id"] = _lease_id
	result["native_release"] = _native_release.duplicate(true)
	result["retained_native_worker"] = _worker != null
	result["automatic_retirement_retry"] = true
	result["scope"] = "ordinary Workbench material and native lease retirement"
	return result

func retry() -> Dictionary:
	if OS.get_thread_caller_id() != OS.get_main_thread_id() or _retrying: return rows()
	_retrying = true
	if _material != null:
		_material_rows = _material.retry()
		if _material_rows.get("complete",false): _material = null
	if _material == null and _shared_actors != null:
		# The physical query has returned and the material owner is gone.
		# Preserve refused resource releases under the same retry collector.
		_actor_rows = _shared_actors.finish_shared_retirement(self)
		if _actor_rows.get("complete",false):
			_shared_actors = null
			_worker.set_physical_actor_epoch(0)
	if _material == null and _shared_actors == null and _worker != null:
		_native_release = _worker.workbench_mechanical_release(_lease_id)
		if _native_release.get("accepted",false):
			_worker.stop_worker()
			_worker = null
	_retrying = false
	var refused: bool = not _native_release.is_empty() and not _native_release.get("accepted",false)
	var receipt: Dictionary = _material_rows.get("receipt",{})
	refused = refused or (not receipt.is_empty() and not receipt.get("accepted",false) and not receipt.get("deferred",false))
	if refused and not _reported_failure:
		_reported_failure = true
		push_error("Ordinary Workbench resource retirement refused: " + JSON.stringify(rows()))
	if rows().complete: _finish_background()
	return rows()

func _retry_on_frame() -> void:
	retry()

func _finish_background() -> void:
	if _tree == null: return
	if _tree.process_frame.is_connected(_retry_on_frame):
		_tree.process_frame.disconnect(_retry_on_frame)
	if _tree.has_meta(RETIREMENT_META):
		var retained: Array = _tree.get_meta(RETIREMENT_META)
		var remaining: Array[RefCounted] = []
		for custody: RefCounted in retained:
			if custody != self: remaining.append(custody)
		if remaining.is_empty(): _tree.remove_meta(RETIREMENT_META)
		else: _tree.set_meta(RETIREMENT_META,remaining)
	_tree = null
