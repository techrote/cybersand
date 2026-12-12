extends "res://tests/test_pixelboats_voyage.gd"
# This fixture is the actual CP05 Linux source-qualification wet voyage from
# run 47553140215, acquired and hash-checked by the independent qualifier.
# Its old native catalogue is intentionally refused by the cumulative owner.
# A separately named production-owned current-catalogue v1 control exercises
# the outer schema migration; it is never credited as historical continuation.
const LEGACY_SHA256 := "cefb35d809926460c9e4c5a518e4160d842e13a96cd98e6cdc771174f585632e"
var legacy_source := ""
var external_bytes_equal := false
var compartments_equal := false
var continued := false
var legacy_refused := false
var refusal_witnesses: Array[Dictionary] = []
var current_control_source := ""
var current_control_sha256 := ""
var evidence_directory := ""
var diagnostic_resets: Array[Dictionary] = []
var last_refusal_generation := -1
var restored_generation := -1

func _write_control(destination: String, bytes: PackedByteArray) -> bool:
	var file := FileAccess.open(destination,FileAccess.WRITE)
	if not check(file!=null,"separate control file is writable"): return false
	file.store_buffer(bytes)
	file.close()
	return true

func _open_refused(source: String, expected_reason: String, label: String) -> bool:
	var before_path := evidence_directory.path_join(label+"-before.cyboat")
	if not await save_voyage(before_path): return false
	var before := read_voyage(before_path)
	if before.is_empty(): return false
	check(int(before.capsule.flooding.quantity)>0,label+" refusal control owns real compartment Water")
	var session: Variant = host.physical_actor_session
	var worker: Variant = host.simulation_worker
	var body_ids: Array[int] = []
	for body: Node in session.bodies(): body_ids.append(body.get_instance_id())
	var queued: bool = ui.pixelboats.persistence.request_open(source)
	if queued and not await until(func() -> bool: return str(ui.pixelboats.persistence.last_report.get("status","")) in ["restored","failed"],label+" refusal completes"):
		return false
	var report: Dictionary = ui.pixelboats.persistence.last_report.duplicate(true)
	var refused := str(report.get("status",""))=="failed" and str(report.get("reason","")).contains(expected_reason)
	check(refused,label+" is refused for the exact expected contract / "+str(report))
	if not await until(installed,label+" leaves the existing owner settled"): return false
	var after_path := evidence_directory.path_join(label+"-after.cyboat")
	if not await save_voyage(after_path): return false
	var after := read_voyage(after_path)
	if after.is_empty(): return false
	last_refusal_generation=int(after.capsule.native_generation)
	var after_ids: Array[int] = []
	for body: Node in host.physical_actor_session.bodies(): after_ids.append(body.get_instance_id())
	var native_equal: bool = before.capsule.bytes==after.capsule.bytes and before.capsule.sha256==after.capsule.sha256 \
		and before.capsule.physical_hash==after.capsule.physical_hash and before.capsule.completed_tick==after.capsule.completed_tick \
		and before.capsule.native_generation==after.capsule.native_generation
	var owners_equal: bool = before.bodies==after.bodies and before.capsule.flooding==after.capsule.flooding \
		and before.capsule.water_driver==after.capsule.water_driver and before.physical_tick==after.physical_tick
	check(native_equal,label+" preserves exact native bytes, physical hash, clock and generation")
	check(owners_equal,label+" preserves all body poses, momenta, equipment, compartment cells and ledgers")
	check(host.physical_actor_session==session and host.simulation_worker==worker and body_ids==after_ids,
		label+" replaces neither physical bodies nor their session/worker owners")
	check(host.paused and before.setup==after.setup and before.water_options==after.water_options,
		label+" retains the paused authored setup and Water settings")
	check(FileAccess.get_sha256(legacy_source)==LEGACY_SHA256,label+" leaves authentic CP05 bytes unchanged")
	refusal_witnesses.append({"control":label,"queued":queued,"reason":report.get("reason",""),
		"native_bytes_equal":native_equal,"owners_equal":owners_equal,"paused":host.paused})
	return refused and native_equal and owners_equal

