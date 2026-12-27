extends SceneTree
## Full stock IDs through proposal inspection, Stage, the local review ledger
## and the two distinct document encodings used at the Batch Lab boundary.
const Stage = preload("res://scripts/art_batch_review_stage.gd")
const Ledger = preload("res://scripts/art_batch_operation_ledger.gd")
const Context = preload("res://scripts/art_world_context.gd")
const Tile = preload("res://scripts/batch_lab/batch_lab_tile_host.gd")
const Paint = preload("res://scripts/workbench_paint_editor_executor.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1

func _initialize() -> void:
	var area := Rect2i(0,0,2,2)
	var marks := PackedInt32Array([256, 301, 58 | (1 << 16), 287 | (86 << 16)])
	var capture := {"region":area,"materials":marks,"kind":"capture","backend":"CyberNativeCellWorld",
		"generation":1,"observed_generation":1,"authoring_generation":1,"revision":3,"tick":0,"status":"completed"}
	var policy := {"extent":area.size,"region":area,"allowed":[256,287,301],"tool_material":301}
	var context := Context.build(capture,policy)
	check(context.ok and context.model.material_distribution.map(func(row: Dictionary) -> int: return row.id) == [58,256,287,301],"Count substrates separately from finishes")
	check(context.ok and context.model.coarse_occupancy.grid[8][0][2]==0,"A dressed wall is not a plain source")
	check(context.ok and context._capture.materials==marks and context.model.tool_state.material_id==301,"Keep the exact capture and tool ID")
	var op := {"shape":"pixels","material":301,"points":[[0,0],[1,0]]}
	var stage := Stage.new()
	if stage.prepare([op],area.size,area,[],{"materials":[301]}):
		while not stage.poll(): pass
		check(stage.error.is_empty() and stage.asset.parts.values()[0]==[[0,0,2,1,301]],"Store complete IDs in editable parts")
	else: check(false,stage.error)
	var ledger := Ledger.new()
	ledger.begin(capture)
	ledger.stage("approach",0,[op])
	ledger.select_operation(0)
	ledger.record(Vector2i.ZERO,marks[0])
	ledger.record(Vector2i(1,1),marks[3],"Preserved")
	check(ledger.cell(0,1).before==marks[3] and ledger.cell(0,1).reason=="Preserved","A painted stock never overlaps a rejection code")
	ledger.acknowledge(0,{"backend":"CyberNativeCellWorld","confirmed":1,"readback":[[0,0,256,301]]})
	check(ledger.cell(0,0).confirmed and ledger.cell(0,0).before==256,"Native acknowledgement retains both bytes")
	var tile := Tile.new()
	tile.extent = area.size
	var source := PackedByteArray()
	source.resize(Tile.ARENA.x*Tile.ARENA.y*Tile.Baseline.STRIDE)
	for i: int in 4:
		var offset := ((i/2)*Tile.ARENA.x+i%2)*Tile.Baseline.STRIDE
		source.encode_u16(offset,marks[i]&65535)
		source[offset+2] = marks[i]>>16
	var ids := tile._crop(source)
	check(ids.size()==8 and ids.decode_u16(0)==256 and ids.decode_u16(2)==301 and ids.decode_u16(4)==58 and ids.decode_u16(6)==287,"Batch Lab projects three-byte native cells to unambiguous uint16 IDs")
	tile.free()
	var native := Paint.native_materials()
	check(301 in native and 256 in native and 10 not in native,"Use the loaded PAINT catalogue")
	print("ART_STOCK_IDS failures=",failures)
	quit(int(failures>0))
