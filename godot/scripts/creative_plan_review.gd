extends RefCounted
## Immutable construction review and an ephemeral, owner-bound finite grant.
## This helper never captures, dispatches, submits, writes, or restores authority.
## The existing session/native executor must still validate every admitted stage.

const NativePlan = preload("res://scripts/art_batch_plan.gd")
const SCHEMA := "cybersand-creative-plan-review-v1"
const MAX_STAGES := 8
const MAX_OPERATIONS := 64
const MAX_STAGE_CANDIDATES := 262144
const MAX_CANDIDATES := 1048576
const DURATION_MSEC := 120000
const MAX_REVIEW_BYTES := 1048576

var _review: Dictionary = {}
var _owner_id := 0
var _state := "idle"
var _reason := ""
var _next_index := -1
var _expected_source: Dictionary = {}
var _expected_materials := ""
var _in_flight: Dictionary = {}
var _verified: Array = []
var _deadline_msec := -1
var _last_msec := -1

static func _error(code: String, message: String) -> Dictionary:
	return {"ok":false,"reason_code":code,"error":message}

static func capability(workspace: String) -> Dictionary:
	return {"workspace":workspace,"sequence_supported":workspace == "art",
		"approval_default":"each_stage","provider_authority":false,
		"reason":"" if workspace == "art" else "Architecture requires a separately inspected native approval for every stage; future connectors are not native evidence."}

static func _normalized(value: Variant, depth := 0) -> Dictionary:
	if depth > 24: return _error("review_depth","Review data exceeds its structural bound.")
	if value is Dictionary:
		if value.size() > 512: return _error("review_size","Review dictionary exceeds its bound.")
		var output: Dictionary = {}
		for key: Variant in value:
			if not (key is String or key is StringName or key is int):
				return _error("review_type","Review keys must be text or integer identities.")
			var item := _normalized(value[key],depth+1)
			if not item.ok: return item
			# Preserve key types: integer material 58 cannot alias text "58".
			output[str(typeof(key))+":"+str(key)] = item.value
		return {"ok":true,"value":output}
	if value is Array:
		if value.size() > 4096: return _error("review_size","Review list exceeds its bound.")
		var output: Array = []
		for entry: Variant in value:
			var item := _normalized(entry,depth+1)
			if not item.ok: return item
			output.append(item.value)
		return {"ok":true,"value":output}
	if value is Rect2i:
		return {"ok":true,"value":{"rect2i":[value.position.x,value.position.y,value.size.x,value.size.y]}}
	if value is Vector2i: return {"ok":true,"value":{"vector2i":[value.x,value.y]}}
	if value is String or value is StringName:
		if str(value).to_utf8_buffer().size() > 131072: return _error("review_size","Review text exceeds its bound.")
		return {"ok":true,"value":str(value)}
	if value is float and not is_finite(value): return _error("review_number","Review numbers must be finite.")
	if value == null or value is bool or value is int or value is float:
		return {"ok":true,"value":value}
	return _error("review_type","Review data cannot contain objects, callables or live authority.")

static func _digest(value: Variant) -> String:
	var normalized := _normalized(value)
	if not normalized.ok: return ""
	var text := JSON.stringify(normalized.value,"",true,true)
	if text.to_utf8_buffer().size() > MAX_REVIEW_BYTES: return ""
	return text.sha256_text()

static func executable_fingerprint(compiled: Dictionary) -> String:
	# Bind the executable input retained by the existing zero-write preview.
	# Identifiers alone cannot attest to an in-place edited command dictionary.
	if not compiled.get("ok",false) or not compiled.get("stages") is Array \
			or not compiled.get("proposal") is Dictionary or not compiled.get("budget") is Dictionary:
		return ""
	return _digest({"schema":"cybersand-art-executable-input-v1",
		"proposal":compiled.proposal,"proposal_digest":compiled.get("proposal_digest",""),
		"policy_digest":compiled.get("policy_digest",""),"capture_digest":compiled.get("context_digest",""),
		"source":compiled.get("source",{}),"allow_destructive":compiled.get("allow_destructive"),
		"requires_resolution":compiled.get("requires_resolution"),"stages":compiled.stages,
		"budget":compiled.budget,"bounds":compiled.get("bounds",[])})

