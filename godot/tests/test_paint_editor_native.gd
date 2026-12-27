extends SceneTree

# Actual existing worker/native World. No RG8 render samples are material identity.
const Setup = preload("res://scripts/workbench_setup.gd")
const Executor = preload("res://scripts/workbench_paint_editor_executor.gd")
const Profiles = preload("res://scripts/player_environment_profiles.gd")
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
var contract_gate_witnesses: int = 0
var same_cycle_witnesses: Array[Dictionary] = []
var real_owner_witnesses: Array[Dictionary] = []
func sources() -> Dictionary:
	var out := {}
	for name: String in ["main.gd","simulation_worker.gd","shared_workbench.gd","workbench_setup.gd","workbench_paint_editor_executor.gd","workbench_paint_editor_controller.gd","workbench_paint_editor_history.gd","workbench_paint_editor_shapes.gd","workbench_paint_procedural.gd","workbench_paint_editor_overlay.gd"]:
		out[name]=FileAccess.get_sha256("res://scripts/"+name)
	out["test_paint_editor_native.gd"]=FileAccess.get_sha256("res://tests/test_paint_editor_native.gd")
	if OS.get_name()=="Windows":
		out["native_windows"]=FileAccess.get_sha256("res://addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll")
	else:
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
	out.expected_authoring_generation = int(state.authoring_generation)
	return out
func result() -> Dictionary:
	if not check(await wait_for(func() -> bool: return worker.paint_state().receipt_ready),"native acknowledgement arrives"): return {}
	return worker.paint_take_result()
