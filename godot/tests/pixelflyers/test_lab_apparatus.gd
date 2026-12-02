extends SceneTree

# Apparatus validation only. Force results come from the production flight model;
# these fixed observations do not qualify trajectories or Rapier integration.
const Lab = preload("res://scripts/pixelflyers/lab_experiments.gd")
const Flight = preload("res://scripts/pixelflyers/flight_model.gd")
const Atmosphere = preload("res://scripts/pixelflyers/atmosphere.gd")
const Timing = preload("res://scripts/pixelflyers/timing_observation.gd")
const Snapshot = preload("res://scripts/simulation_snapshot.gd")
const NativeProfile = preload("res://scripts/pixelflyers/native_timing_profile.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> void:
	checks+=1
	if not value:
		failures+=1
		push_error("PIXELFLYERS_LAB: "+label)

func _timing_observations() -> void:
	# Controlled immutable-publication values exercise copy/age semantics only.
	var source := Snapshot.new()
	source.serial = 12
	source.physics_world_generation = 7
	source.rigid_body_epoch = 3
	source.tick_index = 81
	source.published_usec = 5000
	source.worker_handoff_usec = 5200
	source.last_native_tick_world_generation = 7
	source.last_native_tick_started_usec = 1000
	source.last_native_tick_completed_usec = 4000
	source.last_native_tick_body_sample = 19
	source.last_native_tick_body_publication = 21
	source.render_exchange_time_ms = 1.25
	source.hard_surface_packet_time_ms = 0.25
	source.snapshot_publication_time_ms = 0.5
	var first: Dictionary = Timing.snapshot_fields(source,10000)
	check(first.render_exchange_usec==1250.0 and first.hard_surface_packet_usec==250.0 and first.snapshot_publication_usec==500.0,
		"published stage timings copy milliseconds to microseconds without adding overlapping scopes")
	check(not first.has("native_usec") and not first.has("worker_step_usec") and not first.has("active_blocks"),
		"extra timing observation leaves existing compatibility measurements untouched")
	check(first.timing.native_completion_valid and first.timing.native_age_usec==6000 and first.timing.native_tick==81
		and first.timing.world_generation==7 and first.timing.rigid_epoch==3 and first.timing.native_body_sample==19,
		"native completion age binds to the same copied World tick and body sample")
	source.serial = 13
	source.paused = true
	source.published_usec = 8000
	source.worker_handoff_usec = 8500
	var paused: Dictionary = Timing.snapshot_fields(source,12000)
	check(paused.timing.snapshot_paused and paused.timing.native_tick==first.timing.native_tick
		and paused.timing.native_completed_usec==first.timing.native_completed_usec and paused.timing.native_age_usec==8000,
		"newer paused publication does not claim a new native completion")
	check(first.timing.snapshot_serial==12 and first.timing.native_age_usec==6000 and not first.timing.snapshot_paused,
		"copied timing identity does not change with later source publications")
	var forged: Dictionary = paused.timing.duplicate(true)
	forged.native_age_usec = 1
	forged.native_completion_valid = false
	forged["unbounded_extra"] = {"must_not_escape":true}
	var sanitized: Dictionary = Timing.copied_identity(forged)
	check(sanitized.native_completion_valid and sanitized.native_age_usec==8000 and not sanitized.has("unbounded_extra"),
		"export derives age and validity from bounded source fields rather than trusting supplied flags")
	source.last_native_tick_world_generation = 6
	var old_world: Dictionary = Timing.snapshot_fields(source,12000)
	check(not old_world.timing.native_completion_valid and not old_world.timing.has("native_age_usec"),
		"completion from a retired World cannot receive a current age")
	source.last_native_tick_world_generation = 7
	var future: Dictionary = Timing.snapshot_fields(source,3000)
	check(not future.timing.native_completion_valid and not future.timing.has("native_age_usec"),
		"future completion or handoff clocks do not fabricate a negative age")
	source.last_native_tick_started_usec = 5000
	check(not Timing.snapshot_fields(source,12000).timing.native_completion_valid,"reversed native interval is explicitly unavailable")
	source.last_native_tick_started_usec = 1000
	source.tick_index = 0
	check(not Timing.snapshot_fields(source,12000).timing.native_completion_valid,"tick-zero snapshot is not a completed material measurement")
	source.render_exchange_time_ms = NAN
	source.hard_surface_packet_time_ms = -1.0
	var invalid: Dictionary = Timing.snapshot_fields(source,12000)
	check(not invalid.has("render_exchange_usec") and not invalid.has("hard_surface_packet_usec")
		and invalid.snapshot_publication_usec==500.0,"invalid stage observations are omitted independently")
	check(Timing.snapshot_fields(null,12000).is_empty() and Timing.copied_identity({"schema":"unknown"}).is_empty(),
		"missing snapshot or unknown identity schema stays unavailable")

func _profile_sample(tick: int, duration: float, generation: int = 5, epoch: int = 2) -> Dictionary:
	# Supplied durations exercise bounded statistics, not measured runtime cost.
	var clock: int = 1000000+tick*1000
	return {"native_usec":duration,"worker_step_usec":17.0,"active_blocks":4,
		"timing":{"schema":Timing.SCHEMA,"snapshot_serial":tick+100,"world_generation":generation,
			"rigid_epoch":epoch,"native_tick":tick,"snapshot_paused":false,
			"native_world_generation":generation,"native_started_usec":clock,
			"native_completed_usec":clock+100,"snapshot_published_usec":clock+200,
			"worker_handoff_usec":clock+300,"observed_usec":clock+400,
			"native_body_sample":tick,"native_body_publication":tick+1}}

func _native_tail_profile() -> void:
	var profile := NativeProfile.new()
	var metadata: Dictionary = {"route":"supplied-observation-fixture"}
	check(profile.begin(metadata,_profile_sample(0,0.0).timing),"native profile admits explicit tick-zero owner boundary")
	metadata.route = "mutated"
	var all_accepted: bool = true
	for tick: int in range(1,2001):
		all_accepted = profile.observe(_profile_sample(tick,float(tick))) and all_accepted
	check(all_accepted,"each fresh same-owner native completion is counted once")
	var current: Dictionary = profile.summary()
	check(current.accepted_native_samples==2000 and current.slowest.size()==16
		and current.histogram.counts.size()==267,"native profile storage remains fixed while observation count grows")
	check(current.slowest[0].native_tick==2000 and current.slowest[-1].native_tick==1985
		and current.slowest[0].tick_modulo_256==208,"only the slowest samples and descriptive tick phase are retained")
	var total: int = 0
	for count: int in current.histogram.counts: total += count
	check(total==2000 and current.minimum_native_usec==1.0 and current.maximum_native_usec==2000.0
		and is_equal_approx(current.mean_native_usec,1000.5),"fixed histogram and online extrema/mean account for every admitted duration")
	check(current.p50_native_usec_bounds.lower_usec==750.0 and current.p50_native_usec_bounds.upper_usec==1000.0
		and current.p95_native_usec_bounds.lower_usec==1750.0 and current.p95_native_usec_bounds.upper_usec==2000.0,
		"quantiles expose containing histogram bounds rather than fabricated exact percentiles")
	check(not current.trailing_coverage_known and not current.coverage_complete,
		"a recording without a final owner observation cannot claim complete route coverage")
	var paused: Dictionary = _profile_sample(2000,2000.0)
	paused.timing.snapshot_paused = true
	paused.timing.snapshot_serial = 5000
	paused.timing.observed_usec += 10000
	check(not profile.observe(paused) and profile.summary().counts.duplicates==1
		and profile.summary().accepted_native_samples==2000,"newer paused publication cannot duplicate a native duration")
	var complete: Dictionary = profile.finish(paused)
	check(complete.finished and complete.coverage_complete and complete.native_tick_span==2000
		and complete.metadata.route=="supplied-observation-fixture","final copied boundary closes exact coverage without retaining caller metadata")
	check(not profile.observe(_profile_sample(2001,2001.0)),"finished profile refuses later observations")
	complete.slowest[0].native_usec = -1.0
	complete.histogram.counts[0] = -1
	check(profile.summary().slowest[0].native_usec==2000.0 and profile.summary().histogram.counts[0]>=0,
		"published native profile is an owned copy")
	check(profile.begin({},_profile_sample(0,0.0).timing),"new explicit profile resets the former owner segment")
	profile.observe(_profile_sample(1,100.0))
	profile.observe(_profile_sample(4,400.0))
	var gap: Dictionary = profile.finish(_profile_sample(4,400.0))
	check(gap.accepted_native_samples==2 and gap.missing_native_ticks==2 and not gap.coverage_complete,
		"unobserved native ticks are reported and never filled from repeated last timings")
	profile.begin()
	profile.observe(_profile_sample(10,100.0))
	var unknown: Dictionary = profile.finish(_profile_sample(10,100.0))
	check(not unknown.leading_coverage_known and not unknown.coverage_complete,
		"an unknown leading boundary cannot claim full-window coverage")
	profile.begin({},_profile_sample(0,0.0).timing)
	profile.observe(_profile_sample(1,100.0))
	check(not profile.observe(_profile_sample(0,0.0,6)) and profile.summary().boundary_change.next_world_generation==6,
		"World replacement is fenced even before the replacement has a native completion")
	check(not profile.observe(_profile_sample(2,200.0)) and profile.summary().accepted_native_samples==1,
		"owner boundary seals the old profile instead of resuming it silently")
	profile.begin({},_profile_sample(0,0.0).timing)
	profile.observe(_profile_sample(1,100.0))
	check(not profile.observe(_profile_sample(2,200.0,5,3)) and profile.summary().boundary_change.next_rigid_epoch==3,
		"physical owner epoch changes remain explicit")
	profile.begin({},_profile_sample(0,0.0).timing)
	check(not profile.observe(_profile_sample(1,NAN)) and not profile.observe(_profile_sample(1,-1.0))
		and profile.summary().counts.invalid_duration==2,"invalid native durations do not become invented zero samples")
	profile.observe(_profile_sample(2,200.0))
	check(not profile.observe(_profile_sample(1,100.0)) and profile.summary().counts.stale==1,
		"stale native publications cannot change the histogram")
	check(not profile.observe(_profile_sample(2,201.0)) and profile.summary().counts.inconsistent_completion==1,
		"one completion identity cannot acquire a second different duration")
	var bad: Dictionary = _profile_sample(3,300.0)
	bad.timing.native_world_generation = 4
	check(not profile.observe(bad) and profile.summary().counts.unavailable==1,
		"invalid completion identity cannot enter the native distribution")
	profile.begin({},_profile_sample(0,0.0).timing)
	profile.observe(_profile_sample(1,70000000.0))
	var overflow: Dictionary = profile.finish(_profile_sample(1,70000000.0))
	check(overflow.p99_native_usec_bounds.lower_usec==64000000.0
		and overflow.p99_native_usec_bounds.upper_usec==null and overflow.maximum_native_usec==70000000.0,
		"extreme finite tail retains its actual value in an explicit open-ended histogram bucket")
	var startup: Dictionary = {"schema":Timing.SCHEMA,"world_generation":5,"rigid_epoch":2,
		"native_tick":0,"snapshot_paused":true,"snapshot_serial":1,"snapshot_published_usec":500,
		"worker_handoff_usec":600,"observed_usec":700,"native_world_generation":-1,
		"native_started_usec":-1,"native_completed_usec":-1}
	check(profile.begin({},startup),"real startup without a native completion admits tick-zero baseline")
	var idle: Dictionary = profile.finish({"timing":startup})
	check(idle.leading_coverage_known and idle.trailing_coverage_known and idle.final_native_tick==0
		and idle.accepted_native_samples==0 and not idle.coverage_complete,
		"paused tick-zero window is known but never claims measured native work")
	var stale_baseline: Dictionary = _profile_sample(4,400.0).timing
	stale_baseline.native_world_generation = 3
	check(not profile.begin({},stale_baseline),"nonzero baseline requires an actual same-World completion identity")
	profile.begin({},startup)
	profile.observe(_profile_sample(1,100.0))
	var invalid_terminal: Dictionary = _profile_sample(1,100.0)
	invalid_terminal.timing.snapshot_paused = true
	invalid_terminal.timing.native_completed_usec = -1
	var refused_terminal: Dictionary = profile.finish(invalid_terminal)
	check(not refused_terminal.trailing_coverage_known and not refused_terminal.coverage_complete
		and refused_terminal.counts.invalid_final_identity==1,
		"unavailable terminal completion cannot certify full interval coverage")
	profile.begin({},startup)
	profile.observe(_profile_sample(1,100.0))
	profile.observe(_profile_sample(2,200.0))
	var regressed_terminal: Dictionary = profile.finish(_profile_sample(1,100.0))
	check(not regressed_terminal.trailing_coverage_known and not regressed_terminal.coverage_complete
		and regressed_terminal.native_tick_span==2 and regressed_terminal.accepted_native_samples==2,
		"stale terminal tick cannot shrink the observed native span")
	check(not profile.begin({"oversized":"x".repeat(16385)}),"profile metadata has an explicit fixed byte budget")

func run() -> void:
	_timing_observations()
	_native_tail_profile()
	var frontier: Dictionary = preload("res://scripts/pixelflyers/environments.gd").build("thermal_frontier")
	var frontier_field := Atmosphere.new()
	check(frontier_field.configure(frontier.atmosphere),"expedition admits the actual thermal field")
	var warm_markers := 0
	var sink_markers := 0
	for landmark: Dictionary in frontier.landmarks:
		if str(landmark.kind)!="atmosphere": continue
		var sample: Dictionary = frontier_field.sample(landmark.position,1.0)
		if str(landmark.id).begins_with("frontier-thermal-"):
			warm_markers += 1
			check(Vector2(sample.wind).y < -20.0,"marked thermal actually supplies rising air: "+str(landmark.id))
		elif str(landmark.id)=="frontier-sink":
			sink_markers += 1
			check(Vector2(sample.wind).y > 10.0,"marked sink actually supplies descending air")
	check(warm_markers==7 and sink_markers==1,"expedition navigation covers every authored rising column and sink")
	var field := Atmosphere.new()
	var model := Flight.new()
	check(model.configure(Flight.default_profile("surfaces")),"production aerodynamic model configured")
	var motion := {"position":Vector2(100,100),"velocity":Vector2(100,0),"angle":0.0,
		"angular_velocity":0.0,"mass":2.0,"inertia":100.0,"center_of_mass":Vector2.ZERO}
	for id: String in Lab.IDS:
		var definition := Lab.definition(id)
		check(not definition.is_empty(),"preset definition "+id)
		check(field.configure(Atmosphere.preset(definition.weather)),"preset atmospheric field "+id)
		for tick: int in [0,60,119,120,149,150,179,180,209,210,239,240,299,300,359,360,449,450,599]:
			var controls := Lab.controls_at(id,tick)
			var result := model.advance(motion,controls,field.sample(motion.position,float(tick)/60.0),1.0/60.0)
			check(result.get("valid",false),"preset uses actual admitted flight input "+id+"/"+str(tick)+" "+str(result.get("reason","")))
			for event: Dictionary in Lab.events_at(id,tick): check(event.tick==tick,"event dispatch is exact semantic tick")
	check(Lab.events_at("material_release",120).size()==1 and Lab.events_at("material_release",121).is_empty(),"payload event cannot repeat outside its declared tick")
	var recorder := Lab.new()
	check(recorder.begin("thrust_response",{"source":"test","runtime":"actual flight helper"}),"bounded session recorder starts")
	for tick: int in range(1400):
		motion.position = Vector2(100.0+float(tick)*0.01,100)
		motion.velocity = Vector2(100.0+float(tick)*0.01,0)
		var result := model.advance(motion,Lab.controls_at("thrust_response",tick),field.sample(motion.position,float(tick)/60.0),1.0/60.0)
		check(recorder.record(tick,1.0/60.0,motion,result,{}, {},{"step_usec":12.0}),"bounded observed sample accepted")
	var summary := recorder.summary()
	var retained := recorder.samples()
	check(summary.samples_recorded==1400 and summary.samples_retained==1024 and retained.size()==1024,"history ring does not grow after capacity")
	check(retained[0].tick==376 and retained[-1].tick==1399,"bounded history preserves chronological order")
	check(not retained[-1].has("body_count") and not retained[-1].has("memory_bytes"),"unavailable telemetry is absent rather than fabricated")
	check(not recorder.record(1399,1.0/60.0,motion) and not recorder.record(1300,1.0/60.0,motion),"duplicate and stale semantic samples refused")
	motion.velocity = Vector2(INF,0)
	check(not recorder.record(1400,1.0/60.0,motion),"nonfinite kinematics refused")
	retained[0].tick = -1
	check(recorder.samples()[0].tick==376,"published history is an owned copy")
	var path := "user://pixelflyers-lab-apparatus-test.json"
	check(recorder.export_json(path).is_empty(),"explicit bounded JSON export")
	var loaded: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(loaded is Dictionary and loaded.samples.size()==1024 and loaded.refused_samples==3,"export readback matches observations")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var extreme := Lab.new()
	check(extreme.begin("thrust_response"),"extreme finite observation session")
	motion.velocity = Vector2(1.0e30,-1.0e30)
	check(extreme.record(0,1.0/60.0,motion,{"drag":Vector2(-1.0e30,1.0e30)}),"finite large observations remain admitted")
	var extreme_row: Dictionary = extreme.samples()[0]
	check(is_finite(float(extreme_row.speed)) and is_finite(float(extreme_row.drag_magnitude)),"derived norms do not overflow Vector2 precision")
	var measured := Lab.new()
	check(measured.begin("water_landing"),"measurement-only recorder fixture begins")
	motion.velocity = Vector2(3,4)
	var performance := {"step_usec":12.5,"flush_usec":3.0,"body_count":1,"body_collider_count":6,"terrain_collider_count":8,"collider_count":14,
		"active_blocks":4,"scanned_cells":96,"godot_tracked_static_bytes":1048576,"native_usec":INF,"snapshot_copy_usec":NAN}
	var clock_source := Snapshot.new()
	clock_source.serial = 30
	clock_source.physics_world_generation = 4
	clock_source.rigid_body_epoch = 9
	clock_source.tick_index = 12
	clock_source.last_native_tick_world_generation = 4
	clock_source.last_native_tick_started_usec = 1000
	clock_source.last_native_tick_completed_usec = 2000
	clock_source.published_usec = 2500
	clock_source.worker_handoff_usec = 3000
	clock_source.snapshot_publication_time_ms = 0.7
	performance.merge(Timing.snapshot_fields(clock_source,5000))
	var hydro := {"sample":7,"snapshot":11,"age":0,"response_scale":0.25,"fixed_delta":1.0/60.0,
		"native":{"impulse":Vector2(0,-3),"buoyancy_impulse":Vector2(0,-4),"resistance_impulse":Vector2(0,1),
		"buoyancy_torque":0.5,"wet_area":20.0,"area":100.0,"volume_samples":16,"capacity_scale":NAN,"mean_flow":Vector2(INF,0)}}
	var assisted: Dictionary = model.advance(motion,{"assistance":"hover"},field.sample(motion.position,0.0),1.0/60.0)
	check(assisted.get("valid",false) and Vector2(assisted.assistance_force).length()>0.0,"production assistance force is available for observation")
	check(measured.record(0,1.0/60.0,motion,assisted, {}, {},performance,hydro),"supplied performance and accepted Water receipt fields are recorded")
	var measured_row: Dictionary = measured.samples()[0]
	check(measured_row.assistance_force==[assisted.assistance_force.x,assisted.assistance_force.y] and measured_row.assistance_force_magnitude>0.0,
		"recorder copies post-budget assistance force and its magnitude without altering mechanics")
	check(measured_row.step_usec==12.5 and measured_row.body_collider_count==6 and measured_row.active_blocks==4 and measured_row.scanned_cells==96,"observed timings and counts retain their source units")
	check(measured_row.snapshot_publication_usec==700.0 and measured_row.timing.native_tick==12 and measured_row.timing.native_age_usec==3000,
		"export retains native completion identity and age beside separate publication cost")
	check(measured_row.godot_tracked_static_bytes==1048576 and not measured_row.has("memory_bytes"),"tracked Godot allocation does not fabricate process-memory telemetry")
	check(measured_row.hydro_buoyancy_impulse==[0.0,-4.0] and measured_row.hydro_buoyancy_impulse_magnitude==4.0 and measured_row.hydro_response_scale==0.25,"Water components remain raw with separate response scaling")
	check(measured_row.hydro_sample==7 and measured_row.hydro_snapshot==11 and measured_row.hydro_age==0,"Water receipt sample provenance is retained")
	check(not measured_row.has("native_usec") and not measured_row.has("snapshot_copy_usec") and not measured_row.has("hydro_capacity_scale") and not measured_row.has("hydro_mean_flow"),"invalid scalar/vector measurements are omitted without inventing replacement zeroes")
	performance.step_usec = 99.0
	performance.timing.native_completed_usec = 999999
	hydro.native.buoyancy_impulse = Vector2(0,-100)
	check(measured.samples()[0].step_usec==12.5 and measured.samples()[0].hydro_buoyancy_impulse==[0.0,-4.0] and measured.samples()[0].timing.native_completed_usec==2000,"recorded measurements are owned copies")
	check(measured.record(1,1.0/60.0,motion),"subsequent observation can omit unavailable instrumentation")
	var absent: Dictionary = measured.samples()[1]
	check(not absent.has("step_usec") and not absent.has("hydro_sample") and not absent.has("godot_tracked_static_bytes") and not absent.has("timing"),"missing observations do not repeat stale measurements")
	check(not absent.has("assistance_force") and not absent.has("assistance_force_magnitude"),"missing assistance receipt is absent rather than a fabricated zero")
	check(measured.record(2,1.0/60.0,motion,{"assistance_force":Vector2(INF,0)}),"invalid vector does not reject otherwise valid kinematics")
	check(not measured.samples()[2].has("assistance_force"),"nonfinite assistance vector is omitted from export")
	print("PIXELFLYERS_LAB_RESULT "+JSON.stringify({"checks":checks,"failures":failures,"presets":Lab.IDS.size(),"samples":summary.samples_recorded,"retained":summary.samples_retained,
		"scope":"Input and observation apparatus; trajectory qualification belongs to actual Rapier runtime."}))
	quit(1 if failures>0 else 0)