static func _unsigned(review: Dictionary) -> Dictionary:
	var result: Dictionary = review.duplicate(true)
	result.erase("fingerprint")
	return result

static func _sha(value: Variant) -> bool:
	if not value is String or value.length() != 64: return false
	for index: int in value.length():
		if str(value[index]) not in "0123456789abcdef": return false
	return true

static func _source_valid(value: Variant) -> bool:
	if not value is Dictionary: return false
	for key: String in ["generation","revision","tick","authoring_generation"]:
		if not value.get(key) is int or int(value[key]) < (1 if key == "authoring_generation" else 0):
			return false
	return value.size() == 4

static func _rect(value: Rect2i) -> Array:
	return [value.position.x,value.position.y,value.size.x,value.size.y]

static func _review_valid(value: Dictionary) -> bool:
	return value.get("ok",false) == true and value.get("schema","") == SCHEMA \
		and value.get("workspace","") == "art" and value.get("sequence_supported",false) == true \
		and _sha(value.get("fingerprint")) and _sha(value.get("plan_fingerprint")) \
		and _sha(value.get("executable_fingerprint")) \
		and value.fingerprint == _digest(_unsigned(value)) \
		and value.get("duration_msec",-1) == DURATION_MSEC \
		and value.get("stages") is Array and not value.stages.is_empty() \
		and value.stages.size() <= MAX_STAGES and value.get("stage_count",-1) == value.stages.size() \
		and _source_valid(value.get("source")) \
		and _sha(value.get("policy_digest")) and _sha(value.get("proposal_digest")) \
		and _sha(value.get("before_materials_sha256")) \
		and value.get("start_index") is int and value.get("total_stage_count") is int \
		and int(value.start_index) >= 0 and int(value.start_index) < int(value.total_stage_count) \
		and int(value.total_stage_count) <= MAX_STAGES \
		and int(value.stage_count) == int(value.total_stage_count)-int(value.start_index)

