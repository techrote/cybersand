extends SceneTree
## Offline, profile-isolated replay of queue files. This never invokes a process.
const Inbox = preload("res://scripts/workbench_art_inbox.gd")
const Queue = preload("res://scripts/workbench_art_queue.gd")
const AREA := Rect2i(105,223,72,57)
var root_path := "user://test-inbox-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
var batch := root_path.get_file()
var folder := root_path.path_join(batch).path_join("astra")
var checks := 0
var failures := []


class SenderFixture:
	extends "res://scripts/workbench_art_queue.gd"

	func submit(batch_id: String, tier: String, plan: Dictionary, before_launch: Callable = Callable()) -> Dictionary:
		var saved := write_plan(batch_id,tier,plan)
		var message: String = before_launch.call(saved)
		if not message.is_empty(): return _fail(message)
		_launch = {"state":"failed","error":"Simulated launch failure","ok":false,"batch":batch_id,"tier":tier}
		return {"state":"submitting","ok":true}


func _initialize() -> void:
	drive.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error(label)


func put(path: String, value: Variant) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(value if value is String else JSON.stringify(value))
	file.close()


func record(job: Dictionary, state: String) -> Dictionary:
	var api := {"id":job.id,"requested_model":Queue.MODELS.astra,"model":Queue.MODELS.astra,
		"state":state,"provider_id":"fixture-"+job.id,"input_tokens":18,"output_tokens":42,"usage":60}
	var dest := folder.path_join("jobs").path_join(job.id)
	put(dest+"/api.json",api)
	put(dest+"/reply.txt","layer "+job.id+" • editable\n")
	return api


func entries(area: Rect2i = AREA, tier: String = "astra") -> Array:
	return Inbox.recent(area,tier).filter(func(entry: Dictionary) -> bool: return entry.batch==batch)


func drive() -> void:
	var plan := {"model":Queue.MODELS.astra,"lanes":1,"jobs":[]}
	var tags := {"group":"assembly-7","retry_of":"earlier-source-3","revision":2}
	for i: int in 5:
		var brief := {"at":[105,223],"selection_size":[72,57],"source":"shaft","take":i}
		plan.jobs.append({"id":batch+"-"+str(i),"guide":"No openings covered","prompt":JSON.stringify(brief)})
	put(folder+"/plan.json",plan)
	var status := {"batch":batch,"tier":"astra","state":"running","total":5,"in_flight":1,"queued":4}
	put(folder+"/status.json",status)
	var snapshot := Inbox.inspect(batch,"astra",{},root_path)
	check(snapshot.ok and snapshot.pending and snapshot.jobs.size()==5,"Multiple pages can belong to a plan")
	check(entries().is_empty(),"Fixture does not populate history unless explicitly imported")
	var reader := Inbox.new()
	check(reader.refresh(batch,"astra",plan,root_path,tags,true),"Start immutable background read")
	check(reader.busy() and not reader.refresh(batch,"astra",{},root_path),"Do not replace a pending read")
	plan.jobs[0].guide = "Changed after scheduling"
	tags.group = "unrelated"
	while reader.busy():
		snapshot = reader.take()
		if snapshot.is_empty(): await process_frame
	check(snapshot.ok and snapshot.pending and not snapshot.cached,"Worker returns real running state")
	check(snapshot.tags.group=="assembly-7" and snapshot.jobs[0].job.guide=="No openings covered","Worker captured exact reviewed brief")
	check(Inbox.read_plan(batch,"astra").jobs[0].guide=="No openings covered","Imported original is available independently")
	check(entries().size()==1 and entries()[0].pending,"Index includes pending batch")
	check(entries(Rect2i(105,222,72,57)).is_empty() and entries(AREA,"terra").is_empty(),"Filter footprint and tier")
	check(not Inbox.inspect(batch,"astra",plan,root_path,{},true).ok,"No substitution under the same batch name")
	check(not Inbox.inspect(batch,"astra",{},root_path,tags,true).ok,"Do not reparent a submitted retry")
	var original := {"group":"assembly-7","retry_of":"earlier-source-3","revision":2}
	check(Inbox.inspect(batch,"astra",{},root_path,original,true).ok,"Retry lineage compares by serialized value")
	var records := []
	for i: int in 4: records.append(record(plan.jobs[i],["completed","incomplete","failed","completed"][i]))
	status.queued = 0
	put(folder+"/status.json",status)
	snapshot = Inbox.inspect(batch,"astra",{},root_path,{},true)
	check(snapshot.pending and snapshot.jobs[4].state=="running","Identify the last running job")
	check(snapshot.jobs[2].state=="failed" and snapshot.jobs[2].reply.is_empty(),"Failure is distinct and has no admissible output")
	var offline := root_path.path_join("removed")
	snapshot = Inbox.inspect(batch,"astra",{},offline,{},true)
	check(snapshot.cached and snapshot.pending and snapshot.jobs[0].api==JSON.parse_string(JSON.stringify(records[0])),"Reopen a partially settled batch offline")
	check(snapshot.jobs[0].reply_sha256==snapshot.jobs[0].reply.sha256_text(),"Retain exact raw text and receipt")
	var changed: String = folder+"/jobs/"+plan.jobs[0].id+"/reply.txt"
	put(changed,"Different geometry")
	check(not Inbox.inspect(batch,"astra",{},root_path,{},true).ok,"Do not rebind previously accepted bytes")
	record(plan.jobs[0],"completed")
	records.append(record(plan.jobs[4],"completed"))
	status.state = "complete"
	status.in_flight = 0
	put(folder+"/status.json",status)
	put(folder+"/done.json",records)
	snapshot = Inbox.inspect(batch,"astra",{},root_path,{},true)
	check(snapshot.ok and snapshot.settled and not snapshot.pending,"Automatic refresh can stop on mixed settlement")
	var history: Dictionary = entries()[0]
	check(history.total==5 and history.completed==3 and history.failed==1 and history.incomplete==1,"Mixed receipt counts")
	check(history.tags.retry_of=="earlier-source-3" and history.jobs[3].usage==60,"Keep retry lineage and job usage")
	var recalled := Inbox.inspect(batch,"astra",{},offline,{},true)
	check(recalled.cached and recalled.jobs==snapshot.jobs and recalled.plan==snapshot.plan,"Exact report and jobs after dispatcher files disappear")
	check(recalled.tags==snapshot.tags and recalled.status==snapshot.status,"Status and revision survive reopening")
	var file := Queue._path(batch,"astra").get_base_dir().path_join(history.jobs[0].receipt+".json")
	put(file,"damaged")
	check(not Inbox.inspect(batch,"astra",{},offline,{},true).ok,"Damaged cache never supplies a proposal")
	reader._sender = SenderFixture.new()
	batch += "-retry"
	var launch := reader.submit(batch,"astra",plan,original)
	check(launch.ok and entries()[0].pending and entries()[0].tags.revision==2,"Pin retry before launch")
	check(reader.poll().state=="failed" and not entries()[0].pending,"Persist failure to start without retrying")
	check(not reader.submit(batch,"astra",plan).ok,"Cannot send the same name again")
	print("WORKBENCH_ART_INBOX ",JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
