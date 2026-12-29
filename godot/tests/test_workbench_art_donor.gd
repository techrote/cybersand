extends SceneTree
## Exercise the real contact sheet and review controls with a frozen PAINT
## read and a private shelf. Only the PAINT authority is a fixture.
const Review = preload("res://scripts/workbench_art_review.gd")
const Sheet = preload("res://scripts/workbench_art_batch_window.gd")
const Record = preload("res://scripts/workbench_art_record.gd")
const Foundry = preload("res://scripts/workbench_art_foundry.gd")
var failures := []


class Paint extends Control:
	signal cells_operation_finished(token: int, result: Dictionary)
	var selection := Rect2i(2,3,4,3)
	var dragging := false
	var paused := true
	var host: Control = self
	var bench: Control = self
	var simulation_worker: Control = self
	var applied := {}
	var revision := 1
	var written := {}
	var _operation := {}

	func busy() -> bool: return false
	func paint_mode_active() -> bool: return true
	func tool_name() -> String: return "Select"
	func strata_play_edit_reason() -> String: return ""
	func extent() -> Vector2i: return Vector2i(16,16)
	func paint_materials() -> PackedInt32Array: return PackedInt32Array([50,62,77,80,119,260,261,300])
	func material_name(id: int) -> String: return "Material %d" % id
	func _source(state: Dictionary) -> Dictionary: return state
	func _current() -> Dictionary: return {"revision":revision}
	func _say(_message: String) -> void: pass
	func _queue_capture(kind: String, area: Rect2i, _where := Vector2i.ZERO, _key := {}) -> bool:
		return kind=="gen_context" and area==selection.grow(1)
	func commit_proposal(cells: PackedInt32Array, before: PackedInt32Array, key: String,
			rows: Array, _label: String, _token: int) -> bool:
		written = {"cells":cells,"before":before,key:rows}
		return true


func _initialize() -> void:
	drive.call_deferred()


func check(ok: bool, message: String) -> bool:
	if not ok:
		failures.append(message)
		push_error(message)
	return ok


