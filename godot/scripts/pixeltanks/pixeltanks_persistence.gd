extends RefCounted
const MAGIC: String = "PXTANKS1"
const MAX_BYTES: int = 512*1024*1024
const DEFAULT_PATH: String = "user://pixeltanks/workshop.pxt"

static func _hash(bytes: PackedByteArray) -> PackedByteArray:
	var hasher := HashingContext.new()
	hasher.start(HashingContext.HASH_SHA256)
	hasher.update(bytes)
	return hasher.finish()

static func save(runtime: Node, path: String = DEFAULT_PATH) -> Dictionary:
	var state: Dictionary = runtime.capture_state()
	if not bool(state.get("ok",false)): return state
	var payload: PackedByteArray = var_to_bytes(state)
	if payload.is_empty() or payload.size() > MAX_BYTES: return {"ok":false,"reason":"Continuation exceeds file capacity."}
	var full: String = ProjectSettings.globalize_path(path)
	if DirAccess.make_dir_recursive_absolute(full.get_base_dir()) != OK:
		return {"ok":false,"reason":"Cannot create save folder."}
	var stage: String = full+".pending-"+str(Time.get_ticks_usec())
	var file := FileAccess.open(stage,FileAccess.WRITE)
	if file == null: return {"ok":false,"reason":"Cannot create staged save."}
	file.store_buffer(MAGIC.to_ascii_buffer())
	file.store_64(payload.size())
	file.store_buffer(_hash(payload))
	file.store_buffer(payload)
	file.flush()
	var write_error: Error = file.get_error()
	file.close()
	if write_error != OK: return {"ok":false,"reason":"Save write failed; existing save retained."}
	var verified: Dictionary = read(stage)
	if not bool(verified.get("ok",false)):
		return {"ok":false,"reason":"Save readback failed; existing save retained."}
	var previous: String = full+".previous"
	if FileAccess.file_exists(previous): DirAccess.remove_absolute(previous)
	var had_previous: bool = FileAccess.file_exists(full)
	if had_previous and DirAccess.rename_absolute(full,previous) != OK:
		return {"ok":false,"reason":"Cannot retain previous save."}
	if DirAccess.rename_absolute(stage,full) != OK:
		if had_previous: DirAccess.rename_absolute(previous,full)
		return {"ok":false,"reason":"Save replacement failed; previous save restored."}
	return {"ok":true,"path":full,"bytes":payload.size(),"sha256":_hash(payload).hex_encode(),
		"tick":state.tick,"note":"Native continuation and mechanical poses; live tether released on reopen."}

static func read(path: String = DEFAULT_PATH) -> Dictionary:
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null: return {"ok":false,"reason":"No saved workshop at this path."}
	if file.get_length() < 48 or file.get_length() > MAX_BYTES+48:
		file.close()
		return {"ok":false,"reason":"Invalid continuation length."}
	if file.get_buffer(8).get_string_from_ascii() != MAGIC:
		file.close()
		return {"ok":false,"reason":"Unknown continuation format."}
	var count: int = file.get_64()
	var expected: PackedByteArray = file.get_buffer(32)
	if count <= 0 or count > MAX_BYTES or file.get_length() != count+48:
		file.close()
		return {"ok":false,"reason":"Invalid payload length."}
	var payload: PackedByteArray = file.get_buffer(count)
	file.close()
	if payload.size() != count or _hash(payload) != expected:
		return {"ok":false,"reason":"Continuation checksum mismatch."}
	var decoded: Variant = bytes_to_var(payload)
	if not decoded is Dictionary: return {"ok":false,"reason":"Invalid continuation object."}
	return {"ok":true,"state":decoded}

static func restore(runtime: Node, path: String = DEFAULT_PATH) -> Dictionary:
	var result: Dictionary = read(path)
	if not bool(result.get("ok",false)): return result
	if not runtime.restore_state(result.state):
		return {"ok":false,"reason":runtime.last_error}
	return {"ok":true,"path":ProjectSettings.globalize_path(path),"tick":runtime.tick}
