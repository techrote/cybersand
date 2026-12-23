extends "res://tests/test_workbench_session_lifetime.gd"

# Exercise actual Workbench widgets and hit tests against the paused, editable
# inlet. These are Viewport events. They neither drive the OS nor stand in for
# visual inspection of the saved framebuffers.
var layout: Node
var first_bad: Dictionary = {}

func _settle(count: int = 6) -> void:
	for i: int in count: await process_frame

func _hover(point: Vector2) -> Control:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion,true)
	return root.gui_get_hovered_control()

func _mouse(point: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	_hover(point)
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = button
	event.button_mask = 1 << (button-1)
	event.pressed = true
	root.push_input(event,true)
	event.pressed = false
	event.button_mask = 0
	root.push_input(event,true)

func _chord(code: Key, ctrl: bool = false, target: Viewport = root) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.ctrl_pressed = ctrl
	if code == KEY_P: event.unicode = "p".unicode_at(0)
	event.pressed = true
	target.push_input(event,true)
	event.pressed = false
	target.push_input(event,true)

func _bounds(c: Control) -> Rect2:
	return c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO,c.size)

func _clip(c: Control) -> Rect2:
	var clip := root.get_visible_rect()
	var p := c.get_parent()
	while p is Control:
		if p.clip_contents or p is ScrollContainer: clip = clip.intersection(_bounds(p))
		if p is ScrollContainer:
			for bar: ScrollBar in [p.get_v_scroll_bar(),p.get_h_scroll_bar()]:
				if not bar.is_visible_in_tree() or not _bounds(bar).intersects(clip): continue
				if bar is VScrollBar: clip.end.x = minf(clip.end.x,_bounds(bar).position.x)
				else: clip.end.y = minf(clip.end.y,_bounds(bar).position.y)
		p = p.get_parent()
	return clip

func _reveal(c: Control) -> bool:
	if not c.is_visible_in_tree(): return false
	if _clip(c).grow(1.0).encloses(_bounds(c)): return true
	var p := c.get_parent()
	while p is Control:
		if p is ScrollContainer:
			p.ensure_control_visible(c)
			await _settle(2)
		p = p.get_parent()
	return _clip(c).grow(1.0).encloses(_bounds(c))

func _widgets(c: Control, items: Array[Control]) -> void:
	if not c.is_visible_in_tree(): return
	if c is BaseButton or c is SpinBox or c is LineEdit or c is ItemList or c is Slider:
		items.append(c)
		return
	if c is ScrollBar: return
	for child: Node in c.get_children():
		if child is Control: _widgets(child,items)

func _audit_controls(c: Control, label: String) -> void:
	var items: Array[Control] = []
	_widgets(c,items)
	var misses: Array[Dictionary] = []
	var scrolled := 0
	for item: Control in items:
		if not _clip(item).grow(1.0).encloses(_bounds(item)): scrolled += 1
		var in_view := await _reveal(item)
		var rect := _bounds(item)
		var hit := _hover(rect.get_center())
		if in_view and rect.has_area() and (hit == item or (hit != null and item.is_ancestor_of(hit))): continue
		var detail := {"path":str(item.get_path()),"control":item.text if item is Button else item.get_class(),
			"bounds":rect,"clip":_clip(item),"hover":str(hit.get_path()) if hit != null else "none"}
		misses.append(detail)
		if not first_bad.has(label):
			first_bad[label] = detail
			await capture(label+"-miss")
	check(not items.is_empty() and misses.is_empty(),label+" reachable controls / "+str(misses.size())+" missed")
	evidence.append({"label":label,"widgets":items.size(),"scroll_needed":scrolled,"misses":misses})

