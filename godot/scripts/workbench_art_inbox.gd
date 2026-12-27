extends RefCounted
## A profile owns its reviewed plan, immutable retry tags and verified replies.
## Queue.cmd remains the only sender. Reads never send work or decide adoption.
## Each refresh runs once on a worker using copied data, without any scene nodes.
const Queue = preload("res://scripts/workbench_art_queue.gd")
const SCHEMA := "workbench.parts.inbox.1"
const PENDING := ["waiting","queued","running"]
const COUNTS := ["completed","incomplete","failed","rejected","uncertain"]
var _sender := Queue.new()
var _reader := Thread.new()
var _launching := false


static func _path(batch: String, tier: String) -> String:
	return Queue._path(batch,tier).get_base_dir().path_join(tier+"-inbox.json")


static func _error(reason: String) -> Dictionary:
	var result := Queue._fail(reason)
	result.merge({"pending":false,"cached":false,"tags":{},"settled":false})
	return result


static func read_plan(batch: String, tier: String, root: String = "") -> Dictionary:
	if not Queue.safe_name(batch) or not Queue.MODELS.has(tier): return {}
	var path := Queue._path(batch,tier)
	if root.is_empty() and FileAccess.file_exists(path): return Queue._plan(path,batch,tier)
	return Queue.read_plan(batch,tier,root)


static func _entry(batch: String, tier: String) -> Dictionary:
	var data: Variant = Queue._json(_path(batch,tier),4*Queue.SOURCE_BYTES)
	if not data is Dictionary or not is_same(data.get("schema"),SCHEMA) \
			or not is_same(data.get("batch"),batch) or not is_same(data.get("tier"),tier) \
			or not data.get("pending") is bool or not data.get("state") is String \
			or not data.get("tags") is Dictionary or not data.get("status") is Dictionary \
			or not data.get("updated") is float or not data.get("jobs") is Array: return {}
	if not data.get("plan_file_sha256") is String or not data.get("at") is Array or not data.get("selection_size") is Array: return {}
	for key: String in COUNTS+["total"]:
		if not Queue._natural(data.get(key)): return {}
	if data.total!=data.jobs.size(): return {}
	for row: Variant in data.jobs:
		if not row is Dictionary or not Queue.safe_name(row.get("id")) or not row.get("state") is String: return {}
		if not row.get("error") is String or (row.state not in PENDING and row.state not in COUNTS): return {}
		if row.get("usage")!=null and not Queue._natural(row.usage): return {}
	return data


static func _summary(report: Dictionary) -> Dictionary:
	var item := {"schema":SCHEMA,"updated":Time.get_unix_time_from_system(),"at":[],"selection_size":[],
		"total":report.plan.jobs.size(),"jobs":[]}
	for key: String in ["batch","tier","state","sha256","plan_file_sha256","pending","status","tags"]:
		item[key] = report[key]
	for key: String in COUNTS: item[key] = 0
	var data := JSON.new()
	if data.parse(report.plan.jobs[0].prompt)==OK and data.data is Dictionary:
		var revision: Variant = data.data.get("revision")
		if Queue._natural(revision) and revision>=1: item.brief_revision = revision
		for key: String in ["at","selection_size"]:
			var pair: Variant = data.data.get(key)
			if pair is Array and pair.size()==2 and Queue._natural(pair[0]) and Queue._natural(pair[1]):
				item[key] = pair
	for row: Dictionary in report.jobs:
		var job := {"id":row.id,"state":row.state,"usage":row.api.get("usage"),"error":row.error}
		if job.usage!=null and not Queue._natural(job.usage): job.usage = null
		item.jobs.append(job)
		if row.state in COUNTS: item[row.state] += 1
	return item


static func recent(area: Rect2i = Rect2i(), tier: String = "") -> Array[Dictionary]:
	var history: Array[Dictionary] = []
	if not DirAccess.dir_exists_absolute("user://art_queue"): return history
	for batch: String in DirAccess.get_directories_at("user://art_queue"):
		if not Queue.safe_name(batch): continue
		for name: String in Queue.MODELS:
			if not tier.is_empty() and tier!=name: continue
			var item := _entry(batch,name)
			# Pre-inbox profiles only have the original plan. Keep these readable.
			if item.is_empty() and not FileAccess.file_exists(_path(batch,name)):
				var path := Queue._path(batch,name)
				if not FileAccess.file_exists(path): continue
				var plan := Queue._plan(path,batch,name)
				if plan.is_empty(): continue
				item = _summary(_initial(batch,name,plan,{}))
				item.updated = FileAccess.get_modified_time(path)
			if item.is_empty(): continue
			# Previously imported external plans did not have submission tags.
			# Recover just their displayed revision without changing any job.
			if not item.has("brief_revision") and not item.tags.has("revision"):
				var saved := read_plan(batch,name)
				if not saved.is_empty():
					var prompt: Variant = JSON.parse_string(saved.jobs[0].prompt)
					if prompt is Dictionary and Queue._natural(prompt.get("revision")):
						item.brief_revision = prompt.revision
			if area.has_area() and (item.get("at")!=[float(area.position.x),float(area.position.y)] \
					or item.get("selection_size")!=[float(area.size.x),float(area.size.y)]): continue
			history.append(item)
	history.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.updated>b.updated)
	return history


