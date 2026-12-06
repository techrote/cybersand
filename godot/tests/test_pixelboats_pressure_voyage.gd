extends "res://tests/test_pixelboats_voyage.gd"
# Both selected pressure laws retain exact host masks, wet machinery and actual
# towing through independent ordinary Main/Workbench process lifetimes.
const Config=preload("res://scripts/pixelboats_config.gd")
var solver: String=""
const Maritime=preload("res://scripts/pixelboat_maritime_profile.gd")
var comparison: Dictionary={}
var marine_completed: bool=false

func release_keys() -> void:
	super.release_keys()
	for code: Key in [KEY_T,KEY_Z,KEY_Y,KEY_W,KEY_S,KEY_A,KEY_D]: key(code,false)

func author_and_save() -> void:
	var extent:=Vector2i(512,512)
	var sea:=Scenes.waterline(extent)
	var policy:=PackedInt32Array(ui.applied.liquid_policy)
	policy[21]=3
	policy[22]=2
	var candidate:=Scenes.create("mechanical_basin",policy,extent)
	candidate.pixelboats=Config.defaults("mechanical_basin")
	candidate.pixelboats.solver=solver
	candidate.pixelboats.enabled=false
	var source:=Setup.instance("pixelboat_survey",1,Vector2(260,sea-10))
	var casualty:=Setup.instance("pixelboat_motor",2,Vector2(160,sea-10))
	source.control.source="human"
	casualty.control.source="passive"
	source.options["boat"]={"thrust_multiplier":1.0,"throttle_slew":2.4,"ballast":1.9,"trim":-0.7,"initial_tank_fill":0.2}
	casualty.options["boat"]={"thrust_multiplier":0.0,"throttle_slew":2.4,"initial_breach_a":0.3,"initial_tank_fill":0.3,"initial_tank_trim":0.4}
	for actor: Dictionary in [source,casualty]: actor.options["hydromechanics"]=Maritime.hydro(StringName(actor.model))
	candidate.actors=[source,casualty]
	candidate.next_id=3
	if not check(ui.apply(candidate,false,0,false,false,{},{},false),"ordinary authoring installs two marine vessels / "+str(ui.message)): return
	if not await until(installed,"two marine owners acknowledged"): return
	if not check(ui.pilot_instance(1),"take actual source vessel controls"): return
	rig=ui.pixelboats.selected_rig()
	if not check(ui.toggle_pause(),"Play coupled marine voyage"): return
	if not await advance("real initial ballast and damaged casualty",120): return
	await pulse(KEY_T)
	var session: Variant=host.physical_actor_session
	if not check(session._boat_towing.has_line(1),"ordinary T casts real cross-vessel cable"): return
	key(KEY_Z,true)
	if not await advance("finite powered winch",12): return
	key(KEY_Z,false)
	key(KEY_W,true)
	if not await advance("coupled powered tow before save",90): return
	key(KEY_W,false)
	check(rig.set_pixelboat_parameters({"depth_hold":true,"depth_target":float(sea+12),"tank_rate":32.0}),"save retains a real active ballast governor")
	if not await advance("depth control changes only real tank inventory",90): return
	key(KEY_Z,true)
	if not await advance("held reel before capture",6): return
	var destination:=OS.get_environment("CYBERSAND_PIXELBOATS_OUTPUT")
	if destination.is_empty(): destination=OS.get_cache_dir().path_join("cybersand-marine-voyage-"+process_nonce)
	if not path.is_empty(): destination=path.get_base_dir()
	DirAccess.make_dir_recursive_absolute(destination)
	if path.is_empty(): path=destination.path_join(solver+"-voyage.cyboat")
	if not await save_voyage(path): return
	release_keys()
	var packet:=read_voyage(path)
	if packet.is_empty(): return
	check(packet.schema==Voyage.PRESSURE_SCHEMA,"pressure machinery uses explicit pressure voyage v1")
	check(packet.bodies.size()==2 and session.bodies().size()==10,"both full physical assemblies saved")
	check(packet.capsule.schema==2 and packet.capsule.physical_format_version==(8 if solver=="pressure_bulk" else 4),"selected law owns its native format and capsule")
	check(packet.capsule.host_masks.occupied.size()>0 and packet.capsule.host_masks.roster.size()>=20,"actual occupied host masks and full proxy roster are saved")
	check(not packet.capsule.water_driver.settings.enabled and packet.water_options.workbench_pressure_voyages,"pressure profile has explicit save admission and no Wave forcing")
	var masquerade:=packet.duplicate(true)
	masquerade.schema=Voyage.SCHEMA
	check(not Voyage.decode(Voyage.encode(masquerade)).ok,"pressure capsule cannot masquerade as a Wave voyage")
	masquerade=packet.duplicate(true)
	masquerade.water_options.workbench_pressure_bulk=not bool(masquerade.water_options.workbench_pressure_bulk)
	check(not Voyage.decode(Voyage.encode(masquerade)).ok,"solver-mismatched pressure voyage refuses before owner replacement")
	check(int(packet.capsule.flooding.quantity)>0,"actual native Water is owned by saved tanks")
	check(packet.bodies[1].boat.flood_settings.depth_hold and packet.bodies[2].boat.flood_settings.breach_a==0.3,"depth mode and casualty damage saved")
	check(packet.bodies[1].boat.equipment.tow.state=="attached","physical cable joins source voyage state")
	var expected: Dictionary={"pid":OS.get_process_id(),"nonce":process_nonce,"native":native_sha256,
		"source":source_revision,"voyage":FileAccess.get_sha256(path),"native_tick":packet.capsule.completed_tick,
		"physical_tick":packet.physical_tick,"body_count":session.bodies().size()}
	var file:=FileAccess.open(path+".witness",FileAccess.WRITE)
	if not check(file!=null,"write separate-lifetime marine expectation"): return
	file.store_buffer(var_to_bytes(expected))
	file.close()
	await release_host()
	if create_only:
		marine_completed=true
		return
	var output: Array=[]
	var args:=PackedStringArray(["--headless","--path",ProjectSettings.globalize_path("res://"),"--script",
		"res://tests/test_pixelboats_pressure_voyage.gd","--","--pressure-solver",solver,"--voyage-reopen",path])
	var code:=OS.execute(OS.get_executable_path(),args,output,true,false)
	check(code==0,"independent marine reopener exits successfully")
	for chunk: Variant in output:
		for line: String in str(chunk).split("\n"):
			if line.begins_with("PIXELBOATS_PRESSURE_VOYAGE_PROFILE "):
				var result: Variant=JSON.parse_string(line.trim_prefix("PIXELBOATS_PRESSURE_VOYAGE_PROFILE "))
				if result is Dictionary: child_result=result
	fresh_process=bool(child_result.get("fresh_process",false))
	check(fresh_process and bool(child_result.get("passed",false)) and int(child_result.get("checks",0))>=53,"independent process retains and continues real marine machinery")
	marine_completed=not child_result.is_empty() and bool(child_result.get("completed",false))
	if not failures.is_empty() or not marine_completed:
		for chunk: Variant in output: print(str(chunk))

