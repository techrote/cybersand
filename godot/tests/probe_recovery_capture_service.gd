extends "res://tests/test_art_undo.gd"

# Bounded local causal probe. The inherited capture retains every original
# request, ownership guard, 4,096-cell slice and full material readback.
var capture_rows: Array = []

func capture(region: Rect2i) -> PackedInt32Array:
	var before: Dictionary = worker.paint_state()
	var started := Time.get_ticks_usec()
	var values: PackedInt32Array = await super.capture(region)
	var elapsed := Time.get_ticks_usec()-started
	var after: Dictionary = worker.paint_state()
	var row := {"region":[region.position.x,region.position.y,region.size.x,region.size.y],
		"cells":values.size(),"wall_usec":elapsed,"slices":int(after.get("slices",-1)),
		"checked":int(after.get("checked",-1)),"status":str(after.get("status","")),
		"source_generation":int(before.generation),"final_generation":int(after.generation),
		"source_revision":int(before.revision),"final_revision":int(after.revision),
		"source_tick":int(before.tick),"final_tick":int(after.tick)}
	capture_rows.append(row)
	check(before.generation==after.generation and before.revision==after.revision and before.tick==after.tick,
		"read capture preserves complete source boundary")
	print("RECOVERY_CAPTURE_SAMPLE ",JSON.stringify(row))
	return values

func run() -> void:
	source_identity = identity()
	source_identity.probe_sha256 = FileAccess.get_sha256("res://tests/probe_recovery_capture_service.gd")
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	bench = host.shared_workbench
	worker = host.simulation_worker
	if bench!=null:
		editor = bench.paint_editor
		panel = bench._ensure_art_batches()
		art = panel.executor
	if check(bench!=null and editor!=null,"actual native Workbench mounted") \
		and await until(ready,"initial actual native Workbench ready",180000):
		var data: Dictionary = Setup.fresh(PackedInt32Array(bench.applied.liquid_policy),Vector2i(2048,1024))
		data.edits = [[0,1020,2048,4,56]]
		var generation := int(worker.paint_state().generation)
		if check(bench.apply(data),"full landscape source admitted") and await until(func() -> bool:
			return ready() and int(worker.paint_state().generation)>generation,"exact authored source installed"):
			for trial: int in 3:
				for side: int in [64,128,256,512]:
					check(uniform(await capture(Rect2i(0,0,side,side)),side*side,0),"complete empty source region")
			var started := Time.get_ticks_usec()
			var full := await capture_tiled(Rect2i(0,0,2048,1024))
			var elapsed := Time.get_ticks_usec()-started
			var exact := full.size()==2048*1024
			for index: int in full.size():
				if full[index]!=(56 if index>=2048*1020 else 0):
					exact=false
					break
			check(exact,"every original landscape cell agrees with declared source")
			var hash := HashingContext.new()
			hash.start(HashingContext.HASH_SHA256)
			hash.update(full.to_byte_array())
			measurements.append({"full_capture_cells":full.size(),"wall_usec":elapsed,
				"sha256":hash.finish().hex_encode()})
	host.queue_free()
	await process_frame
	await process_frame
	print("RECOVERY_CAPTURE_SERVICE ",JSON.stringify({"checks":checks,"failures":failures,
		"workers":workers,"samples":capture_rows,"full_captures":measurements,
		"material_witnesses":witnesses,"source_identity":source_identity,
		"scope":"Local headless causal observation; no application or physical acceptance"}))
	quit(1 if not failures.is_empty() else 0)
