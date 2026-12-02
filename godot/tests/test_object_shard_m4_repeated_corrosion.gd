extends "res://tests/test_object_shard_m4_acid_severance.gd"

# Repeated ordinary native destruction after two natural releases. Every
# geometry/pose observation comes from the current installed owner and actual
# Main Rapier. No authored Cut, direct payload write or supplied pose is used.
func _geometry_roster() -> Dictionary:
	var roster: Dictionary = {}
	for row: Dictionary in f.frame().get("shards",[]):
		if not row.get("owns_inventory",false) or not row.get("has_body",false): continue
		var key: String = "%d:%d:%d"%[int(row.id),int(row.generation),int(row.body_generation)]
		roster[key]=int(row.geometry_revision)
	return roster

func _corrosion_round(number: int) -> bool:
	stage="detached_native_corrosion_%d"%number
	var wood_before: int = f.material_count(Setup.WOOD)
	var destroyed_before: int = _accounted("destroyed",Setup.WOOD)
	var authored_before: int = _accounted("authored_destroyed",Setup.WOOD)
	var roster_before: Dictionary = _geometry_roster()
	var tick_before: int = f.tick()
	var physical_before: int = int(f.runtime().physical_steps)
	var attempts: int = 0
	var admitted: int = 0
	var tried: Dictionary = {}
	track_acid=true
	for batch: int in range(24):
		var stamped: bool = false
		for candidate: Dictionary in _find_exposures():
			var point: Vector2i = candidate.position
			if tried.has(point): continue
			tried[point]=true
			attempts+=1
			if await _stamp_acid(point,true):
				admitted+=1
				stamped=true
				break
			if not f.failures.is_empty(): return false
			if attempts>=192: break
		if not stamped: break
		for interval: int in range(16):
			if not await _step(stage): return false
			if _accounted("destroyed",Setup.WOOD)>destroyed_before: break
		if _accounted("destroyed",Setup.WOOD)>destroyed_before or attempts>=192: break
	track_acid=false
	var wood_after: int = f.material_count(Setup.WOOD)
	var destroyed_after: int = _accounted("destroyed",Setup.WOOD)
	var roster_after: Dictionary = _geometry_roster()
	var changed: bool = false
	for key: String in roster_after:
		changed=changed or not roster_before.has(key) or int(roster_after[key])>int(roster_before[key])
	var result: Dictionary = {"round":number,"tick_before":tick_before,"first_damage_tick":f.tick(),
		"attempts":attempts,"admitted_sources":admitted,"wood_before":wood_before,"wood_after":wood_after,
		"destroyed_before":destroyed_before,"destroyed_after":destroyed_after,
		"authored_before":authored_before,"authored_after":_accounted("authored_destroyed",Setup.WOOD),
		"geometry_before":roster_before,"geometry_after":roster_after,"geometry_changed":changed}
	evidence.rounds.append(result)
	if not f.expect(admitted>0 and destroyed_after>destroyed_before and wood_after>0 \
		and wood_before-wood_after==destroyed_after-destroyed_before \
		and _accounted("authored_destroyed",Setup.WOOD)==authored_before,
		"successive ordinary Acid round removes exact owned Wood without authored structural deletion"): return false
	if not f.expect(changed and f.body_count()>0,
		"natural corrosion publishes changed geometry on surviving actual coherent bodies"): return false
	await _capture_chemistry("acid-round-%d-first-damage"%number)
	# Observe another complete interval of actual contact and motion authority
	# after the first damage, including any further natural corrosion meanwhile.
	var trace_start: int = evidence.trace.size()
	for interval: int in range(48):
		if not await _step(stage+"_continued_contact"): return false
	var contact: bool = false
	for sample: Dictionary in evidence.trace.slice(trace_start):
		for body: Dictionary in sample.bodies:
			for collision: Dictionary in body.contacts:
				contact=contact or str(collision.kind) in ["terrain","shard"]
	result.final_tick=f.tick()
	result.physical_steps=int(f.runtime().physical_steps)-physical_before
	result.semantic_ticks=f.tick()-tick_before
	result.continued_contact=contact
	result.final_geometry=_geometry_roster()
	await _capture_chemistry("acid-round-%d-continued-contact"%number)
	f.validate_physics()
	return f.expect(contact and int(result.physical_steps)==int(result.semantic_ticks)*4,
		"changed coherent geometry keeps actual terrain/body contact through every four-substep interval")

func _run() -> void:
	f=Fixture.new(self)
	evidence={"trace":[],"releases":[],"acid_stamps":[],"inventory":{},"rounds":[],
		"scope":"three successive actual native detached-corrosion rounds with installed Main Rapier geometry; no authored Cut credit"}
	if await f.open("tower") and await _install():
		await _capture_chemistry("acid-initial-connected-structures")
		if await _release(Vector2i(250,442),"lower_native_release"):
			for interval: int in range(60):
				if not await _step("lower_native_fall"): break
			if f.failures.is_empty() and await _release(Vector2i(215,402),"upper_native_release"):
				for interval: int in range(120):
					if not await _step("released_body_contact"): break
				if f.failures.is_empty():
					await _capture_chemistry("acid-two-naturally-released-bodies")
					f.expect(f.material_count(Setup.FIRE)==0 and f.material_count(Setup.LAVA)==0,
						"repeated corrosion has no Fire or Lava source")
					for number: int in range(1,4):
						if not f.failures.is_empty() or not await _corrosion_round(number): break
		if f.runtime()!=null and str(f.runtime().held_reason).is_empty():
			evidence.inventory.after=await f.validate_quantity_ledger()
	f.expect(evidence.rounds.size()==3,"three distinct successive detached corrosion rounds completed")
	evidence.terrain_contact=terrain_contact
	evidence.shard_contact=shard_contact
	evidence.travel_by_exact_geometry=travel
	var moved: bool = false
	for distance: float in travel.values(): moved=moved or distance>1.0
	f.expect(terrain_contact and shard_contact and moved,
		"naturally released objects establish measured travel, terrain contact and body-to-body contact")
	if f.host!=null:
		f.validate_display()
		evidence.display=f.display_witness()
		evidence.final_diagnostics=f.diagnostics()
	evidence.inventory_witnesses=f.inventory_witnesses
	await f.close()
	print(JSON.stringify({"schema":"objectshard-m4-repeated-corrosion-v1",
		"source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"checks":f.checks,
		"failures":f.failures,"evidence":evidence}))
	quit(0 if f.failures.is_empty() else 1)
