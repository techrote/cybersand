extends SceneTree

# Headless observer. The regulating thread touches only detached values,
# timers and the IPC streams. Godot scene/RID state stays process local.
class Courier:
	extends RefCounted
	const LIMIT := 16384
	const TIMEOUT_US := 8000000
	var lock := Mutex.new()
	var age := 0
	var pending := false
	var poses := PackedByteArray()
	var read_ahead := ""
	var error := ""
	var arrival := 0

	func poll() -> Array:
		lock.lock()
		# Replacement only. Published packed arrays are never modified.
		var reply := [age, pending, poses, arrival]
		lock.unlock()
		return reply

	func receive(pipe: FileAccess, errors: FileAccess) -> String:
		var deadline := Time.get_ticks_usec() + TIMEOUT_US
		while Time.get_ticks_usec() < deadline:
			var end := read_ahead.find("\n")
			if end >= 0:
				var line := read_ahead.left(end).strip_edges()
				read_ahead = read_ahead.substr(end + 1)
				if line.begins_with("ISOLATED "):
					return line
				continue
			var diagnostic := errors.get_buffer(4096)
			if not diagnostic.is_empty():
				error = diagnostic.get_string_from_utf8()
				break
			var chunk := pipe.get_buffer(LIMIT)
			if chunk.is_empty():
				OS.delay_usec(300)
				continue
			read_ahead += chunk.get_string_from_utf8()
			if read_ahead.length() >= LIMIT:
				error = "packet over capacity"
				break
		if error.is_empty(): error = "response timeout"
		return ""

	func decode(line: String) -> Dictionary:
		if line.is_empty(): return {}
		var result: Variant = JSON.parse_string(line.trim_prefix("ISOLATED "))
		if result is Dictionary: return result
		error = "invalid packet"
		return {}

	func run(pipe: FileAccess, errors: FileAccess) -> Dictionary:
		var packets: Array[String] = []
		var timings: Array = []
		var init := receive(pipe,errors)
		var meta := decode(init)
		if meta.get("kind") != "ready" or meta.turns != 150 or not meta.main_thread or not meta.isolated:
			return {"error":"startup " + error}
		packets.append(init)
		var start := Time.get_ticks_usec()
		for i: int in 150:
			# No speculative dispatch. An overrun delays
			# submission but never changes simulation dt or skips any turn.
			var due := start + roundi(i * (1000000.0 / 60.0))
			var wait := due - Time.get_ticks_usec()
			if wait > 0: OS.delay_usec(wait)
			var seq := i + 1
			var sign_x := 1 if seq == 9 else (-1 if seq == 48 else 0)
			lock.lock()
			pending = true
			lock.unlock()
			var sent := Time.get_ticks_usec()
			pipe.store_line("%s %d %d" % [meta.epoch,seq,sign_x])
			var line := receive(pipe,errors)
			var row := decode(line)
			if row.get("kind") != "accepted" or row.epoch != meta.epoch or row.turn != seq or row.steps != 4 * seq or row.tick != meta.tick + seq:
				return {"error":"no accepted frontier %d %s" % [seq,error + line.left(60)]}
			var payload := Marshalls.base64_to_raw(row.states)
			if payload.size() != 8 * 10 * 8:
				return {"error":"invalid observation size"}
			var now := Time.get_ticks_usec()
			lock.lock()
			age = seq
			poses = payload
			arrival = now
			pending = false
			lock.unlock()
			timings.append([due, sent, now])
			packets.append(line)
		var done := receive(pipe,errors)
		if decode(done).get("kind") != "complete": return {"error":"completion " + error}
		packets.append(done)
		return {"packets":packets,"timings":timings}


func _initialize() -> void:
	call_deferred("observe")


func observe() -> void:
	var link := Courier.new()
	var args := PackedStringArray(["--headless","--path",ProjectSettings.globalize_path("res://").simplify_path(),
		"--log-file",OS.get_environment("ISOLATED_CHILD_LOG"),
		"--script","res://tests/test_isolated_rapier_owner.gd","--","--isolated"])
	var child := OS.execute_with_pipe(OS.get_executable_path(), args, false)
	if child.is_empty():
		print("CLIENT_ERROR spawn")
		quit(1)
		return
	var courier := Thread.new()
	var observations := []
	var result: Dictionary = {"error":"no courier"}
	if courier.start(link.run.bind(child.stdio,child.stderr)) == OK:
		while courier.is_alive():
			await process_frame
			var frontier := link.poll()
			var bytes: PackedByteArray = frontier[2]
			if frontier[0] > 0:
				var sha := HashingContext.new()
				sha.start(HashingContext.HASH_SHA256)
				sha.update(bytes)
				observations.append([Time.get_ticks_usec(),frontier[0],frontier[1],frontier[3],sha.finish().hex_encode()])
		result = courier.wait_to_finish()
	var deadline := Time.get_ticks_usec() + 2000000
	while OS.is_process_running(child.pid) and Time.get_ticks_usec() < deadline:
		await process_frame
	if OS.is_process_running(child.pid):
		OS.kill(child.pid)
		result = {"error":"owner failed to exit"}
	elif OS.get_process_exit_code(child.pid) != 0:
		result["error"] = "child exit " + str(result.get("error",""))
	child.stdio.close()
	child.stderr.close()
	if result.has("error"):
		print("CLIENT_ERROR ",result.error)
		quit(1)
		return
	for line: String in result.packets:
		print(line)
	print("CLIENT ",JSON.stringify({"observations":observations,"timings":result.timings},"",true,true))
	quit(0)