static func art_review(compiled: Dictionary, preview: Dictionary, execution_context: Dictionary,
		start_index: int, live_policy_digest: String = "") -> Dictionary:
	if not compiled.get("ok",false) or not preview.get("ok",false) \
			or preview.get("status","") != "ready" or preview.get("zero_native_writes",false) != true \
			or compiled.get("requires_resolution",true) != false \
			or not compiled.get("proposal") is Dictionary or not compiled.get("budget") is Dictionary \
			or not compiled.get("allow_destructive") is bool or not _source_valid(compiled.get("source")):
		return _error("review_not_ready","A complete, conflict-free preview with resolved owner decisions is required.")
	if not execution_context.get("ok",false) or not _source_valid(execution_context.get("source")) \
			or not execution_context.get("region") is Rect2i or not execution_context.get("inspector") is Dictionary:
		return _error("review_capture","Review needs the owning session's complete native capture identity.")
	var source: Dictionary = execution_context.source
	var policy_id := str(compiled.get("policy_digest",""))
	var proposal_id := str(compiled.get("proposal_digest",""))
	var capture_id := str(compiled.get("context_digest",""))
	var actual_policy := str(execution_context.get("policy_digest","")) if live_policy_digest.is_empty() else live_policy_digest
	if not _sha(policy_id) or not _sha(proposal_id) or not _sha(capture_id) \
			or actual_policy != policy_id or execution_context.get("policy_digest","") != policy_id \
			or preview.get("policy_digest","") != policy_id or preview.get("proposal_digest","") != proposal_id \
			or preview.get("context_digest","") != capture_id or preview.get("source",{}) != compiled.get("source",{}):
		return _error("review_identity","The proposal, captured policy and complete preview must describe the same immutable plan.")
	var executable_id := executable_fingerprint(compiled)
	if not _sha(executable_id) or preview.get("executable_fingerprint","") != executable_id:
		return _error("preview_commands_changed","The executable commands changed after this preview. Revalidate the proposal and prepare its exact zero-write projection again.")
	var all_stages: Variant = compiled.get("stages",[])
	var predictions: Variant = preview.get("stages",[])
	if not all_stages is Array or all_stages.is_empty() or all_stages.size() > MAX_STAGES \
			or not predictions is Array or predictions.size() != all_stages.size() \
			or start_index < 0 or start_index >= all_stages.size():
		return _error("review_stages","The finite remaining stage order is missing or outside its bound.")
	if start_index == 0 and source != compiled.get("source",{}):
		return _error("review_source","The initial native source differs from the source used by the proposal.")
	var region: Rect2i = execution_context.region
	if not region.has_area(): return _error("review_region","The reviewed native region must be nonempty.")
	var captured_policy: Variant = execution_context.get("_policy")
	if not captured_policy is Dictionary or JSON.stringify(captured_policy).sha256_text() != policy_id \
			or captured_policy.get("region",[]) != _rect(region) \
			or not captured_policy.get("allowed") is Array or not captured_policy.get("protected") is Array \
			or captured_policy.get("allow_destructive") != compiled.allow_destructive:
		return _error("review_policy","The explicit captured native permissions do not match their immutable policy identity.")
	var material_id := str(execution_context.inspector.get("materials_sha256",""))
	if not _sha(material_id): return _error("review_materials","Exact captured native material identity is missing.")
	var stage_rows: Array = []
	var identities: Array = []
	var candidates := 0
	var operations := 0
	var requested := 0
	var changed := 0
	var all_candidates := 0
	var all_operations := 0
	var previous_after := ""
	var plan_scope := Rect2i()
	for index: int in all_stages.size():
		if not all_stages[index] is Dictionary or not predictions[index] is Dictionary:
			return _error("review_stage_type","Every reviewed stage needs an admitted stage and exact projection.")
		var stage: Dictionary = all_stages[index]
		var prediction: Dictionary = predictions[index]
		var identity := str(stage.get("id",""))
		if identity.is_empty() or identity in identities or prediction.get("id","") != identity:
			return _error("review_stage_identity","The stage IDs and prediction order do not agree.")
		if not stage.get("depends_on") is Array:
			return _error("review_dependency","Stage dependencies are missing.")
		for dependency: Variant in stage.depends_on:
			if not dependency is String or dependency not in identities:
				return _error("review_dependency","A reviewed dependency must identify an earlier ordered stage.")
		identities.append(identity)
		if not stage.get("operations") is Array or stage.operations.is_empty() \
				or not stage.get("budget") is Dictionary or not stage.budget.get("operations") is int \
				or not stage.budget.get("candidate_cells") is int:
			return _error("review_budget","Every stage needs explicit operations and finite native raster bounds.")
		var operation_count := int(stage.budget.operations)
		var candidate_count := int(stage.budget.candidate_cells)
		if stage.operations.size() > MAX_OPERATIONS or operation_count < 1 or operation_count > MAX_OPERATIONS \
				or candidate_count < 1 or candidate_count > MAX_STAGE_CANDIDATES:
			return _error("review_budget","Stage operation or raster bounds are invalid.")
		var native_plan := NativePlan.new()
		var world_size: Variant = captured_policy.get("world_size",[])
		if not world_size is Array or world_size.size() != 2:
			return _error("review_bounds","The captured World dimensions are missing.")
		if not native_plan.configure(stage.operations,Rect2i(Vector2i.ZERO,Vector2i(int(world_size[0]),int(world_size[1])))) \
				or native_plan.operations.size() != operation_count:
			return _error("review_budget","The existing native operation expansion differs from the reviewed operation count.")
		all_candidates += candidate_count
		all_operations += operation_count
		if all_candidates > MAX_CANDIDATES or all_operations > MAX_OPERATIONS:
			return _error("review_budget","The complete plan exceeds the finite native operation or raster bound.")
		if not stage.get("scope") is Rect2i or not stage.scope.has_area() or not region.encloses(stage.scope) \
				or not stage.get("guards") is Array or not stage.get("allowed") is Array or stage.allowed.is_empty() \
				or not stage.get("bounds") is Array or stage.bounds.size() != 4:
			return _error("review_bounds","Stage region, protection and material permissions must remain explicit.")
		if index == 0: plan_scope = stage.scope
		elif stage.scope != plan_scope: return _error("review_bounds","All reviewed stages must use the same explicit admitted proposal scope.")
		var guards: Array = []
		for guard: Variant in stage.guards:
			if not guard is Rect2i: return _error("review_protection","A protected region is malformed.")
			guards.append(_rect(guard))
		if guards != captured_policy.protected or stage.allowed != captured_policy.allowed:
			return _error("review_policy","Stage protection or material permissions differ from the captured owner policy.")
		for coordinate: Variant in stage.bounds:
			if not coordinate is int: return _error("review_bounds","The reviewed stage footprint must use integer coordinates.")
		var footprint := Rect2i(int(stage.bounds[0]),int(stage.bounds[1]),int(stage.bounds[2]),int(stage.bounds[3]))
		if not footprint.has_area() or not stage.scope.encloses(footprint):
			return _error("review_bounds","The reviewed stage footprint exceeds its allowed native region.")
		for allowed: Variant in stage.allowed:
			if not allowed is int or allowed < 0 or allowed > 255:
				return _error("review_palette","The reviewed material palette is invalid.")
		for key: String in ["requested","predicted_changed","predicted_unchanged","conflicts"]:
			if not prediction.get(key) is int or int(prediction[key]) < 0:
				return _error("review_prediction","Exact nonnegative stage projection counts are required.")
		if int(prediction.conflicts) != 0 or int(prediction.requested) > candidate_count \
				or int(prediction.predicted_changed)+int(prediction.predicted_unchanged) != int(prediction.requested):
			return _error("review_prediction","The native projection counts conflict with the admitted bounds.")
		var before := str(prediction.get("before_materials_sha256",""))
		var after := str(prediction.get("after_materials_sha256",""))
		if not _sha(before) or not _sha(after) or (index > 0 and previous_after != before):
			return _error("review_material_chain","Ordered stages must form one uninterrupted projected material chain.")
		previous_after = after
		if index == start_index and material_id != before:
			return _error("review_material_drift","Current native materials differ from the next reviewed stage's expected source.")
		if index < start_index: continue
		candidates += candidate_count
		operations += operation_count
		requested += int(prediction.requested)
		changed += int(prediction.predicted_changed)
		stage_rows.append({"index":index,"id":identity,"title":str(stage.get("title",identity)),
			"depends_on":stage.depends_on.duplicate(true),"operations":operation_count,
			"candidate_cells":candidate_count,"requested_cells":int(prediction.requested),
			"predicted_changed":int(prediction.predicted_changed),"bounds":stage.get("bounds",[]).duplicate(),
			"scope":_rect(stage.scope),"allowed_materials":stage.allowed.duplicate(true),"protected_regions":guards,
			"before_materials_sha256":before,"after_materials_sha256":after})
	if compiled.budget.get("candidate_cells",-1) != all_candidates \
			or compiled.budget.get("operations",-1) != all_operations or compiled.budget.get("stages",-1) != all_stages.size():
		return _error("review_budget","The complete plan budget disagrees with its ordered stages.")
	if preview.get("predicted_materials_sha256","") != previous_after:
		return _error("review_material_chain","The final projected material plane does not match the ordered stage chain.")
	var binding := {"executable_fingerprint":executable_id,"proposal":compiled.get("proposal",{}),"proposal_digest":proposal_id,
		"policy_digest":policy_id,"capture_digest":capture_id,"capture_source":compiled.get("source",{}),
		"allow_destructive":compiled.get("allow_destructive",false),"stages":all_stages,
		"budget":compiled.get("budget",{}),"bounds":compiled.get("bounds",[]),
		"projection":predictions,"final_materials_sha256":previous_after}
	var plan_fingerprint := _digest(binding)
	if plan_fingerprint.is_empty(): return _error("review_size","The complete review exceeds the supported copied data bound.")
	var first: Dictionary = stage_rows[0]
	var result := {"ok":true,"schema":SCHEMA,"workspace":"art","sequence_supported":true,
		"plan_fingerprint":plan_fingerprint,"executable_fingerprint":executable_id,"proposal_digest":proposal_id,"policy_digest":policy_id,
		"capture_digest":capture_id,"source":source.duplicate(true),"before_materials_sha256":material_id,
		"start_index":start_index,"stage_count":stage_rows.size(),"total_stage_count":all_stages.size(),
		"title":str(compiled.get("proposal",{}).get("title","Reviewed construction")),
		"operations":operations,"candidate_cells":candidates,"requested_cells":requested,
		"predicted_changed":changed,"scope":first.scope.duplicate(),"capture_region":_rect(region),"allowed_materials":first.allowed_materials.duplicate(true),
		"protected_regions":first.protected_regions.duplicate(true),
		"allow_destructive":bool(compiled.get("allow_destructive",false)),
		"duration_msec":DURATION_MSEC,"stages":stage_rows}
	result.summary = "%d ordered stages · %d native operations · at most %d raster candidates.\n%d requested cells; %d predicted changes across the stages.\nAllowed region: %s · materials: %s · protected regions: %s.\nFinite execution limit: %d seconds. Each stage must pass fresh native checks and exact readback before the next.\nConstruction is incremental. Stop retains acknowledged changes; ordinary Undo/Redo remains available." % [
		result.stage_count,operations,candidates,requested,changed,str(result.scope),str(result.allowed_materials),
		str(result.protected_regions),DURATION_MSEC/1000]
	result.fingerprint = _digest(result)
	if result.fingerprint.is_empty(): return _error("review_size","The immutable review exceeds its data bound.")
	return result