static func _initial(batch: String, tier: String, plan: Dictionary, tags: Dictionary) -> Dictionary:
	var result := {"ok":true,"batch":batch,"tier":tier,"plan":plan,"sha256":Queue._canonical(batch,tier,plan),
		"plan_file_sha256":"","jobs":[],"status":{},"state":"waiting","tags":tags,"pending":true,
		"cached":false,"settled":false,"error":""}
	for job: Dictionary in plan.jobs:
		result.jobs.append({"id":job.id,"job":job,"state":"waiting","api":{},"reply":"","reply_sha256":"","error":""})
	return result


static func _store(path: String, text: String) -> bool:
	var temp := path+".tmp-"+Crypto.new().generate_random_bytes(8).hex_encode()
	var file := FileAccess.open(temp,FileAccess.WRITE)
	if file==null: return false
	file.store_string(text)
	file.close()
	if FileAccess.get_sha256(temp)==text.sha256_text() and DirAccess.rename_absolute(temp,path)==OK: return true
	DirAccess.remove_absolute(temp)
	return false


static func _persist(report: Dictionary, prior: Dictionary = {}) -> String:
	# Write receipts before publishing their index. Polls with unchanged
	# bodies reuse the same files. A retry has a different batch and job ID.
	var entry := _summary(report)
	var path := _path(report.batch,report.tier)
	for i: int in report.jobs.size():
		var row: Dictionary = report.jobs[i]
		if row.api.is_empty(): continue
		var text := JSON.stringify({"sha256":report.sha256,"id":row.id,"api":row.api,"reply":row.reply,
			"reply_sha256":row.reply_sha256},"",true,true)
		var digest := text.sha256_text()
		entry.jobs[i].receipt = digest
		if not prior.is_empty() and prior.jobs[i].state=="completed" and row.state=="completed" \
				and not is_same(prior.jobs[i].get("receipt"),digest):
			return "A completed job changed. Use a new batch ID."
		var target := path.get_base_dir().path_join(digest+".json")
		if FileAccess.file_exists(target):
			if FileAccess.get_sha256(target)!=digest: return "A saved receipt was modified."
		elif not _store(target,text): return "Cannot keep this receipt in the profile."
	var index_text := JSON.stringify(entry,"",true,true)
	if not prior.is_empty():
		var copy := prior.duplicate()
		copy.updated = entry.updated
		if copy==JSON.parse_string(index_text): return ""
	if not _store(path,index_text): return "Cannot write the inbox index."
	return ""


static func _restore(entry: Dictionary, plan: Dictionary) -> Dictionary:
	var report := _initial(entry.batch,entry.tier,plan,entry.tags)
	report.cached = true
	report.settled = not entry.pending
	for key: String in ["status","state","pending","plan_file_sha256"]: report[key] = entry[key]
	for i: int in entry.jobs.size():
		var meta: Dictionary = entry.jobs[i]
		var row: Dictionary = report.jobs[i]
		if row.id!=meta.id: return _error("Invalid inbox job.")
		row.state = meta.state
		row.error = meta.error
		if not meta.has("receipt"):
			if row.state=="completed": return _error("Missing saved receipt.")
			continue
		var digest: Variant = meta.receipt
		if not digest is String or digest.length()!=64 or not digest.is_valid_hex_number(false): return _error("Invalid receipt digest.")
		var path := _path(entry.batch,entry.tier).get_base_dir().path_join(digest+".json")
		var raw := Queue._bytes(path,8*Queue.SOURCE_BYTES)
		var data := JSON.new()
		var text := raw.get_string_from_utf8()
		if text.sha256_text()!=digest or data.parse(text)!=OK: return _error("Missing or modified receipt for "+row.id+".")
		var saved: Variant = data.data
		if not saved is Dictionary or not is_same(saved.get("id"),row.id) or not is_same(saved.get("sha256"),report.sha256) \
				or not saved.get("api") is Dictionary or not saved.get("reply") is String: return _error("Receipt differs from the job.")
		row.api = saved.api
		if row.state=="completed":
			if not is_same(row.api.get("id"),row.id) or not is_same(row.api.get("requested_model"),plan.model) \
					or not is_same(row.api.get("state"),"completed") or not is_same(row.api.get("uncertain",false),false):
				return _error("Receipt identity or completion changed for "+row.id+".")
			if not is_same(saved.get("reply_sha256"),saved.reply.sha256_text()) or saved.reply.is_empty():
				return _error("Edited reply for "+row.id+".")
			row.reply = saved.reply
			row.reply_sha256 = saved.reply_sha256
	return report


