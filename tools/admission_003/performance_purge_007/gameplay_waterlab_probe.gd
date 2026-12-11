extends "res://mission007/gameplay_probe.gd"
## Opt-in actual Water Feel Lab comparison. The common observer is unchanged.
## The original panel's Apply + Reset owns policy, native World and presentation.
## No shader parameter, tower_context, native tick or completed image is assigned here.

const WaterProfiles = preload("res://scripts/water_experiment_profiles.gd")
const WaterScenarios = preload("res://scripts/water_feel_scenarios.gd")
const WATERLAB_FIXTURES := ["waterlab-coverage", "waterlab-oriented"]

var waterlab_installed := false
var waterlab_mode := 1
var waterlab_policy: Dictionary = {}
var waterlab_recipe: Dictionary = {}
var waterlab_policy_hash := ""
var waterlab_recipe_hash := ""
var waterlab_generation := -1
var waterlab_bootstrap: Dictionary = {}
var waterlab_installs: Array[Dictionary] = []

func make_recipe() -> Dictionary:
	if fixture not in WATERLAB_FIXTURES:
		return {"unsupported":"This opt-in observer requires waterlab-coverage or waterlab-oriented."}
	var view := OS.get_environment("CYBERSAND_007_VIEW")
	if view not in ["", "source-default"]:
		return {"unsupported":"Water Feel coverage comparison requires its original source-default camera; Overview is a separate workload."}
	if not host.has_method("water_lab_open") or not host.has_method("water_lab_reset"):
		return {"unsupported":"This source has no original public Water Feel Lab controls."}
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var policy: PackedInt32Array = bridge.default_liquid_policy()
	var found_policy := false
	for choice: Dictionary in bridge.liquid_policy_assignment_choices(policy,Setup.WATER):
		if str(choice.get("family","")) == "pressure_flow_v1" and str(choice.get("variant","")) == "cached_dormant" \
			and bool(choice.get("accepted",false)):
			policy = PackedInt32Array(choice.request)
			found_policy = true
			break
	if not found_policy:
		return {"unsupported":"The common observer's accepted cached_dormant PressureFlow bootstrap policy is unavailable."}
	var data: Dictionary = Setup.fresh(policy, Vector2i(1024,1024))
	data.brush = 2
	data.edits = []
	waterlab_bootstrap = data.duplicate(true)
	# Ordinary Workbench Apply first establishes the same 1024-square extent.
	# The subsequent original Water Feel reset replaces this empty bootstrap.
	return data

func active_fixture() -> bool:
	return fixture in WATERLAB_FIXTURES

func _waterlab_actual() -> Dictionary:
	# This bounded census runs only at lifecycle boundaries. Preserve every
	# acknowledgement operand even when its snapshot is missing or stale.
	var native: Dictionary = worker.paint_state() if worker != null else {}
	var snapshot: Object = host.latest_snapshot
	return {"native_paint_state":native.duplicate(true),
		"bench_present":bench != null,
		"bench_busy":bench.busy() if bench != null else true,
		"bench_applied_empty":bench.applied.is_empty() if bench != null else true,
		"pending_microscenario_apply":host.pending_microscenario_apply.duplicate(true),
		"pending_water_apply":host.pending_water_apply.duplicate(true),
		"host_paused":bool(host.paused),"snapshot_present":snapshot != null,
		"snapshot_paused":bool(snapshot.paused) if snapshot != null else false,
		"generation":int(native.get("generation",-1)),
		"tick":int(native.get("tick",-1)),
		"revision":int(native.get("revision",-1)),
		"paused":bool(native.get("paused",false)),
		"snapshot_generation":int(snapshot.physics_world_generation) if snapshot != null else -1,
		"snapshot_tick":int(snapshot.tick_index) if snapshot != null else -1,
		"snapshot_serial":int(snapshot.serial) if snapshot != null else -1,
		"uploaded_generation":int(host.last_uploaded_world_generation),
		"uploaded_revision":int(host.last_uploaded_revision),
		"uploaded_serial":int(host.last_uploaded_render_snapshot_serial),
		"water_active":bool(host.tower_context.get("water_active",false)),
		"policy_hash":str(host.tower_context.get("water_policy_hash","")),
		"recipe_hash":str(host.tower_context.get("water_recipe_hash","")),
		"policy":host.tower_context.get("water_policy",{}).duplicate(true),
		"mode":int(host.world_shader.get_shader_parameter("water_presentation_mode")),
		"camera":[host.camera_origin.x,host.camera_origin.y],
		"logical_view":[host.current_view_size.x,host.current_view_size.y],
		"world_extent":[host.world_extent.x,host.world_extent.y],
		"camera_follow":bool(host.camera_follow_enabled),
		"panel_visible":host.water_experiment_panel.visible,
		"pending_apply":not host.pending_water_apply.is_empty()}