func snapshot() -> Dictionary:
	return {"state":_state,"active":_state in ["authorized","executing"],
		"review_available":_state == "reviewed","fingerprint":str(_review.get("fingerprint","")),
		"plan_fingerprint":str(_review.get("plan_fingerprint","")),"next_index":_next_index,
		"remaining_stages":maxi(0,int(_review.get("total_stage_count",0))-_next_index) if _next_index >= 0 else 0,
		"verified_stages":_verified.duplicate(),"deadline_msec":_deadline_msec,"reason":_reason}

func _answer(ok: bool, code := "", message := "") -> Dictionary:
	var result := snapshot()
	result.ok = ok
	result.reason_code = code
	result.error = message
	result.completed = _state == "completed"
	return result

func _deny(code: String, message: String, retire := false) -> Dictionary:
	if retire: revoke(message)
	return _answer(false,code,message)

func prepare(review: Dictionary, owner_id: int) -> Dictionary:
	if owner_id == 0 or (_owner_id != 0 and owner_id != _owner_id):
		return _deny("foreign_owner","This review belongs to a different session.")
	if _state in ["authorized","executing"]:
		return _deny("sequence_busy","Stop the active reviewed sequence before preparing another.")
	if not _review_valid(review): return _deny("invalid_review","The immutable review is missing, unsupported or has been altered.")
	_owner_id = owner_id
	_review = review.duplicate(true)
	_state = "reviewed"
	_reason = ""
	_next_index = int(review.start_index)
	_expected_source = review.source.duplicate(true)
	_expected_materials = str(review.before_materials_sha256)
	_in_flight = {}
	_verified.clear()
	_deadline_msec = -1
	_last_msec = -1
	return _answer(true)

