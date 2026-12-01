extends SceneTree
## Pure contract regression. Synthetic copied material captures are not native
## execution evidence; the owning Art-session fixture qualifies real execution.
const Review = preload("res://scripts/creative_plan_review.gd")
const Context = preload("res://scripts/art_world_context.gd")
const Proposal = preload("res://scripts/art_authoring_proposal.gd")
const Preview = preload("res://scripts/art_authoring_preview.gd")
const OWNER := 71
var checks := 0
var failures: Array = []

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error(label)

func fixture(narrow := false, polyline := false) -> Dictionary:
	var region := Rect2i(0,0,32,32)
	var material := PackedInt32Array()
	material.resize(1024)
	material.fill(0)
	var policy := {"extent":Vector2i(32,32),"region":region,"protected":[],"allowed":[58],
		"allow_destructive":false,"objective":"Review a three-part native construction","style":"",
		"complexity":"balanced","variation":0.0,"pinned_constraints":[],
		"include_native_summary":true,"include_knowledge":false,"material_names":{58:"Hard Wall"}}
	var capture := {"kind":"capture","status":"completed","backend":"CyberNativeCellWorld","region":region,
		"materials":material,"generation":9,"observed_generation":9,"revision":11,"tick":0,"authoring_generation":3}
	var context := Context.build(capture,policy)
	var raw := {"schema":Proposal.SCHEMA,"title":"Finite reviewed structure","summary":"Synthetic contract specimen",
		"stages":[
			{"id":"base","title":"Foundation","depends_on":[],"operations":[
				{"shape":"rectangle","x0":2,"y0":22,"x1":25,"y1":23,"material":58}]},
			{"id":"pier","title":"Supporting pier","depends_on":["base"],"operations":[
				{"shape":"rectangle","x0":4,"y0":8,"x1":5,"y1":21,"material":58}]},
			{"id":"span","title":"Gallery","depends_on":["pier"],"operations":[
				{"shape":"rectangle","x0":4,"y0":8,"x1":24,"y1":9,"material":58}]}]}
	if narrow: raw.region = [1,1,30,30]
	if polyline:
		raw.stages[2].operations = [{"shape":"polyline","points":[[4,8],[24,8],[24,12]],"width":1,"material":58}]
	var compiled := Proposal.compile(raw,context,policy)
	if not compiled.get("ok",false): return {"ok":false,"error":compiled.get("error","compile failed")}
	var projection := Preview.new()
	if not projection.configure(compiled,context): return {"ok":false,"error":projection.result.get("error","preview failed")}
	var after: Array = []
	var watchdog := 0
	while projection.active and watchdog < 64:
		var previous := int(projection._index)
		projection.poll()
		watchdog += 1
		if int(projection._index) > previous:
			var observed: Dictionary = capture.duplicate(true)
			observed.materials = projection.predicted_materials()
			observed.revision = int(capture.revision)+after.size()+1
			observed.authoring_generation = int(capture.authoring_generation)+after.size()+1
			after.append(Context.build(observed,policy))
	var preview: Dictionary = projection.result.duplicate(true)
	var review := Review.art_review(compiled,preview,context,0,Context.policy_digest(policy))
	return {"ok":review.get("ok",false),"error":review.get("error",""),"compiled":compiled,
		"preview":preview,"context":context,"after":after,"review":review,"policy":policy,"preview_owner":projection}

func live(f: Dictionary, index: int) -> Dictionary:
	var observed: Dictionary = f.context if index == 0 else f.after[index-1]
	return Review.art_review(f.compiled,f.preview,observed,index,Context.policy_digest(f.policy))

func grant(f: Dictionary) -> RefCounted:
	var result := Review.new()
	check(result.prepare(f.review,OWNER).ok,"Preparing review succeeds without executing")
	check(not result.snapshot().active and result.snapshot().state == "reviewed","Preparation carries no native authority")
	check(result.authorize(f.review.fingerprint,live(f,0),OWNER,100).ok,"Explicit unchanged owner approval arms finite grant")
	return result

func receipt(f: Dictionary, index: int) -> Dictionary:
	var expected: Dictionary = f.preview.stages[index]
	var observed: Dictionary = f.after[index]
	return {"status":"completed","verified":true,"stage":f.compiled.stages[index].id,
		"proposal_digest":f.compiled.proposal_digest,"checked":int(expected.requested),
		"changed":int(expected.predicted_changed),"unchanged":int(expected.predicted_unchanged),
		"excluded":0,"refused":0,"observed_source":observed.source.duplicate(true),
		"materials_sha256":observed.inspector.materials_sha256}

