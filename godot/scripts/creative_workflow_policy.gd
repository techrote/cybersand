extends RefCounted
## Presentation policy shared by Art and Architecture. It owns no World,
## provider, context grant, native stage grant, history or execution engine.
## A profile changes navigation and detail, never construction authority.

const MODE_IDS := ["rapid", "guided", "structured", "advanced"]
const DEFAULT_MODE := "guided"
const STATE_IDS := ["idle", "preparing_context", "review_context", "awaiting_response", "validation", "preview", "construction_approval", "execution", "verification", "verified", "cancelled", "refused", "failed"]

static func profile(mode: String) -> Dictionary:
	var selected := mode if mode in MODE_IDS else DEFAULT_MODE
	var profiles := {
		"rapid": {"label":"Rapid prototype", "description":"Focus on the next useful action. Review every request and choose an explicit construction approval.", "review_style":"next_action", "show_advanced":false, "show_stage_details":false, "request_mode":"propose", "auto_focus_proposal":true},
		"guided": {"label":"Guided", "description":"Review the complete proposal and preview; choose stage control or an available finite-plan approval.", "review_style":"whole_proposal", "show_advanced":false, "show_stage_details":false, "request_mode":"propose", "auto_focus_proposal":true},
		"structured": {"label":"Structured collaborative", "description":"Discuss, propose, develop and review with stage details visible and separate approvals.", "review_style":"each_stage", "show_advanced":false, "show_stage_details":true, "request_mode":"discuss", "auto_focus_proposal":true},
		"advanced": {"label":"Advanced", "description":"Keep specialist controls and detailed stage inspection available. Native safeguards are unchanged.", "review_style":"specialist", "show_advanced":true, "show_stage_details":true, "request_mode":"discuss", "auto_focus_proposal":false},
	}
	var result: Dictionary = profiles[selected].duplicate(true)
	result["id"] = selected
	result["approval_policy"] = "each_stage"
	result["disclosure_policy"] = "one_shot_reviewed_request"
	result["model_requests_automatic"] = false
	result["native_execution_automatic"] = false
	result["whole_plan_authorization"] = false
	return result

static func construction_capabilities(workspace: String, mode: String = DEFAULT_MODE) -> Dictionary:
	# Capability describes an available explicit route, never an active grant.
	var selected := str(profile(mode).id)
	var sequence := workspace == "art" and selected in ["rapid","guided"]
	return {"workspace":workspace,"mode":selected,"sequence_supported":sequence,
		"approval_default":"each_stage",
		"approval_options":["each_stage","reviewed_finite_plan"] if sequence else ["each_stage"],
		"review_required":true,"native_revalidation_each_stage":true,
		"provider_authority":false,"persisted_authority":false,
		"reason":"" if sequence else ("Architecture requires separately inspected native stages; predicted future connectors are not native evidence."
			if workspace == "architecture" else "This mode retains deliberate individual stage approvals.")}

static func modes() -> Array:
	var result: Array = []
	for mode: String in MODE_IDS: result.append(profile(mode))
	return result

static func settings(value: Dictionary = {}) -> Dictionary:
	# Unknown configuration cannot turn a presentation preference into authority.
	var result := profile(str(value.get("mode", DEFAULT_MODE)))
	for key: String in ["show_stage_details", "show_advanced", "auto_focus_proposal"]:
		if value.get(key) is bool: result[key] = value[key]
	return result

static func state_id(raw: String) -> String:
	var value := raw.to_lower().replace("-", "_").replace(" ", "_")
	var aliases := {
		"preparing":"preparing_context", "capturing":"preparing_context", "capture":"preparing_context",
		"awaiting_authorisation":"review_context", "awaiting_authorization":"review_context", "context_ready":"review_context",
		"sending":"awaiting_response", "waiting":"awaiting_response", "requesting":"awaiting_response",
		"parsing":"validation", "validating":"validation", "compiling":"validation",
		"previewing":"preview", "preview_ready":"construction_approval", "ready":"construction_approval", "awaiting_approval":"construction_approval",
		"executing":"execution", "verifying":"verification", "completed":"verified", "complete":"verified", "error":"failed",
	}
	value = str(aliases.get(value, value))
	return value if value in STATE_IDS else "idle"

