extends SceneTree

# Native binding coverage; combined playable locomotion/machinery and physical
# owner evaluation remain separate witnesses.
var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []
var completed_continuations: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		printerr("MECHANOGENESIS_TERRAIN_FLEET_FAIL: " + label)

func _world(extent: Vector2i) -> Object:
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	if not world.diagnostic_reset({"extent":extent,"mechanical_world":true,
		"workbench":true,"workers":1,"telemetry":false,"wave_flow":false}):
		_check(false,"native landscape construction " + str(extent))
		return null
	world.set_simulation_window_enabled(false)
	world.set_cadence_lod_enabled(false)
	if not world.mechanical_terramechanics_configure(Vector2i.ZERO,extent):
		_check(false,"full finite landscape terrain admission " + str(extent))
		return null
	return world

func _contacts(count: int = 4, offset: Vector2 = Vector2(40,128)) -> PackedFloat64Array:
	var result := PackedFloat64Array()
	for assembly: int in range(1,count+1):
		for station: int in range(6):
			for side: int in range(2):
				result.append_array(PackedFloat64Array([assembly,7,station,side,1,1,0,
					offset.x+(assembly-1)*48+station*6,offset.y,1,4,1,100,30,90]))
	return result

func _reverse_rows(source: PackedFloat64Array) -> PackedFloat64Array:
	var result := PackedFloat64Array()
	for index: int in range(source.size()/15-1,-1,-1):
		result.append_array(source.slice(index*15,(index+1)*15))
	return result

func _sand(world: Object, extent: Vector2i) -> int:
	var snapshot: Dictionary = world.mechanical_terrain_snapshot(Vector2i.ZERO,extent)
	return PackedByteArray(snapshot.get("cells",PackedByteArray())).count(2)

func _recovery_safe(receipt: Dictionary) -> bool:
	var moves: PackedInt32Array = receipt.get("recovery_moves",PackedInt32Array())
	var regions: PackedInt32Array = receipt.get("recovery_protected_regions",PackedInt32Array())
	var contacts: Array = receipt.get("contacts",[])
	if moves.size()%5!=0 or regions.size()!=contacts.size()*4:
		return false
	if moves.size()/5!=int(receipt.get("recovery_moved_cells",-1)) or int(receipt.get("recovery_protection_violations",-1))!=0:
		return false
	if not bool(receipt.get("tools_idle",false)) and bool(receipt.get("recovery_applied",true)):
		return false
	for index: int in range(contacts.size()):
		var region := Rect2i(regions[index*4],regions[index*4+1],regions[index*4+2],regions[index*4+3])
		var contact: Dictionary = contacts[index]
		if not region.has_point(Vector2i(int(contact.left),int(contact.surface_y))) or not region.has_point(Vector2i(int(contact.left)+int(contact.width)-1,int(contact.surface_y))):
			return false
		for at: int in range(0,moves.size(),5):
			if region.has_point(Vector2i(moves[at],moves[at+1])) or region.has_point(Vector2i(moves[at+2],moves[at+3])):
				return false
	return true

func _continuation(world: Object, extent: Vector2i) -> void:
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var native_bytes: PackedByteArray = bridge.export_physical_state(world)
	var soil: PackedByteArray = world.mechanical_terramechanics_save()
	var reopened: Object = _world(extent)
	if reopened==null:
		return
	_check(bridge.import_physical_state(reopened,native_bytes),"actual native continuation imported")
	_check(reopened.mechanical_terramechanics_configure(Vector2i.ZERO,extent),"soil owner reconstructed after native replacement")
	var corrupt: PackedByteArray = soil.duplicate()
	corrupt[corrupt.size()-1] ^= 1
	_check(not reopened.mechanical_terramechanics_restore(corrupt),"altered soil checksum rejected")
	_check(reopened.mechanical_terramechanics_restore(soil),"native-derived continuation admits valid soil")
	_check(reopened.mechanical_terramechanics_save()==soil,"entire native soil companion survives exact round-trip")
	_check(bridge.export_physical_state(reopened)==native_bytes,"actual canonical native bytes remain exact")
	var changed: Object = _world(extent)
	if changed==null:
		return
	_check(bridge.import_physical_state(changed,native_bytes),"mismatch witness native import")
	_check(changed.mechanical_terramechanics_configure(Vector2i.ZERO,extent),"mismatch witness fresh soil owner")
	_check(changed.diagnostic_fill_rect(Vector2i(128,80),Vector2i.ONE,2),"legitimate native source-byte transition")
	_check(not changed.mechanical_terramechanics_restore(soil),"mismatched actual native source rejects original soil")
	completed_continuations += 1

