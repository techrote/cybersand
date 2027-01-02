extends RefCounted

## Adapted from DepthLayerRuntime's private-candidate/adopt/copied-publication
## ownership pattern. The ordinary asynchronous owner keeps the only play World.
## This owner constructs exactly three static native decorative Worlds, without
## actors, cross-plane commands, simulation ticks or a second play authority.
const Document = preload("res://scripts/depth/workbench_layer_document.gd")
const Panorama = preload("res://scripts/depth/workbench_panorama.gd")
const Contract = preload("res://scripts/microscenario_contract.gd")
const PaintExecutor = preload("res://scripts/workbench_paint_editor_executor.gd")
const PaintHistory = preload("res://scripts/workbench_paint_editor_history.gd")
const Module = preload("res://scripts/depth/strata_native_module.gd")
const Shapes = preload("res://scripts/workbench_paint_editor_shapes.gd")
const IDS := ["scripted", "effects", "background"]
const MAX_EDIT_CELLS := 16384
const MAX_HISTORY := 32

var last_error := ""
var _document: Dictionary = {}
var _worlds: Dictionary = {}
var _pending: Dictionary = {}
var _cache: Dictionary = {}
var _dirty: Dictionary = {}
var _published: Dictionary = {}
var _failed: Dictionary = {}
var _undo: Dictionary = {}
var _redo: Dictionary = {}
var _generation := 0
var _token_serial := 0
var _operation_serial := 0
var _session_id := Crypto.new().generate_random_bytes(16).hex_encode()
var _native_materials := PackedInt32Array()
var _snapshot_calls := 0
var _wide_snapshot := false
var _cache_hits := 0
var _construction_usec := 0
var _edit_usec := 0
var _retired_worlds := 0


func generation() -> int:
	return _generation


func document() -> Dictionary:
	return _document.duplicate(true)


func _error(message: String) -> Dictionary:
	last_error = message
	return {"ok": false, "accepted": false, "error": message, "generation": _generation}


func _copy_packet(packet: Dictionary) -> Dictionary:
	var copied := packet.duplicate(true)
	if copied.get("cells") is PackedByteArray: copied.cells = copied.cells.duplicate()
	if copied.get("rectangles") is PackedInt32Array: copied.rectangles = copied.rectangles.duplicate()
	if copied.get("finish") is PackedByteArray: copied.finish = copied.finish.duplicate()
	return copied


func _owner_id(id: String, owner_generation: int = -1) -> String:
	return "%s:%d:%s" % [_session_id, _generation if owner_generation < 0 else owner_generation, id]


func _decorate(packet: Dictionary, id: String, scene: Dictionary, owner_generation: int, serial: int) -> Dictionary:
	var row := Document.plane(scene, id)
	packet.layer_id = id
	packet.owner_id = _owner_id(id, owner_generation)
	packet.generation = owner_generation
	packet.reset_generation = owner_generation
	packet.revision = int(row.revision)
	packet.extent = Document.extent_of(scene)
	packet.layer_tick = 0
	packet.serial = serial
	packet.unchanged = false
	return packet


# The diagnostic fixture admits only 2048 cells per side. A wide static plane
# uses the existing actor-free Workbench constructor, never mechanical terrain.
# Submit ordered boxes directly, preserving erase and overpaint. All of this
# runs on a private, unadopted candidate, exactly once per plane at install.
func _prepare_panorama(world: Object, row: Dictionary, extent: Vector2i) -> String:
	if not Panorama.admits(extent) or not ClassDB.class_exists(&"CyberDemoBridge"):
		return "Panorama requires the Windows Workbench native adapter."
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	if not is_instance_valid(bridge) or not bridge.has_method(&"prepare_liquid_world") \
			or not bridge.has_method(&"commit_liquid_world") or not bridge.has_method(&"default_liquid_policy"):
		return "Panorama requires native Workbench construction."
	var definition := Contract.base(Contract.WORKBENCH_ID)
	definition.schema_version = 2
	definition["extent"] = [extent.x, extent.y]
	definition["presentation"] = {"title":"Static Strata " + str(row.id), "instructions":"Decorative material plane",
		"duration_ticks":1, "baseline":"workbench", "profile":"panorama", "regions":[]}
	definition.tools = ["paint", "erase"]
	definition.interest = {"policy":"fixed", "region":[0, 0, extent.x, extent.y]}
	definition.execution.cadence_lod_enabled = false
	for rectangle: Array in row.rectangles: definition.rectangles.append_array(rectangle)
	var checked := Contract.validate(definition)
	if not checked.ok: return str(checked.error)
	var options := {"workbench_extent":extent, "workbench_response":"LA-SELECTIVE", "workbench_worker_threads":1,
		"workbench_sample":{"session":_token_serial + 1, "epoch":_generation + 1, "states":PackedFloat64Array(),
			"geometry":PackedFloat64Array(), "bodies":[], "emitters":[]},
		"definition_hash":checked.hash, "intent":"exploratory", "seed":definition.seed,
		"region":PackedInt32Array(definition.interest.region), "cadence_lod_enabled":false}
	var token: int = bridge.prepare_liquid_world(world, PackedInt32Array(checked.definition.rectangles),
		checked.transport.packed, PackedInt32Array(checked.definition.water_semantics),
		PackedInt32Array(), bridge.default_liquid_policy(), options)
	if token <= 0 or not bridge.commit_liquid_world(world, token):
		return "Native Workbench construction refused · " + str(bridge.get_last_error())
	if world.get_tick_index() != 0: return "Decorative construction must remain at tick zero."
	return ""


