extends SceneTree
## A sparse repaint above a continuous backing and under an adopted lamp.
## Fake the PAINT boundary so captures, expiry and writes are independently observable.
const Review = preload("res://scripts/workbench_art_review.gd")
const Foundry = preload("res://scripts/workbench_art_foundry.gd")
const Record = preload("res://scripts/workbench_art_record.gd")
const Preview = preload("res://scripts/workbench_true_preview.gd")
const Fit = preload("res://scripts/workbench_art_fit.gd")
var failures := []


class Paint extends Control:
	signal cells_operation_finished(token: int, result: Dictionary)
	var selection := Rect2i(2,4,8,1)
	var dragging := false
	var paused := true
	var host: Control = self
	var bench: Control = self
	var simulation_worker: Control = self
	var applied := {}
	var _operation := {}
	var revision := 1
	var written := {}
	var frames := []

	func busy() -> bool: return false
	func paint_mode_active() -> bool: return true
	func tool_name() -> String: return "Select"
	func strata_play_edit_reason() -> String: return ""
	func extent() -> Vector2i: return Vector2i(16,16)
	func paint_materials() -> PackedInt32Array: return PackedInt32Array([50,62,77,80,119,260,261])
	func _source(state: Dictionary) -> Dictionary: return state
	func _current() -> Dictionary: return {"revision":revision}
	func _say(_message: String) -> void: pass
	func _draw_region(area: Rect2i, fill: Color, _edge := Color.TRANSPARENT) -> void: frames.append([area,fill])
	func _queue_capture(kind: String, area: Rect2i, _seed: Vector2i, key: Dictionary) -> bool:
		return kind == "gen_context" and area == selection.grow(1) and key == _current()
	func read() -> void:
		# 4 was painted by hand, 5 is locked, 6 was erased.
		var rim := PackedInt32Array()
		rim.resize(10)
		rim.fill(50)
		var row := PackedInt32Array([50,50,62,62,77,57,62,0,50,50])
		_operation.completion.call({"status":"completed","source":_current(),"materials":rim+row+rim})
	func commit_proposal(cells: PackedInt32Array, before: PackedInt32Array, key: String,
			rows: Array, _label: String, _token: int) -> bool:
		written = {"cells":cells,"before":before,key:rows}
		return true


func _initialize() -> void:
	drive.call_deferred()


func check(ok: bool, message: String) -> void:
	if ok: return
	failures.append(message)
	push_error(message)


func lighting() -> void:
	var proof := Preview.new()
	var view := TextureRect.new()
	var world := ShaderMaterial.new()
	var glow := ShaderMaterial.new()
	var composite := ShaderMaterial.new()
	var source := ImageTexture.create_from_image(Image.create(8,1,false,Image.FORMAT_RG8))
	view.texture = source
	world.set_shader_parameter("current_world_texture",source)
	world.set_shader_parameter("previous_world_texture",source)
	world.set_shader_parameter("finish_enabled",false)
	glow.set_shader_parameter("world_texture",source)
	var clip := {"size":Vector2i(1,1),"materials":PackedInt32Array([77])}
	for i: int in 2:
		# Model the host reasserting its empty-emission proof on a later frame.
		glow.set_shader_parameter("ambient_bounds_valid",true)
		glow.set_shader_parameter("ambient_sources_absent",true)
		composite.set_shader_parameter("ambient_sources_absent",true)
		check(proof.show(view,glow,world,clip,Vector2i.ZERO,false,1,true,composite),"Bind copied picture")
		check(view.texture.has_meta(&"workbench_art_preview") and view.texture != source,"Tag only the copied texture")
		check(glow.get_shader_parameter("world_texture")==view.texture and not glow.get_shader_parameter("ambient_bounds_valid") \
			and not glow.get_shader_parameter("ambient_sources_absent") and not composite.get_shader_parameter("ambient_sources_absent"),"Uncull the new lamp")
	check(proof.updates == 1,"Reuse the preview while inspecting it")
	var first := view.texture
	check(proof.show(view,glow,world,clip.duplicate(true),Vector2i.ZERO,false,1,true,composite) and view.texture != first,"A fresh variant gets its own light identity")
	proof.end()
	check(view.texture == source and not source.has_meta(&"workbench_art_preview") and glow.get_shader_parameter("world_texture")==source \
		and glow.get_shader_parameter("ambient_sources_absent") and composite.get_shader_parameter("ambient_sources_absent"),"Restore Current")
	check(proof.show(view,glow,world,clip,Vector2i.ZERO,false,1) and not view.texture.has_meta(&"workbench_art_preview"),"Ordinary PAINT keeps its light history")
	proof.end()
	view.free()


