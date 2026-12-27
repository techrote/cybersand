extends SceneTree
## No queue, credentials or network. Fixtures are entirely within this test profile.
const Queue = preload("res://scripts/workbench_art_queue.gd")
var checks := 0
var failures := []
var root_path: String


func _initialize() -> void:
	root_path = "user://queue-test-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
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


func drive() -> void:
	var batch := "wb-art-10"
	for unsafe: String in ["","..","a/b","a\\b","CON","a.|","-1","a%TEMP%","$(1)","a;b","a'","cOm1"]:
		check(not Queue.safe_name(unsafe),"Refuse path or command fragment "+unsafe)
	var job := {"id":"lift-a","guide":"Keep the socket.","prompt":"Machine ‘A’\n$x; & 'nested'"}
	var plan := {"model":Queue.MODELS.astra,"lanes":1,"jobs":[job]}
	var folder := root_path.path_join(batch).path_join("astra")
	var waiting := Queue.inspect(batch,"astra",plan,root_path)
	check(waiting.state=="waiting" and waiting.jobs.is_empty(),"Await the recorded plan without inventing jobs")
	check(not Queue.inspect(batch,"terra",plan,root_path).ok,"Tier and model must match")
	var snapshot := plan.duplicate(true)
	snapshot.batch = batch
	snapshot.tier = "astra"
	put(folder+"/plan.json",snapshot)
	check(Queue.read_plan(batch,"astra",root_path).jobs[0].prompt==job.prompt,"Reattach by name")
	var status := {"batch":batch,"tier":"astra","state":"queued","total":1,"queued":1,"in_flight":0}
	put(folder+"/status.json",status)
	var fetched := Queue.inspect(batch,"astra",plan,root_path)
	check(fetched.ok and fetched.jobs[0].state=="queued","Queued")
	check(fetched.sha256==waiting.sha256 and fetched.plan_file_sha256==FileAccess.get_sha256(folder+"/plan.json"),"Canonical plan and exact file identities")
	for key: String in ["prompt","guide"]:
		var changed := plan.duplicate(true)
		changed.jobs[0][key] += "!"
		check(not Queue.inspect(batch,"astra",changed,root_path).ok,"Changed "+key+" refuses old results")
	status.state = "running"
	status.queued = 0
	status.in_flight = 1
	put(folder+"/status.json",status)
	check(Queue.inspect(batch,"astra",{},root_path).jobs[0].state=="running","Live progress without an invented receipt")
	var receipt := {"id":job.id,"state":"completed","requested_model":plan.model,"model":plan.model,
		"provider_id":"fixture-only","input_tokens":12,"output_tokens":7,"usage":19,"uncertain":false}
	var path: String = folder+"/jobs/"+job.id
	put(path+"/api.json",receipt)
	check(Queue.inspect(batch,"astra",plan,root_path).jobs[0].state=="incomplete","No reply")
	var reply := "{\"variants\":[]}"
	put(path+"/reply.txt",reply)
	status.state = "complete"
	status.in_flight = 0
	put(folder+"/status.json",status)
	put(folder+"/done.json",[receipt])
	fetched = Queue.inspect(batch,"astra",{},root_path)
	var row: Dictionary = fetched.jobs[0]
	check(fetched.ok and fetched.state=="complete" and row.state=="completed","Finished saved Astra fixture")
	check(row.reply==reply and row.reply_sha256==reply.sha256_text(),"Reply is text with its own digest")
	check(row.api.usage==19 and row.api.input_tokens==12 and row.api.output_tokens==7,"Token receipt")
	put(folder+"/done.json",[receipt,receipt])
	check(not Queue.inspect(batch,"astra",plan,root_path).ok,"Duplicate receipt")
	put(path+"/api.json",receipt)
	put(folder+"/done.json",[receipt.merged({"usage":0},true)])
	check(Queue.inspect(batch,"astra",plan,root_path).jobs[0].state=="rejected","Cross-check done.json against api.json")
	for wrong: String in ["id","requested_model","provider_id","model","output_tokens","state"]:
		var bad := receipt.duplicate()
		bad[wrong] = -1 if wrong=="output_tokens" else ""
		put(path+"/api.json",bad)
		put(folder+"/done.json",[bad])
		fetched = Queue.inspect(batch,"astra",plan,root_path)
		check(not fetched.ok or fetched.jobs[0].reply.is_empty(),"No reply on invalid "+wrong)
	var sibling := job.duplicate()
	sibling.id = "lift-b"
	snapshot.jobs.append(sibling)
	status.total = 2
	put(folder+"/plan.json",snapshot)
	put(folder+"/status.json",status.merged({"in_flight":"2"},true))
	check(not Queue.inspect(batch,"astra",{},root_path).ok,"Refuse malformed aggregate status")
	put(folder+"/status.json",status)
	put(path+"/api.json",receipt)
	var cut := receipt.duplicate()
	cut.id = sibling.id
	cut.state = "incomplete"
	put(folder+"/done.json",[receipt,cut])
	put(folder+"/jobs/lift-b/api.json",cut)
	put(folder+"/jobs/lift-b/reply.txt","Partial output")
	fetched = Queue.inspect(batch,"astra",{},root_path)
	check(fetched.state=="incomplete" and fetched.jobs[0].reply==reply and fetched.jobs[1].reply.is_empty(),"Retain valid sibling on incomplete result")
	cut.state = "completed"
	cut.uncertain = true
	put(folder+"/done.json",[receipt,cut])
	put(folder+"/jobs/lift-b/api.json",cut)
	fetched = Queue.inspect(batch,"astra",{},root_path)
	check(fetched.jobs[1].state=="uncertain" and fetched.jobs[1].reply.is_empty(),"No automatic retry or admission of uncertain work")
	cut.uncertain = false
	cut.state = "failed"
	put(folder+"/done.json",[receipt,cut])
	put(folder+"/jobs/lift-b/api.json",cut)
	fetched = Queue.inspect(batch,"astra",{},root_path)
	check(fetched.jobs[1].state=="rejected" and fetched.jobs[1].reply.is_empty(),"Reject failed receipt despite available text")
	snapshot.jobs[1].id = job.id.to_upper()
	put(folder+"/plan.json",snapshot)
	check(Queue.read_plan(batch,"astra",root_path).is_empty(),"Reject aliased Windows names")
	var local := "local-plan-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	var saved := Queue.write_plan(local,"astra",plan)
	check(saved.ok and FileAccess.file_exists(saved.path),"Stage plan without launching")
	job.guide += " Edited"
	check(not Queue.write_plan(local,"astra",plan).ok,"Do not replace a reviewed plan")
	if OS.get_name()=="Windows" and "--probe-echo" in OS.get_cmdline_user_args(): await echo_only(saved)
	print("WORKBENCH_ART_QUEUE ",JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures.is_empty() else 1)


