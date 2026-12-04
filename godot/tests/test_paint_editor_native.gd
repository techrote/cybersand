extends SceneTree

# Actual existing worker/native World. No RG8 render samples are material identity.
const Setup = preload("res://scripts/workbench_setup.gd")
const Executor = preload("res://scripts/workbench_paint_editor_executor.gd")
class FocusHost extends "res://scripts/main.gd":
	func _actor_window_has_focus() -> bool: return true
var host: Control
var wb: Control
var worker: RefCounted
var failures: Array[String] = []
var checks := 0
var measurements: Array = []
var witnesses: Array = []
var replacement_retirement := {}
var cancellation_observations: Array = []
var deterministic_cancellation := {}
var source_identity: Dictionary = {}
func sources() -> Dictionary:
	var out := {}
	for name: String in ["main.gd","simulation_worker.gd","shared_workbench.gd","workbench_setup.gd","workbench_paint_editor_executor.gd","workbench_paint_editor_controller.gd","workbench_paint_editor_history.gd","workbench_paint_editor_shapes.gd","workbench_paint_editor_overlay.gd"]:
		out[name]=FileAccess.get_sha256("res://scripts/"+name)
	out["test_paint_editor_native.gd"]=FileAccess.get_sha256("res://tests/test_paint_editor_native.gd")
	out["native_linux"]=FileAccess.get_sha256("res://addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so")
	return out
func _initialize() -> void: run.call_deferred()
func check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		failures.append(label)
		push_error("PAINT_EDITOR_NATIVE " + label)
	return value
func wait_for(predicate: Callable, milliseconds: int = 30000) -> bool:
	var until := Time.get_ticks_msec() + milliseconds
	while Time.get_ticks_msec() < until:
		if predicate.call(): return true
		await process_frame
	return false
func request(values: Dictionary) -> Dictionary:
	var state: Dictionary = worker.paint_state()
	var out := values.duplicate(true)
	out.expected_generation = int(state.generation)
	out.expected_revision = int(state.revision)
	out.expected_tick = int(state.tick)
	return out
func result() -> Dictionary:
	if not check(await wait_for(func() -> bool: return worker.paint_state().receipt_ready),"native acknowledgement arrives"): return {}
	return worker.paint_take_result()
func submit(values: Dictionary) -> Dictionary:
	var admission: Dictionary = worker.paint_queue(request(values))
	if not check(admission.status == "queued", "native request admitted: " + str(admission)): return admission
	var receipt: Dictionary = await result()
	if receipt.get("kind")=="capture" and receipt.get("status")=="completed":
		var hash := HashingContext.new()
		hash.start(HashingContext.HASH_SHA256)
		hash.update(receipt.materials.to_byte_array())
		var area: Rect2i = receipt.region
		witnesses.append({"region":[area.position.x,area.position.y,area.size.x,area.size.y],"sha256":hash.finish().hex_encode()})
	return receipt
func rectangle(area: Rect2i, material: int) -> PackedInt32Array:
	var cells := PackedInt32Array()
	for y: int in range(area.position.y,area.end.y):
		for x: int in range(area.position.x,area.end.x): cells.append_array([x,y,material])
	return cells
func compact_receipt(receipt: Dictionary) -> Dictionary:
	var compact := receipt.duplicate(true)
	for key: String in ["cells","before","after"]:
		compact[key+"_size"] = receipt.get(key,PackedInt32Array()).size()
		compact.erase(key)
	return compact
func exact_edit_prefix(receipt: Dictionary, cells: PackedInt32Array, label: String) -> bool:
	var count := int(receipt.get("applied",-1))
	var before: PackedInt32Array = receipt.get("before",PackedInt32Array())
	var after: PackedInt32Array = receipt.get("after",PackedInt32Array())
	return check(count>=0 and count<=cells.size()/3 and receipt.get("requested_cells")==cells.size()/3
		and receipt.get("checked")==cells.size()/3 and receipt.get("changed")==count
		and before.size()==count and after.size()==count and before.count(0)==count and after.count(2)==count
		and receipt.get("cells",PackedInt32Array())==cells.slice(0,maxi(0,count)*3),label)