# Local fixtures stay out of the author's history unless explicitly imported.
# A settled record remains readable without any access to the dispatcher.
static func inspect(batch: String, tier: String, plan: Dictionary = {}, root: String = "",
		tags: Dictionary = {}, archive_fixture: bool = false) -> Dictionary:
	if not Queue.safe_name(batch) or not Queue.MODELS.has(tier): return _error("Invalid batch or tier.")
	tags = JSON.parse_string(JSON.stringify(tags))
	var keep := root.is_empty() or archive_fixture
	var prior := {}
	if keep:
		var pin := Queue._path(batch,tier)
		if FileAccess.file_exists(pin):
			var original := Queue._plan(pin,batch,tier)
			if original.is_empty(): return _error("Unreadable saved plan.")
			if not plan.is_empty() and Queue._canonical(batch,tier,original)!=Queue._canonical(batch,tier,plan):
				return _error("This batch already has a different brief.")
			plan = original
		if FileAccess.file_exists(_path(batch,tier)):
			prior = _entry(batch,tier)
			if prior.is_empty() or plan.is_empty() or prior.jobs.size()!=plan.jobs.size() \
					or not is_same(prior.get("sha256"),Queue._canonical(batch,tier,plan)):
				return _error("Inbox and original plan disagree.")
			if not tags.is_empty() and tags!=prior.tags: return _error("Retry history already belongs to this batch.")
			tags = prior.tags
			var run := Queue._run(batch,tier,root)
			if not prior.pending or not FileAccess.file_exists(run.path_join("status.json")) \
					or not FileAccess.file_exists(run.path_join("plan.json")):
				return _restore(prior,plan)
	var report := Queue.inspect(batch,tier,plan,root)
	if not report.ok: return _error(report.error)
	if report.jobs.is_empty():
		report = _initial(batch,tier,report.plan,tags)
	else:
		report.tags = tags
		report.pending = not report.settled
		report.cached = false
	if not keep: return report
	if not prior.is_empty() and not report.settled:
		for i: int in prior.jobs.size():
			if prior.jobs[i].state=="completed" and report.jobs[i].state!="completed":
				return _error("Previously completed receipt is unavailable. Kept the saved batch.")
	var stored := Queue.write_plan(batch,tier,report.plan)
	if not stored.ok: return _error(stored.error)
	var message := _persist(report,prior)
	if not message.is_empty(): return _error(message)
	return report


# Consume each started read via take() before requesting another.
func refresh(batch: String, tier: String, plan: Dictionary = {}, root: String = "",
		tags: Dictionary = {}, archive_fixture: bool = false) -> bool:
	if busy(): return false
	return _reader.start(inspect.bind(batch,tier,plan.duplicate(true),root,tags.duplicate(true),archive_fixture))==OK


func busy() -> bool:
	return _reader.is_started()


func take() -> Dictionary:
	if not busy() or _reader.is_alive(): return {}
	var result: Variant = _reader.wait_to_finish()
	if not result is Dictionary: return _error("Could not read the batch.")
	return result


func _notification(what: int) -> void:
	if what==NOTIFICATION_PREDELETE and _reader.is_started(): _reader.wait_to_finish()


func submit(batch: String, tier: String, plan: Dictionary, tags: Dictionary = {}) -> Dictionary:
	if not Queue.safe_name(batch) or not Queue.MODELS.has(tier): return _error("Invalid batch or tier.")
	if poll().state=="submitting": return _error("Waiting for the previous submission.")
	if DirAccess.dir_exists_absolute(Queue._path(batch,tier).get_base_dir()):
		return _error("This profile already knows that batch. Read it or use a new name.")
	var pin := func(_saved: Dictionary) -> String:
		var note := _persist(_initial(batch,tier,plan,tags))
		_launching = note.is_empty()
		return note
	var sent := _sender.submit(batch,tier,plan,pin)
	if not sent.ok and _launching: _failed(batch,tier,sent.error)
	return sent


func _failed(batch: String, tier: String, reason: String) -> void:
	_launching = false
	var entry := _entry(batch,tier)
	if entry.is_empty() or entry.state!="waiting": return
	entry.pending = false
	entry.state = "failed"
	entry.failed = entry.total
	for job: Dictionary in entry.jobs:
		job.state = "failed"
		job.error = reason
	_store(_path(batch,tier),JSON.stringify(entry))


func poll() -> Dictionary:
	var sent := _sender.poll()
	if _launching and sent.state=="failed": _failed(sent.batch,sent.tier,sent.error)
	if sent.state=="submitted": _launching = false
	return sent