func test_review(f: Dictionary) -> void:
	check(f.review.stage_count == 3 and f.review.total_stage_count == 3,"Review exposes finite ordered stage count")
	check(f.review.operations == f.compiled.budget.operations,"Review reports actual native expanded operation count")
	check(f.review.candidate_cells == f.compiled.budget.candidate_cells,"Review reports exact admitted raster bound")
	check(f.review.requested_cells == f.preview.requested,"Review separates native requested accounting")
	check(f.review.predicted_changed == f.preview.predicted_changed,"Review separates predicted changes")
	check(f.review.scope == [0,0,32,32] and f.review.allowed_materials == [58],"Review reports actual region and palette")
	check(f.review.duration_msec == 120000,"Review exposes finite two-minute execution limit")
	check("incremental" in f.review.summary and "Stop" in f.review.summary,"Review discloses partial-prefix semantics")
	check(Review.art_review(f.compiled,f.preview,f.context,0).fingerprint == f.review.fingerprint,"Review fingerprint is deterministic")
	var detached: Dictionary = f.review.duplicate(true)
	detached.stages[0].bounds[0] = 999
	check(f.review.stages[0].bounds[0] != 999,"Returned review is detached data")
	var optional: Dictionary = f.context.duplicate(true)
	optional.inspector["next_request_image_inspected"] = true
	optional["disclosure_digest"] = "subsequent request preparation"
	check(Review.art_review(f.compiled,f.preview,optional,0).fingerprint == f.review.fingerprint,"Unrelated disclosure preparation cannot rewrite construction review")
	check(not Review.capability("architecture").sequence_supported,"Architecture explicitly has no whole-plan execution capability")
	check(Review.capability("art").sequence_supported and not Review.capability("art").provider_authority,"Art capability grants no provider authority")
	var unsupported: Dictionary = f.review.duplicate(true)
	unsupported.workspace = "architecture"
	check(not Review.new().prepare(unsupported,OWNER).ok,"Unsupported workspace cannot reuse Art approval review")
	var narrowed := fixture(true,true)
	check(narrowed.ok,"Narrowed proposal region and native-expanded polyline remain supported")
	if narrowed.ok:
		check(narrowed.review.scope == [1,1,30,30] and narrowed.review.capture_region == [0,0,32,32],"Narrower construction scope stays distinct from captured area")
		check(narrowed.compiled.stages[2].budget.operations > narrowed.compiled.stages[2].operations.size(),"Polyline fixture exercises actual expansion")
		check(narrowed.review.operations == narrowed.compiled.budget.operations,"Expanded polyline accounting is retained exactly")

func test_authority(f: Dictionary) -> void:
	var actual_owner := RefCounted.new()
	var actual_id := actual_owner.get_instance_id()
	var actual_grant := Review.new()
	check(actual_id != 0 and actual_grant.prepare(f.review,actual_id).ok,
		"Real RefCounted session ID is accepted even when its high bit makes the Variant integer negative")
	check(actual_grant.authorize(f.review.fingerprint,f.review,actual_id,100).ok,
		"Real RefCounted owner can explicitly authorize its review")
	check(not Review.new().prepare(f.review,0).ok,"Null owner identity is refused")
	var sequence := Review.new()
	check(not sequence.authorize(f.review.fingerprint,f.review,OWNER,100).ok,"Approval cannot exist before explicit review preparation")
	check(sequence.prepare(f.review,OWNER).ok,"Session can prepare review")
	check(not sequence.authorize(f.review.fingerprint,f.review,OWNER+1,100).ok,"Foreign session cannot authorize review")
	check(sequence.snapshot().state == "reviewed","Foreign owner refusal does not consume the legitimate review")
	check(sequence.authorize(f.review.fingerprint,f.review,OWNER,100).ok,"Original session can authorize its own review")
	check(not sequence.authorize(f.review.fingerprint,f.review,OWNER,100).ok,"Repeated approval is not a second grant")
	check(sequence.snapshot().state == "authorized","Duplicate approval does not create or replace active work")
	var saved: Dictionary = sequence.snapshot()
	check(not Review.new().prepare(saved,OWNER).ok,"Serialized grant state cannot be reopened as a review")
	check(not Review.new().authorize(f.review.fingerprint,f.review,OWNER,100).ok,"Fresh process has no restored authority")
	var other := Review.new()
	check(other.prepare(f.review,OWNER+1).ok and not other.snapshot().active,"Reusable plan may be reviewed elsewhere without carrying authority")
	check(not sequence.take_stage(live(f,0),OWNER+1,101).ok,"Foreign owner cannot consume a stage")
	check(sequence.take_stage(live(f,0),OWNER,101).ok,"Stage permit is consumed once immediately before native admission")
	check(not sequence.take_stage(live(f,0),OWNER,102).ok,"Duplicate stage admission refuses during execution")
	check(sequence.snapshot().next_index == 0 and sequence.snapshot().state == "executing","Duplicate does not advance or lose the acknowledged in-flight stage")
	check(not sequence.prepare(f.review,OWNER).ok,"Active finite grant cannot be replaced by another review")
	check(sequence.verify_stage(receipt(f,0),f.after[0],OWNER,103).ok,"Only verified stage readback advances the grant")
	check(not sequence.verify_stage(receipt(f,0),f.after[0],OWNER,104).ok,"Duplicate native receipt cannot advance twice")
	check(sequence.snapshot().next_index == 1,"Receipt replay preserves correct next stage")
	var snapshot: Dictionary = sequence.snapshot()
	snapshot.verified_stages.append("forged")
	check("forged" not in sequence.snapshot().verified_stages,"Published status cannot mutate private verified-prefix state")
	sequence.revoke("Owner cancelled")
	check(not sequence.take_stage(live(f,1),OWNER,105).ok and not sequence.snapshot().active,"Revoked approval cannot construct the remaining suffix")
	check(sequence.snapshot().verified_stages == ["base"],"Revocation retains already verified prefix identity")