func join_geometry() -> void:
	var shape := Vector2i(6,3)
	var at := Vector2i(4,7)
	var cut := Rect2i(at,shape).grow(1)
	var host := PackedInt32Array()
	host.resize(cut.get_area())
	host[16] = 62
	host[19] = 260 | (82<<16)
	var visible := PackedInt32Array([0,0,0,0,0,0,50,50,260,50,50,0,0,0,0,0,0,0])
	var body := visible.duplicate()
	body[8] = 0
	var held := PackedByteArray()
	held.resize(visible.size())
	held[8] = 2
	var report := Fit.inspect(shape,at,cut,host,visible,body,held,[[0,1],[4,1]])
	check(report.contacts==1 and report.gaps==[Vector2i(4,1)],"Interior pin needs host contact")
	check(report.loose==2 and report.marks[9]==Fit.LOOSE and report.marks[10]==Fit.MISSED,"Never bridge through a late hand edit")
	check(report.late==1 and report.marks[8]==Fit.LATE and report.marks[6]==Fit.SEATED,"Exact held and seated cells")
	var spans := Fit.measure(visible,shape)
	check(spans.size()==3 and spans[2].right and spans[2].depth==1,"Minimum depth on the stepped side")
	Fit.probe(report,shape,visible,{"first":0,"last":2,"depth":3,"right":true})
	check(report.clear==1 and report.marks[9]==Fit.OBSTRUCTED and report.marks[5]==Fit.CLEAR,"Probe the same rows from the right")
	check(body[8]==0 and visible[8]==260 and host[19]==(260 | (82<<16)),"Diagnostics never edit the proposal or host")
	host[8] = 62
	host[24] = 62
	var pinned := Fit.inspect(shape,at,cut,host,visible,body,held,[[0,1]])
	var face := Fit.inspect(shape,at,cut,host,visible,body,held,[])
	check(pinned.edges[0].rows==[0,2] and not pinned.steps and pinned.marks[0]==0,"A pin on a tall wall is a point contact")
	check(face.steps==2 and face.marks[0]==Fit.STEP,"Keep the same mismatches on an unpinned join")


