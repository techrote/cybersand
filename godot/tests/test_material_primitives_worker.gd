extends SceneTree

const Worker = preload("res://scripts/simulation_worker.gd")
const Mailbox = preload("res://scripts/material_primitives_mailbox.gd")
var checks: int = 0
var failures: Array[String] = []

class GatedWorker extends "res://scripts/simulation_worker.gd":
	var entered := Semaphore.new()
	var release := Semaphore.new()
	func _worker_loop() -> void:
		entered.post()
		release.wait()
		super()

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("MATERIAL_PRIMITIVES_WORKER: " + label)

func await_receipt(worker: RefCounted, sequence: int) -> Dictionary:
	var deadline := Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < deadline:
		var state: Dictionary = worker.get_material_primitives_configuration()
		if int(state.get("last_request",{}).get("sequence",-1)) == sequence:
			return state
		await process_frame
	check(false,"native owner returned the requested material receipt")
	return worker.get_material_primitives_configuration()

func pause_before_start(worker: RefCounted) -> void:
	worker.set_frame_state(0.0,false,true,Vector2i(32,32),Vector2i.ZERO,
		Vector2i(64,64),0,0,false,false,true)

func queued_authoring_control(expected_wet: bool) -> void:
	# Hold the real native owner before its first consume boundary. This fixes
	# ordering without racing a timer or replacing the public brush admission.
	var worker := GatedWorker.new()
	pause_before_start(worker)
	var started: int = worker.start_worker(Vector2(32,32))
	check(started == OK,"queued-edit control starts its real native owner")
	if started != OK: return
	worker.entered.wait()
	var generation := int(worker.get_material_primitives_configuration().world_generation)
	check(worker.queue_emit_disc(32,32,0,CyberCellWorld.SAND),
		"a real legacy brush command is admitted before material configuration")
	check(worker.paint_state().legacy_busy,
		"queued but unconsumed brush retains native authoring custody")
	var refused: Dictionary = worker.queue_material_primitives_configuration("wetting",not expected_wet,generation)
	check(not refused.get("accepted",false) and str(refused.get("reason","")).contains("authoring"),
		"material configuration cannot leapfrog an already admitted brush command")
	var retained: Dictionary = worker.get_material_primitives_configuration()
	check(retained.sand_wetting_enabled == expected_wet and not retained.request_pending,
		"queued-edit refusal retains acknowledged configuration and no pending option")
	worker.release.post()
	var deadline := Time.get_ticks_msec()+10000
	while worker.paint_state().legacy_busy and Time.get_ticks_msec()<deadline:
		await process_frame
	check(not worker.paint_state().legacy_busy,"the original brush command retires naturally")
	var admitted: Dictionary = worker.queue_material_primitives_configuration("wetting",not expected_wet,generation)
	check(admitted.get("accepted",false),"material request admits after brush custody retires")
	if admitted.get("accepted",false):
		var applied: Dictionary = await await_receipt(worker,int(admitted.sequence))
		check(applied.last_request.status == "applied" and applied.sand_wetting_enabled == not expected_wet,
			"paused native owner applies the later acknowledged option")
	worker.stop_worker()

