extends SceneTree
# Opens one Reaction Atlas save in the ordinary Shared Workbench, paused, with a small pocket guide.
# The guide only frames pockets and shows text. It never edits cells, runs time or fakes a result.
const Setup = preload("res://scripts/workbench_setup.gd")
const Baseline = preload("res://scripts/workbench_material_baseline.gd")
var host: Node
var wb: Control
var guide: Dictionary
var at := 0
var panel: PanelContainer
var body: VBoxContainer
var menu: OptionButton
var heading: Label
var text: Label
var fold: Button

func _initialize() -> void:
	run.call_deferred()

func fail(reason: String) -> void:
	printerr("REACTION ATLAS FAIL: ",reason)
	OS.alert(reason,"Reaction Atlas")
	quit(1)

func ready_paused() -> bool:
	return wb != null and host.latest_snapshot != null and not wb.applied.is_empty() and not wb.busy(true)

func run() -> void:
	var here := OS.get_environment("REACTION_ATLAS_ROOT")
	var label := OS.get_environment("REACTION_ATLAS_GRID")
	guide = JSON.parse_string(FileAccess.get_file_as_string(here.path_join("Data/%s.guide.json" % label)))
	if guide.is_empty(): fail("Guide data missing for "+label); return
	var shipped := here.path_join("Saves/setup-%s.json" % label)
	var target := ProjectSettings.globalize_path("user://workbench/setup-%s.json" % label)
	DirAccess.make_dir_recursive_absolute(target.get_base_dir())
	if FileAccess.file_exists(target) and FileAccess.get_sha256(target) != FileAccess.get_sha256(shipped):
		# Someone saved over the atlas name. Keep that work beside the restored original.
		var stamp := Time.get_datetime_string_from_system().replace(":","").replace("-","").replace("T","-")
		if DirAccess.rename_absolute(target,target.get_base_dir().path_join("setup-%s-mine-%s.json" % [label,stamp])) != OK:
			fail("Could not keep your edited copy of "+label+". Nothing was replaced."); return
	if not FileAccess.file_exists(target) and DirAccess.copy_absolute(shipped,target) != OK:
		fail("Could not install "+shipped); return
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	root.add_child(host)
	current_scene = host
	var until := Time.get_ticks_msec()+30000
	while Time.get_ticks_msec() < until and not ready_paused():
		await process_frame
		wb = host.shared_workbench
	if not ready_paused(): fail("Workbench startup timed out"); return
	wb._name.text = label
	if not wb.load_setup(): fail("Workbench refused the save: "+wb.message); return
	var size := Vector2i(guide.width,guide.height)
	until = Time.get_ticks_msec()+30000
	while Time.get_ticks_msec() < until and (Setup.extent_of(wb.applied) != size or not host.paused or not host.latest_snapshot.paused or wb.busy(true)):
		await process_frame
	if Setup.extent_of(wb.applied) != size or not host.paused: fail("The save did not open paused: "+wb.message); return
	build()
	show_pocket(0)
	if guide.surveys: wb.fieldwork.show_strip(false)
	print("REACTION ATLAS OPEN ",label," ",size," paused at tick ",host.latest_snapshot.tick_index)

func button(row: Node, title: String, tip: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = title
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	row.add_child(b)
	return b

func build() -> void:
	panel = PanelContainer.new()
	panel.name = "ReactionAtlasGuide"
	panel.z_index = 40
	var style := StyleBoxFlat.new()
	style.bg_color = Color("0c1821f0")
	style.border_color = Color("2f4a5c")
	style.set_border_width_all(1)
	style.set_content_margin_all(6)
	panel.add_theme_stylebox_override("panel",style)
	var all := VBoxContainer.new()
	panel.add_child(all)
	var row := HBoxContainer.new()
	all.add_child(row)
	fold = button(row,"Hide guide","Fold the pocket guide away",func() -> void:
		body.visible = not body.visible
		menu.visible = body.visible
		fold.text = "Hide guide" if body.visible else "Guide"
		place())
	menu = OptionButton.new()
	menu.focus_mode = Control.FOCUS_NONE
	menu.fit_to_longest_item = false
	menu.custom_minimum_size.x = 190
	for p: Dictionary in guide.pockets: menu.add_item(p.pocket+"  "+p.caption)
	menu.item_selected.connect(show_pocket)
	row.add_child(menu)
	button(row,"‹","Previous pocket",func() -> void: show_pocket(posmod(at-1,guide.pockets.size())))
	button(row,"›","Next pocket",func() -> void: show_pocket(posmod(at+1,guide.pockets.size())))
	button(row,"Whole grid","Frame the complete grid",func() -> void: frame(Rect2(0,0,guide.width,guide.height)))
	body = VBoxContainer.new()
	all.add_child(body)
	heading = Label.new()
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.add_theme_color_override("font_color",Color("73f5dc"))
	body.add_child(heading)
	text = Label.new()
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size.x = 400
	text.add_theme_font_size_override("font_size",13)
	body.add_child(text)
	host.world_view.add_child(panel)
	host.world_view.resized.connect(place)

func place() -> void:
	await process_frame
	panel.reset_size()
	panel.position = Vector2(host.world_view.size.x-panel.size.x-10,10)

func show_pocket(index: int) -> void:
	at = index
	menu.select(index)
	var p: Dictionary = guide.pockets[index]
	heading.text = p.title
	text.text = p.text
	place()
	frame(Rect2(p.frame[0],p.frame[1],p.frame[2],p.frame[3]))

func frame(area: Rect2) -> void:
	# Leave room for the guide on the right; the Workbench camera owns the actual view.
	var aspect: float = host.world_view.size.x/maxf(host.world_view.size.y,1.0)
	var size := area.size*Vector2(1.1,1.1)
	if body.visible: size.x *= 1.45
	size = Vector2(maxf(size.x,size.y*aspect),maxf(size.y,size.x/aspect))
	wb.set_camera(0)
	wb._set_view((area.get_center()-Vector2(size.x*(0.4 if body.visible else 0.5),size.y*0.5)).max(Vector2.ZERO),Vector2i(size))
