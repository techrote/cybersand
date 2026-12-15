extends SceneTree
# Actual native Water, native material geometry, AircraftRig and Rapier.
# Read-only hydromechanics: no synthetic Water force or pose steering.
const Session=preload("res://scripts/physical_actor_session.gd")
const Aircraft=preload("res://scripts/pixelflyers/catalogue.gd")
const Structure=preload("res://scripts/pixelflyers/aircraft_structure.gd")
const Registry=preload("res://scripts/workbench_actor_catalog.gd")
const Contract=preload("res://scripts/microscenario_contract.gd")
const DT:=1.0/60.0
var scene_owner:Node2D
var native_bridge:Object
var checked:Dictionary
var cases:Array=[]
var checks:=0
var failures:Array[String]=[]
func check(value:bool,message:String)->bool:
	checks+=1
	if not value:
		failures.append(message)
		push_error("PIXELFLYERS_HYDROMECHANICS: "+message)
	return value
func sample_session(session:Node2D,hydro:bool)->Dictionary:
	var sample:Dictionary=session.pack_workbench_sample()
	if not hydro:
		# Explicit opt-out uses the native absent-config contract. No body
		# geometry, mass, motion or impulse application is replaced.
		for body:Dictionary in sample.bodies:
			body.erase("hydromechanics")
			body.erase("hydromechanical_probe")
			body.erase("hydromechanical_com_offset")
	return sample
func _initialize()->void:run.call_deferred()
func get_state(body:RigidBody2D)->Dictionary:
	var pose:Transform2D=PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
	var direct:PhysicsDirectBodyState2D=PhysicsServer2D.body_get_direct_state(body.get_rid())
	return {"position":pose.origin,"angle":pose.get_rotation(),"velocity":PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),"angular_velocity":PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY),"mass":body.mass,"inertia":body.inertia,"godot_reported_inverse_mass":direct.inverse_mass if direct!=null else -1.0,"godot_reported_inverse_inertia":direct.inverse_inertia if direct!=null else -1.0}
