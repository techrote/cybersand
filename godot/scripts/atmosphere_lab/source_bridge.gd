extends RefCounted

## Pure copied-event translation. No World/cell access, polling or retained
## timers. Component owners enforce source capacities and finite lifetimes.
const VERSION: int = 1
const MAX_BATCH_EVENTS: int = 16
const MAX_SOURCES_PER_EVENT: int = 2
const MAX_ID_LENGTH: int = 48
const MAX_DURATION_TICKS: int = 900
const KINDS: Array[String] = ["fire", "evaporation", "spray", "dry_disturbance",
	"damaged_engine", "clean_engine", "canopy_shed"]
const KEYS: Array[String] = ["version", "id", "kind", "position", "radius", "intensity", "duration_ticks"]


static func translate(event: Dictionary) -> Dictionary:
	var checked: Dictionary = _validate(event)
	if not checked.valid:
		return {"version": VERSION, "valid": false, "sources": [], "reason": checked.reason}
	var value: Dictionary = checked.event
	var sources: Array[Dictionary] = []
	var intensity: float = value.intensity
	if intensity > 0.0:
		match String(value.kind):
			"fire":
				sources.append(_plume(value, "smoke", "smoke", 24.0, 3.0))
				sources.append({"id": value.id + "-lift", "kind": "thermal",
					"center": [float(value.position.x), float(value.position.y)],
					"radius": [maxf(32.0, value.radius * 4.0), maxf(64.0, value.radius * 8.0)],
					"strength": 96.0 * intensity, "lifetime_ticks": value.duration_ticks,
					"temperature_delta": 0.3 * intensity})
			"evaporation":
				sources.append(_scalar(value, "humidity", 0.1))
			"spray":
				sources.append(_scalar(value, "spray", 0.12))
			"dry_disturbance":
				sources.append(_plume(value, "dust", "dust", 30.0, 0.15))
			"damaged_engine":
				sources.append(_plume(value, "smoke", "smoke", 18.0, 1.6))
				sources.append(_plume(value, "exhaust", "exhaust", 24.0, 2.0))
			"clean_engine":
				sources.append(_plume(value, "clean_exhaust", "heat", 24.0, 2.5))
			"canopy_shed":
				sources.append(_plume(value, "dust", "canopy", 12.0, 0.0))
	return {"version": VERSION, "valid": true, "sources": sources, "reason": "",
		"event_id": value.id, "event_kind": value.kind,
		"duration_ticks": value.duration_ticks, "no_op": sources.is_empty(),
		"proxy_note": "Suspended dust proxy only; no biological seed/spore identity." if value.kind == "canopy_shed" else "Atmospheric proxies; no native material transfer."}


static func translate_batch(events: Array) -> Dictionary:
	if events.size() > MAX_BATCH_EVENTS:
		return {"valid": false, "events": [], "reason": "material event batch capacity (16)"}
	var translations: Array[Dictionary] = []
	var identities: Dictionary = {}
	var source_count: int = 0
	for index: int in events.size():
		if not events[index] is Dictionary:
			return {"valid": false, "events": [], "reason": "material batch entry must be a dictionary", "index": index}
		var result: Dictionary = translate(events[index])
		if not result.valid:
			return {"valid": false, "events": [], "reason": result.reason, "index": index}
		if identities.has(result.event_id):
			return {"valid": false, "events": [], "reason": "duplicate material event id in one batch", "index": index}
		identities[result.event_id] = true
		source_count += result.sources.size()
		translations.append(result)
	return {"version": VERSION, "valid": true, "events": translations,
		"source_count": source_count, "reason": ""}


static func submit(world: Variant, event: Dictionary) -> Dictionary:
	var translated: Dictionary = translate(event)
	if not translated.valid:
		return _invalid_submission(translated.reason)
	if not _valid_world(world):
		return _invalid_submission("material source target must expose emit(source)")
	return _submit_translation(world, translated)


static func submit_batch(world: Variant, events: Array) -> Dictionary:
	# Validate the complete bounded batch before any target calls. Target
	# admission itself remains sequential and can be partial, never atomic.
	var translated: Dictionary = translate_batch(events)
	if not translated.valid:
		return _invalid_submission(translated.reason)
	if not _valid_world(world):
		return _invalid_submission("material source target must expose emit(source)")
	var event_receipts: Array[Dictionary] = []
	var accepted: int = 0
	var refused: int = 0
	var unknown: int = 0
	for item: Dictionary in translated.events:
		var receipt: Dictionary = _submit_translation(world, item)
		event_receipts.append(receipt)
		accepted += int(receipt.accepted_count)
		refused += int(receipt.refused_count)
		unknown += int(receipt.unknown_count)
	var result: Dictionary = _summary(accepted, refused, unknown)
	result["event_receipts"] = event_receipts
	result["event_count"] = event_receipts.size()
	return result