func prepare(candidate: Dictionary, expected_generation: int = -1) -> Dictionary:
	if not _pending.is_empty(): return _error("A Strata candidate is already prepared; commit or cancel it first.")
	if expected_generation != -1 and expected_generation != _generation:
		return _error("Stale Strata candidate generation.")
	if not _document.is_empty() and expected_generation == -1:
		return _error("Replacing Strata requires the current generation.")
	var error := Document.validate(candidate)
	if not error.is_empty(): return _error(error)
	if not ClassDB.class_exists(&"CyberNativeCellWorld"):
		return _error("Strata requires the current CyberNativeCellWorld extension.")
	if _native_materials.is_empty(): _native_materials = PaintExecutor.native_materials()
	if _native_materials.is_empty(): return _error("The native material catalogue is unavailable.")
	var started := Time.get_ticks_usec()
	var scene := Document.canonical(candidate)
	var extent := Document.extent_of(scene)
	var wide := Panorama.admits(extent)
	var worlds: Dictionary = {}
	var packets: Dictionary = {}
	for id: String in IDS:
		var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
		if world == null or not world.has_method(&"diagnostic_reset") \
				or not world.has_method(&"stored_material_at"):
			return _error("The native Strata material adapter is unavailable.")
		var row := Document.plane(scene, id)
		if wide:
			var reason := _prepare_panorama(world, row, extent)
			if not reason.is_empty(): return _error("Panorama %s · %s" % [id, reason])
		elif not world.diagnostic_reset({"extent": extent, "workers": 1, "telemetry": false}):
			return _error("Could not prepare the native %s plane." % id)
		world.set_cadence_lod_enabled(false)
		world.set_simulation_window(Vector2i.ZERO, extent, 16, 16)
		world.set_simulation_window_enabled(true)
		if not wide:
			for rectangle: Array in row.rectangles:
				if not world.diagnostic_fill_rect(Vector2i(rectangle[0], rectangle[1]),
						Vector2i(rectangle[2], rectangle[3]), int(rectangle[4])):
					var paint := int(rectangle[4])
					return _error("Native %s rejected material %d, finish %d at %d,%d (%d×%d). Check runtime version." %
						[id,paint & 65535,paint >> 16,rectangle[0],rectangle[1],rectangle[2],rectangle[3]])
		if world.has_failed(): return _error("The candidate %s plane entered native quarantine." % id)
		_wide_snapshot = _wide_ids(row)
		var packet: Dictionary = _take_snapshot(world)
		_snapshot_calls += 1
		if bool(packet.get("failed", false)) or not packet.get("cells") is PackedByteArray \
				or not packet.get("rectangles") is PackedInt32Array \
				or int(packet.get("channels", 0)) != (4 if _wide_snapshot else 2) \
				or packet.cells.size() != extent.x * extent.y * int(packet.channels) or not packet.get("full_refresh", false):
			return _error("Native preparation did not publish a complete %s material plane." % id)
		worlds[id] = world
		packets[id] = _decorate(packet, id, scene, _generation + 1, 1)
	_token_serial += 1
	_pending = {"token": _token_serial, "expected_generation": _generation,
		"document": scene, "worlds": worlds, "packets": packets}
	_construction_usec = Time.get_ticks_usec() - started
	last_error = ""
	return {"ok": true, "token": _token_serial, "generation": _generation,
		"candidate_generation": _generation + 1, "extent": extent,
		"construction_usec": _construction_usec}


func commit(token: int) -> bool:
	# All fallible construction and initial publications precede this boundary.
	# Root commits only after the existing play owner has acknowledged its own
	# authored-start transaction; this method allocates no additional native owner.
	if _pending.is_empty() or token != int(_pending.token) \
			or int(_pending.expected_generation) != _generation:
		last_error = "Stale or cancelled Strata candidate token."
		return false
	_retired_worlds += _worlds.size()
	_worlds = _pending.worlds
	_document = _pending.document
	_cache = _pending.packets
	_generation += 1
	_pending = {}
	_dirty = {}
	_published = {}
	_failed = {}
	_undo = {}
	_redo = {}
	for id: String in IDS:
		_dirty[id] = false
		_published[id] = false
		_undo[id] = []
		_redo[id] = []
	last_error = ""
	return true