func mailbox_custody_control(box: RefCounted) -> void:
	# The initial stopped receipt is deliberately left unacknowledged while
	# later callers complete. A late consumer must retain that exact outcome.
	var first: Dictionary = box.receipts[1].duplicate(true)
	for index: int in range(1,box.RECEIPT_CAPACITY):
		var next: Dictionary = box.submit("mechanisms",0,9,9,"")
		check(next.get("accepted",false),"bounded terminal successor %d admits" % index)
		box.finish("applied",{"ok":true,"sand_wetting_enabled":false},9)
	var before: Dictionary = box.snapshot(9)
	check(before.requests.size() == box.RECEIPT_CAPACITY and before.requests[1] == first,
		"sixteen unacknowledged terminal receipts retain the oldest exact outcome")
	check(not box.submit("wetting",true,9,9,"").accepted,
		"terminal receipt capacity refuses without overwriting earlier custody")
	check(box.snapshot(9).requests == before.requests and box.pending.is_empty(),
		"capacity refusal retains the whole completed population")
	var detached: Dictionary = before.requests[1]
	detached.status = "forged"
	check(box.snapshot(9).requests[1] == first,"copied terminal history cannot mutate owner custody")
	check(box.acknowledge(1),"exact terminal acknowledgment releases one receipt")
	check(not box.acknowledge(1) and box.receipts.size() == box.RECEIPT_CAPACITY-1,
		"duplicate acknowledgment cannot release another caller's receipt")
	var replacement: Dictionary = box.submit("wetting",true,9,9,"")
	check(replacement.accepted,"one acknowledged slot admits exactly one later request")
	box.finish("applied",{"ok":true,"sand_wetting_enabled":true},9)
	check(box.receipts.size() == box.RECEIPT_CAPACITY and box.receipts.has(int(replacement.sequence)),
		"new completed receipt occupies the released bounded slot")
	var stale: Dictionary = box.snapshot(10)
	check(not stale.ok and int(stale.observed_generation) == 9 and int(stale.world_generation) == 10,
		"cached predecessor readback cannot claim the current World generation")
	box.observe({"ok":true,"sand_wetting_enabled":true},10,true)
	check(not box.snapshot(10).ok,"failed owner health overrides otherwise valid configuration fields")
	box.observe({"ok":true,"sand_wetting_enabled":true},10,false)
	check(box.snapshot(10).ok and int(box.snapshot(10).observed_generation) == 10,
		"fresh healthy observation restores only its actual generation")

