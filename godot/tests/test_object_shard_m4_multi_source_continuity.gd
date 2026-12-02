extends "res://tests/test_object_shard_m4_repeated_corrosion.gd"

# Separate ordinary Workbench specimen; do not credit a visible proximity
# hint as a selected native Acid kernel event or a per-cell lineage receipt.
func _batch() -> bool:
	var start: int = f.tick()
	var wood: int = f.material_count(Setup.WOOD)
	var destroyed: int = _accounted("destroyed",Setup.WOOD)
	var authored: int = _accounted("authored_destroyed",Setup.WOOD)
	var initial: Dictionary = {}
	_sample("batch_before")
	for body: Dictionary in evidence.trace.back().bodies:
		var parts: PackedStringArray = str(body.identity).split(":")
		initial[int(parts[1])] = {"prefix":"%s:%s:%s:%s:"%[parts[0],parts[1],parts[2],parts[3]],
			"revision":int(parts[4]),"rid":int(body.rid),"structural":int(body.structural)}
	var hints: Dictionary = {}
	var tried: Dictionary = {}
	stage="same_paused_tick_sources"
	track_acid=true
	for attempt: int in range(192):
		var selected: Dictionary = {}
		for c: Dictionary in _find_exposures():
			if initial.has(int(c.owner)) and not hints.has(int(c.owner)) and not tried.has(c.position):
				selected=c
				break
		if selected.is_empty(): break
		tried[selected.position]=true
		if await _stamp_acid(selected.position,true):
			hints[int(selected.owner)]={"position":[selected.position.x,selected.position.y],
				"cell_hint":int(selected.cell),"tick":f.tick()}
		if not f.failures.is_empty(): return false
		if hints.size()==2: break
	evidence["admitted_hints"]=hints
	if not f.expect(f.tick()==start and f.material_count(Setup.WOOD)==wood,
		"ordinary source admissions advance no semantic clock and delete no Wood"): return false
	if hints.size()!=2:
		evidence["coverage"]="NOT_ESTABLISHED_TWO_DISTINCT_SOURCE_ADMISSIONS"
		return false
	var changed: Dictionary = {}
	for interval: int in range(48):
		if not await _step("multi_source_progress"): return false
		for body: Dictionary in evidence.trace.back().bodies:
			var parts: PackedStringArray = str(body.identity).split(":")
			var id: int = int(parts[1])
			if not hints.has(id): continue
			var old: Dictionary = initial[id]
			if not str(body.identity).begins_with(old.prefix) or int(body.rid)!=int(old.rid): continue
			if int(parts[4])>int(old.revision) and int(body.structural)<int(old.structural) and not changed.has(id):
				changed[id]={"tick":f.tick(),"revision":int(parts[4]),"rid":body.rid,"subsequent_contact":false}
			if changed.has(id) and f.tick()>int(changed[id].tick):
				for contact: Dictionary in body.contacts:
					if str(contact.kind) in ["terrain","shard"]: changed[id].subsequent_contact=true
	track_acid=false
	evidence["changed_owner_hints"]=changed
	var debit: int = _accounted("destroyed",Setup.WOOD)-destroyed
	evidence["wood_debit"]=debit
	f.expect(wood-f.material_count(Setup.WOOD)==debit and _accounted("authored_destroyed",Setup.WOOD)==authored,
		"exact aggregate natural Wood debit, no authored erasure")
	f.validate_physics()
	evidence.inventory.after=await f.validate_quantity_ledger()
	var covered: bool = changed.size()==2 and debit>0
	for item: Dictionary in changed.values(): covered=covered and bool(item.subsequent_contact)
	evidence["coverage"]="OBSERVED_TWO_HINTED_BODY_CHANGES_AND_CONTACT" if covered else "NOT_ESTABLISHED_TWO_BODY_DAMAGE_CONTACT"
	return covered and f.failures.is_empty()

func _run() -> void:
	f=Fixture.new(self)
	evidence={"trace":[],"releases":[],"acid_stamps":[],"inventory":{},"coverage":"NOT_ESTABLISHED_SETUP",
		"scope":"actual ordinary source edits and native/Rapier intervals; distinct owner hints are not kernel attribution"}
	var covered: bool = false
	if await f.open("tower") and await _install() and await _release(Vector2i(250,442),"lower_native_release"):
		for interval: int in range(60):
			if not await _step("lower_native_fall"): break
		if f.failures.is_empty() and await _release(Vector2i(215,402),"upper_native_release"):
			for interval: int in range(120):
				if not await _step("released_body_contact"): break
			if f.failures.is_empty(): covered=await _batch()
	if f.host!=null: f.validate_display()
	evidence.inventory_witnesses=f.inventory_witnesses
	await f.close()
	print(JSON.stringify({"schema":"objectshard-m4-multi-source-continuity-v1",
		"source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"checks":f.checks,
		"failures":f.failures,"evidence":evidence}))
	# Exit 2 means coverage not established, NOT a semantic pass.
	quit(1 if not f.failures.is_empty() else (0 if covered else 2))
