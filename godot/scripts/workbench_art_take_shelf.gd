extends RefCounted
## Three audition slots, independent of how many drafts are on the shelf.
## Changing one slot preserves the author's Off choices and other sources.
const Foundry = preload("res://scripts/workbench_art_foundry.gd")
var editor: Window
var choices := {}
var guards := {}
var revisions := {}
var active := []
var comparison_key := ""
var controls := []
var retry_slot := -1
# Small summaries only. Raster masks belong to the live placement preview.
var summaries := {}
var _scan := 0


func mount(sheet: Window, card: Dictionary, slot: int) -> void:
	editor = sheet
	var menu := MenuButton.new()
	menu.clip_text = true
	menu.alignment = HORIZONTAL_ALIGNMENT_LEFT
	menu.about_to_popup.connect(_populate.bind(slot))
	menu.get_popup().index_pressed.connect(select.bind(slot))
	card.caption.get_parent().add_child(menu)
	card.caption.get_parent().move_child(menu,0)
	var revise: Button = sheet._button(card.use.get_parent(),"↻","Revise one take. Include measured join problems in the editable draft. No submission.",_retry.bind(slot))
	controls.append({"menu":menu,"revise":revise,"card":card})
	menu.hide()
	revise.hide()


func clear_view() -> void:
	_scan += 1
	for control: Dictionary in controls:
		control.menu.hide()
		control.revise.hide()
		control.card.caption.show()


func reset() -> void:
	clear_view()
	comparison_key = ""
	active = []
	choices.clear()
	summaries.clear()
	guards.clear()
	revisions.clear()
	retry_slot = -1


func _describe(menu: PopupMenu, index: int, id: String) -> void:
	var part: Dictionary = choices[id]
	var refused := menu.is_item_disabled(index)
	var result: Dictionary = summaries.get(id,{})
	var status: String = "rejected" if refused else result.get("label","…")
	menu.set_item_text(index,"%s   ·   %s   ·   %s"%[part.id,revisions[id],status])
	menu.set_item_tooltip(index,"%s\n%s\n%s"%[result.get("note",""),part.model,part.run])


func _summary(id: String) -> Dictionary:
	if not summaries.has(id):
		var fit: Dictionary = editor.fit_for(choices[id],guards[id].changed,guards[id].locks)
		if not fit.is_empty():
			var avoid := []
			if fit.held:
				var width: int = editor.source_size.x
				for i: int in fit.marks.size():
					if fit.marks[i] in [editor.Fit.LATE,editor.Fit.HELD]:
						@warning_ignore("integer_division")
						avoid.append(Vector2i(i%width,i/width))
						if avoid.size()==8: break
			summaries[id] = {"label":fit.label,"warning":fit.warning,"note":fit.note,
				"gaps":fit.gaps,"hint":fit.hint,"avoid":avoid}
	return summaries.get(id,{})


# Never rasterise the entire inbox on a menu click. Fill in the same rows
# in place, leaving selection, ordering and human decisions alone.
func _inspect(menu: PopupMenu, ticket: int) -> void:
	var next := 0
	while is_instance_valid(menu) and menu.visible and ticket==_scan and next<menu.item_count:
		if not editor._check(): return
		var start := Time.get_ticks_usec()
		while next<menu.item_count:
			var id: String = menu.get_item_metadata(next)
			if not menu.is_item_disabled(next) and not summaries.has(id):
				_summary(id)
				_describe(menu,next,id)
			next += 1
			if Time.get_ticks_usec()-start>=2000: break
		await menu.get_tree().process_frame


func _populate(slot: int) -> void:
	var menu: PopupMenu = controls[slot].menu.get_popup()
	menu.clear()
	for id: String in choices:
		var index := menu.item_count
		var current: bool = slot<active.size() and id==active[slot]
		var refused: bool = editor.panel._decisions.get_value("review",id,"unreviewed")=="rejected"
		menu.add_check_item("")
		menu.set_item_metadata(index,id)
		menu.set_item_checked(index,current)
		menu.set_item_disabled(index,refused)
		_describe(menu,index,id)
	_scan += 1
	_inspect.call_deferred(menu,_scan)


func select(index: int, slot: int) -> void:
	var menu: PopupMenu = controls[slot].menu.get_popup()
	var id: String = menu.get_item_metadata(index)
	if not editor._check() or not choices.has(id): return
	var old := active.find(id)
	if old>=0 and slot<active.size(): active[old] = active[slot]
	if slot<active.size(): active[slot] = id
	elif old<0: active.append(id)
	display(true)


