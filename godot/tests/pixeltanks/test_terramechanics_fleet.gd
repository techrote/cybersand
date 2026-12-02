extends SceneTree

# Native binding coverage; combined playable locomotion/machinery and physical
# owner evaluation remain separate witnesses.
var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []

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

func _run() -> void:
	if not ClassDB.class_exists(&"CyberNativeCellWorld"):
		_check(false,"source-matched native runtime available")
	else:
		var probe: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
		_check(probe.has_method("mechanical_terramechanics_fleet_step"),"fleet native API available")
		if probe.has_method("mechanical_terramechanics_fleet_step"):
			_fleet()
			_large(Vector2i(8192,1024),Vector2i(7808,768))
			_large(Vector2i(4096,2048),Vector2i(3904,1960))
	print("MECHANOGENESIS_TERRAIN_FLEET_RESULT " + JSON.stringify({"schema":1,"checks":checks,
		"failures":failures,"rows":rows,"owner_physical_acceptance":false,
		"scope":"native binding, actual cells and clock; combined Rapier operation separately qualified"}))
	quit(0 if failures.is_empty() else 1)
