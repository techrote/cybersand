extends SceneTree

const Transaction = preload("res://scripts/workbench_file_transaction.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const OLD := "{\"version\":1,\"value\":\"old complete document\"}"
const NEW := "{\"version\":1,\"value\":\"new complete document\"}"

class FaultIO extends Transaction.FileOperations:
	var fault := ""
	var staging := ""
	var replace_calls := 0
	var create_calls := 0
	var forced_suffix := ""

	func replacement_bridge() -> Object:
		return null if fault == "capability" else super.replacement_bridge()

	func random_suffix() -> String:
		return forced_suffix if not forced_suffix.is_empty() else super.random_suffix()

	func create(path: String) -> FileAccess:
		create_calls += 1
		staging = path
		return null if fault == "create" else super.create(path)

	func store(file: FileAccess, bytes: PackedByteArray) -> bool:
		if fault in ["write", "silent-truncate"]:
			file.store_buffer(bytes.slice(0, 7))
			return fault == "silent-truncate"
		if fault == "same-length-corruption":
			var corrupt := bytes.duplicate()
			corrupt[0] = 33
			return super.store(file, corrupt)
		return super.store(file, bytes)

	func flush(file: FileAccess) -> Error:
		var result := super.flush(file)
		return ERR_FILE_CANT_WRITE if fault == "flush" else result

	func close(file: FileAccess) -> Error:
		var result := super.close(file)
		return ERR_FILE_CANT_WRITE if fault == "close" else result

	func verify(path: String, expected: PackedByteArray) -> String:
		return "Injected readback-open failure." if fault == "verify" else super.verify(path, expected)

	func replace(bridge: Object, source: String, target: String) -> Dictionary:
		replace_calls += 1
		if fault in ["replace", "cleanup"]:
			return {"ok":false, "error":"Injected native replacement refusal."}
		return super.replace(bridge, source, target)

	func remove(path: String) -> Error:
		return ERR_BUSY if fault == "cleanup" else super.remove(path)

# Deterministic injection at the individual native attempt, not the whole
# transaction. Run the Windows retry policy on both CI platforms without
# sleeping or weakening any real sharing/permission-denial test.
class RetryIO extends Transaction.FileOperations:
	var platform := "Windows"
	var refusals := 0
	var refusal_message := ""
	var attempts := 0
	var waits: Array[int] = []
	var staging_paths: Array[String] = []
	var staging_hashes: Array[String] = []

	func replacement_platform() -> String:
		return platform

	func wait_for_replacement_retry(delay_ms: int) -> void:
		waits.append(delay_ms)

	func replace_once(bridge: Object, source: String, target: String) -> Dictionary:
		attempts += 1
		staging_paths.append(source)
		staging_hashes.append(FileAccess.get_sha256(source))
		if attempts <= refusals:
			return {"ok":false, "error":refusal_message}
		return super.replace_once(bridge, source, target)

var checks := 0
var failures: Array[String] = []
var cases: Array[Dictionary] = []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("FILE_TRANSACTION: " + label)

func put(path: String, content: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	check(file != null, "fixture file opened")
	if file != null:
		check(file.store_string(content), "fixture bytes written")
		file.close()

func run() -> void:
	var directory := ProjectSettings.globalize_path("user://file-transaction-tests")
	check(DirAccess.make_dir_recursive_absolute(directory) == OK, "disposable directory exists")
	var target := directory.path_join("named.json")
	put(target, OLD)
	var old_sha := FileAccess.get_sha256(target)
	for fault: String in ["capability", "create", "write", "silent-truncate",
			"same-length-corruption", "flush", "close", "verify", "replace", "cleanup"]:
		var io := FaultIO.new()
		io.fault = fault
		var result := Transaction.write_text(target, NEW, 1024, io)
		check(not result.ok and not result.committed, fault + " explicitly refuses")
		check(FileAccess.get_sha256(target) == old_sha, fault + " preserves old bytes")
		check(result.error.contains("did not replace"), fault + " truthful failure text")
		if fault in ["replace", "cleanup"]:
			check(io.replace_calls == 1, fault + " reaches commit boundary")
		else:
			check(io.replace_calls == 0, fault + " never reaches commit boundary")
		if fault == "cleanup":
			check(result.staging_retained == io.staging and FileAccess.file_exists(io.staging), "cleanup refusal identifies retained staging")
			check(result.error.contains(io.staging), "retained staging is visible in failure feedback")
			DirAccess.remove_absolute(io.staging)
		elif not io.staging.is_empty():
			check(not FileAccess.file_exists(io.staging), fault + " cleans only its own staging")
		cases.append({"kind":"injected", "fault":fault, "phase":result.phase,
			"old_sha256":old_sha, "after_sha256":FileAccess.get_sha256(target),
			"replacement_calls":io.replace_calls})
	# Collision refuses without opening or cleaning somebody else's file.
	var collision := FaultIO.new()
	collision.forced_suffix = "1234567890abcdef1234567890abcdef"
	var stale := target + "." + collision.forced_suffix + ".tmp"
	put(stale, "unrelated stale staging bytes")
	var stale_sha := FileAccess.get_sha256(stale)
	var refused := Transaction.write_text(target, NEW, 1024, collision)
	check(not refused.ok and refused.phase == "stage-name", "staging collision refuses")
	check(collision.create_calls == 0 and FileAccess.get_sha256(stale) == stale_sha, "collision never truncates or deletes existing staging")
	if OS.get_name() == "Linux":
		DirAccess.remove_absolute(stale)
		check(DirAccess.open(directory).create_link(target, stale) == OK, "pre-existing staging symlink prepared")
		refused = Transaction.write_text(target, NEW, 1024, collision)
		check(not refused.ok and refused.phase == "stage-name" and collision.create_calls == 0, "staging symlink is never opened or removed")
		check(FileAccess.get_sha256(target) == old_sha and DirAccess.open(directory).is_link(stale.get_file()), "staging symlink and its destination remain unchanged")
		DirAccess.remove_absolute(stale)
		put(stale, "unrelated stale staging bytes")
		check(FileAccess.get_sha256(stale) == stale_sha, "stale regular fixture restored")
	var saved := Transaction.write_text(target, NEW, 1024)
	check(saved.ok and saved.committed and saved.error.is_empty(), "native normal replacement succeeds")
	check(FileAccess.get_file_as_string(target) == NEW, "native replacement publishes complete new bytes")
	check(FileAccess.get_sha256(stale) == stale_sha, "success leaves unrelated stale file intact")
	var fresh := directory.path_join("fresh-水.json")
	DirAccess.remove_absolute(fresh)
	saved = Transaction.write_text(fresh, NEW, 1024)
	check(saved.ok and FileAccess.get_file_as_string(fresh) == NEW, "new Unicode-named file succeeds")
	var missing := directory.path_join("missing-parent/file.json")
	refused = Transaction.write_text(missing, NEW, 1024)
	check(not refused.ok and refused.phase == "create" and not FileAccess.file_exists(missing), "actual missing directory refuses")
	var occupied := directory.path_join("occupied.json")
	check(DirAccess.make_dir_recursive_absolute(occupied) == OK, "directory collision prepared")
	put(occupied.path_join("keep.txt"), OLD)
	refused = Transaction.write_text(occupied, NEW, 1024)
	check(not refused.ok and refused.phase == "replace", "actual native directory collision refuses")
	check(FileAccess.get_file_as_string(occupied.path_join("keep.txt")) == OLD, "directory collision preserves contents")
	for invalid: String in ["", "relative.json", directory + "/"]:
		refused = Transaction.write_text(invalid, NEW, 1024)
		check(not refused.ok and refused.phase == "validate", "invalid path refused: " + invalid)
	refused = Transaction.write_text(target, NEW, 3)
	check(not refused.ok and refused.phase == "validate", "bounded payload limit precedes I/O")
	for label: String in ["../escape", "a/b", "", "x".repeat(49)]:
		check(Setup._path(label).is_empty(), "named-save path traversal/invalid name rejected")
	# Actual endpoint symlink refusal. The POSIX test does not stand in for
	# Windows reparse-point execution; native Windows qualification runs there.
	if OS.get_name() == "Linux":
		var link := directory.path_join("link.json")
		DirAccess.remove_absolute(link)
		check(DirAccess.open(directory).create_link(fresh, link) == OK, "symlink fixture created")
		refused = Transaction.write_text(link, OLD, 1024)
		check(not refused.ok and refused.phase == "replace", "actual native symlink collision refuses")
		check(FileAccess.get_file_as_string(fresh) == NEW and DirAccess.open(directory).is_link(link.get_file()), "symlink target and link preserved")
		DirAccess.remove_absolute(link)
	# All three transient-compatible native move errors share the same bounded
	# policy. Persistent denial and other refusal classes must remain truthful.
	var retry_fixtures := [
		{"name":"windows-success-first", "platform":"Windows", "refusals":0, "message":"", "ok":true, "attempts":1, "waits":[]},
		{"name":"windows-move-5", "platform":"Windows", "refusals":2, "message":"Atomic material baseline replacement failed (Windows error 5)", "ok":true, "attempts":3, "waits":[5,10]},
		{"name":"windows-move-32", "platform":"Windows", "refusals":2, "message":"Atomic material baseline replacement failed (Windows error 32)", "ok":true, "attempts":3, "waits":[5,10]},
		{"name":"windows-move-33", "platform":"Windows", "refusals":2, "message":"Atomic material baseline replacement failed (Windows error 33)", "ok":true, "attempts":3, "waits":[5,10]},
		{"name":"windows-persistent-denial", "platform":"Windows", "refusals":99, "message":"Atomic material baseline replacement failed (Windows error 5)", "ok":false, "attempts":5, "waits":[5,10,20,40]},
		{"name":"windows-other-move-refusal", "platform":"Windows", "refusals":99, "message":"Atomic material baseline replacement failed (Windows error 17)", "ok":false, "attempts":1, "waits":[]},
		{"name":"windows-identity-refusal", "platform":"Windows", "refusals":99, "message":"Cannot inspect material baseline replacement identity (Windows error 5)", "ok":false, "attempts":1, "waits":[]},
		{"name":"non-windows-no-retry", "platform":"Linux", "refusals":99, "message":"Atomic material baseline replacement failed (Windows error 5)", "ok":false, "attempts":1, "waits":[]}]
	for fixture: Dictionary in retry_fixtures:
		put(target, OLD)
		var prior := FileAccess.get_sha256(target)
		var io := RetryIO.new()
		io.platform = fixture.platform
		io.refusals = fixture.refusals
		io.refusal_message = fixture.message
		var outcome := Transaction.write_text(target, NEW, 1024, io)
		var label: String = fixture.name
		check(outcome.ok == fixture.ok and outcome.committed == fixture.ok, label + " truthful outcome")
		check(io.attempts == fixture.attempts and io.waits == fixture.waits, label + " bounded attempt/wait sequence")
		check(not io.staging_paths.is_empty() and not io.staging_hashes.is_empty(), label + " reaches exact staging boundary")
		for index: int in io.staging_paths.size():
			check(io.staging_paths[index] == io.staging_paths[0] and io.staging_hashes[index] == io.staging_hashes[0], label + " reuses the same closed bytes")
		check(FileAccess.get_file_as_string(target) == (NEW if fixture.ok else OLD), label + " installs or preserves complete bytes")
		if not fixture.ok:
			check(FileAccess.get_sha256(target) == prior and outcome.error.contains("did not replace"), label + " preserves original hash with explicit refusal")
		if not io.staging_paths.is_empty():
			check(not FileAccess.file_exists(io.staging_paths[0]), label + " retires only its own staging")
		cases.append({"kind":"injected-native-attempt", "case":label, "attempts":io.attempts,
			"waits_ms":io.waits, "committed":outcome.committed, "before_sha256":prior,
			"after_sha256":FileAccess.get_sha256(target), "staging_hashes":io.staging_hashes})
	_test_binary_transactions(directory)
	print("FILE_TRANSACTION_RESULT ", JSON.stringify({"schema":1, "checks":checks,
		"failures":failures, "cases":cases, "platform":OS.get_name(),
		"native_commit":"CyberDemoBridge.replace_material_baseline_file"}))
	quit(0 if failures.is_empty() else 1)


func _test_binary_transactions(directory: String) -> void:
	# Invalid UTF-8 and embedded NULs prove the byte path does not round-trip
	# through text. The same real native endpoint remains the commit boundary.
	var original := PackedByteArray([0, 255, 128, 13, 10, 254, 1, 2, 3, 0])
	var replacement := PackedByteArray([255, 0, 129, 0, 10, 13, 252, 3, 2, 1, 0])
	var target := directory.path_join("frame-binary.ids")
	var initial := Transaction.write_bytes(target, original, 1024)
	check(initial.ok and FileAccess.get_file_as_bytes(target) == original, "binary initial write preserves exact non-text bytes")
	var prior := FileAccess.get_sha256(target)
	for fault: String in ["capability", "create", "write", "silent-truncate",
			"same-length-corruption", "flush", "close", "verify", "replace", "cleanup"]:
		var io := FaultIO.new()
		io.fault = fault
		var result := Transaction.write_bytes(target, replacement, 1024, io)
		check(not result.ok and not result.committed, "binary " + fault + " truthfully refuses")
		check(FileAccess.get_sha256(target) == prior, "binary " + fault + " preserves exact old bytes")
		check(result.error.contains("did not replace"), "binary " + fault + " reports no commit")
		if fault == "cleanup":
			check(result.staging_retained == io.staging and FileAccess.file_exists(io.staging), "binary cleanup failure identifies retained staging")
			DirAccess.remove_absolute(io.staging)
		elif not io.staging.is_empty():
			check(not FileAccess.file_exists(io.staging), "binary " + fault + " retires its staging")
		cases.append({"kind":"injected-binary-boundary", "fault":fault, "phase":result.phase,
			"before_sha256":prior, "after_sha256":FileAccess.get_sha256(target)})
	var saved := Transaction.write_bytes(target, replacement, 1024)
	check(saved.ok and saved.committed and FileAccess.get_file_as_bytes(target) == replacement,
		"binary retry after refusals publishes complete exact bytes")
	for budget: int in [0, replacement.size() - 1]:
		var refused := Transaction.write_bytes(target, replacement, budget)
		check(not refused.ok and refused.phase == "validate", "binary invalid budget refuses before mutation")
	check(not Transaction.write_bytes(target, PackedByteArray(), 1024).ok, "binary empty payload refuses")
	check(FileAccess.get_file_as_bytes(target) == replacement, "binary validation preserves committed replacement")
	var fixtures := [
		{"name":"windows-binary-last-allowed-attempt", "refusals":4, "ok":true},
		{"name":"windows-binary-one-too-many-refusals", "refusals":5, "ok":false}]
	for fixture: Dictionary in fixtures:
		check(Transaction.write_bytes(target, original, 1024).ok, "binary retry baseline restored")
		var io := RetryIO.new()
		io.refusals = fixture.refusals
		io.refusal_message = "Atomic material baseline replacement failed (Windows error 32)"
		var outcome := Transaction.write_bytes(target, replacement, 1024, io)
		check(outcome.ok == fixture.ok and outcome.committed == fixture.ok, fixture.name + " truthful outcome")
		check(io.attempts == 5 and io.waits == [5,10,20,40], fixture.name + " stops at exact retry budget")
		check(FileAccess.get_file_as_bytes(target) == (replacement if fixture.ok else original), fixture.name + " publishes or preserves exact bytes")
		for index: int in io.staging_paths.size():
			check(io.staging_paths[index] == io.staging_paths[0] and io.staging_hashes[index] == io.staging_hashes[0], fixture.name + " reuses verified staging")
		check(not FileAccess.file_exists(io.staging_paths[0]), fixture.name + " cleans staging")
		cases.append({"kind":"injected-native-attempt-binary", "case":fixture.name,
			"attempts":io.attempts, "waits_ms":io.waits, "committed":outcome.committed,
			"staging_hashes":io.staging_hashes, "after_sha256":FileAccess.get_sha256(target)})
