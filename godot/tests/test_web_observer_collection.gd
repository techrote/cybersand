extends SceneTree
## Exact output parity against the original 14a03a2 collector, real ItemList/TabBar
## input, cache invalidation, and paired same-tree elapsed timing distributions.
## No live World is advanced and no renderer/owner-hardware speed claim is made.
const Platform = preload("res://scripts/web_platform.gd")
const MainScript = preload("res://scripts/main.gd")
const LEGACY_PLATFORM_BLOB := "c0263257f6e2f5011e22ef8b69ab54f14606a2fc"
const PAIRS := 48

class DynamicProperties:
	extends Node
	var second_schema := false
	var list_reads := 0
	func _get_property_list() -> Array[Dictionary]:
		list_reads += 1
		return [{"name":"second_dynamic" if second_schema else "first_dynamic",
			"type":TYPE_INT,"usage":PROPERTY_USAGE_DEFAULT}]
	func _get(property: StringName) -> Variant:
		if property in [&"first_dynamic",&"second_dynamic"]: return 7
		return null

# The exact original collector below is retained as a local independent oracle.
# Its public geometry helpers were not modified by the optimization.
class LegacyCollector:
	extends RefCounted
	func _collect_controls(node: Node, result: Array) -> void:
		if result.size() >= 512: return
		if node is Window:
			if not node.visible: return
		if node is Control and not node.is_visible_in_tree(): return
		var first_entry: int = result.size()
		if node is ItemList:
			var list_box: Rect2 = Platform.control_root_rect(node,Rect2(Vector2.ZERO,node.size))
			var list_rect := [list_box.position.x,list_box.position.y,list_box.size.x,list_box.size.y]
			for index: int in mini(node.item_count,256):
				if result.size() >= 512: break
				# Godot 4.7 returns unscrolled content coordinates here.
				var item_box: Rect2 = node.get_item_rect(index)
				item_box.position -= Vector2(0,node.get_v_scroll_bar().value)
				item_box = Platform.control_root_rect(node,item_box)
				result.append({"text":node.get_item_text(index),"path":str(node.get_path()),"type":"Item",
					"disabled":node.is_item_disabled(index) or not node.is_item_selectable(index),"index":index,
					"selected":node.is_selected(index),"list_rect":list_rect,
					"rect":[item_box.position.x,item_box.position.y,item_box.size.x,item_box.size.y]})
		elif node is TabBar:
			for index: int in node.tab_count:
				if node.is_tab_hidden(index): continue
				var tab_box: Rect2 = Platform.control_root_rect(node,node.get_tab_rect(index))
				result.append({"text":node.get_tab_title(index),"path":str(node.get_path()),"type":"Tab",
					"disabled":node.is_tab_disabled(index),"index":index,
					"rect":[tab_box.position.x,tab_box.position.y,tab_box.size.x,tab_box.size.y]})
		elif node is Label:
			var label_box: Rect2 = Platform.control_root_rect(node,Rect2(Vector2.ZERO,node.size))
			result.append({"text":node.text,"path":str(node.get_path()),"type":"Label","disabled":true,
				"rect":[label_box.position.x,label_box.position.y,label_box.size.x,label_box.size.y]})
		elif node is LineEdit:
			var edit_box: Rect2 = Platform.control_root_rect(node,Rect2(Vector2.ZERO,node.size))
			result.append({"text":node.text,"placeholder":node.placeholder_text,"path":str(node.get_path()),
				"type":"LineEdit","disabled":not node.editable,
				"rect":[edit_box.position.x,edit_box.position.y,edit_box.size.x,edit_box.size.y]})
		elif node is SpinBox:
			var spin_box: Rect2 = Platform.control_root_rect(node,Rect2(Vector2.ZERO,node.size))
			result.append({"text":str(node.name),"path":str(node.get_path()),"type":"SpinBox",
				"disabled":not node.editable,"value":node.value,"minimum":node.min_value,"maximum":node.max_value,
				"rect":[spin_box.position.x,spin_box.position.y,spin_box.size.x,spin_box.size.y]})
		elif node is BaseButton:
			var box: Rect2 = Platform.control_root_rect(node,Rect2(Vector2.ZERO,node.size))
			var entry := {"text":str(node.get("text")) if node is Button else str(node.name),
				"path":str(node.get_path()),"disabled":node.disabled,"pressed":node.button_pressed,
				"rect":[box.position.x,box.position.y,box.size.x,box.size.y]}
			if node is OptionButton:
				var options: Array[String] = []
				for index: int in node.item_count: options.append(node.get_item_text(index))
				entry["options"] = options
				entry["selected"] = node.selected
			result.append(entry)
		if node is Control and result.size() > first_entry:
			var clipped := Platform.control_root_clip(node)
			var scroll := Platform.control_root_scroll(node)
			for index: int in range(first_entry,result.size()):
				result[index]["clip_rect"] = [clipped.position.x,clipped.position.y,clipped.size.x,clipped.size.y]
				if scroll.has_area():
					result[index]["scroll_rect"] = [scroll.position.x,scroll.position.y,scroll.size.x,scroll.size.y]
		for child: Node in node.get_children(true): _collect_controls(child, result)