func direct_capture(world: Variant, area: Rect2i) -> PackedInt32Array:
	var values := PackedInt32Array()
	for y: int in range(area.position.y,area.end.y):
		for x: int in range(area.position.x,area.end.x): values.append(int(world.stored_material_at(x,y)))
	return values
func test_deterministic_native_cancellation(palette: PackedInt32Array) -> void:
	# A separate real native World, owned here only, makes the partial boundary
	# independent of GUI/process-frame timing. The live Workbench stays private.
	# The application's Auto preference is zero, not a resolved pool size. This
	# private deterministic owner explicitly uses one worker; normal Workbench
	# admission above still exercises the configured/resolved native worker pool.
	var world: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
	if not check(world!=null and world.diagnostic_reset({"extent":Vector2i(512,512),
		"workers":1}),
		"deterministic cancellation uses a fresh actual native World"): return
	var area := Rect2i(120,120,128,128)
	var cells := rectangle(area,2)
	var command := {"kind":"edit","cells":cells,"expected_generation":1,
		"expected_revision":int(world.revision),"expected_tick":int(world.tick_index)}
	if not check(Executor.request_error(command).is_empty(),"deterministic native edit is a valid public request"): return
	command.merge({"operation_id":1,"_epoch":1,"_settings_revision":0})
	var context := {"epoch":1,"generation":1,"revision":int(world.revision),"tick":int(world.tick_index),
		"paused":true,"settings_revision":0,"authoring_generation":1,"error":"","paint_allowed":true,"erase_allowed":true}
	var owner: RefCounted = Executor.new()
	owner.begin(command,Vector2i(512,512),palette)
	var receipt: Dictionary = {}
	for index: int in range(4):
		receipt=owner.step(world,context)
		if not check(receipt.is_empty() and owner.checked==(index+1)*Executor.SLICE_CELLS and owner.applied==0,
			"deterministic native preflight stays write-free at slice "+str(index)): return
	receipt=owner.step(world,context)
	if not check(receipt.is_empty() and owner.applied==4096 and owner.checked==16384,
		"deterministic native application stops after exactly one 4096-cell slice"): return
	context.epoch=2
	receipt=owner.step(world,context)
	deterministic_cancellation=compact_receipt(receipt)
	check(receipt.get("status")=="partial" and receipt.get("termination")=="cancelled" and receipt.get("applied")==4096
		and receipt.get("operation_id")==1 and receipt.get("generation")==1 and receipt.get("observed_generation")==1
		and receipt.get("tick")==0 and receipt.get("backend")=="CyberNativeCellWorld" and receipt.get("recovery_possible",false),
		"deterministic native cancellation reports a recoverable 4096-cell partial receipt")
	if not exact_edit_prefix(receipt,cells,"deterministic cancelled receipt preserves exact cardinality and prefix IDs"): return
	var expected := PackedInt32Array(); expected.resize(16384); expected.fill(0)
	for index: int in range(4096): expected[index]=2
	check(direct_capture(world,area)==expected,"deterministic native cancellation has its exact prefix and no hidden tail")
	var recovery: PackedInt32Array = receipt.cells.duplicate()
	for index: int in range(recovery.size()/3): recovery[index*3+2]=receipt.before[index]
	command={"kind":"edit","cells":recovery,"expected_before":receipt.after,"expected_generation":1,
		"expected_revision":int(world.revision),"expected_tick":int(world.tick_index),"operation_id":2,"_epoch":2,"_settings_revision":0}
	owner=Executor.new()
	owner.begin(command,Vector2i(512,512),palette)
	check(owner.step(world,context).is_empty(),"deterministic prefix reversal preflights before writing")
	var recovered: Dictionary = owner.step(world,context)
	check(recovered.get("status")=="completed" and recovered.get("applied")==4096 and recovered.get("changed")==4096,
		"deterministic native cancelled prefix reverses completely")
	expected.fill(0)
	check(direct_capture(world,area)==expected,"deterministic cancellation recovery restores the entire native region")
	print("PAINT_STOP_DETERMINISTIC ",JSON.stringify(deterministic_cancellation))
	world=null