func _fleet() -> void:
	var extent := Vector2i(512,256)
	var first: Object = _world(extent)
	var second: Object = _world(extent)
	if first == null or second == null:
		return
	for world: Object in [first,second]:
		_check(world.diagnostic_fill_rect(Vector2i(0,128),Vector2i(512,64),2),"native Sand bed")
		_check(world.diagnostic_fill_rect(Vector2i(0,192),Vector2i(512,16),1),"native retaining base")
		# A native World is spatially unbounded; the finite census therefore
		# requires actual side walls, not an assumption that the crop is a wall.
		_check(world.diagnostic_fill_rect(Vector2i(0,0),Vector2i(1,208),1),"left native containment wall")
		_check(world.diagnostic_fill_rect(Vector2i(511,0),Vector2i(1,208),1),"right native containment wall")
	var inventory: int = _sand(first,extent)
	var ordered: PackedFloat64Array = _contacts()
	var reversed: PackedFloat64Array = _reverse_rows(ordered)
	var moved: int = 0
	var maximum_examinations: int = 0
	var maximum_hash_columns: int = 0
	for tick: int in range(24):
		var prior: PackedByteArray = first.mechanical_terramechanics_save()
		var invalid: PackedFloat64Array = ordered.duplicate()
		invalid[7] = 9000
		invalid[22] = 9000
		var rejected: Dictionary = first.mechanical_terramechanics_fleet_step(invalid,tick,true)
		_check(not bool(rejected.get("ok",true)),"entire invalid fleet refused before turn " + str(tick))
		_check(first.mechanical_terramechanics_save()==prior,"refusal preserves exact paired native/soil state")
		var a: Dictionary = first.mechanical_terramechanics_fleet_step(ordered,tick,true)
		var b: Dictionary = second.mechanical_terramechanics_fleet_step(reversed,tick,true)
		_check(bool(a.get("ok",false)) and bool(b.get("ok",false)),"all assemblies admitted at turn " + str(tick))
		if not bool(a.get("ok",false)) or not bool(b.get("ok",false)):
			rows.append({"failure_a":a,"failure_b":b})
			return
		_check(int(a.get("assemblies",0))==4 and int(a.get("projected_contacts",0))==24,"complete fleet receipt")
		_check(int(a.examined_cells)<=24576 and int(a.removed_cells)<=48,"single global fleet budget")
		_check(int(a.removed_cells)==int(a.deposited_cells) and int(a.lost_cells)==0,"native conservation receipt")
		_check(_recovery_safe(a) and _recovery_safe(b),"independent recovery endpoint and loaded footprint witness")
		_check(a.history_hash==b.history_hash and a.removed_cells==b.removed_cells and a.examined_cells==b.examined_cells,
			"shuffled submission has identical history and work")
		var observed: Array = a.get("contacts",[])
		for index: int in range(observed.size()):
			var contact: Dictionary = observed[index]
			_check(int(contact.assembly_id)==index/6+1 and int(contact.generation)==7 and int(contact.station)==index%6,
				"explicit ordered contact identity " + str(index))
		var duplicated: Dictionary = first.mechanical_terramechanics_fleet_step(ordered,tick,true)
		_check(not bool(duplicated.get("ok",true)) and str(duplicated.get("reason",""))=="stale_or_wrong_tick",
			"duplicate native turn cannot reapply fleet loads")
		maximum_examinations = maxi(maximum_examinations,int(a.examined_cells))
		maximum_hash_columns = maxi(maximum_hash_columns,int(a.get("history_hash_columns",0)))
		moved += int(a.removed_cells)
		_check(first.simulation_tick() and second.simulation_tick(),"both real native clocks advance")
	_check(moved>0,"fleet moves actual native soil")
	_check(_sand(first,extent)==inventory and _sand(second,extent)==inventory,"native Sand conservation after ordinary ticks")
	_check(first.get_physical_state_hash()==second.get_physical_state_hash(),"exact resulting native physical state parity")
	_continuation(first,extent)
	rows.append({"case":"four-machine-native-binding","ticks":24,"relocations":moved,
		"maximum_examinations":maximum_examinations,"maximum_hash_columns":maximum_hash_columns,
		"sand_cells":inventory,"final_sand_a":_sand(first,extent),"final_sand_b":_sand(second,extent),"source_count":4,"ordinary_native_ticks":true})

