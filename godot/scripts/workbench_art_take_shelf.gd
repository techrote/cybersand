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


func mount(sheet: Window, card: Dictionary, slot: int) -> void:
	editor = sheet
	var menu := MenuButton.new()
	menu.clip_text = true
	menu.alignment = HORIZONTAL_ALIGNMENT_LEFT
	menu.about_to_popup.connect(_populate.bind(slot))
	menu.get_popup().index_pressed.connect(select.bind(slot))
	card.caption.get_parent().add_child(menu)
	card.caption.get_parent().move_child(menu,0)
	var revise: Button = sheet._button(card.use.get_parent(),"↻","Revise this take without losing its siblings.",_retry.bind(slot))
	controls.append({"menu":menu,"revise":revise,"card":card})
	menu.hide()
	revise.hide()


func clear_view() -> void:
	for control: Dictionary in controls:
		control.menu.hide()
		control.revise.hide()
		control.card.caption.show()


func reset() -> void:
	clear_view()
	comparison_key = ""
	active = []
	choices.clear()
	guards.clear()
	revisions.clear()
	retry_slot = -1


func _populate(slot: int) -> void:
	var menu: PopupMenu = controls[slot].menu.get_popup()
	menu.clear()
	for id: String in choices:
		var part: Dictionary = choices[id]
		var index := menu.item_count
		var current: bool = slot<active.size() and id==active[slot]
		var refused: bool = editor.panel._decisions.get_value("review",id,"unreviewed")=="rejected"
		menu.add_check_item("%s   ·   %s%s"%[part.id,revisions[id],"   rejected" if refused else ""])
		menu.set_item_metadata(index,id)
		menu.set_item_checked(index,current)
		menu.set_item_disabled(index,refused)
		menu.set_item_tooltip(index,part.model+"\n"+part.id+"\n"+part.run)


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
	retry_slot = slot
	var source: Dictionary = choices[active[slot]]
	var meta: Dictionary = JSON.parse_string(source.settings)
	editor.inbox.revise(meta.batch,meta.tier,source.id)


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
		guards[identity] = proposal.changed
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
		for box: Array in guards[id]:
			if box not in editor.changed: editor.changed.append(box)
	var model: RefCounted = editor.inbox.proposal
	if model==null:
		editor.info.text = "Read the original batch to compare these takes."
		return
	editor.panel.bind_context(editor.variants,editor.changed)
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