func _canvas(label: String) -> float:
	var view: Control = host.world_view
	var viewport := root.get_visible_rect()
	var content: Rect2 = view.get_global_transform_with_canvas() * host.view_content_rect()
	var shown := content.intersection(viewport)
	var overlaps := {}
	var chrome: Array[Control] = [ui,ui.pixelboats.strip,layout.quick_actions,layout.shelf]
	if is_instance_valid(layout.studio) and layout.studio.is_visible_in_tree():
		for rail: Node in layout.studio.get_children():
			if rail is PanelContainer: chrome.append(rail)
	for part: Control in chrome:
		if part.is_visible_in_tree() and shown.intersects(_bounds(part)):
			overlaps[str(part.get_path())] = shown.intersection(_bounds(part)).get_area()
	var blocked := {}
	# Count uncovered pointer targets on the actual aspect-fitted image. This
	# catches input-stealing overlays even when all layout rectangles fit.
	for y: int in 7:
		for x: int in 13:
			var hit := _hover(shown.position+shown.size*Vector2((x+0.5)/13.0,(y+0.5)/7.0))
			if hit == view: continue
			var path := str(hit.get_path()) if hit != null else "none"
			blocked[path] = int(blocked.get(path,0))+1
	check(viewport.grow(1.0).encloses(_bounds(view)) and view.size.y >= 180.0 and shown.has_area(),
		label+" visible World bounds")
	check(blocked.is_empty(),label+" uncovered pointer grid")
	check(overlaps.is_empty(),label+" no chrome over the World")
	for item: Control in [layout.collapse_button,layout.stop_button,layout.workspace_menu,layout.commands_button,ui._status]:
		check(item.is_visible_in_tree() and _clip(item).grow(1.0).encloses(_bounds(item)),
			label+" mandatory "+str(item.name))
	evidence.append({"label":label,"window":root.size,"viewport":viewport,"density":layout.density,
		"scale":layout.text_scale,"world":_bounds(view),"image":content,"image_visible_px":shown.get_area(),
		"image_window_fraction":shown.get_area()/viewport.get_area(),"samples":91,"blocked":blocked,"overlap_px":overlaps})
	return _bounds(view).get_area()

func _shelf_case(label: String) -> void:
	await _audit_controls(layout.quick_actions,label+"-quick")
	if ui.pixelboats.strip.is_visible_in_tree():
		await _audit_controls(ui.pixelboats.strip,label+"-instruments")
	var bar: TabBar = layout.tabs.get_tab_bar()
	check(bar.tab_count >= 3,label+" shelf groups")
	for index: int in bar.tab_count:
		layout.shelf.scroll_vertical = 0
		await _settle(3)
		var tab: Rect2 = bar.get_global_transform_with_canvas()*bar.get_tab_rect(index)
		_mouse(tab.get_center())
		await _settle()
		var page: Control = layout.tabs.get_tab_control(index)
		var name := label+"-group"+str(index)
		if not check(layout.tabs.current_tab == index and page.is_visible_in_tree(),
				name+" click "+bar.get_tab_title(index)): continue
		_canvas(name)
		await capture(name)
		var scroll: VScrollBar = layout.shelf.get_v_scroll_bar()
		if scroll.is_visible_in_tree() and scroll.max_value > scroll.page + 1.0:
			var camera := Rect2(host.camera_origin,Vector2(host.current_view_size))
			_mouse(_bounds(scroll).get_center(),MOUSE_BUTTON_WHEEL_DOWN)
			await _settle(3)
			check(layout.shelf.scroll_vertical > 0 and Rect2(host.camera_origin,Vector2(host.current_view_size)) == camera,
				name+" wheel scrolls the shelf alone")
			layout.shelf.scroll_vertical = 0
			await _settle(2)
		await _audit_controls(page,name)
		if layout.shelf.scroll_vertical > 0: await capture(name+"-scrolled")
	var expanded := _bounds(host.world_view).get_area()
	_mouse(_bounds(layout.collapse_button).get_center())
	await _settle()
	if not check(layout.collapsed,label+" pointer folds shelf"):
		_chord(KEY_F1,true)
		await _settle()
		check(layout.collapsed,label+" keyboard fallback folds shelf")
	var folded := _canvas(label+"-folded")
	check(layout.collapsed and not layout.shelf.visible and folded > expanded,label+" collapse recovers canvas")
	await capture(label+"-folded")
	_chord(KEY_F1,true)
	await _settle()
	check(not layout.collapsed and layout.shelf.is_visible_in_tree(),label+" Ctrl+F1 recovers shelf")