func _large(extent: Vector2i, origin: Vector2i) -> void:
	var started: int = Time.get_ticks_usec()
	var world: Object = _world(extent)
	if world == null:
		return
	_check(world.diagnostic_fill_rect(origin,Vector2i(96,32),2),"distant native soil patch " + str(extent))
	_check(world.diagnostic_fill_rect(origin+Vector2i(0,32),Vector2i(96,8),1),"distant retaining base")
	var input: PackedFloat64Array = _contacts(1,Vector2(origin+Vector2i(24,0)))
	var result: Dictionary = world.mechanical_terramechanics_fleet_step(input,0,true)
	_check(bool(result.get("ok",false)) and int(result.get("projected_contacts",0))==6,"distant stations admitted " + str(extent))
	_check(int(result.get("history_count",0))>=24,"distant native history is retained")
	_check(int(result.get("history_capacity",0))==16384,"large-world fixed sparse history capacity")
	_check(int(result.get("examined_cells",999999))<=24576 and int(result.get("removed_cells",9999))<=48,
		"large canvas preserves local work limit")
	rows.append({"case":"large-native-landscape","extent":extent,"origin":origin,
		"wall_seconds":float(Time.get_ticks_usec()-started)/1000000.0,"receipt":result})

func _step_overlap() -> void:
	# Transpose measured Scout 12-cell-step ray geometry onto an authored
	# native Sand step. Actual combined ray/terrain traversal is a separate test.
	var extent := Vector2i(256,256)
	var world: Object = _world(extent)
	if world == null:
		return
	_check(world.diagnostic_fill_rect(Vector2i(0,128),Vector2i(160,64),2),"overlap lower native shelf")
	_check(world.diagnostic_fill_rect(Vector2i(160,116),Vector2i(96,76),2),"overlap upper native shelf")
	var inventory: int = _sand(world,extent)
	var input := PackedFloat64Array()
	var observations: Array = [[158.082931518555,128,33.6298418045044,4.41134548187256],
		[160.095169067383,116,351.0,3.59908747673035]]
	for station: int in range(observations.size()):
		var row: Array = observations[station]
		for side: int in range(2):
			input.append_array(PackedFloat64Array([1,1,station,side,1,1,0,
				row[0],row[1],1,7.19999980926514,3,row[2],row[3],32.2]))
	var result: Dictionary = world.mechanical_terramechanics_fleet_step(input,0,true)
	_check(bool(result.get("ok",false)) and int(result.get("projected_contacts",0))==2,
		"distinct genuinely loaded stations survive projected overlap")
	_check(int(result.get("overlapping_station_pairs",0))==1,"projected overlap is explicit telemetry")
	_check(int(result.get("removed_cells",0))>0 and _sand(world,extent)==inventory,
		"overlapping native stations relocate matter conservatively")
	_check(_recovery_safe(result),"overlapping footprints also protect recovery endpoints")
	rows.append({"case":"measured-step-geometry-native-transposition","receipt":result})