func _current_catalogue_control(historical: Dictionary) -> Dictionary:
	# The CP05 writer at 49bbb4b5 emits the same CYBOAT1 envelope and root fields.
	# Its native/material identity is not changed. Construct a NEW control from
	# current ordinary wet-voyage owners, retaining v1 machinery and all bytes.
	path=evidence_directory.path_join("current-catalogue-production-v2.cyboat")
	create_only=true
	await author_and_save()
	create_only=false
	if not failures.is_empty(): return {}
	var current := read_voyage(path)
	if current.is_empty(): return {}
	var current_keys: Array = current.keys()
	var historical_keys: Array = historical.keys()
	historical_keys.erase("migration")
	current_keys.sort()
	historical_keys.sort()
	if not check(current_keys==historical_keys and Voyage.MAGIC=="CYBOAT1\n" \
		and Voyage.LEGACY_SCHEMA=="pixelboats-voyage-v1" and Voyage.SCHEMA=="pixelboats-voyage-v2",
		"new control has the independently preserved CP05 outer envelope and exact root field inventory"): return {}
	for body: Dictionary in current.bodies.values():
		if not body.has("boat"): continue
		if not check(body.boat.get("version")==1 and body.boat.flood_settings.get("version")==1 \
			and not body.boat.equipment.has("tow"),"new control is genuinely v1 machinery without later tow ownership"): return {}
	var legacy: Dictionary = current.duplicate(true)
	legacy.schema=Voyage.LEGACY_SCHEMA
	current_control_source=evidence_directory.path_join("current-catalogue-outer-v1-control.cyboat")
	if not _write_control(current_control_source,Voyage.encode(legacy)): return {}
	current_control_sha256=FileAccess.get_sha256(current_control_source)
	var migrated := read_voyage(current_control_source)
	if migrated.is_empty(): return {}
	if not check(migrated.get("migration",{})=={"from":Voyage.LEGACY_SCHEMA,"to":Voyage.SCHEMA,"kind":"unchanged-wave-owners"},
		"separate current-catalogue outer-v1 control has the exact explicit migration receipt"): return {}
	var without_receipt := migrated.duplicate(true)
	without_receipt.erase("migration")
	if not check(without_receipt==current,"outer migration changes no current native, body, equipment or authored field"): return {}
	return migrated

