extends SceneTree
## Pure presentation/qualification contracts: no transport or native execution.
const Policy = preload("res://scripts/creative_workflow_policy.gd")
var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error("CREATIVE_WORKFLOW_POLICY: " + label)

func run() -> void:
	for mode: String in Policy.MODE_IDS:
		var policy: Dictionary = Policy.profile(mode)
		check(policy.approval_policy == "each_stage" and policy.disclosure_policy == "one_shot_reviewed_request", mode + " retains separate request and stage approvals")
		check(not policy.model_requests_automatic and not policy.native_execution_automatic and not policy.whole_plan_authorization, mode + " cannot authorize an automatic request or native write")
		policy["approval_policy"] = "none"
		check(Policy.profile(mode).approval_policy == "each_stage", mode + " consumer edits cannot weaken another profile")
		var configured: Dictionary = Policy.settings({"mode":mode, "show_stage_details":true, "show_advanced":true, "auto_focus_proposal":false,
			"approval_policy":"none", "model_requests_automatic":true, "native_execution_automatic":true, "whole_plan_authorization":true})
		check(configured.show_stage_details and configured.show_advanced and not configured.auto_focus_proposal, mode + " admits only bounded display overrides")
		check(configured.approval_policy == "each_stage" and not configured.whole_plan_authorization and not configured.model_requests_automatic and not configured.native_execution_automatic, mode + " hostile config cannot grant authority")
	check(Policy.profile("autoart").id == Policy.DEFAULT_MODE, "unknown and experimental mode cannot activate itself")
	check(Policy.settings({"show_advanced":"true"}).show_advanced == false, "wrong-type display preference does not coerce")
	var values: Array = Policy.modes()
	values[0]["native_execution_automatic"] = true
	check(not Policy.modes()[0].native_execution_automatic, "caller mutation cannot contaminate mode catalogue")
	for state: String in Policy.STATE_IDS:
		var view: Dictionary = Policy.presentation(state)
		check(not view.evidence.request_dispatched and not view.evidence.proposal_admitted and not view.evidence.preview_ready and not view.evidence.preview_retained and not view.evidence.native_verified and view.evidence.native_changed == 0,
			state + " label alone invents no request, proposal, preview or native evidence")
	var claim := Policy.presentation("completed", {"predicted_changed":9000, "model_verified":true, "model_receipt":{"verified":true}})
	check(claim.label == "Result awaiting verification" and claim.next_action == "inspect_result" and not claim.evidence.native_verified and claim.evidence.native_changed == 0,
		"predictions and model-authored receipts cannot appear as actual verified geometry")
	var unfinished := Policy.presentation("ready", {"proposal_admitted":true})
	check(unfinished.approval_kind == "none" and unfinished.next_action == "inspect", "proposal admission without a preview offers no approval")
	var ready := Policy.presentation("ready", {"proposal_admitted":true, "preview_ready":true})
	check(ready.approval_kind == "native_construction" and ready.next_action == "approve_stage" and not ready.evidence.request_dispatched,
		"offline native proposal can offer stage approval without claiming an external request")
	var retained := Policy.presentation("completed", {"proposal_admitted":true, "preview_ready":true, "preview_retained":true, "native_changed":37, "native_verified":true})
	check(retained.evidence_text.contains("Preview: original prediction retained") and not retained.evidence_text.contains("ready (zero writes)"),
		"native completion identifies its original projection without implying a fresh approval preview")
	check(retained.evidence.preview_ready and retained.evidence.native_changed == 37 and retained.evidence.native_verified and not retained.evidence.request_dispatched,
		"retained prediction wording preserves actual accounting and grants no request")
	var remaining := Policy.presentation("ready", {"proposal_admitted":true, "preview_ready":true, "preview_retained":true})
	check(remaining.approval_kind == ready.approval_kind and remaining.next_action == ready.next_action and not remaining.evidence.native_verified and remaining.evidence.native_changed == 0,
		"projection custody changes no native approval or verification semantics")
	var missing_preview := Policy.presentation("ready", {"proposal_admitted":true, "preview_retained":true})
	check(not missing_preview.evidence.preview_retained and missing_preview.evidence_text.contains("Preview: not ready") and missing_preview.approval_kind == "none",
		"a retained flag cannot invent a missing preview or construction approval")
	var absent_fact := Policy.presentation("completed", {"preview_ready":true, "native_changed":37, "native_verified":true})
	check(not absent_fact.evidence.preview_retained and absent_fact.evidence_text.contains("Preview: ready (zero writes)"),
		"native phase and counts do not invent an absent projection-custody fact")
	for invalid_fact: Variant in ["true",1]:
		var wrong_type := Policy.presentation("ready", {"proposal_admitted":true, "preview_ready":true, "preview_retained":invalid_fact})
		check(not wrong_type.evidence.preview_retained and wrong_type.evidence_text.contains("Preview: ready (zero writes)"),
			"only an explicit boolean host fact changes retained-projection wording")
	var terminal := Policy.presentation("cancelled", {"native_changed":37, "native_verified":true})
	check(terminal.evidence.native_changed == 37 and terminal.summary.contains("does not imply rollback"), "cancelled construction preserves its acknowledged prefix")
	check(Policy.presentation("refused", {"reason":"Protected native cells changed"}).reason == "Protected native cells changed", "precise host refusal reason survives presentation")
	for mode: String in Policy.MODE_IDS:
		var art: Dictionary = Policy.construction_capabilities("art",mode)
		check(art.sequence_supported == (mode in ["rapid","guided"]),mode+" exposes only the supported explicit Art sequence route")
		check(art.approval_default == "each_stage" and art.review_required and art.native_revalidation_each_stage,
			mode+" capability cannot skip review or native stage verification")
		check(not art.provider_authority and not art.persisted_authority,mode+" native capability has no request or restored authority")
		var architecture: Dictionary = Policy.construction_capabilities("architecture",mode)
		check(not architecture.sequence_supported and architecture.approval_options == ["each_stage"],
			mode+" does not claim unimplemented Architecture whole-plan projection")
	var detached: Dictionary = Policy.construction_capabilities("art","guided")
	detached.approval_options.clear()
	check(Policy.construction_capabilities("art","guided").approval_options.size() == 2,"Capability lists are detached copies")
	check(not Policy.construction_capabilities("foreign","guided").sequence_supported,"Unknown workspace cannot acquire a sequence capability")
	print("CREATIVE_WORKFLOW_POLICY: %d checks, %d failures" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)