func _column_record(bytes: PackedByteArray, x: int) -> PackedByteArray:
	# Explicit private companion record witness: slot2, x8, then40 state bytes.
	# A format change must deliberately update this qualification reader.
	if bytes.size()<48:
		return PackedByteArray()
	var count: int = bytes.decode_u32(32)
	if bytes.size()!=48+50*count:
		return PackedByteArray()
	for index: int in range(count):
		var start: int = 40+index*50
		if bytes.decode_s64(start+2)==x:
			return bytes.slice(start,start+50)
	return PackedByteArray()

func _local_edits() -> void:
	var extent := Vector2i(512,256)
	var world: Object = _world(extent)
	if world == null:
		return
	# Non-default Sand state makes a same-material paint an actual tuple edit;
	# repainting an already-identical tuple is correctly a native no-op.
	_check(world.diagnostic_fill_rect(Vector2i(0,128),Vector2i(512,64),2,7),"brush native soil setup")
	var input: PackedFloat64Array = _contacts(2,Vector2(80,128))
	var receipt: Dictionary = world.mechanical_terramechanics_fleet_step(input,0,false)
	_check(bool(receipt.get("ok",false)) and not bool(receipt.get("recovery_applied",true)),
		"active work conservatively defers soil recovery")
	var before: PackedByteArray = world.mechanical_terramechanics_save()
	var near: PackedByteArray = _column_record(before,80)
	var far: PackedByteArray = _column_record(before,128)
	var remote: PackedByteArray = _column_record(before,156)
	_check(near.size()==50 and far.size()==50 and remote.size()==50,"real loaded records retained before edit")
	if near.size()!=50 or far.size()!=50 or remote.size()!=50:
		return
	_check(near[27]==1 and far[27]==1 and remote[27]==1,"loaded records are semantically valid")
	var native_before: String = world.get_physical_state_hash()
	world.paint_disc(80,128,0,2)
	_check(world.get_physical_state_hash()!=native_before,"same-material brush changes actual native tuple")
	var after: PackedByteArray = world.mechanical_terramechanics_save()
	var cleared: PackedByteArray = _column_record(after,80)
	_check(cleared.size()==50 and cleared.slice(10).count(0)==40,
		"ordinary same-material brush clears all stale column metadata")
	_check(_column_record(after,128)==far and _column_record(after,156)==remote,
		"local brush preserves distant full soil records exactly")
	_check(after.decode_u32(32)==before.decode_u32(32),"brush invalidation does not evict history slots")
	var slice: Dictionary = world.mechanical_terrain_snapshot(Vector2i(128,128),Vector2i(1,64))
	var materials: PackedByteArray = slice.get("cells",PackedByteArray())
	var first_sand: int = materials.find(2)
	_check(first_sand>=0,"powered tool fixture finds actual native source matter")
	if first_sand<0:
		return
	var origin := Vector2i(128,128+first_sand)
	var inventory: int = _sand(world,extent)
	var collected: Dictionary = world.mechanical_terrain_command({"request_id":1,"kind":"collect",
		"origin":origin,"radius":0,"reach":1,"max_cells":1,"bucket_id":0,"direction":Vector2i(0,1)})
	_check(bool(collected.get("ok",false)) and int(collected.get("collected",0))==1,
		"native tool captures exactly one real cell")
	var after_tool: PackedByteArray = world.mechanical_terramechanics_save()
	cleared = _column_record(after_tool,128)
	_check(cleared.size()==50 and cleared.slice(10).count(0)==40,
		"tool custody transfer invalidates affected soil metadata")
	_check(_column_record(after_tool,156)==remote,"local tool preserves distant full soil record exactly")
	_check(_sand(world,extent)==inventory-1,"tool cargo removed from native bed exactly once")
	var released: Dictionary = world.mechanical_terrain_command({"request_id":2,"kind":"release",
		"origin":origin,"radius":0,"reach":1,"max_cells":1,"bucket_id":0,"direction":Vector2i(0,1)})
	_check(bool(released.get("ok",false)) and int(released.get("released",0))==1 and
		_sand(world,extent)==inventory,"release returns exact cell custody to native bed")
	rows.append({"case":"ordinary-brush-and-native-tool-local-invalidation","collect":collected,"release":released})