var checks := 0
var failures: Array[String] = []
var selected_item := -1
var selected_tab := -1
var candidate: Node
var original: RefCounted
var fixture: Control
var list: ItemList
var tabs: TabBar
var cap_list: ItemList
var lab: Window


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		push_error(message)


func _settle() -> void:
	for frame: int in 3: await process_frame


func _rows(collector: Variant) -> Array:
	var values: Array = []
	collector._collect_controls(fixture,values)
	return values


func _equivalent(label: String) -> Array:
	var before := _rows(original)
	var after := _rows(candidate)
	_check(before == after,label+": exact ordered metadata, geometry, clipping and scroll equality")
	return after


func _click(logical: Vector2) -> void:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = root.get_screen_transform()*logical
	press.pressed = true
	root.push_input(press)
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	root.push_input(release)
	await _settle()


func _rect(row: Dictionary, key: String) -> Rect2:
	var values: Array = row[key]
	return Rect2(values[0],values[1],values[2],values[3])


func _build_tree() -> void:
	root.content_scale_size = Vector2i(1280,800)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.gui_embed_subwindows = true
	root.size = Vector2i(1600,1000)
	fixture = Control.new()
	fixture.name = "ObserverFixture"
	fixture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fixture)
	lab = Window.new()
	lab.name = "CompensatedLab"
	lab.position = Vector2i(240,64)
	lab.size = Vector2i(820,470)
	lab.content_scale_factor = 0.8
	fixture.add_child(lab)
	list = ItemList.new()
	list.name = "ActualItems"
	list.position = Vector2(24,24)
	list.size = Vector2(340,210)
	list.max_columns = 1
	lab.add_child(list)
	for index: int in 300: list.add_item("Observed item %03d" % index)
	list.set_item_disabled(3,true)
	list.set_item_selectable(5,false)
	list.select(7)
	list.item_selected.connect(func(index: int) -> void: selected_item = index)
	tabs = TabBar.new()
	tabs.name = "ActualTabs"
	tabs.position = Vector2(410,24)
	tabs.size = Vector2(310,48)
	lab.add_child(tabs)
	for caption: String in ["One","Disabled","Hidden","Four"]: tabs.add_tab(caption)
	tabs.set_tab_disabled(1,true)
	tabs.set_tab_hidden(2,true)
	tabs.tab_changed.connect(func(index: int) -> void: selected_tab = index)

	var outer_scroll := ScrollContainer.new()
	outer_scroll.name = "OuterScroll"
	outer_scroll.position = Vector2(24,260)
	outer_scroll.size = Vector2(700,160)
	lab.add_child(outer_scroll)
	var content := Control.new()
	content.custom_minimum_size = Vector2(680,420)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer_scroll.add_child(content)
	var parent: Control = content
	for depth: int in 8:
		var container := Control.new()
		container.name = "Depth%d" % depth
		container.position = Vector2(2.25,3.5)
		container.size = Vector2(620-depth*4,350-depth*3)
		container.clip_contents = depth % 2 == 0
		container.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(container)
		parent = container
		for index: int in 12:
			var label := Label.new()
			label.name = "Label%d" % index
			label.text = "Depth %d / label %d" % [depth,index]
			label.position = Vector2(index*3,index*17)
			parent.add_child(label)
	var options := OptionButton.new()
	options.name = "Options"
	options.position = Vector2(200,240)
	for caption: String in ["First","Second","Third"]: options.add_item(caption)
	options.select(1)
	parent.add_child(options)
	var edit := LineEdit.new()
	edit.name = "Text"
	edit.text = "Mutable text"
	edit.placeholder_text = "Placeholder"
	edit.position = Vector2(340,260)
	parent.add_child(edit)
	var spin := SpinBox.new()
	spin.name = "Number"
	spin.position = Vector2(200,290)
	spin.min_value = -10
	spin.max_value = 50
	spin.value = 12
	parent.add_child(spin)
	var hidden := Control.new()
	hidden.name = "HiddenBranch"
	parent.add_child(hidden)
	var hidden_label := Label.new()
	hidden_label.text = "Must never be observed"
	hidden.add_child(hidden_label)
	hidden.hide()
	cap_list = ItemList.new()
	cap_list.name = "CapFixture"
	cap_list.position = Vector2(20,600)
	cap_list.size = Vector2(300,100)
	fixture.add_child(cap_list)
	for index: int in 300: cap_list.add_item("Cap item %d" % index)
	cap_list.hide()
	lab.show()
	await _settle()
	outer_scroll.scroll_vertical = 40
	await _settle()


