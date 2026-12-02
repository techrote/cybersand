extends "res://tests/test_object_shard_m4_acid_severance.gd"

# Actual ordinary Workbench, native World and Main Rapier. The inherited
# specimen is released by native Acid; the new exposure is ordinary World
# Lava painted beside the resulting body, never an authored Wood ignition.
func _burning_owned() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for row: Dictionary in f.frame().get("shards",[]):
		if not row.get("owns_inventory",false) or not row.get("has_body",false): continue
		for cell: int in range(row.materials.size()):
			if int(row.roles[cell])!=1 or int(row.materials[cell])!=Setup.WOOD or int(row.states_b[cell])==0: continue
			result.append({"owner":int(row.id),"generation":int(row.generation),
				"body_generation":int(row.body_generation),"geometry_revision":int(row.geometry_revision),
				"cell":cell,"incarnation":int(row.incarnations[cell]),"burn":int(row.states_b[cell]),
				"state_a":int(row.states_a[cell]),"temperature":int(row.temperature[cell])})
	return result

func _stamp_lava(point: Vector2i) -> bool:
	var material: int = _material_at(point,f.host.image.get_data())
	if not f.expect(material==0 and int(f.runtime().visible_target(point).get("owner",0))==0,
		"Lava source is ordinary Empty outside displayed coherent material"): return false
	var wood_before: int = f.material_count(Setup.WOOD)
	var lava_before: int = f.material_count(Setup.LAVA)
	var tick_before: int = f.tick()
	var editor: Control = f.bench.paint_editor
	var prior: int = int(editor.last_receipt.get("operation_id",-1))
	if not f.expect(editor.commit_cells(PackedInt32Array([point.x,point.y,Setup.LAVA]),
		"Lava continuity: exact ordinary source"),"ordinary exact-cell Lava input admitted"): return false
	if not await f.until(func(): return not editor.busy() and int(editor.last_receipt.get("operation_id",-1))>prior,
		"new native Lava source receipt completes"): return false
	if not await f.pause(): return false
	var receipt: Dictionary = editor.last_receipt.duplicate(true)
	evidence.lava_stamps.append({"position":[point.x,point.y],"tick_before":tick_before,"tick_after":f.tick(),
		"wood_before":wood_before,"wood_after":f.material_count(Setup.WOOD),"lava_before":lava_before,
		"lava_after":f.material_count(Setup.LAVA),"native_edit":receipt})
	if receipt.get("status")=="refused" and str(receipt.get("reason","")).contains("covered cells"):
		f.expect(int(receipt.get("applied",-1))==0 and int(receipt.get("changed",-1))==0 \
			and f.material_count(Setup.WOOD)==wood_before and f.material_count(Setup.LAVA)==lava_before \
			and f.tick()==tick_before,"covered Lava source refusal preserves all material and semantic time")
		return false
	return f.expect(receipt.get("status")=="completed" and receipt.get("kind")=="edit" \
		and int(receipt.get("requested_cells",-1))==1 and int(receipt.get("applied",-1))==1 \
		and receipt.get("before")==PackedInt32Array([0]) and receipt.get("after")==PackedInt32Array([Setup.LAVA]) \
		and f.material_count(Setup.WOOD)==wood_before and f.material_count(Setup.LAVA)==lava_before+1 \
		and f.tick()==tick_before,"actual native edit adds exactly one Lava cell and does not touch Wood")

func _remove_release_acid() -> bool:
	# Ordinary Acid can consume Lava. Retire only the surviving release source
	# before checking whether Lava ignition alone preserves its source inventory.
	var count: int = f.material_count(Setup.ACID)
	if count==0: return true
	var pixels: PackedByteArray = f.host.image.get_data()
	var cells := PackedInt32Array()
	for y: int in range(512):
		for x: int in range(512):
			if _material_at(Vector2i(x,y),pixels)==Setup.ACID: cells.append_array(PackedInt32Array([x,y,0]))
	if not f.expect(cells.size()==count*3,"all remaining release Acid is observed ordinary native material"): return false
	var editor: Control = f.bench.paint_editor
	var prior: int = int(editor.last_receipt.get("operation_id",-1))
	var wood_before: int = f.material_count(Setup.WOOD)
	var tick_before: int = f.tick()
	if not f.expect(editor.commit_cells(cells,"Lava continuity: retire the completed Acid release source"),
		"ordinary exact-cell source cleanup admitted"): return false
	if not await f.until(func(): return not editor.busy() and int(editor.last_receipt.get("operation_id",-1))>prior,
		"native release-source cleanup receipt completes"): return false
	if not await f.pause(): return false
	var receipt: Dictionary = editor.last_receipt.duplicate(true)
	evidence.acid_cleanup={"receipt":receipt,"acid_before":count,"acid_after":f.material_count(Setup.ACID),
		"wood_before":wood_before,"wood_after":f.material_count(Setup.WOOD),"tick":f.tick()}
	var expected_before := PackedInt32Array()
	var expected_after := PackedInt32Array()
	for cell: int in range(count):
		expected_before.append(Setup.ACID)
		expected_after.append(0)
	return f.expect(receipt.get("status")=="completed" and int(receipt.get("applied",-1))==count \
		and receipt.get("before")==expected_before and receipt.get("after")==expected_after \
		and f.material_count(Setup.ACID)==0 and f.material_count(Setup.WOOD)==wood_before and f.tick()==tick_before,
		"completed Acid source retirement does not erase Wood or consume semantic time")