func probe(config:Dictionary)->Dictionary:
	var water:bool=bool(config.get("water",true))
	var hydro_enabled:bool=bool(config.get("hydro",true))
	var unweight:bool=bool(config.get("unweight",false))
	var state:=Aircraft.initial_state("pxf_pelican")
	state.glide=false
	state.atmosphere.density=0.0;state.atmosphere.minimum_density=0.0
	state.ballast=float(config.get("ballast",0.0))
	state.assistance="attitude" if bool(config.get("exit",false)) else "manual"
	var material:=Structure.new()
	check(bool(material.restore(state.structure).get("accepted",false)),"actual material restoration")
	# Removed cells remain owned by the native pending outbox. This test
	# does not discard them or introduce an unbooked ownership transition.
	var original_structure:Dictionary=material.snapshot()
	if bool(config.get("damage",false)):
		var removal:Dictionary=material.remove_rect(Rect2i(2,16,44,8))
		check(removal.accepted and int(removal.changed_cells)>0,"actual authored float material removed")
		state.structure=material.export_state()
	var current_structure:Dictionary=material.snapshot()
	check(int(current_structure.cell_balance_error)==0 and absf(float(current_structure.mass_balance_error))<0.000001,"native structural material ledger closes before Water interaction")
	var control:=Registry.default_control("pxf_pelican")
	control.source="human"
	var definition:Dictionary={"model":"pxf_pelican","instance_id":1,"position":Vector2(256,float(config.get("initial_y",108.0))),"producer":"human","usable_index":control.usable_index,"canvas_extent":Vector2i(512,256),"workbench_control":control,"pixelflyers":state,"workbench_options":{"response":"LA-SELECTIVE","budget":20.0,"mass_multiplier":1.0,"inertia_multiplier":1.0,"thrust_multiplier":1.0,"torque_multiplier":1.0,"boost_multiplier":2.0},"retained_motion":{"rotation":float(config.get("angle",0.0)),"linear_velocity":Vector2.ZERO,"angular_velocity":0.0}}
	var session:=Session.new();scene_owner.add_child(session)
	if not session.configure([definition],scene_owner.get_world_2d().space,1):
		var error:String=session.last_error
		session.free();return {"error":error}
	if not hydro_enabled:
		# Configure the fixture's opt-out before the first native sample. The
		# current bridge validates receipt metadata against its immutable roster;
		# removing only copied fields would impersonate a different owner.
		for member:Dictionary in session.bridge._members:
			member.erase("hydromechanics")
			member.erase("hydromechanical_probe")
			member.erase("hydromechanical_com_offset")
	var lifecycle:Dictionary={}
	if bool(config.get("provisional_cycle",false)):
		# PreparedPhysicalSession freezes provisional bodies, then thaws before
		# this same production adoption call. Exercise that real mode boundary
		# without introducing an extra simulation tick or fixture-side repair.
		var body:RigidBody2D=session.bodies()[0]
		lifecycle={"before":get_state(body),"steps_before":session.bridge.manual_step_count()}
		body.freeze=true
		check(PhysicsServer2D.body_get_mode(body.get_rid())==PhysicsServer2D.BODY_MODE_STATIC,
			"provisional lifecycle enters actual static freeze")
		lifecycle["frozen"]=get_state(body)
		body.freeze=false
		check(PhysicsServer2D.body_get_mode(body.get_rid())==PhysicsServer2D.BODY_MODE_RIGID,
			"provisional lifecycle restores actual dynamic mode")
		lifecycle["thawed_before_adoption"]=get_state(body)
	session.adopt_retained_motion()
	if not lifecycle.is_empty():
		lifecycle["adopted"]=get_state(session.bodies()[0])
		lifecycle["steps_after"]=session.bridge.manual_step_count()
		check(lifecycle.steps_before==lifecycle.steps_after,"thaw/adopt synchronization advances no simulation step")
		check(float(lifecycle.before.mass)==float(lifecycle.adopted.mass)
			and float(lifecycle.before.inertia)==float(lifecycle.adopted.inertia),
			"thaw/adopt retains exact authored mass and inertia")
	var sample:Dictionary=sample_session(session,hydro_enabled)
	var world:Object=ClassDB.instantiate(&"CyberNativeCellWorld")
	var rectangles:=PackedInt32Array([0,248,512,8,1,0,120,8,128,1,504,120,8,128,1])
	if water:rectangles.append_array(PackedInt32Array([8,128,496,120,3]))
	var token:int=native_bridge.prepare_liquid_world(world,rectangles,checked.transport.packed,PackedInt32Array(checked.definition.water_semantics),PackedInt32Array(),native_bridge.default_liquid_policy(),{"workbench_extent":Vector2i(512,256),"workbench_response":"LA-SELECTIVE","workbench_sample":sample,"region":PackedInt32Array([0,0,512,256]),"intent":"exploratory","definition_hash":checked.hash,"initial_bodies":session.bridge.pack_body_states(),"workbench_worker_threads":1})
	if token<=0 or not native_bridge.commit_liquid_world(world,token):
		var error:String=native_bridge.get_last_error()
		session.close();session.free();return {"error":error}
	# A configured owner is immutable. Refused experimental metadata may not
	# silently change the authoritative density or contaminate the next sample.
	if str(config.id)=="intact_float":
		for key:String in ["density","drag","slam","unknown"]:
			var invalid:Dictionary=sample.duplicate(true)
			invalid.bodies[0].hydromechanics[key]=0.03 if key=="density" else NAN
			check(not world.prepare_workbench_coupling(invalid.states,invalid.geometry,invalid.bodies,invalid.session,invalid.epoch,false),"changed or invalid hydro configuration refuses before mutation")
		var missing:Dictionary=sample.duplicate(true)
		missing.bodies[0].erase("hydromechanical_probe")
		check(not world.prepare_workbench_coupling(missing.states,missing.geometry,missing.bodies,missing.session,missing.epoch,false),"missing explicit hydro probe refused")
		var changed:Dictionary=sample.duplicate(true)
		changed.bodies[0].hydromechanical_probe=Vector2(1,0)
		check(not world.prepare_workbench_coupling(changed.states,changed.geometry,changed.bodies,changed.session,changed.epoch,false),"live hydro probe mutation refused")
	world.set_simulation_window_enabled(false)
	session.bridge.queue_hard_surface_chunk_snapshot(world.get_hard_surface_chunk_rectangles())
	session.bridge.process_hard_surface_collider_budget(256,0)
	var initial:Dictionary=world.water_experiment_observation(Vector2i.ZERO,Vector2i(512,256))
	var initial_state:Dictionary=get_state(session.bodies()[0])
	var trace:Array=[]
	var application_samples:Array=[]
	var first_nonzero_impulse_checked:=false
	var contacts:=0;var displaced:=0;var unresolved:=0;var applied:=0
	var maximum_upward_impulse:=0.0;var total_vertical_impulse:=0.0;var earliest_contact:=-1
	var errors:Array=[]
	var current:Dictionary=initial_state
	var first_hydro:Dictionary={}
	var last_hydro:Dictionary={}
	var maximum_wet_area:=0.0
	var minimum_capacity_scale:=1.0
	var wet_steps:=0
	var dry_after_wet:=0
	var ticks:=0
	var readback_usec:Array[int]=[]
	var started:=Time.get_ticks_usec()
	for tick:int in range(int(config.get("steps",600))):
		var controls:Dictionary={"glide":true,"unweight":unweight}
		if bool(config.get("exit",false)) and tick>=600:
			controls.glide=false
			controls["torque"]=-1.0 if tick<660 else 0.0
			controls["thrust"]=0.0 if tick<660 else 1.0
		session.submit_workbench_action(1,{"pixelflyers":controls},{"q":false,"e":false,"s":false,"boost":false},false)
		session.advance(DT)
		sample=sample_session(session,hydro_enabled)
		if not world.prepare_workbench_coupling(sample.states,sample.geometry,sample.bodies,sample.session,sample.epoch,true):errors.append("native sample refused at"+str(tick));break
		if not world.simulation_tick():errors.append("native tick failed at"+str(tick));break
		var readback_start:=Time.get_ticks_usec()
		var packet:Dictionary=world.workbench_coupling_results()
		readback_usec.append(Time.get_ticks_usec()-readback_start)
		if not check(packet.get("rows",[]).size()==1,"one physical body receipt row"):break
		var row:Dictionary=packet.rows[0]
		if tick in [0,120,599]:
			check(world.workbench_coupling_results()==packet,"repeated hydro readback is observational and value-identical")
		var hydro:Dictionary=row.get("hydromechanics",{})
		check(hydro_enabled==(not hydro.is_empty()),"copied hydromechanics only for opted-in owner")
		if hydro_enabled:
			if first_hydro.is_empty():first_hydro=hydro.duplicate(true)
			last_hydro=hydro.duplicate(true)
			maximum_wet_area=maxf(maximum_wet_area,float(hydro.wet_area))
			minimum_capacity_scale=minf(minimum_capacity_scale,float(hydro.capacity_scale))
			check(float(hydro.wet_area)>=0.0 and float(hydro.wet_area)<=float(hydro.area)+0.00001,"displaced area bounded by real geometry")
			check(Vector2(hydro.impulse).is_finite() and is_finite(float(hydro.torque)),"finite hydro impulse and torque")
			check(Vector2(hydro.impulse).distance_to(Vector2(hydro.buoyancy_impulse)+Vector2(hydro.resistance_impulse))<0.0001,"hydro component impulses sum once")
			if float(hydro.wet_area)>0.01:
				wet_steps+=1;dry_after_wet=0
			elif wet_steps>0:dry_after_wet+=1
		contacts+=int(row.contacts);displaced+=int(row.displaced);unresolved+=int(row.unresolved)
		if int(row.contacts)>0 and earliest_contact<0:earliest_contact=tick
		maximum_upward_impulse=maxf(maximum_upward_impulse,-Vector2(row.impulse).y)
		total_vertical_impulse+=Vector2(row.impulse).y
		var nonzero_impulse:bool=not Vector2(row.impulse).is_zero_approx() or not is_zero_approx(float(row.torque))
		var measure:bool=tick in [0,120,599] or (nonzero_impulse and not first_nonzero_impulse_checked)
		var before_application:Dictionary={}
		if measure:before_application=get_state(session.bodies()[0])
		var applied_now:int=session.apply_workbench_results(tick+1,packet)
		applied+=applied_now
		if measure:
			var label:String=str(config.id)+" tick "+str(tick)
			var physical_once:Dictionary=get_state(session.bodies()[0])
			var expected_velocity:Vector2=Vector2(before_application.velocity)+Vector2(row.impulse)/float(before_application.mass)
			var expected_omega:float=float(before_application.angular_velocity)+float(row.torque)/float(before_application.inertia)
			var velocity_error:float=Vector2(physical_once.velocity).distance_to(expected_velocity)
			var angular_error:float=absf(float(physical_once.angular_velocity)-expected_omega)
			var correction:Vector2=Vector2(row.get("correction",Vector2.ZERO))
			check(float(before_application.godot_reported_inverse_mass)>0.0
				and absf(float(before_application.godot_reported_inverse_mass)*float(before_application.mass)-1.0)<0.00001,
				"reported inverse mass is current before native impulse "+label)
			check(float(before_application.godot_reported_inverse_inertia)>0.0
				and absf(float(before_application.godot_reported_inverse_inertia)*float(before_application.inertia)-1.0)<0.00001,
				"reported inverse inertia is current before native impulse "+label)
			# Keep the independent physical first-impulse oracle strict. A raw
			# MASS/INERTIA getter alone does not prove Rapier's solver matrix.
			if correction.length()<0.000001:
				check(velocity_error<0.0001,"actual single receipt delta v equals J/m "+label)
				check(angular_error<0.0001,"actual single receipt delta omega equals torque/I "+label)
			application_samples.append({"tick":tick,"before":before_application,"after":physical_once,
				"row":row.duplicate(true),"applied":applied_now,"bridge_application":session.bridge.last_application.duplicate(true),
				"expected_velocity":expected_velocity,"expected_angular_velocity":expected_omega,
				"velocity_error":velocity_error,"angular_velocity_error":angular_error,
				"oracle_applicable":correction.length()<0.000001,"first_nonzero_impulse":nonzero_impulse and not first_nonzero_impulse_checked})
			if nonzero_impulse:first_nonzero_impulse_checked=true
			check(session.apply_workbench_results(tick+1,packet)==0,"one owner row cannot apply its hydro impulse twice "+label)
			check(physical_once==get_state(session.bodies()[0]),"duplicate receipt cannot alter actual physical motion "+label)
		session.bridge.step();session.complete_step()
		current=get_state(session.bodies()[0])
		if measure:application_samples[-1]["after_physics_step"]=current.duplicate(true)
		ticks=tick+1
		if not check(Vector2(current.position).is_finite() and Vector2(current.velocity).is_finite()
			and is_finite(float(current.angle)) and is_finite(float(current.angular_velocity)),"finite actual Rapier motion after Water coupling"):
			errors.append("nonfinite")
			break
		if tick%30==29:trace.append({"tick":tick+1,"state":current.duplicate(true),"hydromechanics":hydro,"impulse":row.impulse,"torque":row.torque,"contacts":row.contacts,"displaced":row.displaced,"unresolved":row.unresolved,"grounded":session.observation(0).grounded})
		if bool(config.get("exit",false)) and tick>660 and dry_after_wet>=30 and Vector2(current.position).y<95.0:break
	readback_usec.sort()
	check(errors.is_empty(),"native/Rapier semantic steps all admitted "+str(config.id))
	check(ticks>=600,"at least ten physical seconds "+str(config.id))
	var result:Dictionary={"id":config.id,"config":config,"ticks":ticks,"semantic_seconds":ticks*DT,"first_hydro":first_hydro,"last_hydro":last_hydro,"maximum_wet_area":maximum_wet_area,"wet_steps":wet_steps,"dry_after_wet":dry_after_wet,"minimum_capacity_scale":minimum_capacity_scale,"original_structure":original_structure,"current_structure":current_structure,"readback_p50_usec":readback_usec[readback_usec.size()/2] if not readback_usec.is_empty() else 0,"readback_p95_usec":readback_usec[int(readback_usec.size()*0.95)] if not readback_usec.is_empty() else 0,"initial":initial_state,"lifecycle":lifecycle,"end":current,"trace":trace,"application_samples":application_samples,"contacts":contacts,"displaced":displaced,"unresolved":unresolved,"applied":applied,"earliest_contact":earliest_contact,"maximum_upward_impulse":maximum_upward_impulse,"total_vertical_impulse":total_vertical_impulse,"initial_water":initial,"final_water":world.water_experiment_observation(Vector2i.ZERO,Vector2i(512,256)),"wall_seconds":float(Time.get_ticks_usec()-started)/1000000.0,"errors":errors}
	check(int(result.initial_water.water_integer)==int(result.final_water.water_integer),"actual Water quantity closes "+str(config.id))
	if hydro_enabled and water:check(wet_steps>100 and maximum_wet_area>5.0,"sustained contact with actual Water")
	if not water:check(maximum_wet_area==0.0 and last_hydro.get("impulse",Vector2.ZERO)==Vector2.ZERO,"dry aircraft receives no water force")
	if bool(config.get("exit",false)):check(dry_after_wet>=30 and Vector2(current.position).y<95.0,"force-only entry/exit clears actual Water")
	session.close();session.free()
	return result