func echo_only(saved: Dictionary) -> void:
	# Opt-in, inert argument echo. Never reads the installed tool or calls submit.
	var cmd := ProjectSettings.globalize_path(root_path.path_join("echo test.cmd"))
	put(cmd,"@echo off\r\n>\"%~dp0echo.txt\" echo %~1,%~2,%~3,%~4,%~5,%~6\r\nexit /b 0\r\n")
	var bridge = Queue.new()
	check(bridge._start(cmd,saved).state=="submitting","Nonblocking launch")
	var deadline := Time.get_ticks_msec()+10000
	while bridge.poll().state=="submitting" and Time.get_ticks_msec()<deadline: await process_frame
	check(bridge.poll().state=="submitted","Command acknowledged")
	var text := FileAccess.get_file_as_string(root_path.path_join("echo.txt")).strip_edges().replace("\\","/")
	check(text=="enqueue,%s,--batch,%s,--tier,astra"%[saved.path.replace("\\","/"),saved.batch],"PowerShell literal path and exact arguments")
	put(cmd,"@exit /b 5\r\n")
	bridge._start(cmd,saved)
	while bridge.poll().state=="submitting" and Time.get_ticks_msec()<deadline: await process_frame
	check(bridge.poll().state=="failed" and bridge.poll().exit_code==5,"Report launch failure independently of settlement")