func authorize(fingerprint: String, live_review: Dictionary, owner_id: int, now_ms: int) -> Dictionary:
	if owner_id != _owner_id or owner_id == 0: return _deny("foreign_owner","The approval belongs to a different session.")
	if _state != "reviewed": return _deny("approval_consumed","A new explicit review is required; this approval cannot be replayed.")
	if now_ms < 0: return _deny("invalid_clock","A monotonic execution clock is required.")
	if not _review_valid(live_review) or fingerprint != str(_review.get("fingerprint","")) \
			or live_review.fingerprint != _review.fingerprint:
		return _deny("review_changed","The reviewed plan, source or bounds changed. Review the current plan before approval.",true)
	_state = "authorized"
	_last_msec = now_ms
	_deadline_msec = now_ms+int(_review.duration_msec)
	return _answer(true)

func check_deadline(owner_id: int, now_ms: int) -> Dictionary:
	if owner_id != _owner_id or owner_id == 0: return _deny("foreign_owner","The sequence belongs to a different session.")
	if _state not in ["authorized","executing"]: return _deny("sequence_inactive","No active finite construction approval remains.")
	if now_ms < 0 or now_ms < _last_msec: return _deny("invalid_clock","The monotonic sequence clock moved backwards.",true)
	_last_msec = now_ms
	if now_ms >= _deadline_msec: return _deny("sequence_expired","The reviewed execution time limit expired. Inspect the actual prefix before another approval.",true)
	return _answer(true)