func install(size: int) -> bool:
	var generation: int = worker.paint_state().generation
	var data := Setup.fresh(PackedInt32Array(wb.applied.liquid_policy),Vector2i(size,size))
	if not check(wb.apply(data),"install %d admitted" % size): return false
	return check(await wait_for(func() -> bool: return not wb.busy() and worker.paint_state().generation > generation and worker.paint_state().paused),"install %d confirmed" % size)
func test_native() -> void:
	var palette: PackedInt32Array = worker.paint_materials()
	check(palette.size()==197 and 0 in palette and 167 in palette and 185 in palette and 197 in palette and 10 not in palette,"full compiled native roster")
	test_deterministic_native_cancellation(palette)
	if not await install(512): return
	var mixed := PackedInt32Array([40,40,2,41,40,3,42,40,58,40,41,0,41,41,16,42,41,81,40,42,13,41,42,131,42,42,1])
	var edit: Dictionary = await submit({"kind":"edit","cells":mixed})
	check(edit.get("status")=="completed" and edit.get("cells")==mixed and edit.get("backend")=="CyberNativeCellWorld","multi-material native completion")
	var capture: Dictionary = await submit({"kind":"capture","region":Rect2i(40,40,3,3)})
	var wanted := PackedInt32Array([2,3,58,0,16,81,13,131,1])
	check(capture.get("materials")==wanted,"selection captures exact source identities including Empty")
	var flora_edit: Dictionary = await submit({"kind":"edit","cells":PackedInt32Array([44,40,167,45,40,185,46,40,197])})
	check(flora_edit.get("status")=="completed","first, predecessor-last and current-last Megaflora IDs admit through native PAINT")
	capture=await submit({"kind":"capture","region":Rect2i(44,40,3,1)})
	check(capture.get("materials")==PackedInt32Array([167,185,197]),"native PAINT preserves predecessor and expanded Megaflora boundary identities")
	var paste := mixed.duplicate()
	for i: int in range(0,paste.size(),3): paste[i]+=1
	var pasted: Dictionary = await submit({"kind":"edit","cells":paste})
	capture=await submit({"kind":"capture","region":Rect2i(41,40,3,3)})
	check(capture.get("materials")==wanted,"overlapping paste preserves immutable source")
	var undo := paste.duplicate()
	for i: int in range(undo.size()/3): undo[i*3+2]=pasted.before[i]
	var inverse: Dictionary = await submit({"kind":"edit","cells":undo,"expected_before":pasted.after})
	check(inverse.get("status")=="completed" and inverse.get("after")==pasted.get("before"),"native undo exact prior IDs")
	inverse=await submit({"kind":"edit","cells":paste,"expected_before":pasted.before})
	check(inverse.get("status")=="completed" and inverse.get("after")==pasted.get("after"),"native redo exact mixed IDs")
	edit=await submit({"kind":"edit","cells":PackedInt32Array([41,40,0])})
	check(edit.get("after")==PackedInt32Array([0]),"Empty erases natively")
	for invalid: Dictionary in [
		{"kind":"edit","cells":PackedInt32Array([100,100,58,101,100,10])},
		{"kind":"edit","cells":PackedInt32Array([100,100,58,101,100,58]),"protected":[Rect2i(101,100,1,1)]},
		{"kind":"edit","cells":PackedInt32Array([100,100,58]),"expected_before":PackedInt32Array([3])},
		{"kind":"edit","cells":PackedInt32Array([42,40,58]),"source_allowed":PackedInt32Array([0,58])}]:
		edit=await submit(invalid)
		check(edit.get("status")=="refused" and edit.get("applied")==0,"whole-operation refusal: "+str(edit.get("reason")))
	capture=await submit({"kind":"capture","region":Rect2i(100,100,2,1)})
	check(capture.get("materials")==PackedInt32Array([0,0]),"refused operations leave no hidden prefix")
	capture=await submit({"kind":"capture","region":Rect2i(511,511,2,2)})
	check(capture.get("status")=="refused" and capture.get("materials").is_empty(),"incomplete cropped capture refused")
	capture=await submit({"kind":"capture","region":Rect2i(510,510,2,2)})
	check(capture.get("materials").size()==4,"native border captured")
	for field: String in ["expected_generation","expected_revision"]:
		var stale := request({"kind":"edit","cells":PackedInt32Array([100,100,58])})
		stale[field]-=1
		check(worker.paint_queue(stale).status=="refused","stale "+field+" refused")
	var large := rectangle(Rect2i(120,120,128,128),2)
	check(worker.paint_queue(request({"kind":"edit","cells":large})).status=="queued","large shape admitted")
	check(not worker.queue_emit_cells(PackedInt32Array([2,2]),58),"legacy brush cannot interleave")
	check(worker.paint_queue(request({"kind":"edit","cells":large})).status=="refused","single bounded operation slot")
	worker.paint_stop()
	edit=await result()
	check(edit.get("status")=="cancelled" and edit.get("applied")==0,"Stop during preflight writes nothing")
	var stopping_request := request({"kind":"edit","cells":large})
	var stopping_admission: Dictionary = worker.paint_queue(stopping_request)
	if not check(stopping_admission.status=="queued","large shape retry admitted"): return
	check(await wait_for(func()->bool:return int(worker.paint_state().get("applied",0))>=4096),"native application prefix observed")
	var before_stop: Dictionary = worker.paint_state()
	var stop_requested_usec := Time.get_ticks_usec()
	var stop_response: Dictionary = worker.paint_stop()
	edit=await result()
	var stop_observation := {"before_stop":before_stop,"stop_response":stop_response,
		"stop_requested_usec":stop_requested_usec,"receipt_observed_usec":Time.get_ticks_usec(),"receipt":compact_receipt(edit)}
	cancellation_observations.append(stop_observation)
	print("PAINT_STOP_OBSERVATION ",JSON.stringify(stop_observation))
	var stopped_count := int(edit.get("applied",-1))
	var stopped_status := str(edit.get("status",""))
	check(before_stop.get("operation_id")==stopping_admission.operation_id and int(before_stop.get("applied",-1))>=4096
		and stop_response.get("epoch")==int(before_stop.epoch)+1
		and edit.get("operation_id")==stopping_admission.operation_id and edit.get("generation")==stopping_request.expected_generation
		and edit.get("observed_generation")==stopping_request.expected_generation and edit.get("tick")==stopping_request.expected_tick
		and edit.get("backend")=="CyberNativeCellWorld" and edit.get("recovery_possible",false),
		"Stop observation and receipt identify the same recoverable native operation")
	# A process-frame observation can arrive after completion. Stop also permits
	# an already executing finite slice to finish. Neither outcome may be renamed
	# partial; deterministic actual-native partial coverage is exercised above.
	check(stopped_count>=int(before_stop.get("applied",0)) and (
		(stopped_status=="partial" and edit.get("termination")=="cancelled" and stopped_count>=4096 and stopped_count<16384)
		or (stopped_status=="completed" and edit.get("termination")=="completed" and stopped_count==16384)),
		"Stop reports the truthful cancelled prefix or completed operation")
	if before_stop.get("receipt_ready",false) or stop_response.get("acknowledged",false):
		check(stopped_status=="completed" and stopped_count==16384,"Stop after completed work preserves its completed receipt")
	if not exact_edit_prefix(edit,large,"Stop receipt preserves exact checked/applied counts and every confirmed cell"): return
	capture=await submit({"kind":"capture","region":Rect2i(120,120,128,128)})
	var stopped_expected := PackedInt32Array(); stopped_expected.resize(16384); stopped_expected.fill(0)
	for index: int in range(stopped_count): stopped_expected[index]=2
	check(capture.get("materials")==stopped_expected,"stored native region matches the exact Stop prefix and untouched tail")
	var recovery: PackedInt32Array = edit.cells.duplicate()
	for i: int in range(recovery.size()/3): recovery[i*3+2]=edit.before[i]
	inverse=await submit({"kind":"edit","cells":recovery,"expected_before":edit.after})
	check(inverse.get("status")=="completed" and inverse.get("applied")==stopped_count,"confirmed Stop prefix can be reversed safely")
	capture=await submit({"kind":"capture","region":Rect2i(120,120,128,128)})
	var empty := PackedInt32Array(); empty.resize(16384); empty.fill(0)
	check(capture.get("materials")==empty,"recovered cancellation has no hidden tail")
	for size: int in [512,1024,2048]:
		if not await install(size): return
		var area := Rect2i(size-256,size-256,256,256)
		edit=await submit({"kind":"edit","cells":rectangle(area,2)})
		check(edit.get("status")=="completed" and edit.get("applied")==65536,"65536-cell edit on %d world" % size)
		measurements.append({"extent":size,"cells":65536,"slices":edit.get("slices"),"elapsed_usec":edit.get("elapsed_usec"),"maximum_slice_usec":edit.get("maximum_slice_usec")})
		capture=await submit({"kind":"capture","region":area})
		wanted.resize(65536); wanted.fill(2)
		check(capture.get("materials")==wanted,"complete stored readback on %d world" % size)
	if not await install(512): return
	var maximum := rectangle(Rect2i(0,0,512,512),2)
	edit=await submit({"kind":"edit","cells":maximum})
	check(edit.get("status")=="completed" and edit.get("applied")==262144,"maximum operation completes")
	measurements.append({"extent":512,"cells":262144,"slices":edit.get("slices"),"elapsed_usec":edit.get("elapsed_usec"),"maximum_slice_usec":edit.get("maximum_slice_usec")})
	maximum.append_array([0,512,2])
	check(worker.paint_queue(request({"kind":"edit","cells":maximum})).status=="refused","maximum plus one refuses at admission")
	check(worker.paint_queue(request({"kind":"capture","region":Rect2i(0,0,513,512)})).status=="refused","sample memory cap refuses")
	var data := Setup.fresh(PackedInt32Array(wb.applied.liquid_policy),Vector2i(512,512))
	data.actors=[Setup.instance(Setup.BARREL,1,Vector2(250,250))]
	data.next_id=2
	var old_generation: int = worker.paint_state().generation
	check(wb.apply(data) and await wait_for(func()->bool:return not wb.busy() and worker.paint_state().generation>old_generation),"protected body installed")
	edit=await submit({"kind":"edit","cells":PackedInt32Array([200,250,58,250,250,58])})
	check(edit.get("status")=="refused" and edit.get("applied")==0,"body mask refuses whole edit before unprotected prefix")
	capture=await submit({"kind":"capture","region":Rect2i(250,250,1,1)})
	check(capture.get("status")=="refused" and capture.get("materials").is_empty(),"body mask never masquerades as copied stored Wall")
	if not await install(512): return
	var replacing_cells := rectangle(Rect2i(10,10,256,256),58)
	var retiring_request := request({"kind":"edit","cells":replacing_cells})
	var retiring_admission: Dictionary = worker.paint_queue(retiring_request)
	if not check(retiring_admission.status=="queued","replacement race queued"): return
	var stale_source := request({"kind":"edit","cells":PackedInt32Array([100,100,58])})
	var replacement := Setup.fresh(PackedInt32Array(wb.applied.liquid_policy),Vector2i(512,512))
	var started: bool = wb.apply(replacement)
	if not started: worker.paint_stop()
	edit=await result()
	# Replacement preparation runs on the main thread while the old owner may
	# still execute a valid prefix. Its receipt must describe that old World;
	# isolation requires a clean replacement, not a timing-dependent zero prefix.
	replacement_retirement = edit.duplicate(true)
	for key: String in ["cells","before","after"]: replacement_retirement.erase(key)
	var applied_count := int(edit.get("applied",-1))
	var terminal := str(edit.get("status",""))
	check(edit.get("operation_id")==retiring_admission.operation_id
		and edit.get("generation")==retiring_request.expected_generation
		and edit.get("backend")=="CyberNativeCellWorld","replacement receipt identifies the retired native operation")
	check((terminal in ["cancelled","invalidated"] and applied_count==0)
		or (terminal=="partial" and applied_count>0 and applied_count<65536
			and edit.get("termination") in ["cancelled","invalidated"])
		or (terminal=="completed" and applied_count==65536),"retired World reports its truthful terminal prefix")
	var actual_before: PackedInt32Array = edit.get("before",PackedInt32Array())
	var actual_after: PackedInt32Array = edit.get("after",PackedInt32Array())
	check(applied_count>=0 and edit.get("requested_cells")==65536
		and int(edit.get("checked",-1))>=applied_count and int(edit.get("checked",-1))<=65536
		and edit.get("changed")==applied_count and actual_before.size()==applied_count
		and actual_after.size()==applied_count and actual_before.count(0)==applied_count
		and actual_after.count(58)==applied_count
		and edit.get("cells",PackedInt32Array())==replacing_cells.slice(0,maxi(0,applied_count)*3),
		"retired receipt preserves every confirmed old-World cell and count")
	if not started: check(wb.apply(replacement),"replacement admitted after Stop")
	check(await wait_for(func()->bool:return not wb.busy() and worker.paint_state().generation>int(stale_source.expected_generation)),"new native World installed")
	check(worker.paint_queue(stale_source).status=="refused","old source remains invalid after replacement")
	capture=await submit({"kind":"capture","region":Rect2i(0,0,512,512)})
	var replacement_cells: PackedInt32Array = capture.get("materials",PackedInt32Array())
	check(capture.get("status")=="completed" and capture.get("generation")!=retiring_request.expected_generation
		and replacement_cells.size()==262144 and replacement_cells.count(0)==262144,
		"entire replacement native World is Empty with no retired edit leakage")