static func _submit_translation(world: Object, translated: Dictionary) -> Dictionary:
	var receipts: Array[Dictionary] = []
	var accepted: int = 0
	var refused: int = 0
	var unknown: int = 0
	for index: int in translated.sources.size():
		var source: Dictionary = translated.sources[index]
		var raw: Variant = world.call("emit", source.duplicate(true))
		var known: bool = raw is Dictionary and raw.get("accepted") is bool
		var admitted: bool = bool(raw.accepted) if known else false
		if not known:
			unknown += 1
		elif admitted:
			accepted += 1
		else:
			refused += 1
		receipts.append({"source_index": index, "target": _target(source.kind),
			"source_kind": source.kind, "source_id": source.get("id", ""),
			"accepted": admitted, "admission_known": known,
			"reason": str(raw.get("reason", "")) if known else "target returned no valid admission receipt; outcome unknown",
			"target_receipt": raw.duplicate(true) if raw is Dictionary else {}})
	var result: Dictionary = _summary(accepted, refused, unknown)
	result["event_id"] = translated.event_id
	result["event_kind"] = translated.event_kind
	result["duration_ticks"] = translated.duration_ticks
	result["receipts"] = receipts
	result["proxy_note"] = translated.proxy_note
	return result


static func _summary(accepted: int, refused: int, unknown: int) -> Dictionary:
	var total: int = accepted + refused + unknown
	var complete: bool = refused == 0 and unknown == 0
	var partial: bool = accepted > 0 and not complete
	var status: String = "accepted" if complete else ("partial" if partial else ("unknown" if unknown > 0 else "refused"))
	if total == 0:
		status = "no_op"
	return {"version": VERSION, "valid": true, "accepted": complete,
		"complete": complete, "partial": partial, "status": status,
		"source_count": total, "accepted_count": accepted, "refused_count": refused,
		"unknown_count": unknown, "rolled_back": false,
		"reason": "" if complete else str(accepted) + " of " + str(total) + " sources acknowledged as admitted; successful sources retained, no rollback",
		"native_material_writes": 0}


static func _invalid_submission(reason: String) -> Dictionary:
	return {"version": VERSION, "valid": false, "accepted": false, "complete": false,
		"partial": false, "status": "invalid", "source_count": 0, "accepted_count": 0,
		"refused_count": 0, "unknown_count": 0, "receipts": [], "rolled_back": false,
		"reason": reason, "native_material_writes": 0}


static func _validate(event: Dictionary) -> Dictionary:
	if event.size() > KEYS.size():
		return {"valid": false, "reason": "too many material event fields"}
	for key: Variant in event:
		if not (key is String or key is StringName) or str(key) not in KEYS:
			return {"valid": false, "reason": "unknown material event field: " + str(key)}
	for key: String in ["id", "kind", "position", "radius", "intensity", "duration_ticks"]:
		if not event.has(key):
			return {"valid": false, "reason": "missing material event field: " + key}
	if not _integer(event.get("version", VERSION), VERSION, VERSION):
		return {"valid": false, "reason": "material event version"}
	if not (event.id is String or event.id is StringName) or not _stable_id(str(event.id)):
		return {"valid": false, "reason": "material event id must be 1-48 ASCII letters, digits, dash, underscore, dot or colon"}
	if not (event.kind is String or event.kind is StringName) or str(event.kind) not in KINDS:
		return {"valid": false, "reason": "unsupported material event kind"}
	if not event.position is Vector2 or not event.position.is_finite() \
			or absf(event.position.x) > 1000000.0 or absf(event.position.y) > 1000000.0:
		return {"valid": false, "reason": "material event position must be a finite bounded Vector2"}
	if not _number(event.radius) or float(event.radius) < 1.0 or float(event.radius) > 64.0:
		return {"valid": false, "reason": "material event radius must be 1-64 cells"}
	if not _number(event.intensity) or float(event.intensity) < 0.0 or float(event.intensity) > 1.0:
		return {"valid": false, "reason": "material event intensity must be 0-1"}
	if not _integer(event.duration_ticks, 2, MAX_DURATION_TICKS):
		return {"valid": false, "reason": "material event duration must be 2-900 semantic ticks"}
	return {"valid": true, "event": {"version": VERSION, "id": str(event.id), "kind": str(event.kind),
		"position": event.position, "radius": float(event.radius), "intensity": float(event.intensity),
		"duration_ticks": int(event.duration_ticks)}, "reason": ""}


static func _plume(event: Dictionary, kind: String, suffix: String, rate: float, heat: float) -> Dictionary:
	return {"id": event.id + "-" + suffix, "kind": kind, "position": event.position,
		"radius": event.radius, "amount": maxf(0.001, event.intensity), "heat": heat * event.intensity,
		"rate": rate * event.intensity, "burst": 1, "lifetime_ticks": event.duration_ticks,
		"puff_lifetime_ticks": maxi(60, int(event.duration_ticks))}


static func _scalar(event: Dictionary, kind: String, rate: float) -> Dictionary:
	# A copied event summarises this bounded duration. Deposit its proxy dose
	# once; the adapter does not own a recurring source or claim exact timing.
	return {"kind": kind, "position": event.position, "radius": event.radius,
		"amount": rate * event.intensity * float(event.duration_ticks) / 30.0}


static func _target(kind: String) -> String:
	if kind == "thermal":
		return "wind"
	if kind in ["humidity", "spray"]:
		return "clouds"
	return "plumes"


static func _valid_world(world: Variant) -> bool:
	return world is Object and is_instance_valid(world) and world.has_method("emit")


static func _stable_id(id: String) -> bool:
	if id.is_empty() or id.length() > MAX_ID_LENGTH:
		return false
	for character: String in id:
		if not character in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_.:":
			return false
	return true


static func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


static func _integer(value: Variant, minimum: int, maximum: int) -> bool:
	return _number(value) and float(value) == floorf(float(value)) and float(value) >= minimum and float(value) <= maximum