func drive() -> void:
	lighting()
	join_geometry()
	var paint := Paint.new()
	var panel := Review.new()
	root.add_child(paint)
	paint.add_child(panel)
	panel.mount(paint)
	panel.show()
	panel._decisions = ConfigFile.new()
	var asset := {"id":"Motor","parent":"","run":"fixture","model":"Fixture","settings":"{}",
		"brief":{"role":"Motor","size":[8,1],"plane":"play","orientation":"east","sockets":[],
			"clearance":"Keep slot","protect":[[5,0,1,1]],"vary":"Wheel facing"},
		"parts":{"back":[[0,0,8,1,50]],"wheel":[[1,0,6,1,62]],"lamp":[[3,0,1,1,77]],"off":[[4,0,1,1,80]]},
		"order":["back","wheel","lamp","off"]}
	var prior := {"asset":asset,"parts":["back","wheel","lamp"],"target":[2,4],"plane":"play",
		"review":"accepted","locks":[],"mode":"gaps","placed":Foundry.pack(PackedInt32Array([50,62,62,77,62,62,62,50]),paint.selection.size)}
	paint.applied.art_receipts = [prior]
	var variants := []
	for material: int in [260,261,119]:
		var child := Foundry.repair(asset,["wheel"],0,1,material)
		child.parts.wheel = [[1,0,1,1,material],[3,0,4,1,material]]
		variants.append(child)
	var inputs := variants+[asset]
	var mix: Dictionary = variants[0].duplicate(true)
	mix.id = "Original mix"
	panel._decisions.set_value("review",Foundry.key(variants[2]),"rejected")
	check(panel.try_mix(mix,inputs,prior.parts,variants,asset,true),"Stage repair")
	paint.read()
	check(panel.versions.visible and panel.versions.get_child(2).disabled,"Retain rejected vote")
	check(not panel.preview_variant(2) and panel._asset() == mix,"No rejected switch")
	check(panel.preview_variant(1),"Select B")
	paint.read()
	for proposed: bool in [false,true]:
		panel.compare.button_pressed = proposed
		paint.frames.clear()
		check(panel.guide(paint,true) and paint.frames[0] == [paint.selection,Color.TRANSPARENT],"One frame with no colour wash")
		check(paint.frames.size() == (3 if proposed else 1),"Flag both the erased and repainted cells on Proposed only")
	check(panel.candidate.counts == {"added":0,"replaced":1,"erased":0,"protected":1,"changed":2,"occupied":0},"Count each outcome separately")
	check(panel.candidate.fit.late==2 and panel.candidate.fit.locked==1 and panel.candidate.context.size()==8,"Rim stays outside repair ownership")
	check(panel.candidate.cells == PackedInt32Array([3,4,261]),"Skip omitted, covered, repainted, locked and erased pixels")
	panel._flags.back.button_pressed = false
	check(panel.preview_variant(3),"Return to cached mix")
	paint.read()
	check(panel._asset() == mix and panel._parts() == ["wheel","lamp"],"Keep the current checks")
	paint.revision += 1
	check(not panel.preview_variant(0) and not panel.adopt() and paint.written.is_empty(),"Reject stale comparison")
	var bad := mix.duplicate(true)
	bad.parts.back = [[0,0,8,1,77]]
	check(not panel._repair_valid(bad,prior),"An unchecked layer cannot be revised")
	paint.applied.art_receipts = []
	check(not panel._repair_valid(mix,{}),"A moved repair cannot silently fill gaps")
	var draft := mix.duplicate(true)
	draft.id = "Unplaced draft"
	check(panel.keep_mix(draft,inputs,["wheel"]) and panel._repair_valid(draft,{}),"A new design can iterate before placement")
	paint.applied.art_receipts = [prior]
	var earlier := [[3,4,1,1]]
	check(panel.try_mix(variants[0],inputs,["wheel"],variants,asset,true,[],{},earlier),"Recall original protected rectangle")
	paint.read()
	check(panel.candidate.before.is_empty() and panel.candidate.counts.protected==2 and panel.candidate.counts.changed==2 and panel.candidate.locks==earlier,"Reopened lock distinct from late edits")
	var masks := [[3,4,1,1]]
	check(panel.bind_context(variants,masks),"Bind the original late-edit mask")
	check(panel.try_mix(variants[0],inputs,["wheel"],variants,asset,true,masks),"Inspect late edit")
	paint.read()
	check(panel.candidate.before.is_empty() and panel.candidate.counts.changed==3 and panel.candidate.locks.is_empty(),"Late edits block writes without becoming permanent locks")
	check(panel.preview_variant(1),"Same mask when switching")
	paint.read()
	check(not panel.adopt() and paint.written.is_empty(),"Another variant cannot write through a late edit")
	paint.revision += 1
	panel._reload(panel._register(variants[0]))
	check(not panel.preview(),"Direct re-selection cannot bypass stale checks")
	var remixed := mix.duplicate(true)
	remixed.id = "Remix"
	var settings: Dictionary = JSON.parse_string(mix.settings)
	settings.operation = "mix"
	settings.origins = {"wheel":{"id":variants[0].id,"run":variants[0].run}}
	remixed.settings = JSON.stringify(settings)
	check(not panel.try_mix(remixed,inputs,["wheel"],variants,asset,true),"A stale input cannot be mixed into a new proposal")
	check(panel.try_mix(mix,inputs,["wheel"],variants,asset,true),"Stage only wheel")
	paint.read()
	check(panel.adopt(),"Explicit adoption")
	check(paint.written.cells == PackedInt32Array([3,4,260]) and paint.written.before == PackedInt32Array([62]),"Only the expected cell")
	var row: Dictionary = paint.written.art_receipts.back()
	check(row.parts == prior.parts and row.asset.parent == asset.id,"Keep all adopted components")
	check(mix in row.sources and asset in row.sources and Record.valid([row],paint.extent()),"Original planes survive")
	check(Foundry.raster(row.asset.parts.wheel,paint.selection.size) == PackedInt32Array([0,260,62,62,62,62,62,0]),"Merge into the original editable wheel")
	check(Foundry.raster(row.placed,paint.selection.size) == PackedInt32Array([50,260,62,77,0,62,0,50]),"Never claim a hand edit")
	paint.free()
	print("ART_REPAIR_SCOPE ",JSON.stringify(failures))
	quit(0 if failures.is_empty() else 1)
