extends Node

# One explicit browser chooser belongs to one live UI owner. Replacing or
# closing that owner cancels the request; stale file bytes cannot enter a new
# scene. Validators remain the existing desktop file readers.
const Platform = preload("res://scripts/web_platform.gd")
var _platform: Node
var _complete: Callable
var _failed: Callable
var _owns_request := false


static func request(owner: Node, accept: String, maximum: int,
		completed: Callable, failed: Callable) -> Error:
	var platform := Platform.ensure(owner.get_tree())
	if platform == null: return ERR_UNAVAILABLE
	var transfer := new()
	transfer._platform = platform
	transfer._complete = completed
	transfer._failed = failed
	owner.add_child(transfer)
	platform.file_imported.connect(transfer._received)
	platform.import_failed.connect(transfer._refused)
	var error: Error = platform.request_file_import(accept, maximum)
	if error != OK:
		transfer._disconnect()
		transfer.queue_free()
		return error
	transfer._owns_request = true
	return OK


func _disconnect() -> void:
	if not is_instance_valid(_platform): return
	if _platform.file_imported.is_connected(_received): _platform.file_imported.disconnect(_received)
	if _platform.import_failed.is_connected(_refused): _platform.import_failed.disconnect(_refused)


func _received(filename: String, bytes: PackedByteArray) -> void:
	_owns_request = false
	_disconnect()
	if _complete.is_valid(): _complete.call(filename, bytes)
	queue_free()


func _refused(message: String) -> void:
	_owns_request = false
	_disconnect()
	if _failed.is_valid(): _failed.call(message)
	queue_free()


func _exit_tree() -> void:
	_disconnect()
	if _owns_request and is_instance_valid(_platform): _platform.cancel_file_import()
	_owns_request = false


static func stage_bytes(bytes: PackedByteArray, suffix: String = ".json") -> Dictionary:
	if bytes.is_empty() or bytes.size() > Platform.MAX_IMPORT_BYTES:
		return {"error":"Selected file is empty or exceeds the browser import capacity."}
	var staged := temporary_path(suffix)
	if staged.has("error"): return staged
	var path: String = staged.path
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null: return {"error":"Cannot copy the selected browser file for validation."}
	file.store_buffer(bytes)
	file.flush()
	var complete := file.get_error() == OK and file.get_position() == bytes.size()
	file.close()
	if not complete:
		DirAccess.remove_absolute(path)
		return {"error":"The selected browser file was not copied completely."}
	return staged


static func temporary_path(suffix: String = ".json") -> Dictionary:
	if suffix not in [".json", ".cybersand", ".png"]: return {"error":"Unsupported browser file suffix."}
	var directory := "user://browser-import"
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		return {"error":"Cannot prepare the selected browser file."}
	var path := directory.path_join("selected-%d-%s%s" % [Time.get_ticks_usec(), Crypto.new().generate_random_bytes(8).hex_encode(), suffix])
	return {"path":path}


static func download_file(owner: Node, path: String, filename: String,
		mime: String = "application/octet-stream") -> Error:
	var platform := Platform.ensure(owner.get_tree())
	if platform == null: return ERR_UNAVAILABLE
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null: return FileAccess.get_open_error()
	if file.get_length() > Platform.MAX_IMPORT_BYTES:
		file.close()
		return ERR_OUT_OF_MEMORY
	var bytes := file.get_buffer(file.get_length())
	var complete := bytes.size() == file.get_length()
	file.close()
	if not complete: return ERR_FILE_CANT_READ
	return platform.download_bytes(bytes, filename, mime)