func _run() -> void:
	ProjectSettings.set_setting("cybersand/native_worker_threads",2)
	check(ClassDB.class_exists(&"CyberNativeCellWorld"),"native adapter is loaded")
	var expected_wet := OS.get_cmdline_user_args().has("--sand-wetting")
	var expected_mask := 15 if OS.get_cmdline_user_args().has("--endampen-all") else 0
	var expected_profiles := OS.get_cmdline_user_args().has("--material-primitives")
	var a := Worker.new()
	var b := Worker.new()
	var initial: Dictionary = a.get_material_primitives_configuration()
	check(initial.get("ok",false),"constructed native configuration is healthy")
	check(initial.get("sand_wetting_enabled",not expected_wet) == expected_wet,"startup wetting matches explicit opt-in")
	check(int(initial.get("absorption_mechanisms",-1)) == expected_mask,"startup mechanisms match explicit opt-in")
	check(initial.get("behaviour_primitives_enabled",not expected_profiles) == expected_profiles,"startup profiles match explicit opt-in")
	check(int(initial.get("profile_count",-1)) == (7 if expected_profiles else 0),"startup retains complete existing-ID profile set")
	check(not a.queue_material_primitives_configuration("wetting",true,int(initial.world_generation)).accepted,
		"stopped owner refuses configuration admission")
	pause_before_start(a)
	pause_before_start(b)
	check(a.start_worker(Vector2(32,32)) == OK,"first real native worker starts")
	check(b.start_worker(Vector2(32,32)) == OK,"second real native worker starts")
	var generation := int(initial.world_generation)
	var admission: Dictionary = a.queue_material_primitives_configuration("wetting",not expected_wet,generation)
	check(admission.get("accepted",false) and admission.get("status","") == "queued","material request queues without claiming application")
	var changed: Dictionary = await await_receipt(a,int(admission.get("sequence",-1)))
	check(changed.last_request.status == "applied","paused native owner acknowledges wetting")
	check(changed.sand_wetting_enabled == not expected_wet,"readback describes actual applied state")
	check(b.get_material_primitives_configuration().sand_wetting_enabled == expected_wet,"second worker has independent configuration")
	check(not changed.request_pending,"completed receipt retires its single pending slot")
	var detached: Dictionary = a.get_material_primitives_configuration()
	detached.sand_wetting_enabled = expected_wet
	detached.last_request.status = "forged"
	check(a.get_material_primitives_configuration().last_request.status == "applied","consumer cannot mutate native receipt custody")
	check(a.get_material_primitives_configuration().sand_wetting_enabled == not expected_wet,"consumer cannot mutate native configuration")
	var mask_request: Dictionary = a.queue_material_primitives_configuration("mechanisms",15,generation)
	check(mask_request.get("accepted",false),"bounded mechanism mask queues")
	changed = await await_receipt(a,int(mask_request.get("sequence",-1)))
	check(changed.last_request.status == "applied" and int(changed.absorption_mechanisms) == 15,"paused native owner applies all four mechanism bits")
	for invalid: Variant in [-1,16,1.0,"1",null]:
		check(not a.queue_material_primitives_configuration("mechanisms",invalid,generation).accepted,"invalid mask refuses without coercion: " + str(invalid))
	check(int(a.get_material_primitives_configuration().absorption_mechanisms) == 15,"invalid requests preserve last valid mask")
	check(not a.queue_material_primitives_configuration("wetting",true,generation - 1).accepted,"stale World generation refuses")
	check(not a.queue_material_primitives_configuration("unknown",true,generation).accepted,"unknown configuration operation refuses")
	check(not a.queue_material_primitives_configuration("wetting",1,generation).accepted,"boolean options refuse integer coercion")
	# The ordinary demo has no evaluation-profile materials. Install one using
	# the real owner queue before asking native occupancy to refuse a change.
	check(a.queue_emit_disc(32,32,0,CyberCellWorld.STONE),"affected profile material is admitted through the native brush queue")
	var paint_deadline := Time.get_ticks_msec()+10000
	while a.paint_state().legacy_busy and Time.get_ticks_msec()<paint_deadline:
		await process_frame
	check(not a.paint_state().legacy_busy,"affected material brush completes before profile reconfiguration")
	var profile_request: Dictionary = a.queue_material_primitives_configuration("profiles",not expected_profiles,generation)
	check(profile_request.get("accepted",false),"profile request receives owner admission before native occupancy decision")
	changed = await await_receipt(a,int(profile_request.get("sequence",-1)))
	check(changed.last_request.status == "refused","populated affected materials refuse profile reinterpretation")
	check(changed.behaviour_primitives_enabled == expected_profiles,"profile refusal preserves previous configuration")
	check(changed.sand_wetting_enabled == not expected_wet and int(changed.absorption_mechanisms) == 15,"profile refusal preserves other acknowledged options")
	check(not str(changed.last_request.reason).is_empty(),"native refusal is visible to the caller")
	var last_sequence := int(changed.last_request.sequence)
	a.stop_worker()
	b.stop_worker()
	check(int(a.get_material_primitives_configuration().last_request.sequence) == last_sequence,"Stop preserves completed receipt rather than inventing rollback")
	check(not a.queue_material_primitives_configuration("wetting",expected_wet,generation).accepted,"stopped worker refuses a later request")
	var box := Mailbox.new()
	box.observe({"ok":true,"sand_wetting_enabled":false},9)
	var first: Dictionary = box.submit("wetting",true,9,9,"")
	check(first.accepted,"single-slot mailbox admits a valid copied request")
	check(not box.submit("wetting",false,9,9,"").accepted,"pending request is not overwritten")
	box.stop(9)
	check(box.receipt.status == "stopped" and not box.configuration.sand_wetting_enabled,"Stop before consumption preserves previous native state")
	check(box.pending.is_empty(),"Stop retires pending custody")
	mailbox_custody_control(box)
	await queued_authoring_control(expected_wet)
	print("MATERIAL_PRIMITIVES_WORKER_RESULT ",JSON.stringify({"checks":checks,"failures":failures,
		"startup_wet":expected_wet,"startup_mask":expected_mask,"startup_profiles":expected_profiles,
		"workers":2,"final":changed}))
	quit(0 if failures.is_empty() else 1)
