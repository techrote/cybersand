extends "res://tests/profile_object_shard_m4_dynamics_population.gd"

# The matched population workload adds one distant, trapped ordinary Acid cell.
# Existing cold, settled and mutation windows keep actual Main Rapier clocks,
# worker settings and raw latency tails. No chemistry is disabled for timing.
func _install() -> bool:
	if not f.expect(medium=="dry","sparse Acid service uses the fixed dry population recipe"): return false
	if not await super._install(): return false
	var cells := PackedInt32Array()
	var before := PackedInt32Array()
	var after := PackedInt32Array()
	for y: int in range(63,66):
		# The right-hand Wall ring joins the existing x=509 border. An
		# ungrounded ring is itself eligible coherent architecture and would
		# silently add a body to the measured cohort.
		for x: int in range(506,509):
			var material: int = Setup.ACID if x==507 and y==64 else 1
			cells.append_array(PackedInt32Array([x,y,material]))
			before.append(0)
			after.append(material)
	var tick_before: int = f.tick()
	var wood_before: int = f.material_count(Setup.WOOD)
	var walls_before: int = f.material_count(1)
	var editor: Control = f.bench.paint_editor
	var prior: int = int(editor.last_receipt.get("operation_id",-1))
	if not f.expect(editor.commit_cells(cells,"Sparse Acid service: isolated ordinary native source"),
		"ordinary exact-cell Acid pocket admitted"): return false
	if not await f.until(func(): return not editor.busy() and int(editor.last_receipt.get("operation_id",-1))>prior,
		"native Acid pocket authoring completes"): return false
	if not await f.pause(): return false
	var receipt: Dictionary = editor.last_receipt.duplicate(true)
	result.schema="objectshard-m4-acid-service-population-v1"
	result.scope="actual native World and Main Rapier with one distant noncontact Acid source; matched cold, settled and mutation windows, native compute separated from observed clocks"
	result.profile_inputs_sha256={}
	for path: String in ["res://tests/profile_object_shard_m4_acid_service.gd",
		"res://tests/profile_object_shard_m4_dynamics_population.gd",
		"res://tests/support/object_shard_m4_workbench_fixture.gd",
		"res://tests/support/object_shard_m4_dynamics_cut.gd",
		"res://scripts/workbench_setup.gd"]:
		result.profile_inputs_sha256[path]=FileAccess.get_sha256(path)
	result.acid_source={"position":[507,64],"receipt":receipt,"tick":f.tick(),
		"source_commands_sha256":JSON.stringify(Array(cells)).sha256_text(),
		"native_cells":f.material_count(Setup.ACID),"wood_before":wood_before,"wood_after":f.material_count(Setup.WOOD)}
	return f.expect(receipt.get("status")=="completed" and int(receipt.get("applied",-1))==9 \
		and receipt.get("before")==before and receipt.get("after")==after \
		and f.tick()==tick_before and f.material_count(Setup.ACID)==1 \
		and f.material_count(1)==walls_before+8 and f.material_count(Setup.WOOD)==wood_before,
		"one trapped Acid and eight Walls are admitted without changing Wood or advancing semantic time")

func _exercise() -> bool:
	var passed: bool = await super._exercise()
	var source: int = f.material_count(Setup.ACID)
	if not result.has("acid_source"): result.acid_source={}
	result.acid_source.final_native_cells=source
	return f.expect(source==1,"actual ordinary Acid source survives every measured window") and passed