func candidate_packets(token: int) -> Dictionary:
	# Allows the presentation owner to validate/allocate all surfaces before the
	# ordinary play transaction. No candidate World escapes its exclusive owner.
	if _pending.is_empty() or token != int(_pending.token): return {}
	var result: Dictionary = {}
	for id: String in IDS: result[id] = _copy_packet(_pending.packets[id])
	return result


func prepared_packets(token: int) -> Dictionary:
	return candidate_packets(token)


func cancel(token: int = -1) -> void:
	if _pending.is_empty() or (token != -1 and token != int(_pending.token)): return
	_retired_worlds += _pending.worlds.size()
	_pending = {}


func retire() -> void:
	cancel()
	_retired_worlds += _worlds.size()
	_worlds = {}
	_document = {}
	_cache = {}
	_dirty = {}
	_published = {}
	_failed = {}
	_undo = {}
	_redo = {}
	_generation += 1


func update_settings(id: String, patch: Dictionary) -> bool:
	if _document.is_empty() or id not in Document.IDS:
		last_error = "Unknown Strata plane."
		return false
	for key: Variant in patch:
		if key not in ["visible", "locked", "opacity", "depth", "clock"]:
			last_error = "A settings edit cannot change a plane's identity or authored layout."
			return false
	var candidate := _document.duplicate(true)
	var row := Document.plane(candidate, id)
	for key: Variant in patch: row[key] = patch[key].duplicate(true) if patch[key] is Dictionary else patch[key]
	last_error = Document.validate(candidate)
	if not last_error.is_empty(): return false
	_document = candidate
	return true


func set_presentation(patch: Dictionary) -> bool:
	if _document.is_empty():
		last_error = "Strata has not been initialized."
		return false
	for key: Variant in patch:
		if key not in Document.PRESENTATION_KEYS and key not in Document.OPTIONAL_KEYS:
			last_error = "Unknown Strata presentation field."
			return false
	var candidate := _document.duplicate(true)
	for key: Variant in patch: candidate.presentation[key] = patch[key]
	if candidate.presentation.get("far_bitmap") == {"source":""}: candidate.presentation.erase("far_bitmap")
	if candidate.presentation.get("growth","") == "": candidate.presentation.erase("growth")
	if candidate.presentation.get("back_walls","") in ["","near"]: candidate.presentation.erase("back_walls")
	if candidate.presentation.get("keep_walls",[]).is_empty(): candidate.presentation.erase("keep_walls")
	if candidate.presentation.get("lights",[]).is_empty(): candidate.presentation.erase("lights")
	if candidate.presentation.get("backdrops",[]).is_empty(): candidate.presentation.erase("backdrops")
	last_error = Document.validate(candidate)
	if not last_error.is_empty(): return false
	_document = candidate
	return true


# Lights and backdrop sheets alone, checked alone: a slider must not re-check every drawn rectangle.
func set_scenery(patch: Dictionary) -> bool:
	last_error = ""
	if _document.is_empty(): last_error = "Strata has not been initialized."
	elif patch.has("lights") and not Document.Lights.valid(patch.lights,Document.extent_of(_document)): last_error = "Those lights cannot be placed here."
	elif patch.has("backdrops") and not Document.Backdrops.valid(patch.backdrops): last_error = "Those backdrop sheets are not valid."
	elif patch.has("air") and not patch.air.is_empty() and not CyberAirPresets.valid(patch.air,Document.extent_of(_document)): last_error = "Those air settings are not valid."
	elif patch.has("surfaces") and not CyberMaterialSurface.valid(patch.surfaces): last_error = "That surface tuning is not valid."
	if not last_error.is_empty(): return false
	if patch.has("surfaces"):
		if CyberMaterialSurface.canonical(patch.surfaces).is_empty(): _document.presentation.erase("surfaces")
		else: _document.presentation.surfaces = CyberMaterialSurface.canonical(patch.surfaces)
	if patch.has("air"):
		if patch.air.is_empty(): _document.presentation.erase("air")
		else: _document.presentation.air = CyberAirPresets.canonical(patch.air)
	for key: String in ["lights","backdrops"]:
		if not patch.has(key): continue
		if patch[key].is_empty(): _document.presentation.erase(key)
		else: _document.presentation[key] = (Document.Lights if key == "lights" else Document.Backdrops).canonical(patch[key])
	return true


