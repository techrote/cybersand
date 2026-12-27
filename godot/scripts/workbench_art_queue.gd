extends RefCounted
## The installed queue owns dispatch, credentials, limits and retries. This
## adapter writes only an authored plan in the game profile. Checking a run
## never launches anything, parses model geometry or acquires a World.

const MODELS := {"terra":"gpt-5.6-terra","astra":"gpt-6-astra"}
# Per editable reply, as in workbench_art_parts_request.gd. A plan may span many review pages.
const SOURCE_BYTES := 2 * 1024 * 1024
var _launch := {"ok":true,"state":"idle","error":"","pid":-1}


static func safe_name(value: Variant) -> bool:
	if not value is String or value.is_empty() or not value.is_valid_filename(): return false
	for ch: String in value:
		if ch not in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-": return false
	var upper: String = value.to_upper()
	if upper in ["CON","AUX","NUL","PRN"]: return false
	if upper.length()==4 and upper.left(3) in ["COM","LPT"] and upper.right(1).is_valid_int(): return false
	return value[0] not in ["-","_"]


static func _natural(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(value) and value>=0 and value==int(value)


static func _valid(batch: String, tier: String, plan: Dictionary) -> bool:
	if not safe_name(batch) or not MODELS.has(tier) or not is_same(plan.get("model"),MODELS[tier]): return false
	if not is_same(plan.get("batch",batch),batch) or not is_same(plan.get("tier",tier),tier): return false
	if not _natural(plan.get("lanes")) or plan.lanes<1: return false
	if plan.has("request_cap") and (not _natural(plan.request_cap) or plan.request_cap<1): return false
	if not plan.get("jobs") is Array or plan.jobs.is_empty(): return false
	var seen := {}
	for job: Variant in plan.jobs:
		if not job is Dictionary or not safe_name(job.get("id")) or seen.has(job.id.to_lower()): return false
		seen[job.id.to_lower()] = true
		for key: String in ["prompt","guide"]:
			if not job.get(key) is String or job[key].strip_edges().is_empty(): return false
	return true


static func _home() -> String:
	return OS.get_environment("USERPROFILE").path_join("ArtGenQueue")


static func _run(batch: String, tier: String, root: String) -> String:
	if root.is_empty(): root = _home().path_join("queue/runs")
	return root.path_join(batch).path_join(tier)


static func _path(batch: String, tier: String) -> String:
	return ProjectSettings.globalize_path("user://art_queue".path_join(batch).path_join(tier+"-plan.json"))


static func _bytes(path: String, limit: int = SOURCE_BYTES) -> PackedByteArray:
	var file := FileAccess.open(path,FileAccess.READ)
	if file==null or file.get_length()>limit: return PackedByteArray()
	var size := file.get_length()
	var data := file.get_buffer(size)
	file.close()
	return data if data.size()==size else PackedByteArray()


static func _json(path: String, limit: int = SOURCE_BYTES) -> Variant:
	var data := _bytes(path,limit)
	if data.is_empty(): return null
	var json := JSON.new()
	if json.parse(data.get_string_from_utf8())!=OK: return null
	return json.data


static func _plan(path: String, batch: String, tier: String) -> Dictionary:
	var data: Variant = _json(path,4*SOURCE_BYTES)
	if data is Dictionary and _valid(batch,tier,data): return data
	return {}


static func read_plan(batch: String, tier: String, root: String = "") -> Dictionary:
	if not safe_name(batch) or not MODELS.has(tier): return {}
	return _plan(_run(batch,tier,root).path_join("plan.json"),batch,tier)


static func _canonical(batch: String, tier: String, plan: Dictionary) -> String:
	# JSON parsed by Godot stores numbers as floats. Compare normalized
	# documents so whitespace and 1 vs 1.0 cannot break a valid receipt.
	var value: Dictionary = JSON.parse_string(JSON.stringify(plan))
	value.batch = batch
	value.tier = tier
	return JSON.stringify(value).sha256_text()


static func _fail(reason: String) -> Dictionary:
	return {"ok":false,"pid":-1,"state":"rejected","error":reason,"path":"","sha256":"","jobs":[],"status":{},"plan":{}}


static func write_plan(batch: String, tier: String, plan: Dictionary) -> Dictionary:
	if not _valid(batch,tier,plan): return _fail("Check the batch, tier, model, lane count and unique job names.")
	var path := _path(batch,tier)
	var digest := _canonical(batch,tier,plan)
	if FileAccess.file_exists(path):
		var prior := _plan(path,batch,tier)
		if prior.is_empty() or _canonical(batch,tier,prior)!=digest: return _fail("This name already has a different brief. Choose a new batch.")
	else:
		if DirAccess.make_dir_recursive_absolute(path.get_base_dir())!=OK: return _fail("Cannot create the local plan folder.")
		var text := JSON.stringify(plan,"\t")+"\n"
		if text.to_utf8_buffer().size()>4*SOURCE_BYTES: return _fail("The brief exceeds the editable plan budget.")
		var file := FileAccess.open(path,FileAccess.WRITE)
		if file==null: return _fail("Cannot write the local plan.")
		file.store_string(text)
		file.close()
		if _canonical(batch,tier,_plan(path,batch,tier))!=digest: return _fail("The written plan could not be verified.")
	return {"ok":true,"error":"","batch":batch,"tier":tier,"path":path,"sha256":digest}


func submit(batch: String, tier: String, plan: Dictionary, before_launch: Callable = Callable()) -> Dictionary:
	if poll().state=="submitting": return _fail("Waiting for the previous submission to be acknowledged.")
	if not _valid(batch,tier,plan): return _fail("Check the batch name, tier, model and jobs.")
	if OS.get_name()!="Windows": return _fail("Live submission requires the installed Windows ArtGen queue.")
	var tool := _home().path_join("Queue.cmd")
	if not FileAccess.file_exists(tool): return _fail("Queue.cmd is unavailable in this Windows profile.")
	var run := _run(batch,tier,"")
	if DirAccess.dir_exists_absolute(run.get_base_dir()) or _launch.get("batch")==batch:
		return _fail("Batch name already used. Check its results or choose a new name.")
	var saved := write_plan(batch,tier,plan)
	if not saved.ok: return saved
	if before_launch.is_valid():
		var error: String = before_launch.call(saved)
		if not error.is_empty(): return _fail(error)
	return _start(tool,saved)


func _start(tool: String, saved: Dictionary) -> Dictionary:
	# No prompt, model text or provider options enter the command. Paths are
	# PowerShell literals. Also refuse metacharacters reinterpreted by CMD.
	if not safe_name(saved.batch) or not MODELS.has(saved.tier): return _fail("Invalid queue identity.")
	for path: String in [tool,saved.path]:
		if not path.is_absolute_path(): return _fail("Queue paths must be absolute.")
		for ch: String in path:
			if ch in "\"\n\r%&!^|<>‘’‚‛": return _fail("Move the evaluator to a folder without shell metacharacters.")
	# Portable launchers isolate Godot's LOCALAPPDATA. Queue.cmd resolves
	# its installed interpreter using the Windows user's known folder.
	# Restore it only inside the PowerShell child, never in the editor.
	var command := "$env:LOCALAPPDATA=[Environment]::GetFolderPath('LocalApplicationData'); "
	command += "& '%s' enqueue '%s' --batch %s --tier %s; exit $LASTEXITCODE" % [
		tool.replace("/","\\").replace("'","''"),saved.path.replace("/","\\").replace("'","''"),saved.batch,saved.tier]
	var shell := OS.get_environment("SystemRoot").path_join("System32/WindowsPowerShell/v1.0/powershell.exe")
	var pid := OS.create_process(shell,PackedStringArray(["-NoProfile","-NonInteractive","-Command",command]),false)
	if pid<=0: return _fail("PowerShell could not launch the queue command.")
	_launch = saved.duplicate()
	_launch.merge({"pid":pid,"state":"submitting"})
	return _launch.duplicate()


func poll() -> Dictionary:
	if _launch.state=="submitting" and not OS.is_process_running(_launch.pid):
		var code := OS.get_process_exit_code(_launch.pid)
		_launch.exit_code = code
		_launch.ok = code==0
		_launch.state = "submitted" if code==0 else "failed"
		if code!=0: _launch.error = "Queue.cmd exited with %d. Check the batch before trying a new name."%code
	return _launch.duplicate()


static func _finish(row: Dictionary, state: String, reason: String) -> Dictionary:
	row.state = state
	row.error = reason
	return row


static func _job(folder: String, plan: Dictionary, job: Dictionary, done: Dictionary, settled: bool, waiting: String) -> Dictionary:
	var row := {"id":job.id,"state":waiting,"error":"","job":job,"api":{},"reply":"","reply_sha256":""}
	var path := folder.path_join("jobs").path_join(job.id)
	var receipt := path.path_join("api.json")
	if not FileAccess.file_exists(receipt):
		if settled or done.has(job.id): return _finish(row,"incomplete","Missing api.json.")
		return row
	var api: Variant = _json(receipt)
	if not api is Dictionary or not is_same(api.get("id"),job.id) or not is_same(api.get("requested_model"),plan.model):
		return _finish(row,"rejected","Receipt does not match this job and requested model.")
	for k: String in ["family","variant","width","height","kind","size"]:
		if api.has(k) and job.has(k) and not is_same(api[k],job[k]): return _finish(row,"rejected","Receipt metadata differs from the plan.")
	if done.has(job.id) and done[job.id]!=api: return _finish(row,"rejected","api.json and done.json disagree.")
	if settled and not done.has(job.id): return _finish(row,"incomplete","No matching final receipt.")
	row.api = api
	if not api.get("state") is String or not api.get("uncertain",false) is bool:
		return _finish(row,"rejected","Missing or invalid receipt state.")
	if api.get("uncertain",false) or api.get("state")=="uncertain":
		return _finish(row,"uncertain","Dispatch uncertain. Check the queue before resubmitting.")
	if api.state in ["failed","error","terminal_error"]: return _finish(row,"failed","Queue reported %s."%api.state)
	if not settled and api.state in ["queued","running","in_flight"]:
		return _finish(row,"queued" if api.state=="queued" else "running","")
	if api.get("state")=="incomplete": return _finish(row,"incomplete","The model did not finish this reply.")
	if api.get("state")!="completed": return _finish(row,"rejected","Queue reported %s."%str(api.get("state","an unknown state")))
	for key: String in ["model","provider_id"]:
		if not api.get(key) is String or api[key].is_empty(): return _finish(row,"incomplete","Missing model or response identity.")
	for key: String in ["input_tokens","output_tokens","usage"]:
		if api.get(key)!=null and not _natural(api[key]): return _finish(row,"rejected","Malformed token count.")
	var raw := _bytes(path.path_join("reply.txt"))
	if raw.is_empty(): return _finish(row,"incomplete","Missing, empty or oversized reply.")
	var reply := raw.get_string_from_utf8()
	if reply.to_utf8_buffer()!=raw or reply.strip_edges().is_empty(): return _finish(row,"rejected","Invalid reply text.")
	row.reply = reply
	row.reply_sha256 = reply.sha256_text()
	return _finish(row,"completed","")


static func inspect(batch: String, tier: String, plan: Dictionary = {}, root: String = "") -> Dictionary:
	if not safe_name(batch) or not MODELS.has(tier): return _fail("Invalid batch or tier.")
	var folder := _run(batch,tier,root)
	var remote := read_plan(batch,tier,root)
	# Manual Read may pass the recovered remote plan. Still pin it to this
	# profile's immutable copy whenever this profile made the submission.
	if root.is_empty() and FileAccess.file_exists(_path(batch,tier)):
		var original := _plan(_path(batch,tier),batch,tier)
		if original.is_empty(): return _fail("The original Workbench plan is unreadable.")
		if not plan.is_empty() and _canonical(batch,tier,original)!=_canonical(batch,tier,plan):
			return _fail("This brief differs from the one submitted in Workbench.")
		plan = original
	if plan.is_empty(): plan = remote
	if not _valid(batch,tier,plan): return _fail("No readable plan for this batch and tier.")
	var digest := _canonical(batch,tier,plan)
	var file := folder.path_join("plan.json")
	var result := {"ok":true,"error":"","state":"waiting","batch":batch,"tier":tier,"status":{},
		"plan":plan,"sha256":digest,"plan_file_sha256":"","jobs":[],"settled":false}
	if not FileAccess.file_exists(file): return result
	if remote.is_empty() or _canonical(batch,tier,remote)!=digest:
		return _fail("Queue plan differs from the reviewed request. Check the batch name and original brief.")
	result.plan_file_sha256 = FileAccess.get_sha256(file)
	var status_file := folder.path_join("status.json")
	if not FileAccess.file_exists(status_file): return result
	var status: Variant = _json(status_file)
	if not status is Dictionary or not is_same(status.get("batch"),batch) or not is_same(status.get("tier"),tier) \
			or not _natural(status.get("total")) or status.total!=plan.jobs.size() or not status.get("state") is String:
		return _fail("Missing or mismatched queue status.")
	for key: String in ["queued","completed","in_flight","incomplete","terminal_errors","uncertain"]:
		if status.has(key) and (not _natural(status[key]) or status[key]>status.total): return _fail("Invalid queue count for "+key+".")
	result.status = status
	var waiting := "waiting"
	if status.get("queued")==plan.jobs.size(): waiting = "queued"
	elif status.get("in_flight")==plan.jobs.size(): waiting = "running"
	var done := {}
	var settled := FileAccess.file_exists(folder.path_join("done.json"))
	if settled:
		var records: Variant = _json(folder.path_join("done.json"),4*SOURCE_BYTES)
		if not records is Array: return _fail("Unreadable done.json.")
		var ids := {}
		for job: Dictionary in plan.jobs: ids[job.id] = true
		for record: Variant in records:
			if not record is Dictionary or not record.get("id") is String or not ids.has(record.id) or done.has(record.id):
				return _fail("Unknown or duplicate final job receipt.")
			done[record.id] = record
	result.settled = settled
	result.state = "complete" if settled else str(status.get("state",waiting))
	for job: Dictionary in remote.jobs:
		var row := _job(folder,remote,job,done,settled,waiting)
		result.jobs.append(row)
		if settled and row.state!="completed": result.state = row.state
	if not settled:
		if result.state=="complete": result.state = "waiting"
		# Counts identify individual jobs only if all remaining jobs share a state.
		var pending: Array = result.jobs.filter(func(row: Dictionary) -> bool: return row.state in ["queued","waiting","running"])
		for row: Dictionary in pending:
			if row.state!="waiting": continue
			if status.get("queued")==pending.size(): row.state = "queued"
			elif status.get("in_flight")==pending.size(): row.state = "running"
	return result
