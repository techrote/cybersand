extends RefCounted

# Local inspector only. Never included in a proposal, provider message, save
# or receipt. The existing preview determines eligibility. Crucially this
# follows the *ordered* raster, including no-ops and repeated coordinates.
const Proposal = preload("res://scripts/art_authoring_proposal.gd")
const ACK := 1 << 62
const MAX_REASON := 63
var region: Rect2i
var operations: Array[Dictionary] = []
var _source := PackedInt32Array()
# x,y 16 bits each, pre-operation paint value + 1 (24 bits, zero means unknown), six-bit reason
# and one flag for exact native confirmation. At most 8 MiB across all stages.
var _cells := PackedInt64Array()
var _reasons: Array[String] = [""]
var _stage_start := 0
var _current: Dictionary = {}
var _next := 0
var _next_op := 0
var error := ""


func begin(capture: Dictionary) -> void:
	region = capture.region
	_source = capture.materials


func stage(id: String, index: int, primitives: Array) -> void:
	_stage_start = operations.size()
	for op: Dictionary in primitives:
		operations.append({"stage":id,"index":index,"shape":op.shape,"material":op.material,
			"bounds":Proposal._bounds(op),"start":-1,"count":0,"changed":0,"blocked":0,
			"overwritten":0,"first_blocked":-1,"first_overwrite":-1,"acknowledged":0})


func select_operation(local: int) -> void:
	_current = operations[_stage_start+local]
	if int(_current.start) < 0: _current.start = _cells.size()


func record(point: Vector2i, before: int, reason: String = "") -> void:
	if _cells.size() >= Proposal.MAX_TOTAL_CANDIDATES:
		error = "Operation review exceeded the preview budget."
		return
	var problem := 0
	if not reason.is_empty():
		problem = _reasons.find(reason)
		if problem < 0:
			problem = _reasons.size()
			if problem > MAX_REASON:
				error = "Operation review exceeded the distinct reason budget."
				return
			_reasons.append(reason)
		if int(_current.blocked) == 0: _current.first_blocked = _current.count
		_current.blocked += 1
	elif before != int(_current.material):
		_current.changed += 1
		if before > 0:
			if int(_current.overwritten) == 0: _current.first_overwrite = _current.count
			_current.overwritten += 1
	_cells.append(point.x | (point.y << 16) | ((before+1) << 32) | (problem << 56))
	_current.count += 1


func acknowledge(stage_index: int, receipt: Dictionary) -> void:
	# A refusal or exclusion can remove individual rows. Never guess which
	# occurrence of a repeated coordinate was written after a missing row.
	if not error.is_empty(): return
	var readback: Array = receipt.get("readback",[])
	if receipt.get("backend","") != "CyberNativeCellWorld" or int(receipt.get("excluded",0)) > 0 \
			or int(receipt.get("refused",0)) > 0 or readback.size() != int(receipt.get("confirmed",-1)):
		error = "Incomplete native rows. Only the preceding matched prefix is marked."
		return
	for row: Array in readback:
		while _next_op < operations.size() and int(operations[_next_op].acknowledged) == int(operations[_next_op].count):
			_next_op += 1
		if _next_op >= operations.size() or _next >= _cells.size() or row.size() != 4:
			error = "Unexpected native rows. Only the preceding matched prefix is marked."
			return
		var op := operations[_next_op]
		var word := _cells[_next]
		if int(op.index) != stage_index or (word >> 56) != 0 or int(row[0]) != (word & 65535) \
				or int(row[1]) != ((word >> 16) & 65535) or int(row[2])+1 != ((word >> 32) & 0xffffff) \
				or int(row[3]) != int(op.material):
			error = "Native row differs. Only the preceding matched prefix is marked."
			return
		_cells[_next] = word | ACK
		op.acknowledged += 1
		_next += 1


func cell(index: int, ordinal: int) -> Dictionary:
	if index < 0 or index >= operations.size(): return {}
	var op := operations[index]
	if ordinal < 0 or ordinal >= int(op.count): return {}
	var word := _cells[int(op.start)+ordinal]
	var point := Vector2i(word & 65535,(word >> 16) & 65535)
	var local := point-region.position
	return {"point":point,"original":_source[local.y*region.size.x+local.x] if region.has_point(point) else -1,
		"before":((word >> 32) & 0xffffff)-1,"desired":op.material,"confirmed":bool(word & ACK),
		"reason":_reasons[(word >> 56) & MAX_REASON]}