func test_mutations(f: Dictionary) -> void:
	for attack: String in ["operation","order","bounds","scope","protection","palette","budget","capture","policy","before","after","owner_policy"]:
		var sequence := grant(f)
		var changed: Dictionary = f.compiled.duplicate(true)
		var prediction: Dictionary = f.preview.duplicate(true)
		var policy_id := Context.policy_digest(f.policy)
		match attack:
			"operation": changed.stages[0].operations[0].x1 -= 1
			"order": changed.stages.reverse()
			"bounds": changed.stages[0].bounds[0] += 1
			"scope": changed.stages[0].scope = Rect2i(0,0,31,32)
			"protection": changed.stages[0].guards.append(Rect2i(10,10,2,2))
			"palette": changed.stages[0].allowed.append(1)
			"budget": changed.stages[0].budget.candidate_cells += 1
			"capture": changed.context_digest = "different original capture".sha256_text()
			"policy": changed.policy_digest = "different policy".sha256_text()
			"before": prediction.stages[0].before_materials_sha256 = "wrong".sha256_text()
			"after": prediction.stages[0].after_materials_sha256 = "wrong".sha256_text()
			"owner_policy": policy_id = "changed live owner policy".sha256_text()
		var current := Review.art_review(changed,prediction,f.context,0,policy_id)
		check(not sequence.take_stage(current,OWNER,101).ok,"Immutable grant rejects changed "+attack)
		check(sequence.snapshot().state == "revoked","Changed "+attack+" retires remaining automatic authority")
	var sequence := grant(f)
	check(sequence.take_stage(live(f,0),OWNER,101).ok,"First stage admitted before drift specimen")
	check(sequence.verify_stage(receipt(f,0),f.after[0],OWNER,102).ok,"First stage verified before drift specimen")
	var drift: Dictionary = f.after[0].duplicate(true)
	drift.source.revision += 1
	var current := Review.art_review(f.compiled,f.preview,drift,1)
	check(current.ok,"Poststage drift specimen retains identical actual materials")
	check(not sequence.take_stage(current,OWNER,103).ok,"Source-only drift still refuses despite identical material hash")
	check(sequence.snapshot().verified_stages == ["base"],"Drift refusal preserves verified prefix")
	var altered: Dictionary = f.review.duplicate(true)
	altered.stages[0].candidate_cells += 1
	check(not Review.new().prepare(altered,OWNER).ok,"Mutating a detached review cannot retain its old fingerprint")

