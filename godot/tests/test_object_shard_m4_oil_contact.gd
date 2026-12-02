extends "res://tests/profile_object_shard_m4_dynamics_population.gd"

# A separate existing-law contact witness, not another member of the fixed
# dry/Water/Sand/Lava performance matrix. The ordinary editor admits native Oil
# around grounded structures; real Main Rapier motion then displaces that Oil.
var admitted_oil: int = 0

func _initialize() -> void:
	requested=1
	super._initialize()

func _install() -> bool:
	if not f.expect(medium=="dry" and requested in [1,3],
		"Oil contact uses one or three owners and its explicit native recipe"): return false
	if not await super._install(): return false
	var cells := PackedInt32Array()
	var before := PackedInt32Array()
	var after := PackedInt32Array()
	for y: int in range(432,464):
		for x: int in range(3,509):
			# Preserve the twelve ordinary Wall supports from the parent recipe.
			if x>=37 and x<=479 and (x-37)%40<3: continue
			cells.append_array(PackedInt32Array([x,y,Setup.OIL]))
			before.append(0)
			after.append(Setup.OIL)
	var tick_before: int = f.tick()
	var wood_before: int = f.material_count(Setup.WOOD)
	var walls_before: int = f.material_count(1)
	var editor: Control = f.bench.paint_editor
	var prior: int = int(editor.last_receipt.get("operation_id",-1))
	if not f.expect(editor.commit_cells(cells,"ObjectShard native Oil contact specimen"),
		"ordinary exact-cell Oil pool admitted"): return false
	if not await f.until(func(): return not editor.busy() and int(editor.last_receipt.get("operation_id",-1))>prior,
		"native Oil authoring completes"): return false
	if not await f.pause(): return false
	var receipt: Dictionary = editor.last_receipt.duplicate(true)
	admitted_oil=before.size()
	medium="oil"
	result.schema="objectshard-m4-oil-contact-v1"
	result.medium="oil"
	result.scope="ordinary native Oil displacement by actual Main Rapier bodies, continued geometry mutation, exact material custody; no Oil chemical, buoyancy, energy or general temperature-advection claim"
	result.profile_inputs_sha256={}
	for path: String in ["res://tests/test_object_shard_m4_oil_contact.gd",
		"res://tests/profile_object_shard_m4_dynamics_population.gd",
		"res://tests/support/object_shard_m4_workbench_fixture.gd",
		"res://tests/support/object_shard_m4_dynamics_cut.gd",
		"res://scripts/workbench_setup.gd"]:
		result.profile_inputs_sha256[path]=FileAccess.get_sha256(path)
	result.oil_pool={"receipt":receipt,"cells":admitted_oil,"tick":tick_before,
		"source_commands_sha256":JSON.stringify(Array(cells)).sha256_text()}
	return f.expect(receipt.get("status")=="completed" and int(receipt.get("applied",-1))==admitted_oil \
		and receipt.get("before")==before and receipt.get("after")==after \
		and f.tick()==tick_before and admitted_oil==15040 \
		and f.material_count(Setup.OIL)==admitted_oil and f.material_count(1)==walls_before \
		and f.material_count(Setup.WOOD)==wood_before,
		"exact native Oil admission preserves every Wall support, Wood cell and semantic tick")

func _exercise() -> bool:
	var passed: bool = await super._exercise()
	var moved: int = 0
	for label: String in ["cold_post_admission","settled","persistent_contact","post_mutation"]:
		if result.has(label): moved+=int(result[label].native_counter_deltas.get("relocated_cells",0))
	result.oil_displacement={"relocated_cells":moved,"final_oil":f.material_count(Setup.OIL),
		"final_fire":f.material_count(Setup.FIRE),"semantic_tick":f.tick()}
	var census: PackedInt64Array = result.get("final_inventory",{}).get("raw_resident_material_census",{}).get("material_counts",PackedInt64Array())
	var exact: bool = f.expect(census.size()>Setup.OIL and int(census[Setup.OIL])==admitted_oil \
		and f.material_count(Setup.OIL)==admitted_oil and f.material_count(Setup.FIRE)==0,
		"all Oil remains native owned with exact quantity and no unsupported chemical conversion")
	exact=f.expect(moved>0,"actual physical motion commits native Oil displacement") and exact
	return passed and exact
