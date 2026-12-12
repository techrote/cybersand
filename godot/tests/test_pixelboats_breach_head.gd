extends "res://tests/test_pixelboats_breach_aperture.gd"

# Real prescribed native owners isolate the bounded pressure observation from
# free vessel motion. Explicit fixture fills precede the conserved one-tick law.
var head_records: Array[Dictionary]=[]

func internal_head(owner: Dictionary) -> float:
	var surface:=INF
	var cells: PackedInt32Array=owner.cells
	var quantum:=float(owner.quantity_per_cell)
	for index: int in 84:
		if cells[index]>0:
			var local_y:=float(index/14)-2.5
			surface=minf(surface,local_y+0.5-float(cells[index])/quantum)
	return clampf(3.0-surface,0.0,32.0) if is_finite(surface) else 0.0

func head_witness(pressure: bool,kind: String) -> void:
	_expect(fixture(pressure),"fresh actual Water-law owner / "+kind)
	flood.tank_fill=0.25
	flood.tank_trim=-1.0
	for tick: int in 120: _step()
	_expect(int(latest.quantity)==42*int(latest.quantity_per_cell),"head trial starts with real half-full aft tank")
	flood.tank_fill=-1.0
	flood.breach_a=1.0
	center.y=95
	_expect(_sample(flood),"deep actual aperture and native mask prepared")
	var point:=Vector2i(106,98)
	_expect(world.water_experiment_fill_rect(point-Vector2i(0,20),Vector2i(1,21),255,0),"observed Water column explicitly authored before conserved step")
	match kind:
		"opening_partial": _expect(world.water_experiment_fill_rect(point,Vector2i.ONE,128,0),"partial aperture below actual full Water")
		"interior_partial": _expect(world.water_experiment_fill_rect(point-Vector2i(0,7),Vector2i.ONE,128,0),"partial interior cell with actual Water above and below")
		"partial_column": _expect(world.water_experiment_fill_rect(point-Vector2i(0,15),Vector2i(1,16),128,0),"sixteen observed partial Water cells")
		"air_gap":
			_expect(world.water_experiment_fill_rect(point,Vector2i.ONE,128,0),"partial opening retained under genuine air gap")
			_expect(world.water_experiment_erase_rect(point-Vector2i(0,1),Vector2i.ONE),"actual Empty separates higher Water")
		"isolated_partial":
			_expect(world.water_experiment_fill_rect(point,Vector2i.ONE,128,0),"isolated partial free surface")
			_expect(world.water_experiment_erase_rect(point-Vector2i(0,20),Vector2i(1,20)),"actual air above isolated partial Water")
		"empty_opening": _expect(world.water_experiment_erase_rect(point,Vector2i.ONE),"actual air opening below disconnected Water")
		"full_capped": pass
	var before: Dictionary=world.get_pixelboat_flooding_state().owners[0]
	initial_quantity=_quantity()+int(before.quantity)
	var head:=0.0
	var column: Array[Dictionary]=[]
	var stopped:=false
	for depth: int in 21:
		var p:=point-Vector2i(0,depth)
		var cell: Dictionary=world.inspect_wave_flow_cell(p)
		var material: int=world.stored_material_at(p.x,p.y)
		var mask: int=world.rigid_body_id_at(p.x,p.y)
		var wet:=clampf(float(cell.get("stored_mass",0))/float(before.quantity_per_cell),0.0,1.0)
		column.append({"depth":depth,"material":material,"mask":mask,"quantity":int(cell.get("stored_mass",0)),"wet":wet})
		if depth>=16 or material!=3 or mask!=0 or wet<=0.0: stopped=true
		if not stopped: head+=wet
	var internal:=internal_head(before)
	var difference:=head-internal
	var expected:=signf(difference)*32.0*sqrt(minf(16.0,absf(difference))/16.0)*float(before.quantity_per_cell)/60.0
	_step()
	var after: Dictionary=world.get_pixelboat_flooding_state().owners[0]
	var entered:=int(after.transfer_ledger.breach_ingress)-int(before.transfer_ledger.breach_ingress)
	var discharged:=int(after.transfer_ledger.breach_discharge)-int(before.transfer_ledger.breach_discharge)
	var accounted:=float(entered-discharged)+float(after.breach_credit[0])
	_expect(absf(accounted-expected)<0.000001,"metered signed breach budget matches only contiguous observed head / "+kind)
	if kind in ["opening_partial","interior_partial","partial_column","full_capped"]:
		_expect(entered>0 and discharged==0,"actual connected Water head admits ingress / "+kind)
	else:
		_expect(discharged>0 and entered==0,"genuine Empty boundary preserves passive outward flow / "+kind)
	_expect(_quantity()+int(after.quantity)==initial_quantity,"one complete head-law step preserves exact external and internal Water")
	var policy: Dictionary=world.get_liquid_solver_policy()
	var actual_solver: String=str(policy.get("effective_water_solver",""))
	if actual_solver.is_empty():
		for assignment: Dictionary in policy.get("assignments",[]):
			if int(assignment.get("material",-1))==3: actual_solver=str(assignment.get("applied_family",""))
	head_records.append({"solver":"pressure_bulk_b2_maritime_v1" if bulk_profile else "pressure_flow_v1" if pressure else "wave_flow_v1",
		"observed_solver":actual_solver,"quantity_per_cell":before.quantity_per_cell,"ticks":world.get_tick_index(),
		"internal_cells":before.cells,"breach_credit_before":before.breach_credit[0],"breach_credit_after":after.breach_credit[0],
		"external_after":_quantity(),
		"case":kind,"column":column,"external_head":head,"internal_head":internal,"expected_budget":expected,"accounted_budget":accounted,
		"entered":entered,"discharged":discharged,"quantity_before":before.quantity,"quantity_after":after.quantity,
		"total":initial_quantity,"exact_water":_quantity()+int(after.quantity)==initial_quantity})

func _initialize() -> void:
	var native_path: String="res://addons/cybersand_native/bin/"+("cybersand_native.windows.x86_64.dll" if OS.get_name()=="Windows" else "libcybersand_native.linux.x86_64.so")
	var native_sha: String=FileAccess.get_sha256(native_path)
	if not ClassDB.class_exists(&"CyberNativeCellWorld"):
		_expect(false,"actual native head runtime required");_finish();return
	for law: int in 3:
		bulk_profile=law==2
		for kind: String in ["opening_partial","interior_partial","partial_column","air_gap","isolated_partial","empty_opening","full_capped"]:
			head_witness(law>0,kind)
	print("PIXELBOATS_BREACH_HEAD_RESULT ",JSON.stringify({"suite":"pixelboats_breach_head","checks":checks,"failures":failures,"passed":failures==0,
		"completed":head_records.size()==21,"source_revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"native_sha256":native_sha,
		"records":head_records,"scope":"bounded native aperture law; freely moving Reef recovery qualified separately"}))
	print("PIXELBOATS_BREACH_HEAD: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