func run() -> void:
	source_identity=sources()
	var configured := int(OS.get_environment("PAINT_TEST_WORKERS"))
	if configured in [1,4]: ProjectSettings.set_setting("cybersand/native_worker_threads",configured)
	set_meta("cybersand_feature","shared_workbench")
	host=load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	wb=host.shared_workbench
	worker=host.simulation_worker
	if wb == null:
		check(false,"Workbench mount failed")
		host.queue_free()
		await process_frame
		quit(1)
		return
	if check(await wait_for(func()->bool:return not wb.applied.is_empty() and worker.paint_state().generation>=0,60000),"ordinary native Workbench installed"):
		var snapshot: CyberSimulationSnapshot = worker.take_latest_snapshot(-1)
		check(snapshot != null and (configured not in [1,4] or snapshot.scheduler_thread_capacity_hint==configured),"actual native worker capacity matches requested run")
		await test_native()
	host.queue_free()
	await process_frame
	await process_frame
	check(source_identity==sources(),"tested source and native bytes unchanged during execution")
	print("PAINT_EDITOR_NATIVE ",JSON.stringify({"checks":checks,"failures":failures,"workers":configured,"measurements":measurements,"native_material_witnesses":witnesses,"witness_sha256":JSON.stringify(witnesses).sha256_text(),"source_identity":source_identity,"replacement_retirement":replacement_retirement,"cancellation_observations":cancellation_observations,"deterministic_cancellation":deterministic_cancellation}))
	quit(int(not failures.is_empty()))
