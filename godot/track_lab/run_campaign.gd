extends SceneTree
const Fixture = preload("res://track_lab/fixture.gd")
const Scenarios = preload("res://track_lab/scenarios.gd")
const Portable = preload("res://track_lab/portable.gd")
var failures: Array[String] = []
var results: Array[Dictionary] = []
func _initialize() -> void: call_deferred("_run")
func _arg(key: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--"+key+"="): return arg.substr(key.length()+3)
	return fallback
func _run() -> void:
	var architecture: String = _arg("architecture","raycast")
	var suite: String = _arg("suite","full")
	var selected: String = _arg("case","")
	var output: String = _arg("output","user://track-lab-report.json")
	if _arg("catalog","false") == "true":
		var catalog_error: Error = Portable.write_json(output,{"schema":"track-lab-catalog-v1","cases":Scenarios.cases(suite),"architectures":Fixture.ARCHITECTURES})
		quit(0 if catalog_error == OK else 2)
		return
	if not Fixture.ARCHITECTURES.has(architecture):
		push_error("Unknown architecture: "+architecture)
		quit(2)
		return
	var started: int = Time.get_ticks_usec()
	for scenario: Dictionary in Scenarios.cases(suite):
		if not selected.is_empty() and selected != str(scenario.id): continue
		var row: Dictionary = _experiment(architecture,scenario)
		results.append(row)
		print("TRACK_LAB_CASE "+JSON.stringify({"architecture":architecture,"case":scenario.id,"outcome":row.get("outcome","error"),"distance":row.get("distance",0),"fault":row.get("fault","")}))
		await process_frame
	if results.is_empty(): failures.append("No scenarios selected")
	var report: Dictionary = {"schema":"cybersand-track-lab-v1","architecture":architecture,"suite":suite,"godot":Engine.get_version_info(),"backend":ProjectSettings.get_setting("physics/2d/physics_engine"),"dt":Fixture.DT,"platform":OS.get_name(),"source_sha":OS.get_environment("TRACK_LAB_SOURCE_SHA"),"wall_seconds":(Time.get_ticks_usec()-started)/1000000.0,"results":results,"failures":failures,"physical_owner_accepted":false,"cross_platform_lockstep_claim":false}
	if Portable.write_json(output,report) != OK:
		push_error("Cannot write report: "+output)
		quit(2)
		return
	print("TRACK_LAB_COMPLETE "+JSON.stringify({"cases":results.size(),"failures":failures,"output":output}))
	quit(0 if failures.is_empty() else 1)

func _experiment(architecture: String, scenario: Dictionary) -> Dictionary:
	var created: int = Time.get_ticks_usec()
	var fixture := Fixture.new()
	root.add_child(fixture)
	var admitted: Error = fixture.configure(architecture,str(scenario.course),str(scenario.material),scenario.overrides)
	var construction_us: int = Time.get_ticks_usec()-created
	if admitted != OK:
		failures.append(architecture+"/"+str(scenario.id)+" admission "+str(admitted)+" "+fixture.failure)
		fixture.shutdown()
		fixture.free()
		return {"case":scenario.id,"outcome":"admission_error","error":admitted}
	var initial: Dictionary = Portable.value(fixture.initial_assembly)
	var terrain_geometry: Dictionary = Portable.value(fixture.course)
	var config: Dictionary = Portable.value(fixture.cfg)
	var last: Dictionary = {}
	for tick: int in range(int(scenario.settle_ticks)):
		last = fixture.advance({})
		if not str(last.get("fault","")).is_empty(): break
	var origin: Vector2 = last.get("position",fixture.course.spawn)
	var aggregate: Dictionary = {"minimum_y":origin.y,"maximum_y":origin.y,"max_pitch_degrees":0.0,"max_angular_speed":0.0,"travel_distance":0.0,"slip_abs_mean":0.0,"command_speed_error_abs_mean":0.0,"contact_continuity":0.0,"suspension_saturation_fraction":0.0,"solver_contacts_mean":0.0,"solver_contacts_max":0,"sleeping_bodies_max":0,"joint_gap_max":0.0,"derailment_ticks":0}
	var clear_tick: int = -1
	var mechanics := PackedFloat64Array()
	var solver := PackedFloat64Array()
	var totals := PackedFloat64Array()
	var trace: Array[Dictionary] = []
	var completed: int = 0
	var previous_x: float = origin.x
	var checkpoints: Dictionary = {}
	for tick: int in range(int(scenario.ticks)):
		if not str(last.get("fault","")).is_empty(): break
		if tick == int(scenario.damage_tick): fixture.model.damage(str(scenario.damage))
		var scripted_event: Dictionary = Scenarios.event(str(scenario.profile),tick)
		if not scripted_event.is_empty(): fixture.disturb(scripted_event.impulse,float(scripted_event.spin))
		last = fixture.advance(Scenarios.command(str(scenario.profile),tick))
		completed += 1
		var position: Vector2 = last.position
		aggregate.minimum_y = minf(aggregate.minimum_y,position.y)
		aggregate.maximum_y = maxf(aggregate.maximum_y,position.y)
		aggregate.max_pitch_degrees = maxf(aggregate.max_pitch_degrees,rad_to_deg(absf(wrapf(float(last.pitch),-PI,PI))))
		aggregate.max_angular_speed = maxf(aggregate.max_angular_speed,absf(float(last.angular_velocity)))
		aggregate.travel_distance += absf(position.x-previous_x)
		previous_x = position.x
		aggregate.slip_abs_mean += float(last.slip_abs_mean)
		aggregate.command_speed_error_abs_mean += float(last.command_speed_error_abs_mean)
		aggregate.contact_continuity += int(int(last.footprint_contacts) > 0)
		aggregate.suspension_saturation_fraction += int(int(last.suspension_saturated) > 0)
		aggregate.solver_contacts_mean += float(last.solver_contact_points)
		aggregate.solver_contacts_max = maxi(aggregate.solver_contacts_max,int(last.solver_contact_points))
		aggregate.sleeping_bodies_max = maxi(aggregate.sleeping_bodies_max,int(last.sleeping_bodies))
		var diag: Dictionary = last.diagnostics
		aggregate.joint_gap_max = maxf(aggregate.joint_gap_max,float(diag.get("maximum_anchor_error",diag.get("max_anchor_error",diag.get("max_joint_error",0.0)))))
		aggregate.derailment_ticks += int(bool(diag.get("derailed",false)) or int(diag.get("wheel_outside_loop_count",0)) > 0)
		if clear_tick < 0 and position.x >= float(fixture.course.goal_x): clear_tick = tick+1
		mechanics.append(float(last.mechanics_us))
		solver.append(float(last.solver_us))
		totals.append(float(last.total_tick_us))
		if tick in [179,299,359,539,899,1199]: checkpoints[str(tick)] = Portable.value(last)
		if tick % 6 == 0 or tick == int(scenario.ticks)-1:
			var sample: Dictionary = {}
			for key: String in ["tick","time","position","velocity","pitch","angular_velocity","left","right","brake","slip_abs_mean","command_speed_error_abs_mean","footprint_contacts","solver_contact_points","normal_load","traction_requested_abs","suspension_fraction_mean","suspension_saturated","sleeping_bodies","fault"]: sample[key] = last[key]
			trace.append(Portable.value(sample))
	var fault: String = str(last.get("fault",""))
	if not fault.is_empty(): failures.append(architecture+"/"+str(scenario.id)+": "+fault)
	var sample_rows: Array = Portable.value(fixture.footprint)
	var body_ids: Array[int] = []
	for body: RigidBody2D in fixture.assembly: body_ids.append(body.get_instance_id())
	var final_diagnostics: Dictionary = Portable.value(fixture.model.diagnostics())
	var final_position: Vector2 = last.get("position",origin)
	var destruction_start: int = Time.get_ticks_usec()
	fixture.shutdown()
	fixture.free()
	var destruction_us: int = Time.get_ticks_usec()-destruction_start
	var survivors: int = 0
	for id: int in body_ids: survivors += int(is_instance_id_valid(id))
	if survivors != 0: failures.append(architecture+"/"+str(scenario.id)+": leaked body nodes")
	for key: String in ["slip_abs_mean","command_speed_error_abs_mean","contact_continuity","suspension_saturation_fraction","solver_contacts_mean"]: aggregate[key] /= maxi(completed,1)
	aggregate.merge({"case":scenario.id,"scenario":Portable.value(scenario),"input_schedule":Scenarios.schedule(str(scenario.profile),int(scenario.ticks)),"scripted_events":Portable.value(Scenarios.events(str(scenario.profile))),"terrain_geometry":terrain_geometry,"config":config,"initial_assembly":initial,"outcome":"fault" if not fault.is_empty() else ("cleared" if clear_tick >= 0 else "incomplete"),"fault":fault,"completed_ticks":completed,"construction_us":construction_us,"destruction_us":destruction_us,"body_nodes_surviving":survivors,"distance":final_position.x-origin.x,"average_speed":aggregate.travel_distance/maxf(completed*Fixture.DT,Fixture.DT),"traversal_seconds":null if clear_tick < 0 else clear_tick*Fixture.DT,"final":Portable.value(last),"mechanics_us":_stats(mechanics),"solver_us":_stats(solver),"total_tick_us":_stats(totals),"checkpoints":checkpoints,"final_diagnostics":final_diagnostics,"footprint_sample":sample_rows,"trace_stride_ticks":6,"trace":trace,"trace_sha256":JSON.stringify(trace).sha256_text()})
	return aggregate

func _stats(values: PackedFloat64Array) -> Dictionary:
	if values.is_empty(): return {}
	var sorted: PackedFloat64Array = values.duplicate()
	sorted.sort()
	var sum: float = 0.0
	for value: float in sorted: sum += value
	return {"mean":sum/sorted.size(),"p50":sorted[int(sorted.size()*0.5)],"p95":sorted[mini(int(sorted.size()*0.95),sorted.size()-1)],"max":sorted[-1]}