func _lava_exposure() -> bool:
	stage="detached_lava"
	if not await _remove_release_acid(): return false
	if not f.expect(_burning_owned().is_empty() and f.material_count(Setup.FIRE)==0 \
		and f.material_count(Setup.LAVA)==0,"detached specimen begins without burning Wood, Fire or Lava"): return false
	var authored_before: int = _accounted("authored_destroyed",Setup.WOOD)
	var ignition_before: int = int(f.frame().get("accounting",{}).get("external_ignitions",-1))
	var admitted: int = 0
	var attempts: int = 0
	var tried: Dictionary = {}
	var first_ignition: Array[Dictionary] = []
	for batch: int in range(24):
		var stamped: bool = false
		for choice: Dictionary in _find_exposures():
			var point: Vector2i = choice.position
			if tried.has(point): continue
			tried[point]=true
			attempts+=1
			if await _stamp_lava(point):
				admitted+=1
				stamped=true
				break
			if not f.failures.is_empty(): return false
			if attempts>=192: break
		if not stamped: break
		for interval: int in range(16):
			if not await _step(stage): return false
			first_ignition=_burning_owned()
			if not first_ignition.is_empty(): break
		if not first_ignition.is_empty() or attempts>=192: break
	var ignition_after: int = int(f.frame().get("accounting",{}).get("external_ignitions",-1))
	evidence.lava_exposure={"attempts":attempts,"admitted":admitted,"tick":f.tick(),
		"first_ignition":first_ignition,"external_ignitions_before":ignition_before,
		"external_ignitions_after":ignition_after,"lava_inventory":f.material_count(Setup.LAVA),
		"authored_wood_debit_before":authored_before,"authored_wood_debit_after":_accounted("authored_destroyed",Setup.WOOD)}
	if not f.expect(admitted>0 and not first_ignition.is_empty(),"ordinary native Lava ignites actual detached owned Wood"): return false
	if not f.expect(ignition_before>=0 and ignition_after>ignition_before \
		and _accounted("authored_destroyed",Setup.WOOD)==authored_before \
		and f.material_count(Setup.LAVA)==admitted,"non-consuming Lava opportunity preserves source quantity and authored Wood accounting"): return false
	for witness: Dictionary in first_ignition:
		if not f.expect(int(witness.burn)>0 and int(witness.burn)<=64,
			"first detached ignition uses ordinary Lava burn strength, not the authored Ignite tool"): return false
	await _capture_chemistry("lava-first-native-detached-ignition")
	var first_tick: int = f.tick()
	var first_steps: int = int(f.runtime().physical_steps)
	var progressed_burn: bool = false
	for interval: int in range(48):
		if not await _step("post_lava_continuity"): return false
		for witness: Dictionary in first_ignition:
			var state: Dictionary = f.owned_cell_state(int(witness.owner),int(witness.cell))
			if int(state.get("incarnation",-1))==int(witness.incarnation) and int(state.get("material",0))==Setup.WOOD \
				and int(state.get("state_b",0))>0 and int(state.state_b)<int(witness.burn): progressed_burn=true
	evidence.post_lava={"ticks":f.tick()-first_tick,"physical_steps":int(f.runtime().physical_steps)-first_steps,
		"original_owned_burn_progressed":progressed_burn,"burning":_burning_owned(),"lava_inventory":f.material_count(Setup.LAVA)}
	await _capture_chemistry("lava-continued-native-combustion")
	return f.expect(progressed_burn and f.tick()-first_tick==48 and int(f.runtime().physical_steps)-first_steps==192 \
		and f.material_count(Setup.LAVA)==admitted,"native combustion and actual four-substep Rapier intervals continue after Lava ignition")

func _run() -> void:
	f=Fixture.new(self)
	evidence={"trace":[],"releases":[],"acid_stamps":[],"lava_stamps":[],"inventory":{},
		"scope":"source-bound actual Workbench detached Lava ownership continuity; no general thermal-energy or physical owner acceptance claim"}
	if await f.open("tower") and await _install():
		await _capture_chemistry("lava-grounded-native-structure")
		if await _release(Vector2i(250,442),"native_acid_release"):
			for interval: int in range(120):
				if not await _step("released_body_fall_and_contact"): break
			if f.failures.is_empty():
				await _capture_chemistry("lava-released-body-before-exposure")
				await _lava_exposure()
		if f.runtime()!=null and str(f.runtime().held_reason).is_empty():
			f.validate_physics()
			evidence.inventory.after=await f.validate_quantity_ledger()
	evidence.terrain_contact=terrain_contact
	evidence.travel_by_exact_geometry=travel
	var moved: bool = false
	for distance: float in travel.values(): moved=moved or distance>1.0
	f.expect(terrain_contact and moved,"naturally released body has genuine terrain contact and measured motion")
	if f.host!=null:
		f.validate_display()
		evidence.display=f.display_witness()
		evidence.final_diagnostics=f.diagnostics()
	evidence.inventory_witnesses=f.inventory_witnesses
	await f.close()
	print(JSON.stringify({"schema":"objectshard-m4-lava-continuity-v1",
		"source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"checks":f.checks,
		"failures":f.failures,"evidence":evidence}))
	quit(0 if f.failures.is_empty() else 1)