func _waterlab_acknowledged(previous_generation: int, previous_upload: int) -> bool:
	if not installed() or host.latest_snapshot == null or not host.pending_water_apply.is_empty():
		return false
	var native: Dictionary = worker.paint_state()
	var generation := int(native.get("generation",-1))
	return generation > previous_generation and int(native.get("tick",-1)) == 0 \
		and host.paused and bool(native.get("paused",false)) and host.latest_snapshot.paused \
		and int(host.latest_snapshot.physics_world_generation) == generation \
		and int(host.latest_snapshot.tick_index) == 0 \
		and host.last_uploaded_world_generation == generation \
		and host.last_uploaded_revision == int(native.get("revision",-1)) \
		and host.last_uploaded_render_snapshot_serial > previous_upload \
		and bool(host.tower_context.get("water_active",false)) \
		and host.tower_context.get("water_policy",{}) == waterlab_policy \
		and str(host.tower_context.get("water_policy_hash","")) == waterlab_policy_hash \
		and str(host.tower_context.get("water_recipe_hash","")) == waterlab_recipe_hash \
		and int(host.world_shader.get_shader_parameter("water_presentation_mode")) == waterlab_mode \
		and host.world_extent == Vector2i(1024,1024) \
		and host.current_view_size == Vector2i(480,270) \
		and host.camera_origin == Vector2(waterlab_recipe.camera_origin) \
		and not host.camera_follow_enabled

func _install_waterlab(reset: bool) -> bool:
	if host.water_experiment_panel == null:
		return fail("original Water Feel panel was not mounted")
	var previous_generation := int(worker.paint_state().get("generation",-1))
	var previous_upload := int(host.last_uploaded_render_snapshot_serial)
	var began := Time.get_ticks_usec()
	if reset:
		# Use the same original public reset, retaining the applied policy.
		host.water_lab_reset()
	else:
		waterlab_mode = 2 if fixture == "waterlab-oriented" else 1
		var draft := {"scenario_id":"fast-dump","mass_bits":5,"coherence_ticks":7,
			"interface_mode":"oriented" if waterlab_mode == 2 else "coverage","seed":441}
		host.water_lab_open()
		var panel: Control = host.water_experiment_panel
		if not panel.visible: return fail("original Water Feel panel refused to open")
		var resolved: Dictionary = WaterProfiles.resolve(panel.profile_input,panel.launch_input,draft)
		if not resolved.get("ok",false): return fail("original Water Feel policy resolver refused the draft")
		waterlab_policy = resolved.policy.duplicate(true)
		waterlab_policy_hash = str(resolved.hash)
		waterlab_recipe = WaterScenarios.recipe(str(resolved.policy.scenario_id),int(resolved.policy.seed))
		waterlab_recipe_hash = WaterScenarios.recipe_hash(waterlab_recipe)
		if waterlab_recipe.is_empty(): return fail("original Water Feel scenario is unavailable")
		panel.set_draft(draft)
		if not panel.submit_draft(): return fail("original Water Feel panel refused Apply + Reset")
		# Closing this original presentation panel does not cancel its native reset.
		panel.hide()
	if not await until(func() -> bool: return _waterlab_acknowledged(previous_generation,previous_upload),
		"original Water Feel Apply + Reset, image and effective presentation acknowledgement"):
		var refusal := {"phase":"warmup_reset" if reset else "initial_apply",
			"status":"acknowledgement_failed","elapsed_usec":Time.get_ticks_usec()-began,
			"previous_generation":previous_generation,"previous_uploaded_serial":previous_upload,
			"expected_policy":waterlab_policy.duplicate(true),"expected_policy_hash":waterlab_policy_hash,
			"expected_recipe_hash":waterlab_recipe_hash,"expected_mode":waterlab_mode,
			"actual":_waterlab_actual()}
		waterlab_installs.append(refusal)
		result.waterlab_acknowledgement_failure = refusal.duplicate(true)
		return false
	waterlab_generation = int(worker.paint_state().get("generation",-1))
	waterlab_installed = true
	var actual := _waterlab_actual()
	waterlab_installs.append({"phase":"warmup_reset" if reset else "initial_apply",
		"elapsed_usec":Time.get_ticks_usec()-began,
		"previous_generation":previous_generation,"previous_uploaded_serial":previous_upload,
		"expected_policy_hash":waterlab_policy_hash,"expected_recipe_hash":waterlab_recipe_hash,
		"expected_mode":waterlab_mode,"status":"acknowledged","actual":actual})
	recipe = {"kind":"original_water_feel_lab","scenario":"fast-dump","seed":441,
		"policy":waterlab_policy.duplicate(true),"policy_hash":waterlab_policy_hash,
		"recipe":waterlab_recipe.duplicate(true),"recipe_hash":waterlab_recipe_hash}
	result.effective_recipe = recipe.duplicate(true)
	result.effective_water_options = {"constructor_scope":"original_water_feel_lab",
		"policy":actual.policy.duplicate(true),"policy_hash":actual.policy_hash,
		"ordinary_workbench_bootstrap_replaced":true}
	return true

