extends RefCounted

## Worker-owned, one way installation into the current finite Workbench.
## The caller admits a fresh, ordinary actor-free play plane and serializes
## edits with these slices. Each claimed tile gets exactly one pass, even if
## gravity subsequently empties it. No resident cells are evicted or restored.
const Setup = preload("res://scripts/workbench_setup.gd")
const Format = preload("res://scripts/workbench_frontier_format.gd")
const TILE := Format.TILE
const MAX_RUNS := Format.LIMIT
const MAX_CELLS := Format.MAX_CELLS
const MAX_STEP_CELLS := 512
# A cooperative yield target. The destination count is the hard pump bound.
const STEP_USEC := 1000
const PALETTE := [Setup.SAND, Setup.WALL, Setup.MARBLE, Setup.CHALK, Setup.BASALT,
	Setup.OBSIDIAN, Setup.ADOBE, Setup.RAMMED_EARTH, Setup.ZINC, Setup.BARE_IRON,
	Setup.GLASS_BLOCK, Setup.FROSTED_GLASS, Setup.QUARTZ, Setup.PHOSPHOR, Setup.POLYMER]

var _owner := -1
var _adapter := 0
var _generation := -1
var _session := -1
var _extent := Vector2i.ZERO
var _claimed := 0
# Per manually edited, unvisited tile only. 16 bits per word, 16 KiB per tile.
var _protection: Dictionary = {}
var _region := Rect2i()
var _runs: Array = []
var _run := 0
var _offset := 0
var _state := "idle"
var _reason := ""
var _requested := 0
var _checked := 0
var _written := 0
var _occupied := 0
var _protected := 0
var _step_checked := 0
var _step_written := 0
var _step_usec := 0
var _peak_usec := 0
var _prepare_usec := 0
var _total_usec := 0
var _pumps := 0


func bind(world: Variant, generation: int, extent: Vector2i) -> Dictionary:
	if _owner != -1: return _refusal("Use one writer per fresh World.")
	if extent.x not in [2048, 4096] or extent.y != TILE.y or generation < 0:
		return _refusal("Frontier requires a 2048 or 4096 by 512 Workbench.")
	if not is_instance_valid(world) or world.get_class() != "CyberNativeCellWorld" or world.has_failed():
		return _refusal("A healthy native World is required.")
	var receipt: Dictionary = world.get_applied_liquid_construction_receipt()
	var session: int = world.get_liquid_policy_session_generation()
	if receipt.get("workbench_extent") != extent or receipt.get("initial_body_count") != 0 \
			or receipt.get("session_generation") != session or session <= 0:
		return _refusal("Expected the matching actor-free Workbench construction.")
	_owner = OS.get_thread_caller_id()
	_adapter = world.get_instance_id()
	_generation = generation
	_session = session
	_extent = extent
	return status()


# Call before admitting a user stroke in ungenerated space. Empty is a valid
# authored choice too. A protected rectangle may cross a tile boundary.
func protect(region: Rect2i) -> void:
	if _owner != OS.get_thread_caller_id(): return
	var clipped := region.intersection(Rect2i(Vector2i.ZERO, _extent))
	if not clipped.has_area(): return
	for x: int in range(clipped.position.x / TILE.x * TILE.x, clipped.end.x, TILE.x):
		if _claimed & (1 << (x / TILE.x)) and (_state != "writing" or x != _region.position.x):
			continue
		var mask: PackedInt32Array = _protection.get(x, PackedInt32Array())
		if mask.is_empty(): mask.resize(TILE.x * TILE.y / 16)
		var first := maxi(x, clipped.position.x) - x
		var end := mini(x + TILE.x, clipped.end.x) - x
		if first == 0 and end == TILE.x and clipped.size.y == TILE.y:
			mask.fill(65535)
		else:
			for word: int in range(first / 16, (end + 15) / 16):
				var start_bit := maxi(0, first - word * 16)
				var end_bit := mini(16, end - word * 16)
				var bits := (1 << end_bit) - (1 << start_bit)
				for y: int in range(clipped.position.y, clipped.end.y):
					mask[y * 8 + word] |= bits
		_protection[x] = mask