func update_extensions(patch: Dictionary) -> bool:
	if _document.is_empty() or not _pending.is_empty():
		last_error = "Finish scene preparation before changing authored extensions."
		return false
	for key: Variant in patch:
		if key not in Document.EXTENSION_KEYS:
			last_error = "An extension edit cannot change native geometry or plane ownership."
			return false
	var candidate := Document.upgraded(_document)
	for key: Variant in patch: candidate[key] = patch[key].duplicate(true) if patch[key] is Dictionary else patch[key]
	last_error = Document.validate(candidate)
	if not last_error.is_empty(): return false
	_document = Document.canonical(candidate)
	return true


func set_optics(configuration: Dictionary) -> bool:
	# Settings-only commit: no native call, publication, history or revision edit.
	if _document.is_empty() or not _pending.is_empty():
		last_error = "Finish scene preparation before changing optical settings."
		return false
	last_error = Document.Optics.validate(configuration)
	if not last_error.is_empty(): return false
	# The admitted private document already has valid geometry. Live sliders
	# replace only a copied optical value; do not rescan/copy every rectangle.
	if int(_document.version) == Document.LEGACY_VERSION:
		_document = Document.upgraded(_document)
	_document.version = Document.OPTICAL_VERSION
	_document.optics = Document.Optics.canonical(configuration)
	return true


func preview_visual_settings(patch: Dictionary) -> Dictionary:
	# Validate one complete visual candidate before adopting any settings. This
	# operation cannot replace native layouts, owners, revision or history.
	if _document.is_empty() or not _pending.is_empty():
		return {"ok":false,"error":"Finish scene admission before preparing visual settings."}
	if not Module.keys(patch,["planes","presentation","atmosphere"]) \
			or not patch.planes is Array or patch.planes.size() > 3 or not patch.presentation is Dictionary:
		return {"ok":false,"error":"Visual settings have unsupported fields."}
	var candidate := Document.upgraded(_document)
	var seen := {}
	for item: Variant in patch.planes:
		if not Module.keys(item,["id","opacity","depth"]) or item.id not in IDS or seen.has(item.id):
			return {"ok":false,"error":"A visual preset must name unique decorative planes and only opacity/depth."}
		seen[item.id] = true
		var row := Document.plane(candidate,item.id)
		row.opacity = item.opacity
		row.depth = item.depth
	for key: Variant in patch.presentation:
		if key not in ["parallax_strength","fog_strength"]:
			return {"ok":false,"error":"A visual preset cannot change edit target, mode or visibility."}
		candidate.presentation[key] = patch.presentation[key]
	candidate.atmosphere = patch.atmosphere.duplicate(true) if patch.atmosphere is Dictionary else patch.atmosphere
	var error := Document.validate(candidate)
	return {"ok":error.is_empty(),"error":error,"document":Document.canonical(candidate) if error.is_empty() else {}}


func apply_visual_settings(patch: Dictionary) -> bool:
	var prepared := preview_visual_settings(patch)
	last_error = str(prepared.error)
	if not prepared.ok: return false
	_document = prepared.document
	return true


func _make_executor() -> RefCounted:
	# A narrow factory lets mounted test subclasses exercise containment with
	# actual native prefixes. Production always uses the existing paint executor.
	return PaintExecutor.new()


# Static owners are rebuilt solely from these authored rows. A finish on a
# low ID does not require extra channels. A prior wide row hidden by a later
# edit remains safe until a new revision or Undo no longer contains it.
static func _wide_ids(row: Dictionary) -> bool:
	for stamp: Array in row.rectangles:
		if CyberMaterialFinish.material_of(int(stamp[-1])) > 255: return true
	return false


func _take_snapshot(world: Object) -> Dictionary:
	var packet: Dictionary = world.take_render_snapshot(true,true) if _wide_snapshot else world.take_render_snapshot(true)
	# A plane that carries authored looks publishes them beside its materials.
	if world.has_method(&"get_finish_revision") and int(world.get_finish_revision()) > 0: packet["finish"] = world.copy_finish_plane()
	return packet


func _visibility_error(id: String) -> String:
	if _document.is_empty() or id not in IDS or not _worlds.has(id):
		return "Decorative authoring requires one of the three initialized native planes."
	if _failed.has(id): return str(_failed[id])
	if _worlds[id].has_failed(): return "This native plane is quarantined; reload its retained authored composition."
	var row := Document.plane(_document, id)
	var presentation: Dictionary = _document.presentation
	if not presentation.enabled or not row.visible or float(row.opacity) <= 0.0 \
			or (presentation.solo != "" and presentation.solo != id) \
			or (presentation.mode == "flat" and presentation.active != id):
		return "Hidden or solo-filtered planes cannot receive edits or copied selections."
	return ""


func edit_error(id: String) -> String:
	var error := _visibility_error(id)
	if not error.is_empty(): return error
	if bool(Document.plane(_document, id).locked): return "This plane is locked."
	if not _pending.is_empty(): return "Finish or cancel the prepared Strata composition first."
	return ""


