extends RefCounted

# Test-only exact ordinary terrain path, identical to the production
# structural eraser's visible owner grouping and native transaction port.
# The legacy Workbench.paint() radius is deliberately >=2, even when the
# visible structural brush control is zero. Do not bypass authored validation,
# change applied.brush or infer one-cell effects from legacy brush admission.
static func erase(f: RefCounted, positions: Array) -> Dictionary:
	if not f.expect(not positions.is_empty() and positions.size()<=12 and f.host.paused,
		"bounded deterministic terrain connector edit at a paused owner boundary"): return {}
	var groups: Dictionary = f.runtime().visible_edit_groups(positions,true)
	if not f.expect(groups.size()==1 and groups.get(0,[])==positions,
		"all exact Cut targets are visible ordinary terrain, not a detached owner"): return {}
	for cell: Vector2i in positions:
		if not f.expect(roundi(f.host.image.get_pixelv(cell).r*255.0)==7,
			"each selected support connector is exactly ordinary Wood"): return {}
	if not f.expect(f.bench._object_shard_terrain_history_capacity(positions.size()),
		"ordinary authored-start history has capacity for every acknowledged edit"): return {}
	var before: int = f.material_count(7)
	var tick: int = f.tick()
	var steps: int = f.runtime().physical_steps
	var uploaded: Dictionary = {"world_generation":f.host.last_uploaded_world_generation,
		"world_revision":f.host.last_uploaded_revision,"render_serial":f.host.last_uploaded_render_snapshot_serial}
	var selection: Dictionary = {"probability_ppm":1000000,"seed":0,"material_filter":7}
	var request: Dictionary = f.bench.object_shard_m4_port.queue_intent(
		f.host.simulation_worker,f.host.latest_snapshot,uploaded,f.runtime().visible_observation(),
		"erase",positions[0],{},Time.get_ticks_usec(),[],positions,selection)
	if not f.expect(request.get("ok",false),"exact terrain transaction admitted: "+str(request)): return {}
	if not await f.until(func(): return f.bench.object_shard_m4_port.pending_count()==0,
		"ordinary native terrain transaction completes"): return {}
	if not await f.pause(): return {}
	var receipt: Dictionary = {}
	for terminal: Dictionary in f.bench.object_shard_m4_port.results:
		if terminal.get("action_id")==request.action_id and terminal.get("port_generation")==request.port_generation:
			receipt=terminal.duplicate(true)
	var native: Dictionary = receipt.get("native_receipt",{})
	var changed: Array = native.get("terrain_changed_cells",[])
	var same_cells: bool = changed.size()==positions.size()
	for cell: Vector2i in positions:
		same_cells=same_cells and changed.has(cell)
	var after: int = f.material_count(7)
	if not f.expect(receipt.get("ok",false) and receipt.get("outcome")=="Applied"
		and native.get("accepted")==true and native.get("same_world")==true
		and native.get("domain")=="terrain" and native.get("operation")=="erase"
		and native.get("source_terrain_cells")==positions and same_cells
		and int(native.get("removed_cells",-1))==positions.size()
		and int(native.get("transaction_id",0))>0 and before-after==positions.size()
		and f.tick()==tick and int(f.runtime().physical_steps)==steps,
		"one exact native terrain transaction removes only requested Wood without advancing time: "+str({"receipt":receipt,"before":before,"after":after})): return {}
	return {"receipt":receipt,"wood_before":before,"wood_after":after,"tick":tick,"steps":steps}
