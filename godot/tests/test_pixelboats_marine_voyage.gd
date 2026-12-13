extends "res://tests/test_pixelboats_voyage.gd"
# Two ordinary Main/Workbench lifetimes retain wet machinery and an actual
# cross-vessel cable, then continue the same physical tow.
const Maritime=preload("res://scripts/pixelboat_maritime_profile.gd")
var comparison: Dictionary={}
var marine_completed: bool=false

func release_keys() -> void:
	super.release_keys()
	for code: Key in [KEY_T,KEY_Z,KEY_Y,KEY_W,KEY_S,KEY_A,KEY_D]: key(code,false)

func author_and_save() -> void:
	var extent:=Vector2i(512,512)
	var sea:=Scenes.waterline(extent)
	var candidate:=Scenes.create("mechanical_basin",PackedInt32Array(ui.applied.liquid_policy),extent)
	var source:=Setup.instance("pixelboat_survey",1,Vector2(260,sea-10))
	var casualty:=Setup.instance("pixelboat_motor",2,Vector2(160,sea-10))
	source.control.source="human"
	casualty.control.source="passive"
	source.options["boat"]={"thrust_multiplier":1.0,"throttle_slew":2.4,"ballast":1.9,"trim":-0.7,"initial_tank_fill":0.2,"initial_breach_b_x":13.25,"initial_breach_b_y":-4.5}
	casualty.options["boat"]={"thrust_multiplier":0.0,"throttle_slew":2.4,"initial_breach_a":0.3,"initial_tank_fill":0.3,"initial_tank_trim":0.4}
	for actor: Dictionary in [source,casualty]: actor.options["hydromechanics"]=Maritime.hydro(StringName(actor.model))
	candidate.actors=[source,casualty]
	candidate.next_id=3
	if not check(ui.apply(candidate,false,0,false,false,{},{},false),"ordinary authoring installs two marine vessels / "+str(ui.message)): return
	if not await until(installed,"two marine owners acknowledged"): return
	if not check(ui.pilot_instance(1),"take actual source vessel controls"): return
	rig=ui.pixelboats.selected_rig()
	var lab: RefCounted=ui.pixelboats.laboratory
	lab.open()
	await process_frame
	check(lab.marine_switches.has("level_trim") and not lab.marine_switches.level_trim.button_pressed,"ordinary Flooding tab exposes optional tank trim in manual mode")
	lab.marine_switches.level_trim.button_pressed=true
	lab.apply_fields()
	check(rig._boat_runtime.settings.get("level_trim",false),"ordinary Lab Apply activates only the finite internal trim governor")
	lab.close()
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
	check(rig.set_pixelboat_parameters({"depth_hold":true,"depth_target":float(sea+12),"tank_rate":32.0,"level_trim":true}),"save retains real active depth and internal-trim governors")
	if not await advance("depth control changes only real tank inventory",90): return
	key(KEY_Z,true)
	if not await advance("held reel before capture",6): return
	var destination:=OS.get_environment("CYBERSAND_PIXELBOATS_OUTPUT")
	if destination.is_empty(): destination=OS.get_cache_dir().path_join("cybersand-marine-voyage-"+process_nonce)
	if not path.is_empty(): destination=path.get_base_dir()
	DirAccess.make_dir_recursive_absolute(destination)
	if path.is_empty(): path=destination.path_join("marine-voyage.cyboat")
	if not await save_voyage(path): return
	release_keys()
	var packet:=read_voyage(path)
	if packet.is_empty(): return
	check(packet.schema=="pixelboats-voyage-v2","new machinery uses explicit voyage v2")
	check(packet.bodies.size()==2 and session.bodies().size()==10,"both full physical assemblies saved")
	check(int(packet.capsule.flooding.quantity)>0,"actual native Water is owned by saved tanks")
	check(packet.bodies[1].boat.flood_settings.depth_hold and packet.bodies[2].boat.flood_settings.breach_a==0.3,"depth mode and casualty damage saved")
	check(packet.bodies[1].boat.parameters.get("level_trim",false),"configured tank trim machinery survives voyage capture")
	check(packet.bodies[1].boat.parameters.initial_breach_b_x==13.25 and packet.bodies[1].boat.parameters.initial_breach_b_y==-4.5,"optional authored breach coordinates survive the profile snapshot")
	check(packet.bodies[1].boat.flood_settings.breach_b==0.0 and packet.bodies[1].boat.flood_settings.breach_b_x==13.25 and packet.bodies[1].boat.flood_settings.breach_b_y==-4.5,"closed authored aperture keeps its exact real local coordinates")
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
		"res://tests/test_pixelboats_marine_voyage.gd","--","--voyage-reopen",path])
	var code:=OS.execute(OS.get_executable_path(),args,output,true,false)
	check(code==0,"independent marine reopener exits successfully")
	for chunk: Variant in output:
		for line: String in str(chunk).split("\n"):
			if line.begins_with("PIXELBOATS_MARINE_VOYAGE_RESULT "):
				var result: Variant=JSON.parse_string(line.trim_prefix("PIXELBOATS_MARINE_VOYAGE_RESULT "))
				if result is Dictionary: child_result=result
	fresh_process=bool(child_result.get("fresh_process",false))
	check(fresh_process and bool(child_result.get("passed",false)) and int(child_result.get("checks",0))>=56,"independent process retains and continues real marine machinery")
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
	check(rig._boat_runtime.settings.get("level_trim",false),"independent lifetime restores the configured finite trim governor")
	check(rig.pixelboat_state().parameters.initial_breach_b_x==13.25 and rig.pixelboat_state().flood_settings.breach_b_x==13.25 and rig.pixelboat_state().flood_settings.breach_b_y==-4.5,"independent lifetime restores authored and live aperture coordinates")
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
	marine_completed=true

func finish() -> void:
	check(marine_completed,"complete independent marine witness reached its final boundary")
	var result: Dictionary={"suite":"pixelboats_marine_voyage","passed":failures.is_empty(),"checks":checks,
		"failures":failures,"fresh_process":fresh_process,"child_mode":child_mode,"creation_only":create_only,
		"process_nonce":process_nonce,"pid":OS.get_process_id(),"path":path,"native_sha256":native_sha256,
		"source_revision":source_revision,"completed":marine_completed,"comparison":comparison,"child":child_result,"elapsed_usec":Time.get_ticks_usec()-started,
		"phases":phases,"headless":DisplayServer.get_name()=="headless"}
	print("PIXELBOATS_MARINE_VOYAGE_RESULT ",JSON.stringify(Catalog._json_value(result)))
	await release_host()
	quit(0 if failures.is_empty() else 1)
