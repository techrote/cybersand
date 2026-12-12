extends "res://tests/test_pixelboats_voyage.gd"
# This fixture is the actual CP05 Linux source-qualification wet voyage from
# run 47553140215, acquired and hash-checked by the independent qualifier.
# Relabelling a newly written packet would not exercise historical migration.
const LEGACY_SHA256 := "cefb35d809926460c9e4c5a518e4160d842e13a96cd98e6cdc771174f585632e"
var legacy_source := ""
var external_bytes_equal := false
var compartments_equal := false
var continued := false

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
	if not check(ui.pixelboats.persistence.request_open(legacy_source),"ordinary Open admits historical voyage"):
		await finish()
		return
	if not await until(func() -> bool: return str(ui.pixelboats.persistence.last_report.get("status","")) in ["restored","failed"],"historical native owners restored"):
		await finish()
		return
	if not check(ui.pixelboats.persistence.last_report.get("status")=="restored","historical voyage restored / "+str(ui.pixelboats.persistence.last_report)):
		await finish()
		return
	if not await until(installed,"historical ownership settled"):
		await finish()
		return
	rig=ui.pixelboats.selected_rig()
	check(host.paused and host.world_extent==packet.extent,"migration retains paused original canvas")
	check(ui.applied==packet.setup,"historical material recipe and vessel definition retained")
	var body_count := 0
	for id: Variant in packet.bodies:
		var saved: Dictionary = packet.bodies[id]
		var parts: Array = host.physical_actor_session.capture_workbench_assembly(int(id)).get("parts",[])
		body_count += saved.parts.size()
		check(parts.size()==saved.parts.size(),"historical independent body roster / "+str(id))
		for i: int in mini(parts.size(),saved.parts.size()):
			check(Vector2(parts[i].position).distance_to(saved.parts[i].position)<0.001,"historical body position / "+str(i))
			check(absf(wrapf(float(parts[i].rotation)-float(saved.parts[i].rotation),-PI,PI))<0.0001,"historical body orientation / "+str(i))
			check(Vector2(parts[i].linear_velocity).distance_to(saved.parts[i].linear_velocity)<0.001,"historical body linear momentum / "+str(i))
			check(absf(float(parts[i].angular_velocity)-float(saved.parts[i].angular_velocity))<0.0001,"historical body angular velocity / "+str(i))
	check(host.physical_actor_session.bodies().size()==body_count,"no duplicate migrated mechanical owners")
	var saved_boat: Dictionary = packet.bodies[1].boat
	var restored: Dictionary = rig.export_pixelboat_state()
	check(restored.parameters==saved_boat.parameters,"legacy hull and loading parameters unchanged")
	check(restored.flood_settings==saved_boat.flood_settings,"legacy valves and pumping configuration unchanged")
	for field: Variant in saved_boat.equipment:
		check(restored.equipment.get(field)==saved_boat.equipment[field],"legacy equipment retained / "+str(field))
	check(absf(float(rig.pixelboat_state().get("gravity_multiplier",0))-1.0)<0.00001,"legacy held controls neutral")
	check(host.physical_actor_session._boat_towing.lines.is_empty(),"migration introduces no fabricated tow")
	check(ui.pixelboats.navigation.visited==packet.visited,"historical voyage progress retained")
	var directory := OS.get_environment("CYBERSAND_PIXELBOATS_OUTPUT")
	if directory.is_empty(): directory=OS.get_cache_dir().path_join("cybersand-pixelboats-migration-"+str(OS.get_process_id()))
	DirAccess.make_dir_recursive_absolute(directory)
	path=directory.path_join("migrated-cp05-v2.cyboat")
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
	compartments_equal=again.capsule.flooding.quantity==packet.capsule.flooding.quantity and again.capsule.flooding.owners.size()==packet.capsule.flooding.owners.size()
	for i: int in mini(again.capsule.flooding.owners.size(),packet.capsule.flooding.owners.size()):
		for field: Variant in packet.capsule.flooding.owners[i]:
			compartments_equal=compartments_equal and again.capsule.flooding.owners[i].get(field)==packet.capsule.flooding.owners[i][field]
	check(compartments_equal,"migration preserves every historical compartment cell and transfer ledger field")
	check(FileAccess.get_sha256(legacy_source)==LEGACY_SHA256,"historical artifact remains byte-identical")
	packet.clear()
	again.clear()
	if check(ui.toggle_pause(),"Play migrated voyage"):
		continued=await advance("continued actual CP05 voyage",60)
	check(continued,"historical machinery and Water continue through production owners")
	await finish()

func finish() -> void:
	var result := {"suite":"pixelboats_voyage_migration","passed":failures.is_empty(),"checks":checks,"failures":failures,
		"legacy_source":legacy_source,"legacy_file_sha256":FileAccess.get_sha256(legacy_source) if not legacy_source.is_empty() else "",
		"external_bytes_equal":external_bytes_equal,"compartments_equal":compartments_equal,"continued":continued,
		"source_revision":source_revision,"native_sha256":native_sha256,"pid":OS.get_process_id(),"process_nonce":process_nonce,
		"platform":OS.get_name(),"elapsed_usec":Time.get_ticks_usec()-started}
	print("PIXELBOATS_VOYAGE_MIGRATION_RESULT ",JSON.stringify(Catalog._json_value(result)))
	await release_host()
	quit(0 if failures.is_empty() else 1)