func submit(values: Dictionary) -> Dictionary:
	var admission: Dictionary = worker.paint_queue(request(values))
	if not check(admission.status == "queued", "native request admitted: " + str(admission)): return admission
	var receipt: Dictionary = await result()
	if receipt.get("status") == "completed":
		if OS.get_environment("CYBERSAND_PAINT_NATIVE_SLICES") == "1":
			check(int(receipt.get("native_slice_calls",0)) == int(receipt.slices), "every successful step used native slice ABI")
		else:
			check(not receipt.has("native_slice_calls"), "control retains original receipt shape")
		if OS.get_environment("CYBERSAND_PAINT_NATIVE_BURST") == "1":
			var profile: Dictionary = receipt.get("native_burst_profile",{})
			check(int(profile.get("maximum_steps_per_cycle",0)) in [1,2,3,4]
				and int(profile.get("maximum_apply_steps_per_cycle",-1)) in [0,1,2,3,4]
				and int(profile.get("hard_step_limit",0)) == 4
				and int(profile.get("soft_budget_usec",0)) == 6000,
				"native burst retains bounded owner quantum")
		else:
			check(not receipt.has("native_burst_profile"), "single-step modes retain receipt shape")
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
	var expected_roster := preload("res://tests/district_catalogue.gd").expected_paint_palette()
	check(palette == expected_roster and 0 in palette and 167 in palette and 185 in palette and 197 in palette and 234 in palette and 235 in palette and 236 in palette and 237 in palette and 10 not in palette,"full compiled native roster")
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
	# The first invalid item lives in slice two, after a full valid slice.
	# Complete preflight still must refuse with no writes anywhere.
	var crossing := rectangle(Rect2i(110,110,128,33),58)
	crossing[4096*3] = crossing[4095*3]
	crossing[4096*3+1] = crossing[4095*3+1]
	edit = await submit({"kind":"edit","cells":crossing})
	check(edit.get("status") == "refused" and edit.get("checked") == 4096 and edit.get("applied") == 0, "cross-slice duplicate refuses full operation")
	capture = await submit({"kind":"capture","region":Rect2i(110,110,128,33)})
	check(capture.get("materials",PackedInt32Array()).count(0) == 4224,"cross-slice refusal leaves full area unchanged")
	var large := rectangle(Rect2i(120,120,128,128),2)
	var gates: bool = OS.get_environment("CYBERSAND_PAINT_CONTRACT_GATES") == "1"
	if gates:
		if not check(worker.paint_contract_arm_gate("before_consume"), "pre-consume barrier armed"): return
		if not check(await wait_for(func()->bool:return worker.paint_contract_gate_engaged(),15000),
			"owner reached actual pre-consume barrier"): return
	check(worker.paint_queue(request({"kind":"edit","cells":large})).status=="queued","large shape admitted")
	check(not worker.queue_emit_cells(PackedInt32Array([2,2]),58),"legacy brush cannot interleave")
	check(worker.paint_queue(request({"kind":"edit","cells":large})).status=="refused","single bounded operation slot")
	worker.paint_stop()
	if gates: check(worker.paint_contract_release_gate(), "pre-consume barrier released")
	edit=await result()
	check(edit.get("status")=="cancelled" and edit.get("applied")==0,"Stop during preflight writes nothing")
	if gates:
		contract_gate_witnesses += 1
		if not check(worker.paint_contract_arm_gate("after_first_write"), "first-write barrier armed"): return
	var stopping_request := request({"kind":"edit","cells":large})
	var stopping_admission: Dictionary = worker.paint_queue(stopping_request)
	if not check(stopping_admission.status=="queued","large shape retry admitted"): return
	if gates:
		if not check(await wait_for(func()->bool:return worker.paint_contract_gate_engaged(),15000),
			"owner reached actual first-write barrier"):
			worker.paint_stop()
			worker.paint_contract_release_gate()
			return
	else:
		check(await wait_for(func()->bool:return int(worker.paint_state().get("applied",0))>=4096),"native application prefix observed")
	var before_stop: Dictionary = worker.paint_state()
	var stop_requested_usec := Time.get_ticks_usec()
	var stop_response: Dictionary = worker.paint_stop()
	if gates:
		check(not bool(stop_response.get("acknowledged",true)), "Stop has an inflight acknowledged native prefix")
		check(worker.paint_contract_release_gate(), "first-write barrier released")
	edit=await result()
	var stop_observation := {"before_stop":before_stop,"stop_response":stop_response,
		"contract_gate":gates,"stop_requested_usec":stop_requested_usec,"receipt_observed_usec":Time.get_ticks_usec(),"receipt":compact_receipt(edit)}
	cancellation_observations.append(stop_observation)
	print("PAINT_STOP_OBSERVATION ",JSON.stringify(stop_observation))
	var stopped_count := int(edit.get("applied",-1))
	var stopped_status := str(edit.get("status",""))
	check(stop_response.get("epoch")==int(before_stop.epoch)+1
		and edit.get("operation_id")==stopping_admission.operation_id and edit.get("generation")==stopping_request.expected_generation
		and edit.get("observed_generation")==stopping_request.expected_generation and edit.get("tick")==stopping_request.expected_tick
		and edit.get("backend")=="CyberNativeCellWorld" and edit.get("recovery_possible",false),
		"Stop observation and receipt identify the same recoverable native operation")
	if gates:
		# The owner barrier is inside the native step, before public progress is
		# refreshed. The native receipt, not stale UI progress, proves this prefix.
		check(stopped_status=="partial" and stopped_count==4096 and edit.get("termination")=="cancelled",
			"first-write barrier retains exactly one original 4096-cell slice")
		check(edit.get("cells",PackedInt32Array()).size()==4096*3
			and edit.get("before",PackedInt32Array()).size()==4096
			and edit.get("after",PackedInt32Array()).size()==4096, "exact cancellation prefix receipt")
		contract_gate_witnesses += 1
	else:
		check(before_stop.get("operation_id")==stopping_admission.operation_id and int(before_stop.get("applied",-1))>=4096,
			"ordinary Stop observes the same native application prefix")
		# A process-frame observation may arrive after completion; a finite
		# executing slice may finish. Preserve the truthful completed outcome.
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
# These tests intentionally hold the actual worker after its first real
# application slice. The one-shot diagnostic continuation is not performance
# evidence; real uninstrumented burst execution is measured separately.
func test_same_cycle() -> void:
	if OS.get_environment("CYBERSAND_PAINT_CONTRACT_SAME_CYCLE") != "1": return
	for mode: String in ["continue","stop","settings","authoring","policy","transition","stop"]:
		if not await install(512): return
		var area := Rect2i(120,120,128,128)
		var cells := rectangle(area,58)
		if not check(worker.paint_contract_arm_gate("after_first_write"),mode+" diagnostic barrier armed"): return
		var admitted: Dictionary = worker.paint_queue(request({"kind":"edit","cells":cells}))
		if not check(admitted.get("status")=="queued",mode+" actual edit admitted"): return
		if not check(await wait_for(func()->bool:return worker.paint_contract_gate_engaged(),15000),
				mode+" first application held"):
			worker.paint_stop()
			worker.paint_contract_release_gate()
			return
		var fence_requested_usec: int = Time.get_ticks_usec()
		match mode:
			"stop": worker.paint_stop()
			"settings":
				check(worker.queue_player_environment_profile(Profiles.preset(Profiles.PRESET_CURRENT)),
					"real settings revision changed between native application slices")
			"authoring","policy","transition":
				check(worker.paint_contract_inject_fence(mode),mode+" simulated owner-context fence injected")
		check(worker.paint_contract_release_gate(),mode+" diagnostic barrier released")
		var receipt: Dictionary = await result()
		var fence_to_receipt_usec: int = Time.get_ticks_usec()-fence_requested_usec
		var profile: Dictionary = receipt.get("native_burst_profile",{})
		check(int(profile.get("maximum_steps_per_cycle",0)) in [2,3,4] and int(profile.get("hard_step_limit",0))==4 and int(profile.get("soft_budget_usec",0))==6000,mode+" same-cycle diagnostic retains four-step cap")
		var witness: Dictionary = receipt.get("same_cycle_fence",{})
		if not check(witness.get("diagnostic_timing_override",false)
				and int(witness.get("first_step",0))==1 and int(witness.get("second_step",0))==2
				and int(witness.get("applied_before",-1))==4096,mode+" same-cycle second step witnessed"):
			return
		var prefix: int = int(receipt.get("applied",-1))
		if mode == "continue":
			check(int(witness.get("applied_after",-1))==8192 and receipt.get("status")=="completed"
				and prefix==16384,"two actual application slices in a single diagnostic owner cycle")
		else:
			var reason: String = str(receipt.get("reason",""))
			var expected_reason: String = {"stop":"Operation cancelled.",
				"settings":"Construction settings changed.","authoring":"Authoring history was replaced.",
				"policy":"The installed scenario changed its painting permission.",
				"transition":"The canvas is changing."}[mode]
			check(int(witness.get("applied_after",-1))==4096 and prefix==4096
				and receipt.get("status")=="partial" and reason==expected_reason,
				mode+" next same-cycle slice refuses without extra writes")
		var exact: PackedInt32Array = receipt.get("cells",PackedInt32Array())
		var before: PackedInt32Array = receipt.get("before",PackedInt32Array())
		var after: PackedInt32Array = receipt.get("after",PackedInt32Array())
		if not check(prefix>0 and exact==cells.slice(0,prefix*3) and before.size()==prefix
				and before.count(0)==prefix and after.size()==prefix and after.count(58)==prefix,
				mode+" exact acknowledged native prefix"): return
		var captured: Dictionary = await submit({"kind":"capture","region":area})
		var ids: PackedInt32Array = captured.get("materials",PackedInt32Array())
		var ordered_prefix: bool = ids.size()==16384
		for i: int in range(ids.size()):
			if ids[i] != (58 if i<prefix else 0): ordered_prefix=false; break
		check(ordered_prefix,mode+" entire ordered native prefix and untouched tail")
		var applied_hash: String = witnesses.back().sha256 if not witnesses.is_empty() else ""
		for i: int in range(prefix): exact[i*3+2]=before[i]
		var inverse: Dictionary = await submit({"kind":"edit","cells":exact,"expected_before":after})
		check(inverse.get("status")=="completed",mode+" inverse recovery completed")
		captured = await submit({"kind":"capture","region":area})
		ids = captured.get("materials",PackedInt32Array())
		check(ids.size()==16384 and ids.count(0)==16384,mode+" entire native region restored")
		var row: Dictionary = witness.duplicate(true)
		row.mode = mode
		row.receipt_status = receipt.get("status")
		row.applied = prefix
		row.fence_to_observed_receipt_usec=fence_to_receipt_usec
		row.applied_material_sha256=applied_hash
		row.restored_material_sha256=witnesses.back().sha256 if not witnesses.is_empty() else ""
		row.maximum_steps_per_cycle=int(profile.get("maximum_steps_per_cycle",0))
		row.maximum_apply_steps_per_cycle=int(profile.get("maximum_apply_steps_per_cycle",0))
		same_cycle_witnesses.append(row)