func reopen() -> void:
	var packet:=read_voyage(path)
	if packet.is_empty(): return
	var file:=FileAccess.open(path+".witness",FileAccess.READ)
	if not check(file!=null,"separate-process marine witness exists"): return
	var expected: Dictionary=bytes_to_var(file.get_buffer(file.get_length()))
	file.close()
	fresh_process=str(expected.nonce)!=process_nonce and str(expected.nonce).length()==32
	check(fresh_process,"marine reopener has an independent lifetime nonce")
	check(FileAccess.get_sha256(path)==expected.voyage and native_sha256==expected.native and source_revision==expected.source,"exact saved bytes and runtime identities agree across processes")
	if not check(ui.pixelboats.persistence.request_open(path),"ordinary marine Open admitted"): return
	if not await until(func() -> bool: return ui.pixelboats.persistence.last_report.get("status","") in ["restored","failed"],"marine reopen completes"): return
	if not check(ui.pixelboats.persistence.last_report.get("status")=="restored","all saved marine endpoints restore"): return
	if not await until(installed,"restored marine ownership settles"): return
	rig=ui.pixelboats.selected_rig()
	var session: Variant=host.physical_actor_session
	check(host.paused and session.bodies().size()==expected.body_count,"reopened complete owner starts paused")
	check(session._boat_towing.has_line(1) and session._boat_towing.lines[1].reel==0.0,"saved physical line restores while held reel is neutral")
	var link: Dictionary=session._boat_towing.lines[1]
	var source_body: RigidBody2D=session._rigs[session.slot_for_instance(1)]._parts[0]
	var target_body: RigidBody2D=session._rigs[session.slot_for_instance(2)]._parts[0]
	var source_pose: Transform2D=PhysicsServer2D.body_get_state(source_body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
	var target_pose: Transform2D=PhysicsServer2D.body_get_state(target_body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
	check(Vector2(link.source_point).distance_to(source_pose*Vector2(link.source_local))<0.001,"paused restored cable begins at the actual source fitting")
	check(Vector2(link.target_point).distance_to(target_pose*Vector2(link.target_local))<0.001,"paused restored cable ends at the actual casualty fitting")
	for instance: int in [1,2]:
		var saved: Dictionary=packet.bodies[instance]
		var restored: Dictionary=session.capture_workbench_assembly(instance)
		restored["boat"]=session._rigs[session.slot_for_instance(instance)].export_pixelboat_state()
		check(restored.boat==saved.boat,"complete damage, tank, governor and equipment state retained / "+str(instance))
		check(restored.parts.size()==saved.parts.size(),"complete marine part roster / "+str(instance))
		for index: int in mini(restored.parts.size(),saved.parts.size()):
			var a: Dictionary=restored.parts[index]
			var b: Dictionary=saved.parts[index]
			check(Vector2(a.position).distance_to(b.position)<0.001 and absf(wrapf(a.rotation-b.rotation,-PI,PI))<0.0001,"actual retained marine pose / %d:%d"%[instance,index])
			check(Vector2(a.linear_velocity).distance_to(b.linear_velocity)<0.001 and absf(a.angular_velocity-b.angular_velocity)<0.0001,"actual retained marine momentum state / %d:%d"%[instance,index])
	var verification:=path+".reopened.cyboat"
	if not await save_voyage(verification): return
	var again:=read_voyage(verification)
	if again.is_empty(): return
	comparison={"exact_world_bytes":again.capsule.bytes==packet.capsule.bytes,"exact_world_hash":again.capsule.physical_hash==packet.capsule.physical_hash,
		"exact_internal_cells":true,"exact_internal_quantity":again.capsule.flooding.quantity==packet.capsule.flooding.quantity,
		"saved_native_tick":packet.capsule.completed_tick,"restored_native_tick":again.capsule.completed_tick}
	check(comparison.exact_world_bytes and comparison.exact_world_hash,"exact native World survives the independent process")
	comparison["exact_host_masks"]=again.capsule.host_masks==packet.capsule.host_masks
	comparison["exact_water_options"]=again.water_options==packet.water_options
	check(comparison.exact_host_masks,"exact sparse host-mask custody and proxy identities survive the fresh process")
	check(comparison.exact_water_options,"selected pressure law and execution options survive reopening")
	check(again.capsule.pressure_law==packet.capsule.pressure_law and not again.capsule.water_driver.settings.enabled,"restored pressure law never acquires Wave forcing")
	var retained_quantity:=total_quantity()
	check(comparison.exact_internal_quantity and int(again.capsule.flooding.quantity)>0,"exact real internal Water survives reopening")
	for index: int in packet.capsule.flooding.owners.size():
		var a: Dictionary=again.capsule.flooding.owners[index]
		var b: Dictionary=packet.capsule.flooding.owners[index]
		comparison.exact_internal_cells=bool(comparison.exact_internal_cells) and a.cells==b.cells
		check(a.cells==b.cells and a.cumulative_ingress==b.cumulative_ingress and a.cumulative_discharge==b.cumulative_discharge and a.breach_credit==b.breach_credit,"exact tank cells, fractional breach and custody ledger / "+str(index))
		check(a.transfer_ledger==b.transfer_ledger and a.tank_credit==b.tank_credit,"exact per-mechanism custody and metered trim-pump state / "+str(index))
	var length: float=session._boat_towing.observation(1).length
	var before: Vector2=ui.body_state(2).position
	if not check(ui.toggle_pause(),"Play independently reopened marine owners"): return
	if not await advance("neutral controls retain cable",12): return
	check(session._boat_towing.observation(1).length==length and session._boat_towing.lines[1].reel==0.0,"resumed held reel stays neutral")
	key(KEY_W,true)
	key(KEY_Z,true)
	var begin:=physics_tick()
	var witness: Dictionary={"peak_load":0.0}
	if not await until(func() -> bool:
		witness.peak_load=maxf(float(witness.peak_load),float(session._boat_towing.observation(1).get("load",0.0)))
		return physics_tick()>=begin+120,"physical tow continues in independent process"): return
	release_keys()
	check(session._boat_towing.has_line(1) and float(witness.peak_load)>0.0,"reopened finite cable transmits actual force")
	check(Vector2(ui.body_state(2).position).distance_to(before)>0.5,"same unpowered casualty physically continues its voyage")
	comparison["continued_target_distance"]=Vector2(ui.body_state(2).position).distance_to(before)
	comparison["continued_peak_load"]=witness.peak_load
	check(session.bodies().size()==expected.body_count,"continued machinery never duplicates bodies")
	comparison["conserved_continuation"]=total_quantity()==retained_quantity
	check(comparison.conserved_continuation,"external, ballistic and compartment Water remains exact during continued towing")
	marine_completed=true

func finish() -> void:
	check(marine_completed,"complete independent marine witness reached its final boundary")
	var result: Dictionary={"suite":"pixelboats_pressure_voyage_profile","solver":solver,"passed":failures.is_empty(),"checks":checks,
		"failures":failures,"fresh_process":fresh_process,"child_mode":child_mode,"creation_only":create_only,
		"process_nonce":process_nonce,"pid":OS.get_process_id(),"path":path,"native_sha256":native_sha256,
		"source_revision":source_revision,"completed":marine_completed,"comparison":comparison,"child":child_result,"elapsed_usec":Time.get_ticks_usec()-started,
		"phases":phases,"headless":DisplayServer.get_name()=="headless"}
	print("PIXELBOATS_PRESSURE_VOYAGE_PROFILE ",JSON.stringify(Catalog._json_value(result)))
	await release_host()
	quit(0 if failures.is_empty() else 1)

func total_quantity() -> int:
	var snapshot: CyberSimulationSnapshot=host.latest_snapshot
	var total: int=int(snapshot.lab_context.get("wave_flow",{}).get("water_quantity",-1))
	for row: Dictionary in snapshot.lab_context.get("workbench_gcr",{}).get("rows",[]):
		total+=int(row.get("flooding",{}).get("quantity",0))
	return total

func run() -> void:
	var arguments:=OS.get_cmdline_user_args()
	var index:=arguments.find("--pressure-solver")
	if index>=0 and index+1<arguments.size():
		solver=arguments[index+1]
		if not check(solver in ["pressure","pressure_bulk"],"explicit pressure law selected"):
			await finish();return
		await super.run()
		return
	var profiles: Array[Dictionary]=[]
	for selected: String in ["pressure","pressure_bulk"]:
		var output: Array=[]
		var args:=PackedStringArray(["--headless","--path",ProjectSettings.globalize_path("res://"),"--script",
			"res://tests/test_pixelboats_pressure_voyage.gd","--","--pressure-solver",selected])
		var code:=OS.execute(OS.get_executable_path(),args,output,true,false)
		var profile: Dictionary={}
		for chunk: Variant in output:
			for line: String in str(chunk).split("\n"):
				if line.begins_with("PIXELBOATS_PRESSURE_VOYAGE_PROFILE "):
					var parsed: Variant=JSON.parse_string(line.trim_prefix("PIXELBOATS_PRESSURE_VOYAGE_PROFILE "))
					if parsed is Dictionary: profile=parsed
		check(code==0 and profile.get("passed",false) and profile.get("completed",false),"complete independent pressure voyage / "+selected)
		if code!=0 or not bool(profile.get("passed",false)):
			for chunk: Variant in output: print(str(chunk))
		profiles.append(profile)
	var population:=checks
	for profile: Dictionary in profiles:
		population+=int(profile.get("checks",0))+int(profile.get("child",{}).get("checks",0))
	print("PIXELBOATS_PRESSURE_VOYAGE_RESULT ",JSON.stringify({"suite":"pixelboats_pressure_voyage",
		"passed":failures.is_empty(),"completed":profiles.size()==2 and failures.is_empty(),"checks":population,
		"failures":failures,"profiles":profiles,"source_revision":source_revision,"native_sha256":native_sha256,
		"elapsed_usec":Time.get_ticks_usec()-started}))
	quit(0 if failures.is_empty() else 1)
