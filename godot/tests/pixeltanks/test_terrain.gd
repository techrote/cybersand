extends SceneTree

const Terrain = preload("res://scripts/pixeltanks/pixeltanks_terrain.gd")
var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func expect(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		printerr("PIXELTANKS_TERRAIN_FAIL: "+label)

func count_material(world: Variant, material: int) -> int:
	var capture: Dictionary = world.mechanical_terrain_snapshot(Vector2i.ZERO,Vector2i(256,128))
	var count := 0
	var cells: PackedByteArray = capture.get("cells",PackedByteArray())
	for value: int in cells:
		if value == material: count += 1
	return count

func sample(serial: int, mass: float = 2.0, offset: float = 0.0, friction: float = 0.6) -> Dictionary:
	return {"states":PackedFloat64Array([1,50,50,0,8,8,0,0,0,mass,serial,64,50+offset,50,friction,1.0/60.0,1]),
		"geometry":PackedFloat64Array([-offset,0,8,8]),
		"bodies":[{"id":1,"first_proxy":1,"count":1,"instance_id":1,"generation":1,
			"budget":20.0,"gravity":40.0,"external_drive":false}]}

func prepare(world: Variant, value: Dictionary) -> bool:
	return bool(world.prepare_workbench_coupling(value.states,value.geometry,value.bodies,1,1,true))

func qualify_dynamic_coupling(options: Dictionary) -> void:
	var target: Variant = ClassDB.instantiate("CyberNativeCellWorld")
	expect(target.diagnostic_reset(options),"dynamic mass target constructed")
	expect(target.diagnostic_fill_rect(Vector2i(50,50),Vector2i.ONE,2),"masked grain seeded")
	var first := sample(1,2.0,2.0)
	expect(target.mechanical_prepare_occupancy(first.states,first.geometry,first.bodies,1,1),
		"current COM-relative mask staged before material tools")
	expect(int(target.stored_material_at(50,50))==2 and int(target.rigid_body_id_at(50,50))==1,
		"staging creates occupancy without displacing stored grain")
	var refused: Dictionary = target.mechanical_terrain_command({"kind":"collect","origin":Vector2i(50,50),
		"request_id":1,"radius":0,"max_cells":1,"bucket_id":1})
	expect(int(refused.get("collected",-1))==0,"fresh body mask protects equipment source")
	var loaded := sample(1,4.0,2.0)
	expect(prepare(target,loaded),"same staged serial admits updated mass for one physical preparation")
	var first_packet: Dictionary = target.workbench_coupling_results()
	expect(bool(first_packet.get("valid",false)) and is_equal_approx(float(first_packet.rows[0].mass),4.0),
		"coupling response samples loaded actual mass")
	expect(count_material(target,2)==1,"one overlap reconciliation conserves grain")
	expect(not target.mechanical_prepare_occupancy(loaded.states,loaded.geometry,loaded.bodies,1,1),
		"tools cannot restage after physical preparation in same native tick")
	expect(target.simulation_tick(),"dynamic mass semantic tick")
	var trimmed := sample(2,5.0,-3.0,0.08)
	expect(target.mechanical_prepare_occupancy(trimmed.states,trimmed.geometry,trimmed.bodies,1,1),
		"next tick admits changed ballast, COM and actual terrain friction")
	expect(prepare(target,trimmed),"COM-relative geometry republished with unchanged physical shape")
	var wrong := sample(3,5.0,-3.0)
	wrong.geometry[0] = 0.0
	expect(not prepare(target,wrong),"body-origin geometry with displaced COM refused")
	var ordinary: Variant = ClassDB.instantiate("CyberNativeCellWorld")
	var ordinary_options: Dictionary = options.duplicate()
	ordinary_options.erase("mechanical_world")
	expect(ordinary.diagnostic_reset(ordinary_options),"ordinary Workbench target constructed")
	expect(prepare(ordinary,sample(1)),"ordinary immutable physical roster admitted")
	expect(ordinary.simulation_tick(),"ordinary semantic tick")
	expect(not prepare(ordinary,sample(2,4.0)),"ordinary Workbench mass immutability retained")
	expect(not prepare(ordinary,sample(2,2.0,0.0,0.08)),"ordinary Workbench friction immutability retained")

func qualify_equipment_replay(options: Dictionary) -> void:
	var target: Variant = ClassDB.instantiate("CyberNativeCellWorld")
	expect(target.diagnostic_reset(options),"replay target constructed")
	expect(target.diagnostic_fill_rect(Vector2i(24,20),Vector2i(16,1),2),"replay source seeded")
	var facade := Terrain.new()
	facade.configure(target,Vector2i(256,128))
	var request := {"kind":"collect","origin":Vector2i(31,20),"radius":12,
		"max_cells":4,"bucket_id":1,"request_id":1}
	var first := facade.apply_requests([request])
	expect(first.size()==1 and int(first[0].get("collected",0))==4,
		"equipment identity admitted once")
	var native_serial := int(facade.telemetry().last_request_id)
	var custody: PackedInt32Array = facade.cargo_state().parcels.duplicate()
	var replay := facade.apply_requests([request])
	expect(replay.size()==1 and str(replay[0].get("reason",""))=="stale_equipment_request",
		"equipment replay rejected before native command allocation")
	expect(int(facade.telemetry().last_request_id)==native_serial and facade.cargo_state().parcels==custody,
		"replay cannot change native sequence or exact cargo")
	expect(count_material(target,2)==12,"replayed collection leaves source cells untouched")
	request["request_id"] = 2
	var next := facade.apply_requests([request])
	expect(int(next[0].get("collected",0))==4,"next equipment request remains live")
	request["request_id"] = 1
	request["bucket_id"] = 2
	var other := facade.apply_requests([request])
	expect(int(other[0].get("collected",0))==4,"independent custody owner has independent local sequence")
	expect(count_material(target,2)+facade.cargo_state().parcels.size()/5==16,
		"multiple local sequences preserve total custody")
	request["request_id"] = 3.5
	var invalid := facade.apply_requests([request])
	expect(str(invalid[0].get("reason",""))=="invalid_equipment_identity",
		"noninteger equipment identity cannot bypass replay protection")
	var fresh: Variant = ClassDB.instantiate("CyberNativeCellWorld")
	expect(fresh.diagnostic_reset(options),"fresh replay owner constructed")
	expect(fresh.diagnostic_fill_rect(Vector2i(24,20),Vector2i(16,1),2),"fresh replay source seeded")
	facade.configure(fresh,Vector2i(256,128))
	request["request_id"] = 1
	request["bucket_id"] = 1
	var fresh_receipt := facade.apply_requests([request])
	expect(int(fresh_receipt[0].get("collected",0))==4,
		"new configured world admits new equipment lifetime")

func hydro_sample(serial: int, offset: float = 0.0, loading: float = 156.0) -> Dictionary:
	var value := sample(serial,2.0,offset)
	value.bodies[0]["gravity"] = loading
	value.bodies[0]["hydromechanics"] = {"density":0.02,"drag":1.0,"slam":1.0}
	value.bodies[0]["hydromechanical_probe"] = Vector2(-6.0-offset,0.0)
	value.bodies[0]["hydromechanical_com_offset"] = Vector2(offset,0.0)
	return value

func hydro_fixture(options: Dictionary, surface_y: int, loading: float) -> Dictionary:
	var target: Variant = ClassDB.instantiate("CyberNativeCellWorld")
	expect(target.diagnostic_reset(options),"hydro exclusive native fixture constructed")
	expect(target.diagnostic_fill_rect(Vector2i(10,surface_y),Vector2i(100,110-surface_y),3),
		"hydro fixture uses actual native Water")
	# Authored displaced hull volume starts empty. The production hydro helper
	# reconstructs only from actual Water outside the same native occupancy mask.
	expect(target.diagnostic_fill_rect(Vector2i(46,46),Vector2i(8,8),0),
		"hydro authored initial hull volume contains no retained Water")
	var water_before := count_material(target,3)
	var value := hydro_sample(1,0.0,loading)
	expect(prepare(target,value),"mechanical hydro owner admitted")
	var packet: Dictionary = target.workbench_coupling_results()
	expect(bool(packet.get("valid",false)) and packet.get("rows",[]).size()==1,"hydro response is valid")
	if not bool(packet.get("valid",false)) or packet.get("rows",[]).is_empty(): return {}
	var row: Dictionary = packet.rows[0]
	var hydro: Dictionary = row.get("hydromechanics",{})
	expect(not hydro.is_empty(),"hydro instrumentation accompanies actual physical row")
	if hydro.is_empty(): return {}
	expect(count_material(target,3)==water_before,"hydro sampling never creates or removes actual Water")
	var total: Vector2 = row.impulse
	var fluid: Vector2 = hydro.impulse
	expect(total.is_equal_approx(fluid),"hydro owner receives one fluid wrench without legacy Water pressure")
	expect(int(hydro.get("sample_rows",999))<=192 and int(hydro.get("volume_samples",99999))<=4096,
		"native hydro sampling respects local quadrature bounds")
	return {"world":target,"hydro":hydro,"row":row}

func qualify_hydromechanics(options: Dictionary) -> void:
	var dry := hydro_fixture(options,70,156.0)
	var partial := hydro_fixture(options,50,156.0)
	var wet := hydro_fixture(options,30,156.0)
	var pumped := hydro_fixture(options,30,312.0)
	if dry.is_empty() or partial.is_empty() or wet.is_empty() or pumped.is_empty(): return
	expect(float(dry.hydro.wet_area)==0.0 and Vector2(dry.hydro.impulse)==Vector2.ZERO,
		"dry assembly has no fabricated buoyancy")
	expect(float(partial.hydro.wet_area)>0.0 and float(partial.hydro.wet_area)<64.0,
		"partial immersion produces intermediate displaced volume")
	expect(is_equal_approx(float(wet.hydro.wet_area),64.0) and float(wet.hydro.buoyancy_impulse.y)<0.0,
		"full native immersion provides upward volume-based buoyancy")
	expect(is_equal_approx(float(wet.hydro.buoyancy_impulse.y),-0.02*64.0*156.0/60.0),
		"full-volume native buoyancy matches declared model units")
	expect(float(dry.hydro.propulsor_wetness)==0.0 and float(wet.hydro.propulsor_wetness)>0.9,
		"propulsor admission samples real external Water")
	expect(Vector2(pumped.hydro.buoyancy_impulse).is_equal_approx(Vector2(wet.hydro.buoyancy_impulse)) 		and float(pumped.hydro.fluid_gravity)==156.0,
		"Pump changes assembly weight without scaling fluid gravity")
	expect(wet.world.simulation_tick(),"hydro native semantic tick completed")
	var shifted := hydro_sample(2,3.0)
	expect(wet.world.mechanical_prepare_occupancy(shifted.states,shifted.geometry,shifted.bodies,1,1),
		"hydro COM-relative probe follows actual ballast trim")
	expect(prepare(wet.world,shifted),"trimmed hydro shape and authored propulsor mount admitted")
	var wrong_mount := hydro_sample(3,3.0)
	wrong_mount.bodies[0]["hydromechanical_probe"] = Vector2(-8.0,0.0)
	expect(not prepare(wet.world,wrong_mount),"hydro propulsor mount cannot move during an owner lifetime")
	var wrong_offset := hydro_sample(3,3.0)
	wrong_offset.bodies[0]["hydromechanical_com_offset"] = Vector2(4.0,0.0)
	wrong_offset.bodies[0]["hydromechanical_probe"] = Vector2(-10.0,0.0)
	expect(not prepare(wet.world,wrong_offset),"hydro COM offset must match proxy geometry shift")
	var changed_settings := hydro_sample(3,3.0)
	changed_settings.bodies[0].hydromechanics["density"] = 0.03
	expect(not prepare(wet.world,changed_settings),"hydro material model requires owner reconstruction to change")
	var ordinary: Variant = ClassDB.instantiate("CyberNativeCellWorld")
	var ordinary_options: Dictionary = options.duplicate()
	ordinary_options.erase("mechanical_world")
	expect(ordinary.diagnostic_reset(ordinary_options),"ordinary hydro-refusal fixture constructed")
	expect(prepare(ordinary,sample(1)),"ordinary Workbench admits a dry owner")
	var dry_packet: Dictionary = ordinary.workbench_coupling_results()
	expect(dry_packet.get("rows",[]).size()==1 and not dry_packet.rows[0].has("hydromechanics"),
		"ordinary Workbench does not silently enable experimental hydro")
	expect(ordinary.diagnostic_reset(ordinary_options),"reset for malformed hydro request")
	var incomplete := hydro_sample(1)
	incomplete.bodies[0].erase("hydromechanical_probe")
	expect(not prepare(ordinary,incomplete),"explicit hydro without a probe refuses")
	expect(ordinary.diagnostic_reset(ordinary_options),"reset for explicit hydro request")
	expect(prepare(ordinary,hydro_sample(1)),"ordinary Workbench admits explicitly requested hydro")
	var wet_packet: Dictionary = ordinary.workbench_coupling_results()
	expect(wet_packet.get("rows",[]).size()==1 and wet_packet.rows[0].has("hydromechanics"),
		"explicit hydro returns its own response")
	print("PIXELTANKS_HYDRO_BINDING dry_area=",dry.hydro.wet_area," partial_area=",partial.hydro.wet_area,
		" full_area=",wet.hydro.wet_area," full_buoyancy=",wet.hydro.buoyancy_impulse,
		" pumped_buoyancy=",pumped.hydro.buoyancy_impulse," fluid_gravity=",wet.hydro.fluid_gravity)

func _run() -> void:
	if not ClassDB.class_exists("CyberNativeCellWorld"):
		expect(false,"source-matched native class available")
		quit(1)
		return
	var world: Variant = ClassDB.instantiate("CyberNativeCellWorld")
	var options := {"mechanical_world":true,"extent":Vector2i(256,128),
		"workers":1,"workbench":true,"telemetry":false,"wave_flow":false}
	expect(world.diagnostic_reset(options),"mechanical native World constructed")
	if not world.has_method("mechanical_terrain_command"):
		expect(false,"source-matched terrain API available")
		quit(1)
		return
	expect(world.diagnostic_fill_rect(Vector2i(0,100),Vector2i(256,4),1),"hard floor seeded")
	expect(world.diagnostic_fill_rect(Vector2i(24,85),Vector2i(16,15),2),"Sand bank seeded")
	expect(world.diagnostic_fill_rect(Vector2i(180,90),Vector2i(12,4),9),"Ice support seeded")
	expect(world.diagnostic_fill_rect(Vector2i(210,90),Vector2i(12,4),103),"RawClay support seeded")
	var terrain := Terrain.new()
	terrain.configure(world,Vector2i(256,128))
	var granular := terrain.probe(Vector2(32,60),Vector2(32,110))
	var hard := terrain.probe(Vector2(140,60),Vector2(140,110))
	var ice := terrain.probe(Vector2(185,60),Vector2(185,110))
	var clay := terrain.probe(Vector2(215,60),Vector2(215,110))
	expect(bool(granular.get("hit",false)) and int(granular.get("material_id",0))==2,"real Sand support probed")
	expect(bool(granular.get("displaceable",false)),"Sand marked movable")
	expect(bool(granular.get("native_granular_bearing",false)),"Sand admits native granular bearing")
	expect(not bool(hard.get("native_granular_bearing",true)),"hard Wall bearing remains Rapier-owned")
	expect(not bool(ice.get("native_granular_bearing",true)),"Ice bearing remains Rapier-owned")
	expect(bool(clay.get("hit",false)) and int(clay.get("material_id",0))==103 and not bool(clay.get("native_granular_bearing",true)),"immobile RawClay bearing remains Rapier-owned")
	expect(not bool(terrain.probe(Vector2(140,10),Vector2(140,20)).get("native_granular_bearing",true)),"empty contact has no native granular bearing")
	expect(bool(hard.get("hit",false)) and int(hard.get("material_id",0))==1,"real hard support probed")
	expect(float(ice.get("friction",1))<float(granular.get("friction",0)),"Ice model traction differs")
	expect(not bool(terrain.probe(Vector2.ZERO,Vector2(99999,0)).get("hit",true)),"unbounded probe refused")
	var crop := terrain.crop(Vector2i(20,80),Vector2i(32,24))
	expect(bool(crop.get("ok",false)) and crop.cells.size()==768 and crop.rgba.size()==3072,"bounded crop owns exact native material/RGBA")
	expect(not bool(terrain.crop(Vector2i.ZERO,Vector2i(2048,2048)).get("ok",true)),"oversize crop refused")
	var before := count_material(world,2)
	var gathered := terrain.collect(Vector2i(32,86),0,3,8)
	expect(bool(gathered.get("ok",false)) and int(gathered.get("collected",0))==8,"equipment collects actual cells")
	expect(count_material(world,2)+int(gathered.get("remaining",0))==before,"World plus cargo conservation")
	var release := terrain.release(Vector2i(100,50),0,3,4)
	expect(int(release.get("released",0))==4 and int(release.get("remaining",-1))==4,"partial release retains remaining cargo")
	expect(count_material(world,2)+int(release.get("remaining",0))==before,"partial release conserved")
	var stale: Dictionary = world.mechanical_terrain_command({"kind":"collect","origin":Vector2i(32,90),
		"request_id":int(release.get("request_id",0)),"bucket_id":0,"radius":3,"max_cells":4})
	expect(not bool(stale.get("ok",true)) and str(stale.get("reason",""))=="stale_request","repeated command rejected")
	var invalid: Dictionary = world.mechanical_terrain_command({"kind":"push","origin":Vector2i(32,90),
		"request_id":999,"radius":"3","max_cells":4})
	expect(not bool(invalid.get("ok",true)) and not world.has_failed(),"invalid type refuses without poisoning World")
	expect(world.simulation_tick(),"post-tick native material continuation captured")
	var cargo := terrain.cargo_state()
	expect(int(cargo.get("schema",0))==1 and cargo.parcels.size()==20,"bounded cargo state captured")
	var bridge: Variant = ClassDB.instantiate("CyberDemoBridge")
	var bytes: PackedByteArray = bridge.export_physical_state(world)
	expect(not bytes.is_empty(),"native full physical state exported")
	var restored: Variant = ClassDB.instantiate("CyberNativeCellWorld")
	expect(restored.diagnostic_reset(options),"restore target configured")
	expect(bridge.import_physical_state(restored,bytes),"native physical state imported")
	expect(restored.mechanical_refresh_coupling(),"transient mask field safely reconstructed")
	expect(int(restored.workbench_coupling_results().get("arrival_storage_bytes",0))>0,
		"post-tick continuation retains selective granular arrival observation")
	expect(restored.mechanical_restore_cargo(cargo),"cargo ownership restored")
	expect(not restored.mechanical_restore_cargo(cargo),"cargo import cannot duplicate held material")
	var restored_cargo: Dictionary = restored.mechanical_cargo_state()
	expect(restored_cargo.parcels==cargo.parcels,"cargo tuples remain exact")
	expect(count_material(restored,2)==count_material(world,2),"native cells remain exact after reload")
	var restored_crop: Dictionary = restored.mechanical_terrain_snapshot(Vector2i.ZERO,Vector2i(256,128))
	var source_crop: Dictionary = world.mechanical_terrain_snapshot(Vector2i.ZERO,Vector2i(256,128))
	expect(restored_crop.cells==source_crop.cells,"complete compact canvas identity preserved")
	qualify_dynamic_coupling(options)
	qualify_equipment_replay(options)
	qualify_hydromechanics(options)
	# Actual allocation and probing at both principal canvas shapes.
	# This is a native storage witness, not a traversal/performance pass.
	expect(not world.diagnostic_reset({"extent":Vector2i(8192,1024),"telemetry":false}),
		"ordinary diagnostic extent contract remains bounded")
	for extent: Vector2i in [Vector2i(8192,1024),Vector2i(4096,2048)]:
		var started := Time.get_ticks_usec()
		expect(world.diagnostic_reset({"mechanical_world":true,"extent":extent,"workers":1,
			"workbench":true,"telemetry":false}),"principal mechanical canvas constructed "+str(extent))
		expect(world.diagnostic_fill_rect(Vector2i(extent.x-16,extent.y-8),Vector2i(8,4),2),
			"far-edge native material authored "+str(extent))
		var far: Dictionary = world.mechanical_terrain_snapshot(Vector2i(extent.x-32,extent.y-32),Vector2i(32,32))
		expect(bool(far.get("ok",false)) and far.cells.count(2)==32,"far-edge crop exact "+str(extent))
		print("PIXELTANKS_CANVAS ",extent," construct_and_probe_ms=",float(Time.get_ticks_usec()-started)/1000.0)
	print("PIXELTANKS_TERRAIN_RESULT checks=",checks," failures=",failures.size())
	quit(0 if failures.is_empty() else 1)