func run() -> void:
	legacy_source = OS.get_environment("CYBERSAND_CP05_VOYAGE")
	if legacy_source.is_empty(): legacy_source = OS.get_environment("CYBERSAND_PIXELBOATS_LEGACY_VOYAGE")
	if not check(not legacy_source.is_empty() and FileAccess.file_exists(legacy_source),"authenticated CP05 voyage supplied"):
		await finish()
		return
	if not check(FileAccess.get_sha256(legacy_source)==LEGACY_SHA256,"exact historical CP05 artifact bytes"):
		await finish()
		return
	var packet := read_voyage(legacy_source)
	if packet.is_empty():
		await finish()
		return
	check(packet.schema==Voyage.SCHEMA and packet.get("migration",{}).get("from")==Voyage.LEGACY_SCHEMA,"explicit Wave v1 to v2 migration receipt")
	if not await make_host():
		await finish()
		return
	evidence_directory = OS.get_environment("CYBERSAND_PIXELBOATS_OUTPUT")
	if evidence_directory.is_empty(): evidence_directory=OS.get_environment("CYBERSAND_TEST_ARTIFACT_DIR")
	if evidence_directory.is_empty(): evidence_directory=OS.get_cache_dir().path_join("cybersand-pixelboats-migration-"+str(OS.get_process_id()))
	DirAccess.make_dir_recursive_absolute(evidence_directory)
	var historical: Dictionary = packet
	packet=await _current_catalogue_control(historical)
	if packet.is_empty() or not await make_host():
		await finish()
		return
	var bridge: Variant = ui._liquids.bridge
	var current_validation: Dictionary = bridge.validate_liquid_policy(PackedInt32Array(packet.setup.liquid_policy))
	var historical_validation: Dictionary = bridge.validate_liquid_policy(PackedInt32Array(historical.setup.liquid_policy))
	if not check(current_validation.get("accepted",false) and not historical_validation.get("accepted",true) \
		and historical_validation.get("refusal",{}).get("code")=="stale_capability_matrix" \
		and historical_validation.get("refusal",{}).get("detail")=="catalogue_digest differs from the running build",
		"current catalogue accepted and exact CP05 catalogue refused before material interpretation"):
		await finish()
		return
	var current_v2 := evidence_directory.path_join("current-catalogue-production-v2.cyboat")
	if not check(ui.pixelboats.persistence.request_open(current_v2),"ordinary Open admits real wet current-catalogue refusal control"):
		await finish()
		return
	if not await until(func() -> bool: return str(ui.pixelboats.persistence.last_report.get("status","")) in ["restored","failed"],"wet refusal control restored"):
		await finish()
		return
	if not check(ui.pixelboats.persistence.last_report.get("status")=="restored","wet refusal control uses actual native restoration") or not await until(installed,"wet refusal control settled"):
		await finish()
		return
	legacy_refused=await _open_refused(legacy_source,"stale_capability_matrix: catalogue_digest differs","authentic-cp05")
	# Current malformed and wrong-build controls are distinct from the retained
	# historical packet. Neither decoder nor native membership guards are waived.
	var malformed := Voyage.encode(packet)
	malformed[malformed.size()-1] ^= 1
	var bad_path := evidence_directory.path_join("current-malformed-control.cyboat")
	if _write_control(bad_path,malformed):
		await _open_refused(bad_path,"Voyage checksum differs","current-malformed")
	for item: Array in [[3,"catalogue_digest"],[11,"capability_matrix_digest"]]:
		var stale := packet.duplicate(true)
		stale.setup.liquid_policy[item[0]] = int(stale.setup.liquid_policy[item[0]]) ^ 1
		bad_path=evidence_directory.path_join("current-wrong-"+item[1]+".cyboat")
		if _write_control(bad_path,Voyage.encode(stale)):
			await _open_refused(bad_path,"stale_capability_matrix: "+item[1]+" differs","current-wrong-"+item[1])
	if not failures.is_empty():
		await finish()
		return
	if not check(ui.pixelboats.persistence.request_open(current_control_source),"ordinary Open admits separate compatible current-catalogue outer-v1 control"):
		await finish()
		return
	if not await until(func() -> bool: return str(ui.pixelboats.persistence.last_report.get("status","")) in ["restored","failed"],"compatible current-catalogue native owners restored"):
		await finish()
		return
	if not check(ui.pixelboats.persistence.last_report.get("status")=="restored","compatible current-catalogue voyage restored / "+str(ui.pixelboats.persistence.last_report)):
		await finish()
		return
	if not await until(installed,"compatible current-catalogue ownership settled"):
		await finish()
		return
	rig=ui.pixelboats.selected_rig()
	check(host.paused and host.world_extent==packet.extent,"compatible current-catalogue migration retains paused original canvas")
	check(ui.applied==packet.setup,"compatible current-catalogue material recipe and vessel definition retained")
	var body_count := 0
	for id: Variant in packet.bodies:
		var saved: Dictionary = packet.bodies[id]
		var parts: Array = host.physical_actor_session.capture_workbench_assembly(int(id)).get("parts",[])
		body_count += saved.parts.size()
		check(parts.size()==saved.parts.size(),"compatible current-catalogue independent body roster / "+str(id))
		for i: int in mini(parts.size(),saved.parts.size()):
			check(Vector2(parts[i].position).distance_to(saved.parts[i].position)<0.001,"compatible current-catalogue body position / "+str(i))
			check(absf(wrapf(float(parts[i].rotation)-float(saved.parts[i].rotation),-PI,PI))<0.0001,"compatible current-catalogue body orientation / "+str(i))
			check(Vector2(parts[i].linear_velocity).distance_to(saved.parts[i].linear_velocity)<0.001,"compatible current-catalogue body linear momentum / "+str(i))
			check(absf(float(parts[i].angular_velocity)-float(saved.parts[i].angular_velocity))<0.0001,"compatible current-catalogue body angular velocity / "+str(i))
	check(host.physical_actor_session.bodies().size()==body_count,"no duplicate migrated mechanical owners")
	var saved_boat: Dictionary = packet.bodies[1].boat
	var restored: Dictionary = rig.export_pixelboat_state()
	check(restored.parameters==saved_boat.parameters,"compatible current-catalogue hull and loading parameters unchanged")
	check(restored.flood_settings==saved_boat.flood_settings,"compatible current-catalogue valves and pumping configuration unchanged")
	for field: Variant in saved_boat.equipment:
		check(restored.equipment.get(field)==saved_boat.equipment[field],"compatible current-catalogue equipment retained / "+str(field))
	check(absf(float(rig.pixelboat_state().get("gravity_multiplier",0))-1.0)<0.00001,"compatible current-catalogue held controls neutral")
	check(host.physical_actor_session._boat_towing.lines.is_empty(),"migration introduces no fabricated tow")
	check(ui.pixelboats.navigation.visited==packet.visited,"compatible current-catalogue voyage progress retained")
	var directory := evidence_directory
	DirAccess.make_dir_recursive_absolute(directory)
	path=directory.path_join("migrated-current-catalogue-v2.cyboat")
	if not await save_voyage(path):
		await finish()
		return
	var again := read_voyage(path)
	if again.is_empty():
		await finish()
		return
	external_bytes_equal=again.capsule.bytes==packet.capsule.bytes and again.capsule.sha256==packet.capsule.sha256 and again.capsule.physical_hash==packet.capsule.physical_hash
	check(external_bytes_equal,"migration preserves exact external World bytes and physical hash")
	check(again.capsule.completed_tick==packet.capsule.completed_tick,"migration preserves completed native clock")
	restored_generation=int(again.capsule.native_generation)
	check(restored_generation>last_refusal_generation and again.capsule.flooding.generation==restored_generation,
		"successful migration installs a fresh native owner generation and matching flooding authority")
	compartments_equal=again.capsule.flooding.quantity==packet.capsule.flooding.quantity and again.capsule.flooding.owners.size()==packet.capsule.flooding.owners.size()
	for i: int in mini(again.capsule.flooding.owners.size(),packet.capsule.flooding.owners.size()):
		for field: Variant in packet.capsule.flooding.owners[i]:
			# Both the CP05 and current native restore reconstruct dry_intakes
			# at its fresh-owner default. It is an observational attempt count,
			# never a cell, fractional credit, transfer ledger or solver input.
			if field=="generation":
				compartments_equal=compartments_equal and again.capsule.flooding.owners[i].get(field)==restored_generation \
					and restored_generation>last_refusal_generation
			elif field=="dry_intakes":
				var reset: bool = again.capsule.flooding.owners[i].get(field)==0
				diagnostic_resets.append({"owner":i,"field":field,"saved":packet.capsule.flooding.owners[i][field],"restored":again.capsule.flooding.owners[i].get(field),"expected":0})
				check(reset,"new native owner resets its nonpersistent dry-intake diagnostic")
				compartments_equal=compartments_equal and reset
			else:
				compartments_equal=compartments_equal and again.capsule.flooding.owners[i].get(field)==packet.capsule.flooding.owners[i][field]
	check(compartments_equal,"compatible current-catalogue migration preserves every compartment cell and transfer ledger field")
	check(FileAccess.get_sha256(legacy_source)==LEGACY_SHA256,"historical artifact remains byte-identical")
	packet.clear()
	again.clear()
	if check(ui.toggle_pause(),"Play migrated voyage"):
		continued=await advance("continued compatible current-catalogue v1 control",60)
	check(continued,"compatible current-catalogue machinery and Water continue through production owners")
	await finish()

func finish() -> void:
	var result := {"suite":"pixelboats_voyage_migration","passed":failures.is_empty(),"checks":checks,"failures":failures,
		"legacy_source":legacy_source,"legacy_file_sha256":FileAccess.get_sha256(legacy_source) if not legacy_source.is_empty() else "",
		"historical_refused":legacy_refused,"historical_continued":false,"refusal_witnesses":refusal_witnesses,
		"current_control_source":current_control_source,"current_control_sha256":current_control_sha256,
		"diagnostic_resets":diagnostic_resets,"prior_owner_generation":last_refusal_generation,"restored_owner_generation":restored_generation,"positive_control_scope":"New real-owner current-catalogue outer-v1 to v2 migration; not historical CP05 native continuation",
		"external_bytes_equal":external_bytes_equal,"compartments_equal":compartments_equal,"continued":continued,
		"source_revision":source_revision,"native_sha256":native_sha256,"pid":OS.get_process_id(),"process_nonce":process_nonce,
		"platform":OS.get_name(),"elapsed_usec":Time.get_ticks_usec()-started}
	print("PIXELBOATS_VOYAGE_MIGRATION_RESULT ",JSON.stringify(Catalog._json_value(result)))
	await release_host()
	quit(0 if failures.is_empty() else 1)