func drive() -> void:
	var paint := Paint.new()
	var panel := Review.new()
	var sheet := Sheet.new()
	root.add_child(paint)
	paint.add_child(panel)
	panel.mount(paint)
	panel.show()
	panel._decisions = ConfigFile.new()
	panel._locks = [[1,2,2,2]]
	panel.add_child(sheet)
	sheet.mount(panel)
	var donor := sheet.donor
	donor.shelf = "user://donor-test-"+Crypto.new().generate_random_bytes(8).hex_encode()
	sheet.area = paint.selection
	sheet.cut = paint.selection.grow(1)
	sheet.frozen = panel._all_locks()
	sheet.source_key = paint._current()
	sheet.current.resize(sheet.cut.get_area())
	var paint300 := CyberMaterialFinish.value(300,88)
	sheet.current[0] = 119 # The context rim must never enter the asset.
	sheet.current[7] = 50
	sheet.current[8] = paint300
	sheet.current[9] = 300
	if check(donor.lift(),"Lift the selected paint only · "+donor.error):
		var lift: Dictionary = sheet.source
		var receipt: Dictionary = JSON.parse_string(lift.settings)
		check(lift.order.size()==2 and receipt.original.ids.size()==12,"Group finishes under their material")
		check(lift.brief.protect==[[0,0,1,1]] and not (119 in receipt.original.ids),"Clip global locks and skip the border")
		check(panel._raster()==PackedInt32Array([50,paint300,300,0,0,0,0,0,0,0,0,0]),"Preserve the coating of a wide material")
		check(panel.gaps.disabled and paint.written.is_empty() and panel.candidate.is_empty(),"Lift cannot write to PAINT")
		check(Record.asset_ok(Foundry.repair(lift,[lift.order[1]],0,0,1)),"Replate coated stock with a safe LUT index")
		donor._list()
		if check(donor.saved.get_popup().item_count==1 and not donor.saved.get_popup().is_item_disabled(0),"Store the local donor · "+sheet.info.text):
			panel.assets.pop_back()
			check(donor._recall(0) and sheet.source==lift,"Reuse exact saved geometry and receipt · "+donor.error)
	# Reuse the lifted source elsewhere, with one of its cells masked and
		# another occupied by unrelated work. No automatic canvas write.
		paint.selection = Rect2i(8,8,4,3)
		sheet.area = paint.selection
		sheet.cut = sheet.area.grow(1)
		sheet.current.fill(0)
		sheet.current[9] = 119
		sheet.compare_sources()
		var original: Dictionary = sheet.mix.duplicate(true)
		sheet.flip_mix.button_pressed = true
		var transform: Dictionary = JSON.parse_string(sheet.mix.settings)
		check(sheet.mix!=original and transform.source==Foundry.key(original) and transform.source_sha256==Foundry.identifier(original),"Reversible flip retains parent identity")
		check(sheet.mix.brief==original.brief and sheet.mix.parts[lift.order[0]][0][0]==3,"Keep host masks fixed and mirror only the material")
		sheet.flip_mix.button_pressed = false
		check(sheet.mix==original and sheet.variants[0]==original,"Flip off restores the original and A")
		if check(sheet.stage() and paint.written.is_empty(),"Stage only on Try"):
			paint._operation.completion.call({"status":"completed","source":paint._current(),
				"materials":sheet.current.duplicate()})
			check(panel.candidate.fit==sheet.edges.report and panel.candidate.fit.held==2,"Exact preview marks survive Try")
			if check(panel.adopt(),"Explicit adoption"):
				var row: Dictionary = paint.written.art_receipts.back()
				check(paint.written.cells==PackedInt32Array([9,8,paint300]),"Skip protected and hand-painted cells")
				check(Record.valid([row],paint.extent()) and row.asset==lift,"Validate packed placed paint with full source")
				var reopened: Dictionary = JSON.parse_string(JSON.stringify(row))
				Record.canonical(reopened)
				check(reopened==row,"Preserve the adopted geometry and source through JSON reopen")
				paint.written.clear()
	var raw := {"id":"Valve","model":"Drawing","orientation":"east","size":[4,3],"plane":"background",
		"ids":[0,300,62,0,0,50,62,0,0,77,62,0],"finishes":[0,88,0,0,0,0,0,0,0,0,0,0],
		"order":["stem","cap"],"part_index":[0,1,0,0,0,1,0,0,0,1,0,0],
		"protect":[[0,1,2,2]],"sockets":[[0,1],[2,0],[1,2]]}
	var path := donor.shelf.path_join("input.json")
	var file := FileAccess.open(path,FileAccess.WRITE)
	if check(file!=null,"Create local donor input"):
		file.store_string(JSON.stringify(raw))
		file.close()
		donor._read_file(path)
		check(donor.preview.texture.get_size()==Vector2(4,3),"Read the original donor from a local file")
	var cut := Rect2i(1,0,2,3)
	if check(donor.import_text(JSON.stringify(raw),cut,1,true),"Import the transformed donor · "+donor.error):
		var valve: Dictionary = sheet.source
		var receipt: Dictionary = JSON.parse_string(valve.settings)
		check(receipt.source_layer=="background" and receipt.target_layer=="play" and receipt.mirror_x and receipt.turns==1,"Original and destination layers")
		check(receipt.original==JSON.parse_string(JSON.stringify(raw)),"Entire original including the area outside the crop")
		check(receipt.material_sha256=="e18ead14811b0a6e56898d863409711062d1b3dcdb832d7ad83356f17786a8c2","Original IDs as little-endian u16")
		check(receipt.finish_sha256=="ca3e597a9f77524e13faf26ad9c62753b21f8f4f8ac31279edd7afd0beb31064","Original finishes as u8")
		check(valve.brief.orientation=="north","Turn the mirrored east-facing section to face north")
		check(valve.order==["stem","cap"] and valve.brief.size==[3,2],"Explicit layer order and transformed size")
		check(valve.brief.sockets==[[2,0],[0,1]] and valve.brief.protect==[[0,1,2,1]],"Mirror before rotation. Crop sockets and protections")
		check(panel._raster()==PackedInt32Array([62,62,62,77,50,paint300]),"Rotate and preserve wide coated paint")
		donor._read_source()
		check(donor.fields[2].value==3 and donor.note.text.contains("2 of 2 sockets"),"Source crop controls use local bounds")
		var source := valve.duplicate(true)
		source.parts.cap.append([2,0,1,1,77])
		source.id = "Overprinted"
		source.run = "authored/valve"
		check(donor.import_text(JSON.stringify(source),Rect2i(),2,false) and sheet.source.order==source.order,"Import overlapping ordered Parts")
		check(panel._raster()==PackedInt32Array([paint300,50,77,77,62,62]),"Frontmost layer wins after turning")
		var n := panel.assets.size()
		for value: int in [10,329,4095,65536,CyberMaterialFinish.value(300,82)]:
			source.parts.cap[0][4] = value
			check(not donor.import_text(JSON.stringify(source)),"Reject invalid paint %d" % value)
		raw.material_sha256 = "bogus"
		check(not donor.import_text(JSON.stringify(raw)),"Reject forged plane hash")
		check(not donor.import_text(JSON.stringify(valve),Rect2i(1,0,3,1)),"Reject overflowing crop")
		check(panel.assets.size()==n and paint.written.is_empty(),"A refusal cannot replace a source or edit PAINT")
		paint.revision += 1
		check(not donor.lift() and panel.assets.size()==n,"Stale capture cannot create a new source")
	if DirAccess.dir_exists_absolute(donor.shelf):
		for name: String in DirAccess.get_files_at(donor.shelf): DirAccess.remove_absolute(donor.shelf.path_join(name))
		DirAccess.remove_absolute(donor.shelf)
	paint.free()
	print("ART_DONOR ",JSON.stringify(failures))
	quit(0 if failures.is_empty() else 1)