func _exercise_controls() -> void:
	var rows := _equivalent("Initial compensated Lab")
	var item_rows := rows.filter(func(row: Dictionary) -> bool:
		return row.get("type","") == "Item" and row.path == str(list.get_path()))
	_check(item_rows.size() == 256,"Per-list item cap remains 256")
	_check(item_rows[3].disabled and item_rows[5].disabled and item_rows[7].selected,
		"Disabled, nonselectable and selected item semantics are preserved")
	var target: Dictionary = item_rows[1]
	_check(_rect(target,"clip_rect").has_point(_rect(target,"rect").get_center()),
		"Reported ItemList target is actually visible")
	await _click(_rect(target,"rect").get_center())
	_check(selected_item == 1 and list.is_selected(1),
		"Observed ItemList coordinate activates actual engine selection")
	rows = _equivalent("After real ItemList selection")
	list.get_v_scroll_bar().value = 360
	await _settle()
	rows = _equivalent("Scrolled ItemList")
	var visible_items := rows.filter(func(row: Dictionary) -> bool:
		return row.get("type","") == "Item" and row.path == str(list.get_path()) \
			and not row.disabled and _rect(row,"clip_rect").has_point(_rect(row,"rect").get_center()))
	_check(not visible_items.is_empty(),"Scrolling leaves an observable visible selectable item")
	if not visible_items.is_empty():
		target = visible_items[0]
		await _click(_rect(target,"rect").get_center())
		_check(selected_item == target.index,"Scrolled item coordinate activates its actual index")
	var tab_rows := rows.filter(func(row: Dictionary) -> bool: return row.get("type","") == "Tab")
	_check(tab_rows.size() == 3 and tab_rows[1].disabled,"Hidden tabs omitted; disabled tab retained")
	var last_tab: Dictionary = tab_rows[-1]
	await _click(_rect(last_tab,"rect").get_center())
	_check(selected_tab == 3 and tabs.current_tab == 3,"Observed tab coordinate activates actual engine tab")
	root.size = Vector2i(1920,1200)
	lab.content_scale_factor = 1.0/1.5
	list.position += Vector2(5.5,2.25)
	await _settle()
	_equivalent("New pass after resize, stretch and movement")
	cap_list.show()
	await _settle()
	rows = _equivalent("Combined global control cap")
	_check(rows.size() == 512,"Combined traversal preserves the global 512-entry cap and order")
	cap_list.hide()
	lab.hide()
	await _settle()
	rows = _equivalent("Hidden embedded Window")
	_check(rows.is_empty(),"Hidden Window and hidden cap branch yield no controls")
	lab.show()
	await _settle()


func _exercise_property_cache() -> void:
	var scene := DynamicProperties.new()
	var names: Dictionary = candidate._scene_properties(scene)
	_check(names.has("first_dynamic") and not names.has("second_dynamic"),
		"Initial scene property names come from the actual engine list")
	var reads := scene.list_reads
	var builds: int = candidate._property_cache_builds
	_check(candidate._scene_properties(scene) == names and scene.list_reads == reads,
		"Stable schema lookup does not rebuild the engine property list")
	scene.second_schema = true
	scene.notify_property_list_changed()
	names = candidate._scene_properties(scene)
	_check(names.has("second_dynamic") and not names.has("first_dynamic") \
		and candidate._property_cache_builds == builds+1,
		"Notified dynamic schema change invalidates and rebuilds the names")
	var replacement := GDScript.new()
	replacement.source_code = "extends Node\nvar replacement_field := 4\n"
	_check(replacement.reload() == OK,"Replacement script fixture compiles")
	scene.set_script(replacement)
	names = candidate._scene_properties(scene)
	_check(names.has("replacement_field") and not names.has("second_dynamic"),
		"Actual script replacement invalidates without reading a half-initialized script")
	var previous: WeakRef = weakref(scene)
	scene.free()
	_check(previous.get_ref() == null,"Property cache does not retain a freed scene")
	var other := Node.new()
	names = candidate._scene_properties(other)
	_check(not names.has("replacement_field"),"A new scene never inherits the previous schema")
	candidate._clear_scene_property_cache()
	_check(not other.property_list_changed.is_connected(candidate._invalidate_scene_properties) \
		and not other.script_changed.is_connected(candidate._invalidate_scene_properties),
		"Cache teardown disconnects its scene signal ownership")
	other.free()


