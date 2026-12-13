extends RefCounted

# One preference format for the launcher and Engine Lab. Saving a request does
# not reconfigure the current worker; the launcher applies it before the next
# Workbench constructs its ordinary SimulationWorker.
const FileTransaction = preload("res://scripts/workbench_file_transaction.gd")
const PATH: String = "user://cybersand-engine-lab-workers.json"
const SETTING: String = "cybersand/native_worker_threads"
const MAX_WORKERS: int = 32
const MAX_BYTES: int = 4096


static func valid_request(value: Variant) -> bool:
	if not (value is int or value is float): return false
	var requested := float(value)
	return is_finite(requested) and requested >= 0.0 and requested <= MAX_WORKERS \
		and requested == floor(requested)


static func read_saved(fallback: int, path: String = PATH) -> int:
	if not FileAccess.file_exists(path): return fallback
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null: return fallback
	if file.get_length() > MAX_BYTES:
		file.close()
		return fallback
	var text := file.get_as_text()
	file.close()
	var parsed := JSON.new()
	if parsed.parse(text) != OK or not parsed.data is Dictionary: return fallback
	var saved: Variant = parsed.data.get("native_threads")
	return int(saved) if valid_request(saved) else fallback


static func apply_for_next_session() -> void:
	var current := int(ProjectSettings.get_setting(SETTING, 0))
	ProjectSettings.set_setting(SETTING, read_saved(current))


static func save_request(requested: Variant, path: String = PATH) -> Dictionary:
	if not valid_request(requested):
		return {"ok":false, "error":"Choose a whole native worker count from 0 through 32."}
	return FileTransaction.write_text(path,
		JSON.stringify({"native_threads":int(requested)}) + "\n", MAX_BYTES)