func can_edit(id: String) -> bool:
	return edit_error(id).is_empty()


func _context(world: Object) -> Dictionary:
	return {"epoch": _generation, "generation": _generation, "authoring_generation": _generation,
		"tick": int(world.get_tick_index()), "revision": int(world.revision), "settings_revision": 0,
		"paused": true, "paint_allowed": true, "erase_allowed": true, "error": ""}


func _run(id: String, kind: String, cells: PackedInt32Array, region: Rect2i,
		expected: PackedInt32Array = PackedInt32Array()) -> Dictionary:
	var world: Object = _worlds[id]
	var context := _context(world)
	_operation_serial += 1
	var request := {"kind": kind, "expected_generation": _generation,
		"expected_authoring_generation": _generation, "expected_revision": context.revision,
		"expected_tick": context.tick}
	if kind == "capture": request.region = region
	else:
		request.cells = cells.duplicate()
		if not expected.is_empty(): request.expected_before = expected.duplicate()
	var error := PaintExecutor.request_error(request)
	if not error.is_empty(): return _error(error)
	request._epoch = _generation
	request._settings_revision = 0
	request.operation_id = _operation_serial
	var executor: RefCounted = _make_executor()
	executor.begin(request, Document.extent_of(_document), _native_materials)
	var receipt: Dictionary = {}
	# Existing executor retains its 4096-cell validation/application slices. The
	# caller's smaller 16384-cell admission bounds this synchronous static edit.
	for _slice: int in 10:
		receipt = executor.step(world, context)
		if not receipt.is_empty(): break
	if receipt.is_empty(): return _error("The bounded native layer operation did not terminate.")
	receipt.ok = receipt.status == "completed"
	receipt.accepted = receipt.ok
	receipt.owner_id = _owner_id(id)
	receipt.layer_id = id
	receipt.error = str(receipt.get("reason", ""))
	if not receipt.ok and int(receipt.get("applied", 0)) > 0:
		_failed[id] = "Native layer edit was partial; reload the retained authored composition before continuing."
	_edit_usec = int(receipt.get("elapsed_usec", 0))
	return receipt


func paint_disc(id: String, cell: Vector2i, radius: int, material: int) -> Dictionary:
	if _document.is_empty(): return _error("Strata has not been initialized.")
	var planned := Shapes.line(cell, cell, radius, Document.extent_of(_document), MAX_EDIT_CELLS)
	if not planned.accepted: return _error(str(planned.error))
	if planned.get("clipped", false): return _error("The complete brush must fit inside the selected plane.")
	var triples := PackedInt32Array()
	triples.resize(planned.count * 3)
	for index: int in int(planned.count):
		triples[index * 3] = planned.cells[index * 2]
		triples[index * 3 + 1] = planned.cells[index * 2 + 1]
		triples[index * 3 + 2] = material
	return paint_cells(id, triples, _generation)


# Non-null regions accompany only a reviewed GEN edit. Validate the complete
# plane before native admission and replay its exact metadata with layer Undo.
static func _set_regions(row: Dictionary, regions: Array) -> void:
	if regions.is_empty(): row.erase("gen_regions")
	else: row.gen_regions = regions.duplicate(true)


func paint_cells(id: String, cells: PackedInt32Array, expected_generation: int = -1,
		expected_before: PackedInt32Array = PackedInt32Array(), regions: Variant = null,
		placement: Variant = null, scene_capacity := Document.MANIFEST_LIMIT) -> Dictionary:
	var error := edit_error(id)
	if not error.is_empty(): return _error(error)
	if expected_generation != -1 and expected_generation != _generation:
		return _error("The layer edit belongs to a retired generation.")
	if cells.is_empty() or cells.size() % 3 != 0 or cells.size() / 3 > MAX_EDIT_CELLS:
		return _error("A decorative edit admits at most 16384 exact cell/material triplets.")
	var row := Document.plane(_document, id)
	if int(row.revision) >= Document.MAX_REVISION: return _error("Layer revision capacity exhausted.")
	var encoded := PaintHistory.stamps(cells, Document.extent_of(_document))
	if not encoded.accepted: return _error(str(encoded.error))
	var candidate := _document.duplicate(true)
	var candidate_row := Document.plane(candidate, id)
	if regions != null:
		if not regions is Array: return _error("Invalid GEN region list.")
		_set_regions(candidate_row,regions)
	if placement != null:
		if not placement is Dictionary or placement.get("plane") != id: return _error("Wrong art placement target.")
		if not candidate_row.has("art_receipts"): candidate_row.art_receipts = []
		candidate_row.art_receipts.append(placement.duplicate(true))
	var previous_count: int = candidate_row.rectangles.size()
	candidate_row.rectangles.append_array(encoded.stamps)
	candidate_row.revision = int(candidate_row.revision) + 1
	error = Document.validate(candidate)
	if not error.is_empty(): return _error(error)
	if placement != null and JSON.stringify(candidate,"",true,candidate.version >= Document.VERSION).to_utf8_buffer().size() > scene_capacity:
		return _error("This placement and its sources exceed the Strata save budget.")
	var receipt := _run(id, "edit", cells, Rect2i(), expected_before)
	if not receipt.get("ok", false): return receipt
	_document = candidate
	_dirty[id] = true
	var entry := {"cells": cells.duplicate(), "before": receipt.before.duplicate(),
		"after": receipt.after.duplicate(), "stamps": encoded.stamps.duplicate(true),
		"previous_count": previous_count}
	if regions != null:
		entry.regions_before = row.get("gen_regions",[]).duplicate(true)
		entry.regions_after = regions.duplicate(true)
	# A placement adds one decision, even for a repair. Keep only that
	# decision in history, not copies of every earlier batch.
	if placement != null: entry.placement = placement.duplicate(true)
	_undo[id].append(entry)
	if _undo[id].size() > MAX_HISTORY: _undo[id].pop_front()
	_redo[id].clear()
	receipt.authored_revision = int(candidate_row.revision)
	last_error = ""
	return receipt