func test_native_accounting(f: Dictionary) -> void:
	for attack: String in ["partial","unverified","excluded","refused","changed","checked","unchanged","stage","proposal","material","source","world","tick","revision","generation"]:
		var sequence := grant(f)
		check(sequence.take_stage(live(f,0),OWNER,101).ok,"Admission for "+attack+" native result")
		var result := receipt(f,0)
		var observed: Dictionary = f.after[0].duplicate(true)
		match attack:
			"partial": result.status = "partial"
			"unverified": result.verified = false
			"excluded": result.excluded = 1
			"refused": result.refused = 1
			"changed": result.changed += 1
			"checked": result.checked -= 1
			"unchanged": result.unchanged += 1
			"stage": result.stage = "different-stage"
			"proposal": result.proposal_digest = "other".sha256_text()
			"material": result.materials_sha256 = "other".sha256_text()
			"source": result.observed_source.revision += 1
			"world":
				observed.source.generation += 1
				result.observed_source = observed.source.duplicate()
			"tick":
				observed.source.tick += 1
				result.observed_source = observed.source.duplicate()
			"revision":
				observed.source.revision = int(f.context.source.revision)-1
				result.observed_source = observed.source.duplicate()
			"generation":
				observed.source.authoring_generation = int(f.context.source.authoring_generation)-1
				result.observed_source = observed.source.duplicate()
		check(not sequence.verify_stage(result,observed,OWNER,102).ok,"Native "+attack+" cannot authorize continuation")
		check(sequence.snapshot().state == "revoked" and sequence.snapshot().next_index == 0,"Native "+attack+" leaves no next-stage authority")
	var wrong_context: Dictionary = f.after[0].duplicate(true)
	wrong_context.inspector = "not a native inspector"
	var sequence := grant(f)
	sequence.take_stage(live(f,0),OWNER,101)
	check(not sequence.verify_stage(receipt(f,0),wrong_context,OWNER,102).ok,"Malformed readback refuses without a script error")

func test_executable_projection_binding(f: Dictionary) -> void:
	var executable_id := Review.executable_fingerprint(f.compiled)
	check(not executable_id.is_empty() and f.preview.get("executable_fingerprint","") == executable_id,
		"The complete zero-write projection records its actual executable input")
	check(f.preview_owner.matches_compiled(f.compiled),"The private preview owner recognizes its exact admitted command copy")
	var diagnostic: Dictionary = f.compiled.duplicate(true)
	diagnostic["next_request_disclosure"] = {"image":true,"inspected":true}
	diagnostic["diagnostic_elapsed_usec"] = 999
	check(Review.executable_fingerprint(diagnostic) == executable_id,
		"Unrelated later disclosure and diagnostic metadata cannot retire valid construction geometry")
	var changed: Dictionary = f.compiled.duplicate(true)
	changed.stages[0].operations[0].x1 -= 1
	check(changed.proposal_digest == f.compiled.proposal_digest and changed.context_digest == f.compiled.context_digest,
		"Mutation control retains the old public proposal and capture identities")
	check(Review.executable_fingerprint(changed) != executable_id and not f.preview_owner.matches_compiled(changed),
		"Actual executable geometry cannot borrow an older projection despite identical public IDs")
	var stale_review := Review.art_review(changed,f.preview,f.context,0,Context.policy_digest(f.policy))
	check(not stale_review.ok and stale_review.get("reason_code","") == "preview_commands_changed",
		"Preparing a new review refuses edited commands paired with an old material projection")
	var sequence := grant(f)
	check(not sequence.take_stage(stale_review,OWNER,101).ok and sequence.snapshot().state == "revoked",
		"Changed executable input retires the active finite remainder")
	check(not sequence.prepare(stale_review,OWNER).ok and not sequence.snapshot().active,
		"Re-preparing the retired review cannot revive old projection authority")
	check(not Review.new().prepare(stale_review,OWNER).ok,
		"A fresh grant cannot bless edited commands with the old preview either")
	var absent: Dictionary = f.preview.duplicate(true)
	absent.erase("executable_fingerprint")
	check(not Review.art_review(f.compiled,absent,f.context,0).ok,
		"A projection without its executable input binding cannot authorize a finite plan")
	# Recovery uses the actual normal compiler and preview. No fingerprint or
	# material result is synthesized to make the edited command appear valid.
	var revised_raw: Dictionary = f.compiled.proposal.duplicate(true)
	revised_raw.stages[0].operations[0].x1 -= 1
	var rebuilt := Proposal.compile(revised_raw,f.context,f.policy)
	check(rebuilt.get("ok",false),"Explicit local typed correction recompiles against the original current native capture")
	if not rebuilt.get("ok",false): return
	var projection := Preview.new()
	check(projection.configure(rebuilt,f.context),"Corrected commands require their own zero-write projection")
	var iterations := 0
	while projection.active and iterations < 64:
		projection.poll()
		iterations += 1
	var recovered := Review.art_review(rebuilt,projection.result,f.context,0,Context.policy_digest(f.policy))
	check(recovered.get("ok",false) and projection.matches_compiled(rebuilt),
		"Only actual fresh compilation and projection recover the corrected geometry")
	if not recovered.get("ok",false): return
	check(recovered.executable_fingerprint != executable_id and recovered.fingerprint != f.review.fingerprint,
		"Corrected geometry has new executable and displayed review identities")
	check(sequence.prepare(recovered,OWNER).ok and not sequence.snapshot().active,
		"Corrected review carries no restored native approval")
	check(not sequence.authorize(f.review.fingerprint,recovered,OWNER,102).ok,
		"An old confirmation cannot authorize the newly compiled geometry")
	check(sequence.prepare(recovered,OWNER).ok and sequence.authorize(recovered.fingerprint,recovered,OWNER,103).ok,
		"Corrected geometry requires its own fresh explicit review confirmation")