func json_value(v:Variant)->Variant:
	if v is Vector2 or v is Vector2i:return [float(v.x),float(v.y)]
	if v is Array:
		var a:Array=[]
		for p:Variant in v:a.append(json_value(p))
		return a
	if v is Dictionary:
		var d:Dictionary={}
		for k:Variant in v:d[str(k)]=json_value(v[k])
		return d
	return v
func qualify_outcomes()->void:
	var indexed:Dictionary={}
	for result:Dictionary in cases:
		if result.has("error"):return
		indexed[result.id]=result
	var intact:Dictionary=indexed.intact_float
	var damaged:Dictionary=indexed.damaged_float
	var heavy:Dictionary=indexed.heavy_ballast
	check(Vector2(intact.end.position).y<130.0 and absf(float(intact.end.angle))<0.25
		and Vector2(intact.end.velocity).length()<8.0,"loaded real pontoon retains near-horizontal passive flotation after 600 steps")
	check(Vector2(indexed.legacy_water.end.position).y>225.0,"same aircraft without opt-in hydro reaches basin floor")
	check(float(intact.initial.mass)==float(indexed.legacy_water.initial.mass),"flotation improvement does not secretly reduce physical mass")
	check(float(damaged.initial.mass)<float(intact.initial.mass)-1.0
		and int(damaged.current_structure.occupied_cells)<int(intact.current_structure.occupied_cells),"float removal changes actual mass and native collision volume")
	check(int(damaged.current_structure.pending_material_cells)==352,"all 352 removed pontoon cells remain explicitly owned in outbox")
	check(Vector2(damaged.end.position).y>Vector2(intact.end.position).y+5.0
		and absf(float(damaged.end.angle)-float(intact.end.angle))>0.2,"real float loss changes actual immersion and attitude")
	check(absf(float(heavy.initial.mass)-float(intact.initial.mass)-2.0)<0.00001
		and Vector2(heavy.end.position).y>Vector2(intact.end.position).y+1.0,"two units of actual ballast cause deeper passive immersion")
	var light:Dictionary=indexed.unweight_float
	check(float(light.initial.mass)==float(intact.initial.mass)
		and Vector2(light.end.position).y<Vector2(intact.end.position).y-0.5,"Unweight changes load and immersion without changing inertial mass")
	for id:String in ["fully_immersed_intact","fully_immersed_damaged"]:
		var immersed:Dictionary=indexed[id]
		var area:float=float(immersed.current_structure.occupied_cells)
		check(absf(float(immersed.first_hydro.wet_area)-area)<0.00001,"full immersion samples exactly current solid material area "+id)
		var expected:float=-float(Aircraft.record("pxf_pelican").hydromechanics.density)*area*156.0*DT
		check(absf(Vector2(immersed.first_hydro.buoyancy_impulse).y-expected)<0.00001,"measured hydrostatic impulse follows displaced area/density/gravity/dt "+id)