func capture_region(id: String, region: Rect2i) -> Dictionary:
	var error := _visibility_error(id)
	if not error.is_empty(): return _error(error)
	if region.size.x <= 0 or region.size.y <= 0 or region.size.x * region.size.y > MAX_EDIT_CELLS \
			or not Rect2i(Vector2i.ZERO, Document.extent_of(_document)).encloses(region):
		return _error("A copied decorative selection must fit inside the plane and contain at most 16384 cells.")
	var receipt := _run(id, "capture", PackedInt32Array(), region)
	receipt.extent = Document.extent_of(_document)
	receipt.authored_revision = int(Document.plane(_document, id).revision)
	return receipt


func _history(id: String, redo_action: bool) -> Dictionary:
	var error := edit_error(id)
	if not error.is_empty(): return _error(error)
	var source: Array = _redo[id] if redo_action else _undo[id]
	if source.is_empty(): return _error("No decorative %s operation is available." % ("Redo" if redo_action else "Undo"))
	var entry: Dictionary = source.back()
	var candidate := _document.duplicate(true)
	var row := Document.plane(candidate, id)
	if int(row.revision) >= Document.MAX_REVISION: return _error("Layer revision capacity exhausted.")
	var required_count: int = int(entry.previous_count) + (0 if redo_action else entry.stamps.size())
	if row.rectangles.size() != required_count:
		return _error("Decorative authored history no longer matches this operation.")
	if entry.has("regions_before"):
		_set_regions(row,entry.regions_after if redo_action else entry.regions_before)
	if entry.has("placement"):
		if redo_action:
			if not row.has("art_receipts"): row.art_receipts = []
			row.art_receipts.append(entry.placement.duplicate(true))
		else:
			if row.get("art_receipts",[]).is_empty() or row.art_receipts.back() != entry.placement:
				return _error("Decorative art history no longer matches this placement.")
			row.art_receipts.pop_back()
			if row.art_receipts.is_empty(): row.erase("art_receipts")
	if redo_action: row.rectangles.append_array(entry.stamps.duplicate(true))
	else: row.rectangles.resize(int(entry.previous_count))
	row.revision = int(row.revision) + 1
	error = Document.validate(candidate)
	if not error.is_empty(): return _error(error)
	var triples: PackedInt32Array = entry.cells.duplicate()
	var desired: PackedInt32Array = entry.after if redo_action else entry.before
	for index: int in desired.size(): triples[index * 3 + 2] = desired[index]
	var receipt := _run(id, "edit", triples, Rect2i(), entry.before if redo_action else entry.after)
	if not receipt.get("ok", false): return receipt
	source.pop_back()
	var destination: Array = _undo[id] if redo_action else _redo[id]
	destination.append(entry)
	_document = candidate
	_dirty[id] = true
	receipt.authored_revision = int(row.revision)
	last_error = ""
	return receipt