static func presentation(state: String, facts: Dictionary = {}) -> Dictionary:
	var current := state_id(state)
	var definitions := {
		"idle":["Ready to begin", "Choose a part or describe your intent.", "prepare", "none", false, ""],
		"preparing_context":["Preparing context", "Reading bounded context; no request is authorized by this step.", "wait", "none", true, "cancel"],
		"review_context":["Review context", "Review the destination, model, region and disclosed content before one request.", "approve_and_send", "external_disclosure", true, "cancel"],
		"awaiting_response":["Awaiting response", "The request owner reports progress below. A conversation reply does not admit construction.", "wait", "none", true, "cancel"],
		"validation":["Validating proposal", "Checking the returned geometry, material policy, bounds and dependencies.", "wait", "none", true, "cancel"],
		"preview":["Preparing preview", "Computing a zero-write projection over the captured native source.", "wait", "none", true, "cancel"],
		"construction_approval":["Review construction", "Inspect the current stage and zero-write preview before separate native approval.", "approve_stage", "native_construction", true, "inspect"],
		"execution":["Executing approved stage", "Native execution is incremental. Stop preserves the truthful acknowledged prefix.", "wait", "none", true, "stop"],
		"verification":["Verifying native result", "Reading actual material results before offering the next stage.", "wait", "none", true, "stop"],
		"verified":["Native result verified", "Inspect the actual readback and continue or use ordinary Undo/Redo.", "continue", "none", false, "undo"],
		"cancelled":["Cancelled", "Inspect any acknowledged native changes before retrying; cancellation does not imply rollback.", "review_recovery", "none", false, "inspect_result"],
		"refused":["Refused", "Inspect the precise blocker, correct the local proposal or prepare a scoped revision.", "review_recovery", "none", false, "correct_or_revise"],
		"failed":["Failed", "Inspect the failure and native receipt before deciding whether to retry or undo.", "review_recovery", "none", false, "inspect_result"],
	}
	var item: Array = definitions[current]
	var evidence := {
		"request_dispatched":facts.get("request_dispatched", false) == true,
		"proposal_admitted":facts.get("proposal_admitted", false) == true,
		"preview_ready":facts.get("preview_ready", false) == true,
		"preview_retained":facts.get("preview_ready", false) == true and facts.get("preview_retained", false) is bool and facts.get("preview_retained", false) == true,
		"native_changed":maxi(0, int(facts.get("native_changed", 0))),
		"native_verified":facts.get("native_verified", false) == true,
	}
	var label: String = item[0]
	var summary: String = item[1]
	var next_action: String = item[2]
	var approval_kind: String = item[3]
	# A phase name, model assertion, or predicted count is not native evidence.
	if current == "verified" and not evidence.native_verified:
		label = "Result awaiting verification"
		summary = "A completion label alone does not establish native readback. Inspect the owning session's receipt."
		next_action = "inspect_result"
	if current == "construction_approval" and (not evidence.proposal_admitted or not evidence.preview_ready):
		label = "Inspect proposal"
		next_action = "inspect"
		approval_kind = "none"
	# Only the owning session identifies its retained original projection.
	var preview_label: String = "not ready"
	if evidence.preview_ready:
		preview_label = "original prediction retained" if evidence.preview_retained else "ready (zero writes)"
	return {
		"state":current, "label":label, "summary":summary, "next_action":next_action,
		"approval_kind":approval_kind, "can_cancel":bool(item[4]), "recovery_action":str(item[5]),
		"evidence":evidence,
		"evidence_text":"Request: %s · Proposal: %s · Preview: %s · Native changed: %d · Readback: %s" % [
			"dispatched" if evidence.request_dispatched else "not dispatched",
			"admitted" if evidence.proposal_admitted else "not admitted",
			preview_label,
			evidence.native_changed, "verified" if evidence.native_verified else "not verified"],
		"reason":str(facts.get("reason", "")).left(1024),
	}