func _waterlab_identity_valid(phase: String) -> bool:
	var actual := _waterlab_actual()
	if not bool(actual.water_active) or actual.policy != waterlab_policy or actual.policy_hash != waterlab_policy_hash \
		or actual.recipe_hash != waterlab_recipe_hash or int(actual.mode) != waterlab_mode:
		return fail(phase+": actual Water Feel policy, recipe or presentation mode changed")
	if int(actual.generation) != waterlab_generation or int(actual.snapshot_generation) != waterlab_generation \
		or int(actual.uploaded_generation) != waterlab_generation:
		return fail(phase+": native/snapshot/completed-image generation differs")
	if host.world_extent != Vector2i(1024,1024) or host.current_view_size != Vector2i(480,270) \
		or host.camera_origin != Vector2(waterlab_recipe.camera_origin) or host.camera_follow_enabled:
		return fail(phase+": original source-default world extent or camera changed")
	if bool(actual.pending_apply) or bool(actual.panel_visible):
		return fail(phase+": Water Feel reset or panel remains active")
	return true

func capture_picture(label: String) -> void:
	if label == "before" and not waterlab_installed:
		result.bootstrap_effective_recipe = result.get("effective_recipe",{}).duplicate(true)
		result.bootstrap_workbench_water_options = result.get("effective_water_options",{}).duplicate(true)
		result.bootstrap_startup_and_install_usec = result.get("startup_and_install_usec",-1)
		if not await _install_waterlab(false): return
		result.startup_and_install_usec = Time.get_ticks_usec()-setup_started_usec
	await super.capture_picture(label)