## The rear half of a Worldsmith placement: several planes, any number of bounded native edits,
## one entry in each plane's own history. All of it lands or none of it does. `held` takes it
## back exactly, histories and revisions included, for as long as nobody has published.
func assembly_apply(parts: Dictionary, token: String, forward: bool, room: int = Document.MANIFEST_LIMIT) -> Dictionary:
	var work: Array[Dictionary] = []
	for id: String in parts:
		var error := edit_error(id)
		if not error.is_empty(): return _error(error)
		var part: Dictionary = parts[id]
		# Only this plane's list changes, and only at its end. The rows already there are shared.
		var row: Dictionary = Document.plane(_document,id).duplicate(false)
		row.rectangles = row.rectangles.duplicate(false)
		if int(row.revision) >= Document.MAX_REVISION: return _error("Layer revision capacity exhausted.")
		var to: PackedInt32Array = part.expected
		var from := PackedInt32Array()
		from.resize(part.expected.size())
		for i: int in from.size(): from[i] = part.cells[i*3+2]
		var entry := {}
		if forward:
			var encoded := PaintHistory.stamps(part.cells,Document.extent_of(_document))
			if not encoded.accepted: return _error(str(encoded.error))
			encoded.stamps = preload("res://scripts/worldsmith/encode.gd").fewest(part.cells,encoded.stamps)
			var swap := to
			to = from
			from = swap
			entry = {"assembly":token,"cells":part.cells,"before":from,"after":to,"stamps":encoded.stamps,"previous_count":row.rectangles.size()}
			row.rectangles.append_array(encoded.stamps)
			if row.rectangles.size() > Document.MAX_RECTANGLES: return _error("%s would need %d rectangles. A layer holds %d." % [id.capitalize(),row.rectangles.size(),Document.MAX_RECTANGLES])
			var writes := 0
			for stamp: Array in row.rectangles: writes += int(stamp[2])*int(stamp[3])
			if writes > Document.MAX_LAYOUT_WRITES: return _error("%s has been drawn over too often to hold this piece." % id.capitalize())
		else:
			if _undo[id].is_empty() or _undo[id].back().get("assembly","") != token:
				return _error("%s has a later edit. Undo that on its own layer first." % id.capitalize())
			entry = _undo[id].back()
			if row.rectangles.size() != int(entry.previous_count)+entry.stamps.size(): return _error("Decorative authored history no longer matches this operation.")
			row.rectangles.resize(int(entry.previous_count))
		row.revision = int(row.revision)+1
		work.append({"id":id,"cells":part.cells,"from":from,"to":to,"entry":entry,"row":row,"done":0})
	if forward and not _fits(work,room): return _error("The map would no longer fit in its save file. Use a smaller piece.")
	var held := {"planes":[]}
	for item: Dictionary in work:
		var id: String = item.id
		held.planes.append({"id":id,"row":Document.plane(_document,id),"undo":_undo[id].duplicate(),"redo":_redo[id].duplicate(),"dirty":_dirty[id],"work":item})
		var error := _write_run(item,false)
		if error.is_empty(): continue
		if not assembly_restore(held): error += " The layer could not be restored. Save and reopen the map."
		return _error(error)
	for item: Dictionary in work:
		var id: String = item.id
		for i: int in _document.planes.size(): if _document.planes[i].id == id: _document.planes[i] = item.row
		_dirty[id] = true
		if forward:
			_undo[id].append(item.entry)
			if _undo[id].size() > MAX_HISTORY: _undo[id].pop_front()
			_redo[id].clear()
		else: _undo[id].pop_back()
	last_error = ""
	return {"ok":true,"error":"","held":held}


# A rectangle takes at most 34 bytes to save. Write the whole scene out to measure it only when
# that bound does not already settle it.
func _fits(work: Array[Dictionary], room: int) -> bool:
	var scene := _document.duplicate(false)
	scene.planes = _document.planes.map(func(row: Dictionary) -> Dictionary:
		for item: Dictionary in work: if item.id == row.id: return item.row
		return row)
	var bound := 0
	var slim := scene.duplicate(false)
	slim.planes = []
	for row: Dictionary in scene.planes:
		bound += row.rectangles.size()*34
		var copy := row.duplicate(false)
		copy.rectangles = []
		slim.planes.append(copy)
	if bound+JSON.stringify(slim,"",true,true).to_utf8_buffer().size() <= room: return true
	return JSON.stringify(scene,"",true,true).to_utf8_buffer().size() <= room


func assembly_restore(held: Dictionary) -> bool:
	var whole := true
	for item: Dictionary in held.planes:
		var id: String = item.id
		if not _write_run(item.work,true).is_empty(): whole = false
		for i: int in _document.planes.size(): if _document.planes[i].id == id: _document.planes[i] = item.row
		_undo[id] = item.undo
		_redo[id] = item.redo
		_dirty[id] = item.dirty
	return whole


# `done` counts what really went in, so a failed middle part is taken back no further than it got.
func _write_run(item: Dictionary, back: bool) -> String:
	var total: int = item.done if back else item.to.size()
	var at := 0
	while at < total:
		var end := mini(at+MAX_EDIT_CELLS,total)
		var cells: PackedInt32Array = item.cells.slice(at*3,end*3)
		var values: PackedInt32Array = (item.from if back else item.to).slice(at,end)
		for i: int in values.size(): cells[i*3+2] = values[i]
		var receipt := _run(item.id,"edit",cells,Rect2i(),(item.to if back else item.from).slice(at,end))
		if not back: item.done = at+int(receipt.get("applied",0))
		if not receipt.get("ok",false): return "%s: %s" % [str(item.id).capitalize(),str(receipt.get("error","Native layer edit refused."))]
		at = end
	if back: item.done = 0
	return ""