func test_limits_and_completion(f: Dictionary) -> void:
	var sequence := grant(f)
	check(not sequence.check_deadline(OWNER,99).ok and not sequence.snapshot().active,"Backward monotonic time revokes grant")
	sequence = grant(f)
	check(not sequence.take_stage(live(f,0),OWNER,100+Review.DURATION_MSEC).ok,"Exact deadline bounds the next admission")
	check(sequence.snapshot().state == "revoked","Expired approval cannot be replayed")
	sequence = grant(f)
	sequence.take_stage(live(f,0),OWNER,101)
	check(not sequence.check_deadline(OWNER,100+Review.DURATION_MSEC).ok,"Deadline also retires in-flight authority for owner Stop")
	check(not sequence.verify_stage(receipt(f,0),f.after[0],OWNER,100+Review.DURATION_MSEC+1).ok,"Late result does not resurrect expired continuation")
	var invalid: Dictionary = f.compiled.duplicate(true)
	invalid.stages[0].budget.candidate_cells = Review.MAX_STAGE_CANDIDATES+1
	check(not Review.art_review(invalid,f.preview,f.context,0).ok,"Oversized stage candidate bound refuses")
	invalid = f.compiled.duplicate(true)
	invalid.stages[0].bounds = "not coordinates"
	check(not Review.art_review(invalid,f.preview,f.context,0).ok,"Malformed footprint refuses without a script error")
	var incomplete: Dictionary = f.preview.duplicate(true)
	incomplete.stages.pop_back()
	check(not Review.art_review(f.compiled,incomplete,f.context,0).ok,"Incomplete whole-plan projection cannot be approved")
	incomplete = f.preview.duplicate(true)
	incomplete.status = "needs_decision"
	incomplete.ok = false
	check(not Review.art_review(f.compiled,incomplete,f.context,0).ok,"Unresolved owner decisions still block sequence approval")
	sequence = grant(f)
	for index: int in 3:
		check(sequence.take_stage(live(f,index),OWNER,110+index*2).ok,"Exact ordered admission "+str(index+1))
		check(sequence.verify_stage(receipt(f,index),f.after[index],OWNER,111+index*2).ok,"Exact material readback "+str(index+1))
	var final: Dictionary = sequence.snapshot()
	check(final.state == "completed" and not final.active and final.next_index == 3 and final.remaining_stages == 0,"Finite sequence ends without an unbounded continuation")
	check(final.verified_stages == ["base","pier","span"],"Every acknowledged stage is retained in immutable order")
	check(not sequence.take_stage(live(f,0),OWNER,120).ok,"Completed grant cannot execute again")
	check(not sequence.authorize(f.review.fingerprint,f.review,OWNER,120).ok,"Completed authorization cannot be replayed")
	check(not Review.art_review(f.compiled,f.preview,f.after[2],3).ok,"No approval is fabricated after the final stage")

func _run() -> void:
	var f := fixture()
	check(f.ok,"Compiler and zero-write preview produce the shared contract specimen")
	if f.ok:
		test_review(f)
		test_authority(f)
		test_mutations(f)
		test_native_accounting(f)
		test_executable_projection_binding(f)
		test_limits_and_completion(f)
	else: failures.append(str(f.get("error","fixture failed")))
	print("CREATIVE_PLAN_REVIEW_RESULT "+JSON.stringify({"checks":checks,"failures":failures,
		"model_calls":0,"native_submissions":0,"scope":"Pure copied-data approval contract; real native execution is qualified by owning session tests."}))
	quit(0 if failures.is_empty() else 1)