func _distribution(values: Array[int]) -> Dictionary:
	var sorted := values.duplicate()
	sorted.sort()
	var total := 0
	for value: int in values: total += value
	return {"count":values.size(),"mean_usec":float(total)/values.size(),
		"p50_usec":sorted[ceili(values.size()*0.5)-1],
		"p95_usec":sorted[ceili(values.size()*0.95)-1],
		"p99_usec":sorted[ceili(values.size()*0.99)-1],"max_usec":sorted[-1],
		"samples_usec":values}


func _collection_cost(collector: Variant) -> int:
	var started := Time.get_ticks_usec()
	var values := _rows(collector)
	var elapsed := Time.get_ticks_usec()-started
	_check(not values.is_empty(),"Timed collection still produces the visible tree")
	return elapsed


func _uncached_names(scene: Node) -> Dictionary:
	var names: Dictionary = {}
	for property: Dictionary in scene.get_property_list(): names[str(property.name)] = true
	return names


func _property_cost(scene: Node, cached: bool) -> int:
	var started := Time.get_ticks_usec()
	var names: Dictionary = candidate._scene_properties(scene) if cached else _uncached_names(scene)
	var elapsed := Time.get_ticks_usec()-started
	_check(names.has("simulation_worker"),"Timed property lookup retains Main's real schema")
	return elapsed


func _measure() -> Dictionary:
	for warmup: int in 8:
		_rows(original)
		_rows(candidate)
	var baseline: Array[int] = []
	var optimized: Array[int] = []
	for pair: int in PAIRS:
		if pair % 2 == 0:
			baseline.append(_collection_cost(original))
			optimized.append(_collection_cost(candidate))
		else:
			optimized.append(_collection_cost(candidate))
			baseline.append(_collection_cost(original))
	# Main is never attached to a tree or started. This measures its real
	# declared property schema only, not native simulation or drawing.
	var main := MainScript.new()
	var actual_names := _uncached_names(main)
	var cached_names: Dictionary = candidate._scene_properties(main)
	_check(actual_names == cached_names,"Cached Main property names exactly match the original reflection")
	var property_baseline: Array[int] = []
	var property_optimized: Array[int] = []
	for pair: int in PAIRS:
		if pair % 2 == 0:
			property_baseline.append(_property_cost(main,false))
			property_optimized.append(_property_cost(main,true))
		else:
			property_optimized.append(_property_cost(main,true))
			property_baseline.append(_property_cost(main,false))
	candidate._clear_scene_property_cache()
	main.free()
	return {"scope":"Paired elapsed traversal/reflection on one unchanged live fixture, alternating order after warmup. No full browser, GPU, simulation or owner-hardware benchmark; no timing assertion.",
		"pairs":PAIRS,"control_entries":_rows(candidate).size(),"main_property_names":actual_names.size(),
		"original_collector":_distribution(baseline),"optimized_collector":_distribution(optimized),
		"original_main_property_lookup":_distribution(property_baseline),
		"cached_main_property_lookup":_distribution(property_optimized)}


func _run() -> void:
	candidate = Platform.new()
	original = LegacyCollector.new()
	await _build_tree()
	await _exercise_controls()
	_exercise_property_cache()
	var timing := _measure()
	candidate.free()
	fixture.queue_free()
	await _settle()
	print("WEB_OBSERVER_COLLECTION ",JSON.stringify({
		"schema":"cybersand-web-observer-collection-v1",
		"source_commit":OS.get_environment("GITHUB_SHA"),
		"legacy_platform_blob":LEGACY_PLATFORM_BLOB,
		"godot":Engine.get_version_info().string,"platform":OS.get_name(),
		"checks":checks,"failures":failures,"timing":timing}))
	quit(0 if failures.is_empty() else 1)