# Separate from the injected fence oracle above. These are actual ordinary
# Workbench admission/installation paths while a real native write is held.
# Flatten cannot legally adopt a baseline with the paint slot outstanding.
# A World change may be queued, but generation changes only at an owner
# boundary. The old receipt must retire at its original generation first.
func real_boundary_begin(cells: PackedInt32Array,label: String) -> bool:
	if not check(worker.paint_contract_arm_gate("after_first_write"),label+" first-write barrier armed"): return false
	var admitted: Dictionary=worker.paint_queue(request({"kind":"edit","cells":cells}))
	if not check(admitted.get("status")=="queued",label+" real edit queued"):
		worker.paint_stop()
		return false
	if not check(await wait_for(func()->bool:return worker.paint_contract_gate_engaged(),15000),label+" first real native slice held"):
		worker.paint_stop()
		worker.paint_contract_release_gate()
		return false
	return true

func exact_real_boundary(receipt: Dictionary,cells: PackedInt32Array,prefix: int,next_prefix: int,label: String) -> bool:
	var w: Dictionary=receipt.get("same_cycle_fence",{})
	var p: Dictionary=receipt.get("native_burst_profile",{})
	var before: PackedInt32Array=receipt.get("before",PackedInt32Array())
	var after: PackedInt32Array=receipt.get("after",PackedInt32Array())
	return check(w.get("diagnostic_timing_override",false) and int(w.get("first_step",0))==1
		and int(w.get("second_step",0))==2 and int(w.get("applied_before",-1))==4096
		and int(w.get("applied_after",-1))==next_prefix and int(receipt.get("applied",-1))==prefix
		and int(p.get("maximum_steps_per_cycle",0)) in [2,3,4] and int(p.get("hard_step_limit",0))==4
		and int(p.get("soft_budget_usec",0))==6000
		and receipt.get("cells")==cells.slice(0,prefix*3)
		and before.size()==prefix and before.count(0)==prefix and after.size()==prefix and after.count(58)==prefix,
		label+" exact real next-slice native prefix")