func _retry(slot: int) -> void:
	if slot>=active.size(): return
	if not editor._check(): return
	retry_slot = slot
	var source: Dictionary = choices[active[slot]]
	var fit := _summary(active[slot])
	var meta: Dictionary = JSON.parse_string(source.settings)
	editor.inbox.revise(meta.batch,meta.tier,source.id)
	if editor.inbox.retry_of!=source.id or not fit.get("warning",false): return
	# Repairs of an accepted source cannot extend its silhouette. Keep that
	# strict scope independent of the advice for an unplaced design.
	if not source.parent.is_empty(): return
	var instruction := "Measured join had "+String(fit.label)+". "+String(fit.hint)
	if not fit.avoid.is_empty(): instruction += " Leave clear, including local "+str(fit.avoid)+"."
	if not fit.gaps.is_empty(): instruction += " Required local pins "+str(fit.gaps)+"."
	var direction: LineEdit = editor.direction
	if instruction not in direction.text: direction.text += " [Fit] "+instruction
	direction.caret_column = direction.text.length()
	editor.info.text = "Revise one · fit note added. Review or edit before sending."


func add(results: Array, proposal: RefCounted, manual: bool) -> void:
	if results.is_empty(): return
	var sample: Dictionary = results.front()
	var key := Foundry.identifier({"brief":sample.brief,"order":sample.order,"scope":proposal.request.keys,
		"source":proposal.recipe.get("parent_key",""),"region":proposal.recipe.at})
	if comparison_key!=key: reset()
	comparison_key = key
	var incoming := []
	for asset: Dictionary in results:
		var identity := Foundry.key(asset)
		incoming.append(identity)
		choices[identity] = asset
		var mask := {"changed":proposal.changed,"locks":proposal.saved_locks}
		if guards.get(identity)!=mask: summaries.erase(identity)
		guards[identity] = mask
		var data: Dictionary = JSON.parse_string(asset.settings)
		var used: Variant = data.api.get("usage")
		revisions[identity] = "%s r%d · %s"%[data.tier.capitalize(),data.get("revision",1),"unknown" if used==null else "%d tok"%used]
	var keep := not active.is_empty() and not manual
	var old := active.duplicate()
	if retry_slot>=0 and retry_slot<active.size():
		active[retry_slot] = incoming.front()
		retry_slot = -1
		keep = true
	elif manual or active.is_empty():
		active = incoming.slice(0,3)
	else:
		for id: String in incoming:
			if active.size()>=3: break
			if not active.has(id): active.append(id)
	if old!=active or not editor._fresh or manual: display(keep)


func display(keep: bool) -> void:
	var previous := {}
	if keep:
		for key: String in editor.picks: previous[key] = editor.picks[key].selected
	editor._clear()
	for id: String in active:
		editor.variants.append(choices[id])
		for lock: Array in guards[id].locks:
			if lock not in editor.saved_locks: editor.saved_locks.append(lock)
		for box: Array in guards[id].changed:
			if box not in editor.changed: editor.changed.append(box)
	var model: RefCounted = editor.inbox.proposal
	if model==null:
		editor.info.text = "Read the original batch to compare these takes."
		return
	editor.panel.bind_context(editor.variants,editor.changed,editor.saved_locks)
	editor._repair_keys = model.request.keys.duplicate()
	editor._show("repair" if not model.request.parent.is_empty() else "design")
	for key: String in previous:
		if editor.picks.has(key) and previous[key]<=active.size() and not editor.picks[key].disabled:
			editor.picks[key].select(previous[key] if previous[key]==0 or editor.allowed.get(previous[key]-1,false) else 0)
	if not previous.is_empty(): editor._update()
	for i: int in controls.size():
		var choice: Dictionary = controls[i]
		choice.card.caption.hide()
		choice.menu.show()
		choice.revise.visible = i<active.size()
		choice.menu.disabled = i>active.size() or choices.is_empty()
		choice.menu.text = editor.SLOT[i]+"  Choose…"
		if i<active.size():
			var asset: Dictionary = choices[active[i]]
			var meta: Dictionary = JSON.parse_string(asset.settings)
			var suffix: String = asset.id.trim_prefix(meta.batch+"-")
			choice.menu.text = "%s ▾ %s %s · r%d"%[editor.SLOT[i],String(meta.tier).capitalize(),suffix,meta.get("revision",1)]
			choice.menu.tooltip_text = asset.id+"\n"+revisions[active[i]]+" · "+asset.model+"\nSelect another take from %d compatible proposals."%choices.size()