func run()->void:
	if not ClassDB.class_exists("CyberAircraftStructure") or not ClassDB.class_exists("RapierPhysicsServer2D"):
		push_error("Actual native aircraft geometry and pinned Rapier required")
		quit(2)
		return
	var native_path:="res://addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so"
	if OS.get_name()=="Windows":native_path="res://addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"
	var native_hash:=FileAccess.get_sha256(native_path)
	var source_hashes:Dictionary={}
	for source:String in ["res://scripts/pixelflyers/aircraft_rig.gd","res://scripts/pixelflyers/catalogue.gd",
		"res://authoring/pixelflyers/catalogue.json","res://scripts/workbench_physics_bridge.gd",
		"res://scripts/physical_actor_session.gd","res://scripts/pixelflyers/flight_model.gd",
		"res://scripts/pixelflyers/atmosphere.gd","res://scripts/pixelflyers/mass_properties_sync.gd",
		"res://tests/pixelflyers/test_aircraft_hydromechanics.gd"]:
		source_hashes[source]=FileAccess.get_sha256(source)
	checked=Contract.validate(Contract.parse(FileAccess.get_file_as_string("res://tests/fixtures/lcb/lcb.dam.water.freemass.reference.v1.json")).definition)
	native_bridge=ClassDB.instantiate(&"CyberDemoBridge")
	scene_owner=Node2D.new();root.add_child(scene_owner)
	PhysicsServer2D.space_set_active(scene_owner.get_world_2d().space,false)
	for config:Dictionary in [
		{"id":"dry_opted_in","water":false},
		{"id":"legacy_water","hydro":false},
		{"id":"intact_float"},
		{"id":"damaged_float","damage":true},
		{"id":"heavy_ballast","ballast":2.0},
		{"id":"fully_immersed_intact","initial_y":170.0,"provisional_cycle":true},
		{"id":"fully_immersed_damaged","initial_y":170.0,"damage":true},
		{"id":"unweight_float","unweight":true},
		{"id":"entry_and_powered_exit","exit":true,"steps":1000}]:
		var result:=probe(config)
		check(not result.has("error"),"case initialisation succeeds "+str(config.id))
		cases.append(result)
		await process_frame
	qualify_outcomes()
	scene_owner.free()
	check(native_hash==FileAccess.get_sha256(native_path),"native runtime artifact unchanged throughout actual physical run")
	for source:String in source_hashes:
		check(source_hashes[source]==FileAccess.get_sha256(source),"runtime source unchanged during qualified execution: "+source)
	var report:Dictionary={"suite":"pixelflyers_actual_water_hydromechanics","engine":Engine.get_version_info().string,
		"checks":checks,"failures":failures,"passed":failures.is_empty(),"native_sha256":native_hash,
		"scope":"actual native cellular Water, material geometry, AircraftRig and Rapier; compact 512x256 basin; no rendered/Windows physical claim",
		"limits":["Displaced solid area, without trapped air or flooding.","Water samples are read-only; contact/ejection remains the existing cellular protocol.","Air density is zero in these isolated Water witnesses.","Whole-cell removal stays in the native structure transfer outbox until delivered."],
		"companion_source_commit":"59913b22bfd2bd653718c95fc203d3cb18967d03","cases":cases,"sources":source_hashes}
	report=json_value(report)
	var path:=OS.get_environment("PIXELFLYERS_FLIGHT_REPORT")
	if not path.is_empty():
		var file:=FileAccess.open(path,FileAccess.WRITE)
		if file!=null:file.store_string(JSON.stringify(report,"\t"))
	print("PIXELFLYERS_HYDROMECHANICS_REPORT="+JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