func take_stage(live_review: Dictionary, owner_id: int, now_ms: int) -> Dictionary:
	var clock := check_deadline(owner_id,now_ms)
	if not clock.ok: return clock
	if _state != "authorized": return _deny("stage_in_flight","The current stage already consumed its one-shot admission.")
	if not _review_valid(live_review) or live_review.plan_fingerprint != _review.plan_fingerprint \
			or live_review.policy_digest != _review.policy_digest or live_review.proposal_digest != _review.proposal_digest \
			or int(live_review.start_index) != _next_index \
			or live_review.source != _expected_source or live_review.before_materials_sha256 != _expected_materials \
			or int(live_review.total_stage_count) != int(_review.total_stage_count):
		return _deny("sequence_changed","Plan, order, source, material, policy or bounds changed; the remaining approval was retired.",true)
	var offset := _next_index-int(_review.start_index)
	if offset < 0 or offset >= _review.stages.size() or live_review.stages.is_empty() \
			or _digest(live_review.stages[0]) != _digest(_review.stages[offset]):
		return _deny("stage_changed","The next stage differs from the immutable reviewed stage.",true)
	_in_flight = _review.stages[offset].duplicate(true)
	_state = "executing"
	var result := _answer(true)
	result.stage_index = _next_index
	result.stage_id = str(_in_flight.id)
	return result

func verify_stage(receipt: Dictionary, observed_context: Dictionary, owner_id: int, now_ms: int) -> Dictionary:
	var clock := check_deadline(owner_id,now_ms)
	if not clock.ok: return clock
	if _state != "executing" or _in_flight.is_empty():
		return _deny("no_stage_in_flight","No admitted stage is awaiting verified native readback.")
	if not observed_context.get("inspector") is Dictionary:
		return _deny("readback_mismatch","Fresh native readback is missing its exact material identity.",true)
	var source: Variant = observed_context.get("source")
	var materials := str(observed_context.get("inspector",{}).get("materials_sha256",""))
	if receipt.get("status","") != "completed" or receipt.get("verified",false) != true \
			or receipt.get("stage","") != _in_flight.id or receipt.get("proposal_digest","") != _review.proposal_digest \
			or int(receipt.get("excluded",-1)) != 0 or int(receipt.get("refused",-1)) != 0 \
			or not receipt.get("changed") is int or int(receipt.changed) != int(_in_flight.predicted_changed) \
			or not receipt.get("checked") is int or int(receipt.checked) != int(_in_flight.requested_cells) \
			or not receipt.get("unchanged") is int \
			or int(receipt.unchanged) != int(_in_flight.requested_cells)-int(_in_flight.predicted_changed):
		return _deny("stage_unverified","The stage did not complete with the exact reviewed native accounting; no next stage is authorized.",true)
	if not observed_context.get("ok",false) or not _source_valid(source) \
			or observed_context.get("policy_digest","") != _review.policy_digest \
			or receipt.get("observed_source",{}) != source or receipt.get("materials_sha256","") != materials \
			or materials != str(_in_flight.after_materials_sha256):
		return _deny("readback_mismatch","Fresh native readback does not match the reviewed result; no next stage is authorized.",true)
	if source.generation != _expected_source.generation or source.tick != _expected_source.tick \
			or source.revision < _expected_source.revision or source.authoring_generation < _expected_source.authoring_generation:
		return _deny("source_replaced","World identity or paused source continuity changed during construction.",true)
	_verified.append(str(_in_flight.id))
	_next_index += 1
	_expected_source = source.duplicate(true)
	_expected_materials = materials
	_in_flight = {}
	_state = "completed" if _next_index == int(_review.total_stage_count) else "authorized"
	return _answer(true)

func revoke(reason: String) -> void:
	_state = "revoked"
	_reason = reason.left(1024)
	_in_flight = {}
	_deadline_msec = -1