func _studio_case(label: String) -> void:
	if not check(ui.actions.invoke("workspace.studio"),label+" Studio entry"): return
	await _settle(14)
	var rail: Control = layout.studio
	var with_rails := _canvas(label+"-studio")
	await _audit_controls(layout._paint_row,label+"-paint-tools")
	var switcher: bool = is_instance_valid(rail.get("palette_tab")) and rail.palette_tab.is_visible_in_tree()
	if switcher:
		_mouse(_bounds(rail.tools_tab).get_center())
		await _settle()
		check(rail.buttons["Brush"].is_visible_in_tree(),label+" compact tools tab")
	await capture(label+"-studio")
	await _audit_controls(rail,label+"-rails")
	await capture(label+"-rails-end")
	if switcher:
		await _reveal(rail.palette_tab)
		_mouse(_bounds(rail.palette_tab).get_center())
		await _settle()
		check(rail.search.is_visible_in_tree(),label+" compact palette tab")
		await _audit_controls(rail,label+"-inspector")
		await capture(label+"-inspector")
	if not check(await _reveal(rail.search),label+" material search visible"): return
	var point := _bounds(rail.search).get_center()
	_mouse(point)
	await _settle(2)
	check(rail.search.has_focus(),label+" filter takes keyboard focus")
	_chord(KEY_P)
	_chord(KEY_F1,true)
	_chord(KEY_K,true)
	await _settle()
	check(rail.search.text.contains("p") and host.paused and layout.collapsed and not ui.actions.palette.visible,
		label+" filter owns P, Ctrl+F1 and Ctrl+K")
	rail.search.clear()
	var camera := Rect2(host.camera_origin,Vector2(host.current_view_size))
	_mouse(point,MOUSE_BUTTON_WHEEL_UP)
	await _settle(3)
	check(Rect2(host.camera_origin,Vector2(host.current_view_size)) == camera,label+" dock wheel stays off canvas")
	_mouse(_bounds(rail.tools).get_center())
	await _settle()
	var hidden := _canvas(label+"-hidden")
	check(not rail.visible and not rail.search.has_focus() and hidden > with_rails,label+" hide reclaims both focus and space")
	await capture(label+"-hidden")
	_mouse(_bounds(rail.tools).get_center())
	await _settle()
	check(rail.visible and rail.is_processing(),label+" pointer restores Studio")
	_chord(KEY_K,true)
	await _settle()
	var palette: Window = ui.actions.palette
	if check(palette.visible and ui.actions.search.has_focus(),label+" Commands gets focus after recovery"):
		_chord(KEY_ESCAPE,false,palette)
		await _settle()
	check(not palette.visible,label+" Commands releases input")

func exercise() -> bool:
	if not await until(paused_publication,"paused inlet published"): return false
	var owners := identity()
	var applied: Dictionary = ui.applied.duplicate(true)
	var tick := native_tick()
	var physical := physical_tick()
	layout = ui.workspace_layout
	ui.set_flight_view(false)
	ui.pixelboats.set_pilot_view(false)
	host.world_view.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton: _paint_events += 1)
	for row: Array in [[1280,720,100,"classic"],[1600,900,100,"compact"],
			[1280,720,150,"compact"],[1600,900,150,"classic"]]:
		root.size = Vector2i(row[0],row[1])
		var label := "audit-%dx%d-%d-%s" % row
		if not check(layout.apply_preset("Classic"),label+" restore shelf"): return false
		layout.set_text_scale(row[2])
		layout.set_density(row[3])
		await _settle(14)
		check(root.size == Vector2i(row[0],row[1]) and layout.text_scale == row[2] and layout.density == row[3],
			label+" actual window and preferences")
		await _shelf_case(label)
		await _studio_case(label)
		if not check(host.paused and not ui.actions.palette.visible,label+" leaves no live input"): return false
	check(_paint_events == 0,"UI pointer input never reached World")
	check(ui.applied == applied and identity() == owners,"workspace changes preserve authored map and live owners")
	check(native_tick() == tick and physical_tick() == physical,"layout work left both clocks paused")
	evidence.append({"screenshots":screenshots,"renderer":DisplayServer.get_name(),"paint_events":_paint_events})
	return true