func _ice_support() -> void:
	var extent := Vector2i(256,256)
	var ice: Object = _world(extent)
	var rock: Object = _world(extent)
	if ice==null or rock==null:
		return
	_check(ice.diagnostic_fill_rect(Vector2i(0,128),Vector2i(256,64),9),"existing native Ice ground")
	_check(rock.diagnostic_fill_rect(Vector2i(0,128),Vector2i(256,64),1),"matched rigid native ground")
	var native_before: String = ice.get_physical_state_hash()
	var input: PackedFloat64Array = _contacts(1)
	var frozen: Dictionary = ice.mechanical_terramechanics_fleet_step(input,0,true)
	var rigid: Dictionary = rock.mechanical_terramechanics_fleet_step(input,0,true)
	_check(bool(frozen.get("ok",false)) and bool(frozen.get("metrics_complete",false)),
		"native Ice yields complete contact feedback")
	var ice_contacts: Array = frozen.get("contacts",[])
	var rock_contacts: Array = rigid.get("contacts",[])
	_check(ice_contacts.size()==6 and rock_contacts.size()==6,"all Ice and rock stations admitted")
	for index: int in range(mini(ice_contacts.size(),rock_contacts.size())):
		var a: Dictionary = ice_contacts[index]
		var b: Dictionary = rock_contacts[index]
		_check(str(a.get("outcome",""))=="applied" and int(a.get("support_q8",0))==256 and
			int(a.get("sinkage_q8",1))==0 and int(a.get("compaction_q8",1))==0,
			"Ice retains rigid bearing and no soil compaction")
		_check(int(a.get("traction_capacity_q8",0))>0 and
			int(a.get("traction_capacity_q8",0))*8<int(b.get("traction_capacity_q8",0)),
			"Ice has finite traction materially lower than rock")
	_check(int(frozen.get("removed_cells",1))==0 and ice.get_physical_state_hash()==native_before,
		"soil application cannot move or transform native Ice tuples")
	rows.append({"case":"native-ice-rigid-low-friction","ice":frozen,"rock":rigid})

func _run() -> void:
	if not ClassDB.class_exists(&"CyberNativeCellWorld"):
		_check(false,"source-matched native runtime available")
	else:
		var probe: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
		_check(probe.has_method("mechanical_terramechanics_fleet_step"),"fleet native API available")
		if probe.has_method("mechanical_terramechanics_fleet_step"):
			_fleet()
			_step_overlap()
			_local_edits()
			_ice_support()
			_large(Vector2i(8192,1024),Vector2i(7808,768))
			_large(Vector2i(4096,2048),Vector2i(3904,1960))
			# Runtime script errors can return from an individual function without
			# terminating SceneTree. Every mandatory fixture must reach its receipt.
			_check(rows.size()==6 and completed_continuations==1,"all required native fixture bodies complete")
	print("MECHANOGENESIS_TERRAIN_FLEET_RESULT " + JSON.stringify({"schema":1,"checks":checks,
		"failures":failures,"rows":rows,"owner_physical_acceptance":false,
		"scope":"native binding, actual cells and clock; combined Rapier operation separately qualified"}))
	quit(0 if failures.is_empty() else 1)