func run_window() -> bool:
	if not waterlab_installed: return false
	if not _waterlab_identity_valid("before warmup"): return false
	if not bench.toggle_pause(): return fail("ordinary Play refused the applied Water Feel World")
	# Match the common observer: natural warmup is excluded in its entirety.
	var warmup_end := Time.get_ticks_msec()+5000
	while Time.get_ticks_msec()<warmup_end or warmup_frames<60:
		await process_frame
		warmup_frames += 1
		if worker.has_failed(): return fail("native worker failed during Water Feel warmup")
	if not await pause_ack(): return false
	result.warmup_native_ticks = worker.paint_state().tick
	# Ordinary Workbench Apply would restore its bootstrap and mode0. Reset the
	# actual applied original Water Feel policy instead, through its public API.
	if not await _install_waterlab(true): return false
	result.warmup_simulation_reset_before_timing = true
	if not _waterlab_identity_valid("timed start"): return false
	initial_snapshot = state()
	if int(initial_snapshot.tick) != 0: return fail("Water Feel timed population did not start at native tick zero")
	var native_window_begin := Time.get_ticks_usec()
	result.presentation_before = presentation_context()
	result.native_context_before = host.latest_snapshot.lab_context.duplicate(true)
	result.waterlab_before = _waterlab_actual()
	if not bench.toggle_pause(): return fail("ordinary Play after Water Feel warmup reset refused")
	host.main_elapsed_usec = 0
	host.shader_elapsed_usec = 0
	host.upload_calls.clear()
	host.measure = true
	recording = true
	camera_started_usec = Time.get_ticks_usec()
	next_edit_usec = camera_started_usec+500000
	var end := camera_started_usec+seconds*1000000
	while Time.get_ticks_usec()<end:
		await process_frame
		timed_actions()
		if worker.has_failed():
			fail("native worker failed in Water Feel timed population")
			break
	recording = false
	host.measure = false
	final_snapshot = state()
	result.native_observation_window_usec = Time.get_ticks_usec()-native_window_begin
	result.presentation_after = presentation_context()
	result.timed_upload_calls = host.upload_calls.duplicate(true)
	result.waterlab_after = _waterlab_actual()
	if not await pause_ack(): return false
	if rows.is_empty(): return fail("no natural Water Feel graphical intervals were collected")
	if int(final_snapshot.tick)<=int(initial_snapshot.tick): return fail("active Water Feel native work did not progress")
	return _waterlab_identity_valid("timed finish")

func finish() -> void:
	var environment := {}
	for key: String in ["CYBERSAND_PALETTE_RGBA_CACHE","CYBERSAND_VAPOUR_SEED_SCAN",
		"CYBERSAND_RENDER_PADDED_COPY","CYBERSAND_PROFILE_PRESENTATION_BOUNDARIES",
		"CYBERSAND_WATER_NEIGHBOUR_REUSE_006A","CYBERSAND_EXACT_MATERIAL_UPLOAD",
		"CYBERSAND_EXPERIMENTAL_EMISSION_REUSE","CYBERSAND_NATIVE_OWNER_POLICY",
		"CYBERSAND_NATIVE_CADENCE_MODE","CYBERSAND_NATIVE_STEP_QUIESCENCE","CYBERSAND_NATIVE_STEP_STATUS",
		"CYBERSAND_PALETTE_CACHE","CYBERSAND_PALETTE_MATERIAL_DOMAIN",
		"CYBERSAND_PALETTE_STATIC_REGION_CACHE","CYBERSAND_PALETTE_FULL_HISTORY"]:
		environment[key] = OS.get_environment(key)
	result["waterlab_supplement"] = {"schema":"cybersand007.water-feel-coverage.v1",
		"fixtures":WATERLAB_FIXTURES,"requested_fixture":fixture,"installed":waterlab_installed,
		"expected_mode":waterlab_mode,"expected_policy_hash":waterlab_policy_hash,
		"expected_recipe_hash":waterlab_recipe_hash,"bootstrap":waterlab_bootstrap,
		"installations":waterlab_installs,"selected_environment":environment,
		"helper_sha256":FileAccess.get_sha256(get_script().resource_path),
		"base_observer_sha256":FileAccess.get_sha256("res://mission007/gameplay_probe.gd"),
		"profiles_source_sha256":FileAccess.get_sha256("res://scripts/water_experiment_profiles.gd"),
		"scenario_source_sha256":FileAccess.get_sha256("res://scripts/water_feel_scenarios.gd"),
		"panel_source_sha256":FileAccess.get_sha256("res://scripts/water_experiment_panel.gd"),
		"controls":"existing Water Feel panel set_draft/submit_draft; connected Apply + Reset; public water_lab_reset",
		"scope":"Original Water Feel constructor/policy, not the ordinary PressureFlow mode0 workload. No mouse-device or physical GPU acceptance."}
	await super.finish()