## The placement a plane's next Undo belongs to, if it is not the plane's own edit.
func assembly_on_top(id: String) -> String:
	return str(_undo[id].back().get("assembly","")) if _undo.has(id) and not _undo[id].is_empty() else ""


func undo(id: String) -> Dictionary:
	return _history(id, false)


func redo(id: String) -> Dictionary:
	return _history(id, true)


func paint_at(id: String, cell: Vector2i) -> int:
	if not _worlds.has(id) or not Rect2i(Vector2i.ZERO,Document.extent_of(_document)).has_point(cell): return -1
	return int(_worlds[id].stored_paint_value_at(cell.x,cell.y))


func material_at(id: String, cell: Vector2i) -> int:
	if not _worlds.has(id) or not Rect2i(Vector2i.ZERO, Document.extent_of(_document)).has_point(cell): return -1
	return int(_worlds[id].stored_material_at(cell.x, cell.y))


# Growth anchors consume occupancy only. Preserve the compact path on old
# maps. A wide ID such as 256 must count as occupied even though its low
# byte alone would read as air. Do not reuse a stale dirty publication.
func layer_materials(id: String) -> PackedByteArray:
	if not _worlds.has(id) or _failed.has(id): return PackedByteArray()
	if not _wide_ids(Document.plane(_document,id)): return _worlds[id].get_cells()
	var packet: Dictionary = _cache[id]
	if _dirty.get(id,false):
		_wide_snapshot = true
		packet = _take_snapshot(_worlds[id])
		_snapshot_calls += 1
	if packet.get("failed",false) or packet.get("channels") != 4: return PackedByteArray()
	var cells: PackedByteArray = packet.cells
	var occupied := PackedByteArray()
	occupied.resize(cells.size()/4)
	for i: int in occupied.size(): occupied[i] = int(cells[i*4] != 0 or cells[i*4+2] != 0)
	return occupied


func snapshot_layer(id: String, force: bool = false) -> Dictionary:
	if not _worlds.has(id): return {"failed": true, "error": "Unknown decorative plane."}
	if _failed.has(id): return {"failed": true, "error": _failed[id], "layer_id": id,
		"owner_id": _owner_id(id), "generation": _generation}
	if _dirty.get(id, false):
		_wide_snapshot = _wide_ids(Document.plane(_document,id))
		var packet: Dictionary = _take_snapshot(_worlds[id])
		_snapshot_calls += 1
		if bool(packet.get("failed", false)):
			_failed[id] = str(packet.get("error", "Native publication failed."))
			return {"failed": true, "error": _failed[id], "layer_id": id}
		_cache[id] = _decorate(packet, id, _document, _generation, int(_cache[id].serial) + 1)
		_dirty[id] = false
		_published[id] = false
	if not force and _published.get(id, false):
		_cache_hits += 1
		return {"failed": false, "unchanged": true, "layer_id": id, "owner_id": _owner_id(id),
			"generation": _generation, "reset_generation": _generation,
			"revision": int(Document.plane(_document, id).revision), "extent": Document.extent_of(_document),
			"serial": int(_cache[id].serial), "channels": int(_cache[id].channels), "full_refresh": false,
			"layer_tick": 0, "rectangles": PackedInt32Array(), "cells": PackedByteArray()}
	_published[id] = true
	return _copy_packet(_cache[id])


func stats() -> Dictionary:
	var layers: Dictionary = {}
	for id: String in IDS:
		if not _worlds.has(id): continue
		var world: Object = _worlds[id]
		layers[id] = {"owner_id": _owner_id(id), "native_instance_id": world.get_instance_id(),
			"native_tick": int(world.get_tick_index()), "native_revision": int(world.revision),
			"revision": int(Document.plane(_document, id).revision), "ready": not _failed.has(id),
			"failed": _failed.has(id), "error": _failed.get(id, ""), "clock_mode": "static", "rate_hz": 0,
			"paused": true, "dirty": bool(_dirty[id]), "undo": _undo[id].size(), "redo": _redo[id].size(),
			"publication_serial": int(_cache[id].serial), "cached_bytes": _cache[id].cells.size()}
	return {"session_id": _session_id, "generation": _generation, "native_world_count": _worlds.size(),
		"owns_play_world": false, "pending_native_world_count": 0 if _pending.is_empty() else _pending.worlds.size(),
		"pending_token": -1 if _pending.is_empty() else int(_pending.token), "retired_worlds": _retired_worlds,
		"native_snapshot_calls": _snapshot_calls, "cache_hits": _cache_hits,
		"construction_usec": _construction_usec, "last_edit_usec": _edit_usec, "layers": layers}