func begin(region: Rect2i, runs: Array) -> Dictionary:
	var started := Time.get_ticks_usec()
	if _owner != OS.get_thread_caller_id(): return _refusal("Frontier owner is absent or changed.")
	if _state not in ["idle", "complete"]: return _refusal("A prior tile is unfinished.")
	var x := region.position.x
	if region.size != TILE or region.position.y != 0 or x < 0 or x > _extent.x - TILE.x or x % TILE.x != 0:
		return _refusal("Tile is not aligned within the play plane.")
	var bit := 1 << (x / TILE.x)
	if _claimed & bit: return _refusal("Tile has already been claimed.")
	if runs.size() > MAX_RUNS: return _refusal("Tile exceeds its rectangle budget.")
	# Validate the complete small recipe before its first write. No clipping,
	# last-write-wins or reordering a sand charge ahead of its support.
	var boxes: Array[Rect2i] = []
	var count := 0
	for row: Variant in runs:
		if not row is Array or row.size() != 5: return _refusal("Expected five integer rectangle fields.")
		for value: Variant in row:
			if not value is int: return _refusal("Expected integer rectangle fields.")
		if row[0] < x or row[0] >= region.end.x or row[1] < 0 or row[1] >= TILE.y \
				or row[2] < 1 or row[2] > region.end.x - row[0] or row[3] < 1 or row[3] > TILE.y - row[1]:
			return _refusal("A rectangle crosses its tile.")
		if row[4] not in PALETTE: return _refusal("Material is outside the Frontier palette.")
		var rect := Rect2i(row[0], row[1], row[2], row[3])
		count += rect.get_area()
		if count > MAX_CELLS: return _refusal("Tile exceeds its cell budget.")
		for previous: Rect2i in boxes:
			if previous.intersects(rect): return _refusal("Tile rectangles overlap.")
		boxes.append(rect)
	_claimed |= bit
	_region = region
	_runs = runs.duplicate(true)
	_run = 0
	_offset = 0
	_requested = count
	_checked = 0
	_written = 0
	_occupied = 0
	_protected = 0
	_step_checked = 0
	_step_written = 0
	_step_usec = 0
	_peak_usec = 0
	_pumps = 0
	_state = "complete" if count == 0 else "writing"
	if count == 0: _protection.erase(x)
	_prepare_usec = Time.get_ticks_usec() - started
	_total_usec = _prepare_usec
	return status()


func pump(world: Variant, generation: int) -> Dictionary:
	var started := Time.get_ticks_usec()
	if _owner != OS.get_thread_caller_id(): return _refusal("Frontier owner is absent or changed.")
	if _state != "writing": return _refusal("No pending Frontier writes.")
	var checked_before := _checked
	var written_before := _written
	if generation != _generation or not is_instance_valid(world) or world.get_instance_id() != _adapter \
			or world.get_liquid_policy_session_generation() != _session or world.has_failed():
		_reason = "World changed or failed before Frontier installation."
	else:
		var mask: PackedInt32Array = _protection.get(_region.position.x, PackedInt32Array())
		var stop := mini(_requested, _checked + MAX_STEP_CELLS)
		while _checked < stop:
			var row: Array = _runs[_run]
			var w: int = row[2]
			var x: int = row[0] + _offset % w
			var y: int = row[1] + _offset / w
			_checked += 1
			# Read only on the exclusive owner, immediately before each
			# ordinary radius-zero placement. Ticks between pumps are legal.
			if not mask.is_empty() and (mask[y * 8 + (x - _region.position.x) / 16] & (1 << (x % 16))):
				_protected += 1
			elif world.rigid_body_id_at(x, y) != 0 or world.stored_material_at(x, y) != 0:
				_occupied += 1
			else:
				world.emit_disc(x, y, 0, row[4])
				if world.stored_material_at(x, y) != row[4]:
					_reason = "Native placement refused at (%d, %d)." % [x, y]
					break
				_written += 1
			_offset += 1
			if _offset == w * row[3]:
				_run += 1
				_offset = 0
			if (_checked - checked_before) % 32 == 0 and Time.get_ticks_usec() - started >= STEP_USEC:
				break
		if world.has_failed(): _reason = "Native World failed during Frontier installation."
	if not _reason.is_empty():
		_state = "partial" if _written > 0 else "refused"
	elif _checked == _requested:
		_state = "complete"
		_protection.erase(_region.position.x)
		_runs = []
	_step_checked = _checked - checked_before
	_step_written = _written - written_before
	_pumps += 1
	_step_usec = Time.get_ticks_usec() - started
	_peak_usec = maxi(_peak_usec, _step_usec)
	_total_usec += _step_usec
	return status()


func status() -> Dictionary:
	return {"ok":_reason.is_empty(), "status":_state, "reason":_reason,
		"region":_region, "generation":_generation, "session_generation":_session,
		"requested":_requested, "checked":_checked, "written":_written, "skipped":_occupied + _protected,
		"occupied":_occupied, "protected":_protected, "step_checked":_step_checked, "step_written":_step_written,
		"prepare_usec":_prepare_usec, "step_usec":_step_usec, "peak_usec":_peak_usec,
		"pumps":_pumps, "total_usec":_total_usec}


func _refusal(reason: String) -> Dictionary:
	# Invalid requests never replace the pending cursor or reclaim a finished tile.
	var result := status()
	result.merge({"ok":false, "status":"refused", "reason":reason,
		"step_checked":0, "step_written":0, "step_usec":0}, true)
	return result