func test_real_owner_boundaries() -> void:
	if OS.get_environment("CYBERSAND_PAINT_CONTRACT_SAME_CYCLE")!="1": return
	if not await install(512): return
	var area:=Rect2i(120,120,128,128)
	var cells:=rectangle(area,58)
	if not await real_boundary_begin(cells,"ordinary flatten exclusion"): return
	var held: Dictionary=worker.paint_state()
	var flatten_denial: Dictionary=wb.request_flatten(512*512*2)
	var native_denial: Dictionary=worker.material_capture_request(int(held.generation),512*512*2)
	var concurrent_denial: Dictionary=worker.paint_queue(request({"kind":"edit",
		"cells":PackedInt32Array([121,121,58]),"protected":[Rect2i(121,121,1,1)]}))
	var guards_ok: bool=not flatten_denial.get("ok",false) and not native_denial.get("ok",false) \
		and str(native_denial.get("reason","")).contains("pending paint") \
		and concurrent_denial.get("status")=="refused" and not worker.queue_emit_cells(PackedInt32Array([121,121]),58) \
		and int(worker.paint_state().authoring_generation)==int(held.authoring_generation) \
		and not wb.is_flatten_pending()
	check(guards_ok,"actual flatten, protected edit and legacy writer cannot interleave with held native owner")
	check(worker.paint_contract_release_gate(),"ordinary flatten exclusion barrier released")
	var receipt: Dictionary=await result()
	if not exact_real_boundary(receipt,cells,16384,8192,"guarded continuation"): return
	if not check(receipt.get("status")=="completed" and int(receipt.native_burst_profile.maximum_apply_steps_per_cycle)>=2,
		"two actual native application slices continue after refused competing authoring"): return
	var captured: Dictionary=await submit({"kind":"capture","region":area})
	var ids: PackedInt32Array=captured.get("materials",PackedInt32Array())
	if not check(ids.size()==16384 and ids.count(58)==16384,"guarded continuation exact entire material plane"): return
	var inverse: PackedInt32Array=cells.duplicate()
	for i: int in range(2,inverse.size(),3): inverse[i]=0
	var undone: Dictionary=await submit({"kind":"edit","cells":inverse,"expected_before":receipt.after})
	check(undone.get("status")=="completed","real guarded edit inverse completes")
	captured=await submit({"kind":"capture","region":area})
	ids=captured.get("materials",PackedInt32Array())
	if not check(ids.size()==16384 and ids.count(0)==16384,"real guarded edit entire region restored"): return
	var stale_authoring: Dictionary=request({"kind":"edit","cells":PackedInt32Array([120,120,58])})
	if not check(wb.request_flatten(512*512*2).get("ok",false),"ordinary Flatten admitted only after retirement"): return
	if not check(await wait_for(func()->bool:
		return not wb.is_flatten_pending() and int(worker.paint_state().authoring_generation)>int(stale_authoring.expected_authoring_generation),
		60000),"ordinary Flatten actually adopted a new authoring generation"): return
	var flattened: Dictionary=wb.get_flatten_status()
	var stale_denial: Dictionary=worker.paint_queue(stale_authoring)
	check(flattened.get("status")=="complete" and stale_denial.get("status")=="refused"
		and str(stale_denial.get("reason","")).contains("authored baseline changed"),
		"old authoring generation refused by actual worker admission")
	real_owner_witnesses.append({"mode":"flatten_admission_and_adoption","guards_ok":guards_ok,
		"authoring_before":int(stale_authoring.expected_authoring_generation),
		"authoring_after":int(worker.paint_state().authoring_generation),"stale_reason":str(stale_denial.get("reason","")),
		"diagnostic":receipt.same_cycle_fence,"applied":receipt.applied,"restored_sha256":witnesses.back().sha256})
	for protect: bool in [false,true]:
		if not await install(512): return
		var label: String="protected_replacement" if protect else "world_replacement"
		var replacement: Dictionary=Setup.fresh(PackedInt32Array(wb.applied.liquid_policy),Vector2i(512,512))
		if protect:
			replacement.actors=[Setup.instance(Setup.BARREL,1,Vector2(250,250))]
			replacement.next_id=2
		var stale_source: Dictionary=request({"kind":"edit","cells":PackedInt32Array([120,120,58])})
		if not await real_boundary_begin(cells,label): return
		var before_epoch: int=int(worker.paint_state().epoch)
		# Actual ordinary Workbench Apply calls queue_lab on Main; the held
		# owner cannot install that generation before retiring this prefix.
		var requested_usec: int=Time.get_ticks_usec()
		var started: bool=wb.apply(replacement)
		var fence_advanced: bool=int(worker.paint_state().epoch)>before_epoch
		check(started and fence_advanced,label+" actual Main replacement queued before second slice")
		if not started or not fence_advanced: worker.paint_stop()
		check(worker.paint_contract_release_gate(),label+" diagnostic barrier released")
		receipt=await result()
		var latency: int=Time.get_ticks_usec()-requested_usec
		if not exact_real_boundary(receipt,cells,4096,4096,label): return
		check(receipt.get("status")=="partial" and receipt.get("termination")=="cancelled"
			and receipt.get("reason")=="Operation cancelled."
			and int(receipt.get("generation",-1))==int(stale_source.expected_generation)
			and int(receipt.get("observed_generation",-1))==int(stale_source.expected_generation),
			label+" exact receipt remains bound to the retired World")
		if not started: return
		if not check(await wait_for(func()->bool:
			return not wb.busy() and int(worker.paint_state().generation)>int(stale_source.expected_generation),60000),
			label+" actual replacement generation installed"): return
		var rejection: Dictionary=worker.paint_queue(stale_source)
		check(rejection.get("status")=="refused",label+" stale source cannot write replacement")
		var region: Rect2i=Rect2i(120,120,128,32) if protect else Rect2i(0,0,512,512)
		captured=await submit({"kind":"capture","region":region})
		ids=captured.get("materials",PackedInt32Array())
		var isolated: bool=ids.size()==region.get_area() and ids.count(0)==ids.size()
		check(isolated,label+" replacement has no old applied prefix")
		var protection_pass: bool=false
		if protect:
			var edit: Dictionary=await submit({"kind":"edit","cells":PackedInt32Array([200,250,58,250,250,58])})
			var free_cell: Dictionary=await submit({"kind":"capture","region":Rect2i(200,250,1,1)})
			var masked_cell: Dictionary=await submit({"kind":"capture","region":Rect2i(250,250,1,1)})
			protection_pass=edit.get("status")=="refused" and int(edit.get("applied",-1))==0 \
				and free_cell.get("materials")==PackedInt32Array([0]) and masked_cell.get("status")=="refused" \
				and masked_cell.get("materials",PackedInt32Array()).is_empty()
			check(protection_pass,"actual replacement actor protection refuses even the unprotected prefix")
		real_owner_witnesses.append({"mode":label,"diagnostic":receipt.same_cycle_fence,
			"applied":receipt.applied,"old_generation":int(stale_source.expected_generation),
			"new_generation":int(worker.paint_state().generation),"epoch_advanced":fence_advanced,
			"stale_refused":rejection.get("status")=="refused","replacement_isolated":isolated,
			"protection_pass":protection_pass,"fence_to_observed_receipt_usec":latency})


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
		await test_same_cycle()
		await test_real_owner_boundaries()
	host.queue_free()
	await process_frame
	await process_frame
	check(source_identity==sources(),"tested source and native bytes unchanged during execution")
	print("PAINT_EDITOR_NATIVE ",JSON.stringify({"checks":checks,"failures":failures,"workers":configured,"measurements":measurements,"native_material_witnesses":witnesses,"witness_sha256":JSON.stringify(witnesses).sha256_text(),"source_identity":source_identity,"replacement_retirement":replacement_retirement,"cancellation_observations":cancellation_observations,"deterministic_cancellation":deterministic_cancellation,"contract_gate_witnesses":contract_gate_witnesses,"same_cycle_witnesses":same_cycle_witnesses,"real_owner_witnesses":real_owner_witnesses,"native_burst":OS.get_environment("CYBERSAND_PAINT_NATIVE_BURST") == "1"}))
	quit(int(not failures.is_empty()))
