extends Window
## Optional architecture authoring. All construction passes through reviewed
## typed stages and the ordinary native Workbench executor/history.
const Compiler = preload("res://scripts/batch_lab/architecture_stage_plan.gd")
const Session = preload("res://scripts/batch_lab/architecture_stage_session.gd")
const Examples = preload("res://scripts/batch_lab/architecture_examples.gd")
const ModuleCompositions = preload("res://scripts/batch_lab/architecture_module_compositions.gd")
const Library = preload("res://scripts/batch_lab/native_module_library.gd")
const Module = preload("res://scripts/batch_lab/native_module.gd")
const View = preload("res://scripts/batch_lab/batch_lab_view.gd")
const Controller = preload("res://scripts/batch_lab/batch_lab_controller.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const DocumentEditor = preload("res://scripts/batch_lab/architecture_document_editor.gd")
const ModuleCanvas = preload("res://scripts/batch_lab/architecture_module_canvas.gd")
const SemanticsEditor = preload("res://scripts/batch_lab/architecture_semantics_editor.gd")
const WorkflowPanel = preload("res://scripts/batch_lab/architecture_workflow_panel.gd")
const Connections = preload("res://scripts/batch_lab/native_module_connections.gd")
const Catalogue = preload("res://scripts/batch_lab/native_module_catalogue.gd")
const Flagships = preload("res://scripts/batch_lab/architecture_flagships.gd")
const HierarchyDemo = preload("res://scripts/batch_lab/architecture_hierarchy_demo.gd")
const DetailPanel = preload("res://scripts/batch_lab/architecture_detail_panel.gd")
const CreativeWorkflow = preload("res://scripts/creative_workflow_policy.gd")
const WorkflowParts = preload("res://scripts/batch_lab/architecture_workflow_parts.gd")
const AssemblyRecipes = preload("res://scripts/batch_lab/architecture_assembly_recipes.gd")
const NextPart = preload("res://scripts/batch_lab/architecture_next_part.gd")
var wb: Node
var library := Library.new()
var session: Node
var workflow: Node
var workflow_panel: Control
var detail_panel: Control
var status := Label.new()
var tabs := TabContainer.new()
var search := LineEdit.new()
var part_filter := OptionButton.new()
var modules := ItemList.new()
var module_ids: Array[String] = []
var module_view: Control
var inspect := TextEdit.new()
var module_summary := Label.new()
var module_semantics: Window
var palette_controls := HFlowContainer.new()
var palette_choices: Dictionary = {}
var source_connector := OptionButton.new()
var target_connector := OptionButton.new()
var snap_list := ItemList.new()
var snap_status := Label.new()
var _snap_inventory := {}
var _snap_candidates: Array = []
var _snap_request := {}
var module_guides := CheckBox.new()
var _thumbnail_cache: Dictionary = {}
var _thumbnail_queue: Array = []
var _thumbnail_epoch := 0
var _selected_content := ""
var _search_timer := Timer.new()
var module_name := LineEdit.new()
var module_tags := LineEdit.new()
var module_kind := OptionButton.new()
var transform := OptionButton.new()
var palette := LineEdit.new()
var seed: SpinBox
var keep: SpinBox
var columns: SpinBox
var rows: SpinBox
var gap: SpinBox
var flagship := OptionButton.new()
var area_fields: Array[SpinBox] = []
var origin_fields: Array[SpinBox] = []
var allow_turns := CheckBox.new()
var stage_list := ItemList.new()
var stage_editor := DocumentEditor.new()
var stage_advanced := CheckBox.new()
var stage_intent := TextEdit.new()
var stage_region: Array[SpinBox] = []
var stage_brief := Label.new()
var stage_parts := ItemList.new()
var result_tabs := TabContainer.new()
var prepare_local_button: Button
var workshop_revision_button: Button
var workshop_recovery_button: Button
var source_view: Control
var native_view: Control
var source_label := Label.new()
var native_label := Label.new()
var _last_source := ""
var _last_native := ""
var _last_view_state := ""
var _refresh_scheduled := false
var preview_view: Control
var preview_label := Label.new()
var example := OptionButton.new()
var reference_query := LineEdit.new()
var reference_text := TextEdit.new()
var evidence_text := TextEdit.new()
var _file := FileDialog.new()
var _action := ""
var _harvesting := false
var _epoch := 0
var _last_stage := ""
var _starter_controller: Node
var _building_starters := false
var art_proposal_mount: Node
var art_proposal_dialog: ConfirmationDialog
var _art_proposal_digest := ""
var workflow_mode := CreativeWorkflow.DEFAULT_MODE
var mode_selector := OptionButton.new()
var advanced_tools := CheckBox.new()
var workflow_heading := Label.new()
var workflow_next := Label.new()
var next_action_button: Button
var _next_action := ""
var _session_tools: Control
var _module_advanced: Control
var _stage_tools: Control
var _stage_details: Control
var _show_module_advanced := CheckBox.new()
var _show_stage_details := CheckBox.new()
var _snap_toggle := CheckBox.new()
var _snap_body: Control
var placement_canvas: Control
var placement_canvas_label := Label.new()
var placement_summary := Label.new()
var snap_detail := Label.new()
var _placement_region := Rect2i()
var _placement_source := ""
var _stage_list_identity := ""
var preview_button: Button
var approve_button: Button
var next_stage_button: Button
var place_button: Button
var snap_button: Button
var _construction_note := Label.new()
var recipe_selector := OptionButton.new()
var recipe_toggle := CheckBox.new()
var recipe_summary := Label.new()
var recipe_view: Control
var recipe_propose_button: Button
var recipe_fit_button: Button
var recipe_resize_button: Button
var recipe_add_button: Button
var next_parts := ItemList.new()
var next_parts_summary := Label.new()
var next_part_review_button: Button
var _next_part_result: Dictionary = {}
var _next_part_selection: Dictionary = {}
var _snap_target_preference: Dictionary = {}
var _rechecking_match:=false
var _history_review_revision:=-1

func _ready() -> void:
	title = "Architecture · native modules and staged construction"
	size = Vector2i(1160,780)
	min_size = Vector2i(840,580)
	transient = true
	exclusive = false
	close_requested.connect(_close)
	var dense := Theme.new()
	dense.default_font_size = 14
	theme = dense
	session = Session.new()
	session.wb = wb
	session.library = library
	add_child(session)
	session.changed.connect(_schedule_session_refresh)
	var workflow_path:="res://scripts/batch_lab/architecture_workflow.gd"
	if ResourceLoader.exists(workflow_path):
		workflow=load(workflow_path).new()
		add_child(workflow)
		workflow.bind_session(session)
		workflow.changed.connect(_schedule_session_refresh)
	_build()
	if FileAccess.file_exists(Library.DEFAULT_PATH):
		var restored: Dictionary = library.load_library()
		_note(str(restored.get("reason","Saved module library loaded.")))
	_refresh_modules()
	_refresh_session()
	_note("Choose a module or describe your intent. Opening Architecture admits no construction proposal or model request.")

func _row(parent: Node) -> HBoxContainer:
	var row := HBoxContainer.new()
	parent.add_child(row)
	return row

func _label(parent: Node, text: String) -> Label:
	var value := Label.new()
	value.text = text
	parent.add_child(value)
	return value

func _button(parent: Node, text: String, action: Callable, tip := "") -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tip
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _spin(parent: Node, name: String, min_value: float, max_value: float, value: float, step := 1.0) -> SpinBox:
	_label(parent,name)
	var field := SpinBox.new()
	field.min_value = min_value
	field.max_value = max_value
	field.step = step
	field.value = value
	field.custom_minimum_size.x = 72
	parent.add_child(field)
	return field

func _scroll_tab(name: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = name
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	return body

func _view_controls(parent: Node, view: Control) -> void:
	var controls := HFlowContainer.new()
	parent.add_child(controls)
	_button(controls,"Fit",view.fit,"Show the complete native extent.")
	_button(controls,"1:1",view.native_scale,"One material cell per view pixel. Pan to inspect a larger extent.")
	_label(controls,"Wheel: zoom · right/middle drag: pan")

func _build() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+side,8)
	add_child(margin)
	var body := VBoxContainer.new()
	margin.add_child(body)
	var top := HFlowContainer.new()
	body.add_child(top)
	_label(top,"Workflow")
	for mode: Dictionary in CreativeWorkflow.modes():
		mode_selector.add_item(str(mode.label))
		mode_selector.set_item_metadata(mode_selector.item_count-1,str(mode.id))
	mode_selector.select(CreativeWorkflow.MODE_IDS.find(workflow_mode))
	mode_selector.item_selected.connect(func(index: int) -> void: set_workflow_mode(str(mode_selector.get_item_metadata(index))))
	top.add_child(mode_selector)
	_button(top,"Undo native edit",func() -> void: _history(false),"Uses ordinary Workbench history. A completed result remains historical after Undo.")
	_button(top,"Redo native edit",func() -> void: _history(true))
	_button(top,"Stop / cancel",stop_all,"Stop this workflow. Native changes already acknowledged remain in Undo history.")
	advanced_tools.text="Advanced tools"
	advanced_tools.toggled.connect(_show_advanced_tools)
	top.add_child(advanced_tools)
	_session_tools=HFlowContainer.new()
	body.add_child(_session_tools)
	_button(_session_tools,"Save session…",func() -> void: _choose_file("save_session"))
	_button(_session_tools,"Open session…",func() -> void: _choose_file("open_session"))
	_button(_session_tools,"Download modules" if OS.has_feature("web") else "Save modules",save_modules)
	_button(_session_tools,"Build 8 starter parts",build_starter_parts,"Build and harvest actual native parts in private Batch Worlds.")
	_button(_session_tools,"Import module…",func() -> void: _choose_file("import_module"))
	_button(_session_tools,"Import library…",func() -> void: _choose_file("import_library"))
	_button(_session_tools,"Export module…",func() -> void: _choose_file("export_module"))
	_session_tools.hide()
	var progress := PanelContainer.new()
	body.add_child(progress)
	var progress_body := VBoxContainer.new()
	progress.add_child(progress_body)
	workflow_heading.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	workflow_heading.add_theme_font_size_override("font_size",16)
	progress_body.add_child(workflow_heading)
	workflow_next.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	progress_body.add_child(workflow_next)
	next_action_button=_button(progress_body,"Inspect + zero-write preview",_perform_next_action)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.max_lines_visible = 2
	status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	body.add_child(status)
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(tabs)
	_build_modules()
	_build_stages()
	_build_references()
	_build_workflow()
	var detail_body:=_scroll_tab("Detail jobs")
	detail_panel=DetailPanel.new(); detail_body.add_child(detail_panel)
	detail_panel.bind(session,workflow)
	detail_panel.review_requested.connect(func() -> void: _last_stage=""; _refresh_session(); tabs.current_tab=1)
	_file.access = FileDialog.ACCESS_FILESYSTEM
	_file.filters = PackedStringArray(["*.json ; Architecture and module documents"])
	_file.file_selected.connect(_file_selected)
	add_child(_file)
	set_workflow_mode(workflow_mode)

func _build_modules() -> void:
	var body := _scroll_tab("Modules")
	var introduction := _label(body,"Choose a part → set the allowed region and destination → propose → preview → approve → verify.")
	introduction.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var library_actions := HFlowContainer.new()
	body.add_child(library_actions)
	_button(library_actions,"Add curated templates",add_curated_templates,"Add the original forty source parts and two connected bearing parts. This writes no native cells.")
	_button(library_actions,"Multipart recipes",show_assembly_recipes,"Review a finite connected arrangement using the selected region and foundation anchor.")
	_button(library_actions,"Continue from native part",inspect_next_parts,"Inspect installed authored contacts and find fitting parts in the library. No construction is authorized.")
	_button(library_actions,"Clear search",func() -> void: search.clear(); part_filter.select(0); _refresh_modules())
	var find := _row(body)
	search.placeholder_text = "Search parts: foundation, pier, gallery…"
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.text_changed.connect(func(_text: String) -> void: _schedule_search())
	_search_timer.one_shot=true
	_search_timer.wait_time=0.12
	_search_timer.timeout.connect(_refresh_modules)
	add_child(_search_timer)
	find.add_child(search)
	part_filter.add_item("All parts")
	for part: String in Module.PART_TYPES: part_filter.add_item(part.replace("_"," "))
	part_filter.item_selected.connect(func(_index: int) -> void: _refresh_modules())
	find.add_child(part_filter)
	var split := HSplitContainer.new()
	split.custom_minimum_size.y = 190
	body.add_child(split)
	modules.custom_minimum_size.x = 250
	modules.fixed_icon_size = Vector2i(64,44)
	modules.icon_mode = ItemList.ICON_MODE_LEFT
	modules.add_theme_constant_override("v_separation",6)
	modules.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	modules.item_selected.connect(_select_module)
	split.add_child(modules)
	module_view = ModuleCanvas.new()
	module_view.custom_minimum_size = Vector2(250,190)
	module_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(module_view)
	_view_controls(body,module_view)
	module_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(module_summary)
	var region := HFlowContainer.new()
	body.add_child(region)
	_label(region,"Allowed World region")
	for spec: Array in [["X",0,2047,16],["Y",0,2047,16],["W",1,512,128],["H",1,512,128]]:
		area_fields.append(_spin(region,spec[0],spec[1],spec[2],spec[3]))
	_button(region,"Use selected stage region",use_stage_region,"Copy a reviewed stage's bounds into the placement controls. This does not authorize construction.")
	var place := HFlowContainer.new()
	body.add_child(place)
	_label(place,"Destination (World cells)")
	origin_fields.append(_spin(place,"X",0,2047,16))
	origin_fields.append(_spin(place,"Y",0,2047,16))
	for item: String in Module.TRANSFORMS: transform.add_item(item.replace("_"," "))
	place.add_child(transform)
	place_button=_button(place,"Propose placement",propose_placement,"Create a bounded proposal only. Native preview and approval follow separately.")
	placement_summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(placement_summary)
	for field: SpinBox in area_fields+origin_fields: field.value_changed.connect(func(_value: float) -> void: _placement_settings_changed())
	transform.item_selected.connect(func(_index: int) -> void: _placement_settings_changed())
	_build_recipe_tools(body)
	var canvas_toggle:=CheckBox.new()
	canvas_toggle.text="Choose destination on an inspected canvas"
	body.add_child(canvas_toggle)
	var canvas_body:=VBoxContainer.new()
	body.add_child(canvas_body)
	canvas_toggle.toggled.connect(func(value: bool) -> void: canvas_body.visible=value)
	canvas_body.hide()
	_button(canvas_body,"Inspect placement region",inspect_placement_region,"Read actual native materials in the allowed region, without writing cells.")
	placement_canvas_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	placement_canvas_label.text="Inspect the region, then click the canvas to set the top-left destination. Picking changes coordinates only."
	canvas_body.add_child(placement_canvas_label)
	placement_canvas=ModuleCanvas.new()
	placement_canvas.custom_minimum_size=Vector2(280,180)
	placement_canvas.local_cell_selected.connect(_pick_placement_cell)
	canvas_body.add_child(placement_canvas)
	_view_controls(canvas_body,placement_canvas)
	_snap_toggle.text="Connect to an installed part"
	body.add_child(_snap_toggle)
	_snap_body=VBoxContainer.new()
	body.add_child(_snap_body)
	_snap_toggle.toggled.connect(func(value: bool) -> void: _snap_body.visible=value)
	_build_snap(_snap_body)
	_snap_body.hide()
	_show_module_advanced.text="Module details, palette, repetition and harvesting"
	body.add_child(_show_module_advanced)
	_module_advanced=VBoxContainer.new()
	body.add_child(_module_advanced)
	_show_module_advanced.toggled.connect(func(value: bool) -> void: _module_advanced.visible=value)
	_module_advanced.hide()
	var guides := HFlowContainer.new()
	_module_advanced.add_child(guides)
	module_guides.text = "Show authored / inferred guides"
	module_guides.button_pressed = true
	module_guides.toggled.connect(func(value: bool) -> void: module_view.show_guides=value; module_view.queue_redraw())
	guides.add_child(module_guides)
	var legend:=_label(_module_advanced,"White anchor · green declared connector · purple inferred · blue clearance · red protected · gold variable. Declarations are not installed contacts.")
	legend.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_button(guides,"Edit module semantics…",edit_semantics,"Explicit metadata edits. Geometry and provenance remain read-only.")
	inspect.editable = false
	_module_advanced.add_child(inspect)
	inspect.hide()
	module_semantics = SemanticsEditor.new()
	module_semantics.library = library
	module_semantics.committed.connect(func(_id: String) -> void: _selected_content=""; _refresh_modules(); _result(library.save()))
	add_child(module_semantics)
	var name_row := HFlowContainer.new()
	_module_advanced.add_child(name_row)
	_label(name_row,"Name")
	module_name.text = "Native structural part"
	module_name.custom_minimum_size.x=180
	name_row.add_child(module_name)
	_label(name_row,"Tags")
	module_tags.placeholder_text = "industrial, support"
	module_tags.custom_minimum_size.x=160
	name_row.add_child(module_tags)
	for part: String in Module.PART_TYPES: module_kind.add_item(part.replace("_"," "))
	module_kind.select(Module.PART_TYPES.size()-1)
	name_row.add_child(module_kind)
	_button(name_row,"Rename / tag",annotate_module)
	var harvest := HFlowContainer.new()
	_module_advanced.add_child(harvest)
	_button(harvest,"Harvest native region",harvest_region,"Capture actual stored materials from the allowed World region.")
	_button(harvest,"Harvest selected Batch tile",harvest_selected_tile)
	allow_turns.text = "Allow grid mirror / quarter turns"
	harvest.add_child(allow_turns)
	var repeat := HFlowContainer.new()
	_module_advanced.add_child(repeat)
	columns = _spin(repeat,"Columns",1,8,1)
	rows = _spin(repeat,"Rows",1,8,1)
	gap = _spin(repeat,"Gap",0,128,8)
	for field: SpinBox in [columns,rows,gap]: field.value_changed.connect(func(_value: float) -> void: _placement_settings_changed())
	_label(_module_advanced,"Compatible material roles · Keep original retains exact material identities")
	_module_advanced.add_child(palette_controls)
	palette.text = "{}"
	palette.max_length = 8192
	_module_advanced.add_child(palette)
	palette.hide()
	var variant := HFlowContainer.new()
	_module_advanced.add_child(variant)
	seed = _spin(variant,"Seed",0,2147483647,37901)
	keep = _spin(variant,"Detail retained",0,1,1,0.05)

func set_workflow_mode(value: String) -> void:
	var profile:=CreativeWorkflow.profile(value)
	workflow_mode=str(profile.id)
	mode_selector.select(CreativeWorkflow.MODE_IDS.find(workflow_mode))
	mode_selector.tooltip_text=str(profile.description)
	if is_instance_valid(_module_advanced):
		_show_module_advanced.button_pressed=bool(profile.show_advanced)
		_show_stage_details.button_pressed=bool(profile.show_stage_details)
		stage_list.visible=workflow_mode!="rapid" or _show_stage_details.button_pressed
		evidence_text.visible=bool(profile.show_stage_details)
		advanced_tools.button_pressed=bool(profile.show_advanced)
		_show_advanced_tools(bool(profile.show_advanced))
	_refresh_workflow_strip()

func _show_advanced_tools(value: bool) -> void:
	if is_instance_valid(_session_tools): _session_tools.visible=value
	if is_instance_valid(_stage_tools): _stage_tools.visible=value
	# Existing tab indices and owned controllers remain stable. Only specialist
	# pages are folded; routine placement and intent planning always stay visible.
	if tabs.get_tab_count()>4:
		tabs.set_tab_hidden(2,not value)
		tabs.set_tab_hidden(4,not value)
		if not value and tabs.current_tab in [2,4]: tabs.current_tab=0

func use_stage_region() -> void:
	if session==null or session.stage().is_empty(): _note("Choose a construction stage first, or enter the allowed World region."); return
	var source: Array=session.stage().region
	for index: int in 4: area_fields[index].value=int(source[index])
	_note("Selected stage region copied. Preview and native approval are still required for any placement.")

func _placement_controls_changed() -> void:
	if not is_instance_valid(columns) or not is_instance_valid(rows): return
	# Recipe bounds are reviewed separately. Keep the ordinary part's actual
	# footprint available on its own action without presenting it as a recipe error.
	placement_summary.visible=not recipe_toggle.button_pressed
	var module:=_selected_module()
	if module.is_empty():
		placement_summary.text="Add curated templates and select a part. No native cells have changed."
		if is_instance_valid(place_button):
			place_button.disabled=true
			place_button.tooltip_text=placement_summary.text
		return
	var size: Vector2i=Module.transformed_size(Vector2i(module.extent[0],module.extent[1]),Module.TRANSFORMS[transform.selected])
	var footprint:=Rect2i(Vector2i(int(origin_fields[0].value),int(origin_fields[1].value)),Vector2i(int(columns.value)*(size.x+int(gap.value))-int(gap.value),int(rows.value)*(size.y+int(gap.value))-int(gap.value)))
	var fits:=_region().encloses(footprint)
	placement_summary.text="Single-part proposal footprint X%d Y%d · %d × %d cells · %d part(s) · %d declared clearance(s). %s" % [footprint.position.x,footprint.position.y,footprint.size.x,footprint.size.y,int(columns.value)*int(rows.value),module.clearances.size(),"Inside the selected region; native preview still checks materials and protection." if fits else "Outside the selected region. Move the destination or explicitly adjust the region before proposing."]
	if is_instance_valid(place_button):
		place_button.disabled=not fits or authoring_busy()
		place_button.tooltip_text=placement_summary.text
	if not _placement_source.is_empty() and _region()!=_placement_region:
		placement_canvas_label.text="Region controls changed. Inspect the new region before picking coordinates. The retained image is historical."

func _placement_settings_changed() -> void:
	_placement_controls_changed()
	_invalidate_snap_poses()
	_clear_next_parts("Placement controls changed. Inspect native targets and search again.")
	_update_assembly_recipe()

func inspect_placement_region() -> void:
	if authoring_busy(): _note("Wait for the current native action."); return
	var epoch:=_epoch
	var captured: Dictionary=await session.inspect_region(_region())
	if epoch!=_epoch: return
	if not _result(captured): return
	var inspected: Dictionary=session.inspection_view()
	if not inspected.get("ok",false) or inspected.get("stale",true): return
	_placement_region=Compiler.rect(inspected.region)
	_placement_source=str(inspected.source_sha256)
	placement_canvas.set_result(ImageTexture.create_from_image(Controller.material_image(inspected.cells,_placement_region.size)),_placement_region.size,inspected.cells,"Inspected native placement region; click changes destination only")
	placement_canvas.set_semantics({})
	placement_canvas.fit()
	placement_canvas_label.text="Inspected X%d Y%d · %d × %d cells. Click to choose the destination; no native construction occurs." % [_placement_region.position.x,_placement_region.position.y,_placement_region.size.x,_placement_region.size.y]

func _pick_placement_cell(cell: Vector2i) -> void:
	if authoring_busy(): _note("Wait for native acknowledgement before changing the destination."); return
	var inspected: Dictionary=session.inspection_view()
	if _placement_source.is_empty() or _placement_region!=_region() or not inspected.get("ok",false) or inspected.get("stale",true) or inspected.get("source_sha256")!=_placement_source:
		placement_canvas_label.text="The inspected canvas is stale. Inspect placement region again; no coordinates or native cells changed."
		return
	if not Rect2i(Vector2i.ZERO,_placement_region.size).has_point(cell): return
	var point:=_placement_region.position+cell
	origin_fields[0].value=point.x
	origin_fields[1].value=point.y
	placement_canvas_label.text="Destination selected: X%d Y%d (World cells). Propose placement, then review its zero-write preview." % [point.x,point.y]

func _actions() -> Node:
	return workflow if is_instance_valid(workflow) else session

func authoring_busy() -> bool:
	var owner := _actions()
	return _harvesting or _building_starters or _rechecking_match or (is_instance_valid(owner) and owner.busy())

func _build_workflow() -> void:
	var body:=_scroll_tab("Intent and tasks")
	workflow_panel=WorkflowPanel.new()
	body.add_child(workflow_panel)
	workflow_panel.bind(workflow)
	workflow_panel.review_stage.connect(func(_index: int) -> void:
		_last_stage=""; _refresh_session(); tabs.current_tab=1)
	workflow_panel.save_history_requested.connect(func() -> void: _choose_file("save_decisions"))
	workflow_panel.open_history_requested.connect(func() -> void: _choose_file("open_decisions"))
	workflow_panel.art_configuration_requested.connect(func() -> void: wb.open_art_batches())
	workflow_panel.art_proposal_requested.connect(prepare_art_proposal)

func prepare_art_proposal() -> Dictionary:
	if not is_instance_valid(workflow) or not is_instance_valid(wb):
		return {"ok":false,"reason":"The ordinary Workbench is unavailable."}
	if not is_instance_valid(art_proposal_mount):
		art_proposal_mount = preload("res://scripts/batch_lab/art_architecture_mount.gd").new()
		add_child(art_proposal_mount)
		art_proposal_mount.bind(self)
		art_proposal_mount.changed.connect(_art_proposal_changed)
	var answer: Dictionary = await art_proposal_mount.prepare()
	if answer.get("ok",false): _show_art_proposal_disclosure()
	_note(str(answer.get("reason","Proposal preparation refused.")))
	return answer

func _show_art_proposal_disclosure() -> void:
	var disclosed: Dictionary = art_proposal_mount.disclosure()
	if disclosed.is_empty(): return
	if is_instance_valid(art_proposal_dialog): art_proposal_dialog.queue_free()
	art_proposal_dialog = ConfirmationDialog.new()
	art_proposal_dialog.title = "Review Architecture request before sending"
	art_proposal_dialog.ok_button_text = "Send this proposal request"
	art_proposal_dialog.cancel_button_text = "Cancel request"
	art_proposal_dialog.min_size = Vector2i(640,420)
	add_child(art_proposal_dialog)
	var body := VBoxContainer.new()
	art_proposal_dialog.add_child(body)
	var destination := Label.new()
	destination.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	destination.custom_minimum_size.x = 600
	destination.text = "%s · %s\n%s\nUp to %d output tokens · %.0f seconds · %s\n%s\nSend authorizes one provider request. Construction still requires a separate preview and approval for each stage." % [
		disclosed.provider,disclosed.model,disclosed.endpoint,disclosed.tokens,disclosed.seconds,disclosed.endpoint_category,disclosed.scope]
	body.add_child(destination)
	var text := TextEdit.new()
	text.editable = false
	text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	text.custom_minimum_size = Vector2(600,260)
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text.text = "Provider instructions:\n"+str(disclosed.instructions)+"\n\nAdmitted Architecture request (reference data):\n"+str(disclosed.request_text)
	body.add_child(text)
	_art_proposal_digest = str(disclosed.digest)
	art_proposal_dialog.confirmed.connect(send_art_proposal)
	art_proposal_dialog.canceled.connect(func() -> void: art_proposal_mount.cancel("Unsent Architecture request cancelled"))
	art_proposal_dialog.popup_centered_clamped(Vector2i(800,600),0.90)

func send_art_proposal() -> Dictionary:
	if not is_instance_valid(art_proposal_mount): return {"ok":false,"reason":"Prepare a proposal request first."}
	var answer: Dictionary = art_proposal_mount.send_disclosed(_art_proposal_digest)
	if is_instance_valid(art_proposal_dialog): art_proposal_dialog.hide()
	_note(str(answer.get("reason","Proposal request refused.")))
	return answer

func _art_proposal_changed(message: String) -> void:
	_note(message)
	if is_instance_valid(art_proposal_dialog) and art_proposal_mount.disclosure().is_empty():
		art_proposal_dialog.hide()

func _build_snap(parent: Node) -> void:
	var intro:=_label(parent,"Connect a declared source face to a freshly inspected installed face. A template declaration alone is not a native target.")
	intro.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var source_row:=HFlowContainer.new()
	parent.add_child(source_row)
	_label(source_row,"Source connector")
	source_connector.custom_minimum_size.x=270
	source_connector.item_selected.connect(func(index: int) -> void:
		module_view.selected_connector=str(source_connector.get_item_metadata(index))
		module_view.queue_redraw()
		_invalidate_snap_poses()
		_describe_snap_target())
	source_row.add_child(source_connector)
	var row:=HFlowContainer.new()
	parent.add_child(row)
	_button(row,"Inspect native target connectors",inspect_snap_targets)
	row.add_child(target_connector)
	target_connector.custom_minimum_size.x=260
	target_connector.item_selected.connect(func(_index: int) -> void: _invalidate_snap_poses(); _clear_next_parts("Library suggestions cleared for this target. Find compatible library parts to refresh them."); _describe_snap_target())
	_button(row,"Find bounded snap poses",find_snap_poses)
	var recommendations:=VBoxContainer.new()
	parent.add_child(recommendations)
	var match_actions:=HFlowContainer.new()
	recommendations.add_child(match_actions)
	_button(match_actions,"Find compatible library parts",find_next_parts,"Finite search against the inspected target; preview and native approval remain separate.")
	_button(match_actions,"Review allowed region",func() -> void: await _reveal_module_control(area_fields[0]),"Review X/Y/W/H before explicitly changing the inspected scope. This button changes no region values.")
	next_parts_summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	next_parts_summary.text="Inspect a native target, then find compatible library parts. Template declarations alone are not installed contacts."
	recommendations.add_child(next_parts_summary)
	next_parts.custom_minimum_size.y=108
	next_parts.item_selected.connect(_describe_next_part)
	recommendations.add_child(next_parts)
	next_part_review_button=_button(recommendations,"Review selected library match",review_next_part_match)
	next_part_review_button.disabled=true
	next_parts.hide()
	next_part_review_button.hide()
	snap_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(snap_status)
	snap_status.text="Place and verify a foundation first, then inspect native target connectors in the allowed region."
	snap_list.custom_minimum_size.y=92
	snap_list.item_selected.connect(_describe_snap_candidate)
	parent.add_child(snap_list)
	snap_detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(snap_detail)
	snap_button=_button(parent,"Propose selected snapped placement",propose_snap,"Create one pinned stage. Preview and native construction approval remain separate.")
	snap_button.disabled=true

func _invalidate_snap_poses() -> void:
	_snap_candidates.clear(); _snap_request.clear(); snap_list.clear()
	if is_instance_valid(snap_button): snap_button.disabled=true
	snap_detail.text="No current pose selected. Find bounded snap poses after selecting the source and target connectors."

func _describe_snap_target() -> void:
	if target_connector.selected<0 or target_connector.selected>=_snap_inventory.get("targets",[]).size(): return
	var target: Dictionary=_snap_inventory.targets[target_connector.selected]
	_snap_target_preference={"instance":target.module_instance,"connector":target.id}
	var source: Dictionary={}
	for connector: Dictionary in _selected_module().get("attachments",[]):
		if source_connector.selected>=0 and connector.id==source_connector.get_item_metadata(source_connector.selected): source=connector; break
	var shared: Array=[]
	for tag: String in source.get("compatibility",[]):
		if tag in target.get("compatibility",[]): shared.append(tag)
	snap_status.text="Inspected target %s · %s · World %s → %s
%s. Pose search still checks facing, full contact, footprint, clearance and reservations." % [target.get("id",""),target.get("role","declared contact"),str(target.get("point",[])),str(target.get("end",target.get("point",[]))),"Matching declared tags: "+", ".join(shared) if not shared.is_empty() else "No matching declared tags: choose another face or compatible part"]

func _describe_snap_candidate(index: int) -> void:
	if index<0 or index>=_snap_candidates.size(): return
	var candidate: Dictionary=_snap_candidates[index]
	var module:=_selected_module()
	var pose: Dictionary=candidate.placement
	var extent: Vector2i=Module.transformed_size(Vector2i(module.extent[0],module.extent[1]),str(pose.transform))
	snap_detail.text="Selected pose: %s · World %s · footprint %d × %d · %d contact cells
%d declared clearance(s) checked by search. Proposal only; inspect the fresh native preview before approval." % [pose.transform,str(pose.origin),extent.x,extent.y,candidate.contact.cell_count,module.clearances.size()]
	if is_instance_valid(snap_button): snap_button.disabled=authoring_busy()

func inspect_snap_targets() -> bool:
	if _harvesting or _building_starters or _actions().busy(): _note("Wait for the current native action."); return false
	var epoch:=_epoch
	var selection_before: Dictionary=_match_review_inputs()
	var captured: Dictionary=await session.inspect_region(_region())
	if epoch!=_epoch: return false
	if _match_review_inputs()!=selection_before:
		snap_status.text="Native inspection finished for earlier choices. Your newer workspace, target and placement controls have been kept; inspect again when ready."
		_clear_next_parts(snap_status.text)
		_note(snap_status.text)
		return false
	if not _result(captured): return false
	var previous_target:=_snap_target_preference.duplicate()
	_snap_inventory=session.connection_targets()
	_clear_next_parts("Native targets refreshed. Choose a target and find compatible library parts.")
	target_connector.clear(); snap_list.clear(); _snap_candidates.clear(); _snap_request.clear()
	for target: Dictionary in _snap_inventory.get("targets",[]):
		target_connector.add_item("%s · %s · %s" % [target.id,", ".join(target.get("compatibility",[])),str(target.point)])
	for index: int in _snap_inventory.get("targets",[]).size():
		var target: Dictionary=_snap_inventory.targets[index]
		if target.module_instance==previous_target.get("instance","") and target.id==previous_target.get("connector",""):
			target_connector.select(index)
			break
	target_connector.disabled=target_connector.item_count==0
	snap_status.text="%d contact descriptor(s) rechecked against the current native snapshot. This verifies contact material cells, not the whole part or physical support. %d omitted revision(s)." % [target_connector.item_count,_snap_inventory.get("omissions",[]).size()]
	if target_connector.item_count>0: _describe_snap_target()
	_refresh_result_views(true)
	return true

func find_snap_poses() -> void:
	_invalidate_snap_poses()
	var module:=_selected_module()
	if module.is_empty() or source_connector.item_count==0 or str(source_connector.get_item_metadata(source_connector.selected)).is_empty(): snap_status.text="Select a version 2 source module and declared connector."; return
	if target_connector.selected<0 or target_connector.selected>=_snap_inventory.get("targets",[]).size(): snap_status.text="Inspect and select a native target connector first."; return
	var inspected: Dictionary=session.inspection_view()
	var inventory: Dictionary=session.connection_targets()
	if not inspected.get("ok",false) or inspected.get("stale",true) or not inventory.get("ok",false) or Compiler.rect(inspected.region)!=_region():
		snap_status.text="The selected native inspection is stale or belongs to another region. Inspect target connectors again."; return
	var target: Dictionary=_snap_inventory.targets[target_connector.selected]
	var still_present:=false
	for current: Dictionary in inventory.targets:
		if current.module_instance==target.module_instance and current.id==target.id and current==target: still_present=true; break
	if not still_present: snap_status.text="Target contact identity changed. Inspect again."; return
	var palette_value: Variant=JSON.parse_string(palette.text)
	if not palette_value is Dictionary: snap_status.text="Role palette is invalid."; return
	var references: Dictionary={}
	for current: Dictionary in inventory.targets: references[Module.json_bytes([current.module_instance,current.id]).get_string_from_utf8()]=true
	var bindings: Array=[]
	for contact: Dictionary in inventory.get("reserved_contacts",[]):
		var a:=Module.json_bytes([contact.a.instance,contact.a.connector]).get_string_from_utf8()
		var b:=Module.json_bytes([contact.b.instance,contact.b.connector]).get_string_from_utf8()
		if references.has(a) and references.has(b): bindings.append({"a":contact.a.duplicate(),"b":contact.b.duplicate()})
	var instance:="ui-snap-"+str(Time.get_ticks_usec())
	var controls:={"region":inspected.region,"projected_cells":inspected.cells,"protected":[],"clearances":[],
		"allowed_materials":Setup.MATERIALS.duplicate(),"max_cells":262144,"transforms":module.allowed_transforms.duplicate(),
		"source_instance":instance,"existing_connectors":inventory.targets,"bindings":bindings,
		"reserved_contacts":inventory.get("reserved_contacts",[]),"preferred_origin":[int(origin_fields[0].value),int(origin_fields[1].value)],
		"limit":24,"search_budget":256,"palette":palette_value,"variation":{"seed":int(seed.value),"keep_fraction":keep.value}}
	var answer:=Connections.snap_candidates(module,str(source_connector.get_item_metadata(source_connector.selected)),target,controls)
	for candidate: Dictionary in answer.get("candidates",[]):
		var placement: Dictionary=candidate.placement
		# The shared finite solver includes all retained native reservations,
		# including partners outside this inspection. Stage compilation repeats it.
		_snap_candidates.append(candidate)
		snap_list.add_item("%s at %s · %d contact cells · %s ↔ %s" % [placement.transform,str(placement.origin),candidate.contact.cell_count,str(candidate.contact.a_span),str(candidate.contact.b_span)])
	_snap_request={"module_id":module.id,"module_sha256":module.content_sha256,"instance_id":instance,"source_sha256":inspected.source_sha256,
		"generation":inspected.generation,"region":inspected.region.duplicate(),"palette":palette_value.duplicate(),"variation":controls.variation.duplicate()}
	if not _snap_candidates.is_empty(): snap_list.select(0); _describe_snap_candidate(0)
	snap_status.text="%d zero-write pose proposal(s) · %d considered%s. Contact spans are exact grid declarations; native preview still checks permissions, protected geometry and current capacity." % [_snap_candidates.size(),answer.get("considered",0)," · finite search exhausted" if answer.get("truncated",false) else ""]
	if _snap_candidates.is_empty(): snap_status.text+="\n"+"; ".join(answer.get("reasons",[]))

func propose_snap() -> void:
	if _actions().busy() or _harvesting: _note("Wait for the current native action."); return
	var selection:=snap_list.get_selected_items()
	if selection.is_empty() or selection[0]>=_snap_candidates.size(): _note("Find and select a bounded snap pose first."); return
	var module:=_selected_module()
	var inspected: Dictionary=session.inspection_view()
	if module.get("content_sha256")!=_snap_request.get("module_sha256") or not inspected.get("ok",false) or inspected.get("stale",true) or inspected.source_sha256!=_snap_request.source_sha256:
		_note("Source module or native inspection changed. Find fresh snap poses."); return
	var candidate: Dictionary=_snap_candidates[selection[0]]
	if target_connector.selected<0 or target_connector.selected>=_snap_inventory.get("targets",[]).size():
		_note("Select and inspect the intended native target again."); return
	var target: Dictionary=_snap_inventory.targets[target_connector.selected]
	if str(target.module_instance)!=str(candidate.target.instance) or str(target.id)!=str(candidate.target.connector):
		_note("Target selection changed. Find fresh snap poses before proposing."); return
	var current_palette: Variant=JSON.parse_string(palette.text)
	if not current_palette is Dictionary or Module.json_bytes(current_palette)!=Module.json_bytes(_snap_request.palette) or \
		Module.json_bytes({"seed":int(seed.value),"keep_fraction":keep.value})!=Module.json_bytes(_snap_request.variation) or _region()!=Compiler.rect(_snap_request.region) or \
		str(source_connector.get_item_metadata(source_connector.selected))!=str(candidate.source_connector.connector):
		_note("Connector, region or variation controls changed. Find fresh snap poses for these values."); return
	var stage:=Compiler.stage_defaults("snap-"+str(Time.get_ticks_usec()),Compiler.rect(_snap_request.region))
	stage.intent="Connect "+module.name+" to a native inspected authored contact."
	stage.modules=[{"module_id":module.id,"module_sha256":module.content_sha256,"instance_id":_snap_request.instance_id,"placement":candidate.placement.duplicate(true)}]
	stage["module_bindings"]=[{"a":candidate.source_connector.duplicate(),"b":candidate.target.duplicate()}]
	var plan:={"format":Compiler.FORMAT,"id":"snap-plan-"+str(Time.get_ticks_usec()),"intent":stage.intent,"stages":[stage]}
	if _result(_actions().load_plan(Module.canonical(plan))):
		_last_stage=""; _refresh_session(); tabs.current_tab=1
		_note("Snapped placement proposed. Inspect + preview, then explicitly approve this exact native stage.")

func show_assembly_recipes() -> void:
	tabs.current_tab=0
	recipe_toggle.button_pressed=true
	await get_tree().process_frame
	var scroll:=recipe_toggle.get_parent().get_parent() as ScrollContainer
	if scroll!=null: scroll.scroll_vertical=roundi(recipe_toggle.position.y)

func _build_recipe_tools(parent: Node) -> void:
	recipe_toggle.text="Multipart assembly recipes"
	parent.add_child(recipe_toggle)
	var body:=VBoxContainer.new()
	parent.add_child(body)
	recipe_toggle.toggled.connect(func(value: bool) -> void:
		body.visible=value
		_placement_controls_changed()
		if value: _update_assembly_recipe())
	var row:=HFlowContainer.new()
	body.add_child(row)
	for descriptor: Dictionary in AssemblyRecipes.descriptions():
		recipe_selector.add_item(descriptor.name)
		recipe_selector.set_item_metadata(recipe_selector.item_count-1,descriptor.id)
	recipe_selector.item_selected.connect(func(_index: int) -> void: _update_assembly_recipe())
	row.add_child(recipe_selector)
	recipe_propose_button=_button(row,"Propose assembly stages",propose_assembly_recipe)
	var fitting:=HFlowContainer.new()
	body.add_child(fitting)
	recipe_fit_button=_button(fitting,"Fit anchor inside selected region",fit_assembly_anchor,"Move only the foundation anchor to center the complete declared recipe inside the current allowed region. This does not inspect or authorize construction.")
	recipe_resize_button=_button(fitting,"Resize selected region explicitly",resize_assembly_region)
	recipe_add_button=_button(fitting,"Add curated templates",add_curated_templates,"Add the required source parts to this library. No World cells change.")
	var anchor_help:=_label(body,"Destination X/Y is the western foundation anchor. Recipes use their pinned identity poses and materials; single-part repetition and variation controls do not change them.")
	anchor_help.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	recipe_summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(recipe_summary)
	recipe_view=View.new()
	recipe_view.custom_minimum_size=Vector2(300,180)
	body.add_child(recipe_view)
	var diagram_label:=Label.new()
	diagram_label.text="DECLARED ARRANGEMENT · not native preview"
	diagram_label.position=Vector2(8,6)
	diagram_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	diagram_label.add_theme_color_override("font_color",Color("ffe0a0"))
	diagram_label.add_theme_color_override("font_outline_color",Color("101622"))
	diagram_label.add_theme_constant_override("outline_size",4)
	recipe_view.add_child(diagram_label)
	_view_controls(body,recipe_view)
	body.hide()
	_update_assembly_recipe()

func _recipe_candidate(nonce := "review") -> Dictionary:
	if recipe_selector.item_count==0 or origin_fields.size()<2: return {"ok":false,"reason":"Choose an assembly recipe."}
	return AssemblyRecipes.plan(str(recipe_selector.get_item_metadata(recipe_selector.selected)),library,
		Vector2i(int(origin_fields[0].value),int(origin_fields[1].value)),_region(),nonce)

func fit_assembly_anchor() -> void:
	if authoring_busy(): _note("Wait for native acknowledgement before changing the recipe destination."); return
	var fitting:=AssemblyRecipes.placement_in_region(str(recipe_selector.get_item_metadata(recipe_selector.selected)),_region())
	if not _result(fitting): return
	origin_fields[0].value=fitting.anchor[0]
	origin_fields[1].value=fitting.anchor[1]
	_update_assembly_recipe()
	_note("Foundation anchor fitted inside the unchanged selected region. This is declared geometry only; propose, inspect and approve native stages separately.")

func resize_assembly_region() -> void:
	if authoring_busy(): _note("Wait for native acknowledgement before changing the selected region."); return
	var fitting:=AssemblyRecipes.placement_in_region(str(recipe_selector.get_item_metadata(recipe_selector.selected)),_region())
	if fitting.get("ok",false): fit_assembly_anchor(); return
	if not fitting.has("needed_size"): _result(fitting); return
	area_fields[2].value=fitting.needed_size[0]
	area_fields[3].value=fitting.needed_size[1]
	fit_assembly_anchor()
	_note("Selected region resized by your explicit action. Review its bounds and the fitted recipe; no native inspection, grant or construction has occurred.")

func _update_assembly_recipe() -> void:
	if not is_instance_valid(recipe_view) or not is_instance_valid(recipe_propose_button): return
	var descriptor: Dictionary=AssemblyRecipes.descriptions()[recipe_selector.selected]
	var fitting:=AssemblyRecipes.placement_in_region(str(descriptor.id),_region())
	recipe_fit_button.disabled=not fitting.get("ok",false) or authoring_busy()
	recipe_resize_button.visible=not fitting.get("ok",false) and fitting.has("needed_size")
	recipe_resize_button.disabled=authoring_busy()
	if recipe_resize_button.visible:
		recipe_resize_button.text="Set region to W%d × H%d" % [fitting.needed_size[0],fitting.needed_size[1]]
		recipe_resize_button.tooltip_text="Explicitly resize the selected region at X%d Y%d from W%d H%d to W%d H%d, then fit the anchor. No native authority or writes are granted." % [_region().position.x,_region().position.y,_region().size.x,_region().size.y,fitting.needed_size[0],fitting.needed_size[1]]
	recipe_add_button.visible=false
	for identity: String in descriptor.module_ids:
		if library.get_module(identity).is_empty(): recipe_add_button.visible=true; break
	recipe_add_button.disabled=authoring_busy()
	var candidate:=_recipe_candidate()
	recipe_propose_button.disabled=true
	if not candidate.get("ok",false):
		recipe_summary.text=str(candidate.get("reason","Assembly recipe unavailable."))+"\n"+("Fit the foundation anchor inside the selected region; its bounds remain unchanged." if fitting.get("ok",false) else str(fitting.get("reason","Review the selected region.")))
		recipe_view.set_result(null,Vector2i.ONE,PackedByteArray(),"No valid declared arrangement")
		return
	var layout:=AssemblyRecipes.declared_layout(candidate.plan,library)
	if not layout.get("ok",false):
		recipe_summary.text=str(layout.get("reason","Declared arrangement refused."))
		recipe_view.set_result(null,Vector2i.ONE,PackedByteArray(),"No valid declared arrangement")
		return
	var bounds:=Compiler.rect(layout.region)
	recipe_view.set_result(ImageTexture.create_from_image(Controller.material_image(layout.cells,bounds.size)),bounds.size,layout.cells,"Declared arrangement only; not native preview")
	recipe_view.fit()
	recipe_summary.text="%s\nDECLARED ARRANGEMENT · %d stages · %d occupied cells · %d planned contacts · maximum %d native cell checks.\nWorld footprint X%d Y%d W%d H%d. Existing material and protection are not inspected here. Preview and approve every native stage separately." % [candidate.plan.intent,candidate.stage_count,layout.occupied_cells,layout.declared_contacts.size(),candidate.maximum_checked_cells,bounds.position.x,bounds.position.y,bounds.size.x,bounds.size.y]
	recipe_propose_button.disabled=authoring_busy()

func propose_assembly_recipe() -> void:
	if authoring_busy(): _note("Wait for native acknowledgement before proposing an assembly."); return
	var candidate:=_recipe_candidate("r"+str(Time.get_ticks_usec()))
	if not _result(candidate): return
	var layout:=AssemblyRecipes.declared_layout(candidate.plan,library)
	if not _result(layout): return
	if _result(_actions().load_plan(candidate.plan)):
		_last_stage=""
		tabs.current_tab=1
		_refresh_session()
		_note("Assembly proposed: %d ordered stages. The arrangement is declared geometry; inspect and approve each stage against actual native material." % candidate.stage_count)

func _clear_next_parts(reason := "Inspect native targets again before choosing a match.") -> void:
	var selected:=next_parts.get_selected_items()
	if not selected.is_empty() and selected[0]<_next_part_result.get("matches",[]).size():
		var item: Dictionary=_next_part_result.matches[selected[0]]
		_next_part_selection={"module_id":item.module_id,"source_connector":item.source_connector,"target":item.target.duplicate(true),
			"origin":item.candidate.placement.origin.duplicate(),"transform":item.candidate.placement.transform}
	_next_part_result.clear()
	next_parts.clear()
	next_parts.hide()
	if is_instance_valid(next_part_review_button):
		next_part_review_button.disabled=true
		next_part_review_button.hide()
	next_parts_summary.text=reason

func inspect_next_parts() -> void:
	if authoring_busy(): _note("Wait for the current native action before inspecting possible next parts."); return
	tabs.current_tab=0
	_snap_toggle.button_pressed=true
	var previous_target:=_snap_target_preference.duplicate()
	var inspected_ok: bool=await inspect_snap_targets()
	if not inspected_ok or not _snap_inventory.get("ok",false): return
	var preferred:=-1
	for index: int in _snap_inventory.get("targets",[]).size():
		var target: Dictionary=_snap_inventory.targets[index]
		if target.module_instance==previous_target.get("instance","") and target.id==previous_target.get("connector","") and NextPart.is_target_available(target,_snap_inventory):
			preferred=index
			break
	if preferred<0: preferred=NextPart.suggested_target_index(_snap_inventory)
	if preferred<0:
		_clear_next_parts("No available inspected authored face. Place and verify a foundation first, or inspect another region.")
		return
	target_connector.select(preferred)
	_describe_snap_target()
	await find_next_parts()

func find_next_parts() -> void:
	if authoring_busy(): _note("Wait for the current native action."); return
	_clear_next_parts("Checking a finite set of library parts against the selected native target…")
	var epoch:=_epoch
	await get_tree().process_frame
	if epoch!=_epoch: return
	var inspected: Dictionary=session.inspection_view()
	var inventory: Dictionary=session.connection_targets()
	if not inspected.get("ok",false) or inspected.get("stale",true) or Compiler.rect(inspected.get("region"))!=_region() \
		or not inventory.get("ok",false) or target_connector.selected<0 or target_connector.selected>=_snap_inventory.get("targets",[]).size():
		_clear_next_parts("Inspect native target connectors in the selected region before searching.")
		return
	var target: Dictionary=_snap_inventory.targets[target_connector.selected]
	var answer:=NextPart.find(library,inventory,inspected,target,Vector2i(int(origin_fields[0].value),int(origin_fields[1].value)))
	if not answer.get("ok",false): _clear_next_parts(str(answer.get("reason","Native match search refused."))); return
	_next_part_result=answer
	for match_value: Dictionary in answer.matches:
		var candidate: Dictionary=match_value.candidate
		next_parts.add_item("%s · %s → %s · %s at %s · %d contact cells" % [match_value.name,match_value.source_connector,target.id,candidate.placement.transform,str(candidate.placement.origin),candidate.contact.cell_count])
	next_parts_summary.text="%d UNAPPROVED fitting suggestion(s) · %d searches · %d scanned cells%s. Choose a match to inspect its source, target and pose. Native stage preview still checks permissions and protection." % [answer.matches.size(),answer.attempts,answer.scan_cells," · finite search limit reached" if answer.truncated else ""]
	if answer.matches.is_empty():
		if not answer.reasons.is_empty(): next_parts_summary.text+="\n"+"; ".join(answer.reasons)
		next_parts_summary.text+="\nNo fitting declared partner was found within these controls. Review the allowed region, choose another native target or select an explicit part; changed region bounds require fresh inspection."
		if answer.truncated: next_parts_summary.text+=" A smaller inspection region or explicit part search can help stay within the finite search budget."
	else:
		next_parts.show()
		next_part_review_button.show()
		var restored:=0
		for index: int in answer.matches.size():
			var item: Dictionary=answer.matches[index]
			if item.module_id==_next_part_selection.get("module_id","") and item.source_connector==_next_part_selection.get("source_connector","") \
				and item.target==_next_part_selection.get("target",{}) and item.candidate.placement.origin==_next_part_selection.get("origin",[]) \
				and item.candidate.placement.transform==_next_part_selection.get("transform",""):
				restored=index
				break
		next_parts.select(restored)
		_describe_next_part(restored)
	await _reveal_module_control(next_parts if not answer.matches.is_empty() else next_parts_summary)

func _reveal_module_control(control: Control) -> void:
	await get_tree().process_frame
	if not control.is_visible_in_tree(): return
	var node: Node=control.get_parent()
	while node!=null and not node is ScrollContainer: node=node.get_parent()
	if node is ScrollContainer: node.ensure_control_visible(control)

func _describe_next_part(index: int) -> void:
	if index<0 or index>=_next_part_result.get("matches",[]).size(): return
	next_part_review_button.disabled=authoring_busy()
	var match_value: Dictionary=_next_part_result.matches[index]
	_next_part_selection={"module_id":match_value.module_id,"source_connector":match_value.source_connector,"target":match_value.target.duplicate(true),
		"origin":match_value.candidate.placement.origin.duplicate(),"transform":match_value.candidate.placement.transform}
	next_part_review_button.tooltip_text="%d declared clearances were checked for this fitting suggestion. Review prepares the existing snap controls; no construction occurs." % int(match_value.clearance_count)

func _match_review_inputs() -> Dictionary:
	var source: String=str(source_connector.get_item_metadata(source_connector.selected)) if source_connector.selected>=0 else ""
	var target: Dictionary={}
	if target_connector.selected>=0 and target_connector.selected<_snap_inventory.get("targets",[]).size():
		var descriptor: Dictionary=_snap_inventory.targets[target_connector.selected]
		target={"instance":descriptor.module_instance,"connector":descriptor.id}
	var selected_candidates: Array=[]
	for index: int in snap_list.get_selected_items():
		var candidate: Dictionary={}
		if index>=0 and index<_snap_candidates.size(): candidate=_snap_candidates[index].duplicate(true)
		selected_candidates.append({"index":index,"candidate":candidate})
	return {"workspace_tab":tabs.current_tab,"module_sha256":_selected_content,"query":search.text,"filter":part_filter.selected,"source":source,"target":target,"selected_candidates":selected_candidates,
		"region":Compiler.rect_array(_region()),"origin":[origin_fields[0].value,origin_fields[1].value],"transform":transform.selected,
		"palette":palette.text,"variation":[seed.value,keep.value],"repeat":[columns.value,rows.value,gap.value]}

func review_next_part_match() -> void:
	if authoring_busy(): _note("Wait for native acknowledgement."); return
	var selected:=next_parts.get_selected_items()
	if selected.is_empty() or selected[0]>=_next_part_result.get("matches",[]).size(): _note("Select a fitting library match first."); return
	var match_value: Dictionary=_next_part_result.matches[selected[0]].duplicate(true)
	var expected: Dictionary=_next_part_result.duplicate(true)
	var selection_before:=_match_review_inputs()
	var epoch:=_epoch
	# A cheap observation fence cannot see every native edit path. This explicit
	# Review action reads the actual region again before preparing snap controls.
	_rechecking_match=true
	next_part_review_button.disabled=true
	next_parts_summary.text="Rechecking the selected match against actual native material… The earlier proposal is retained; no new construction is admitted."
	_refresh_workflow_strip()
	var inspected: Dictionary=await session.inspect_region(_region())
	_rechecking_match=false
	_refresh_workflow_strip()
	if epoch!=_epoch: return
	if _match_review_inputs()!=selection_before:
		_clear_next_parts("Your workspace, library, target or placement choices changed during inspection. They have been kept; search and review the current choices when ready.")
		return
	var current:=next_parts.get_selected_items()
	if _next_part_result.is_empty() or current.is_empty() or current[0]!=selected[0]:
		if not current.is_empty(): _describe_next_part(current[0])
		next_parts_summary.text="The region or selected match changed during inspection. Search and review the current selection again."
		_note(next_parts_summary.text)
		return
	if not inspected.get("ok",false) or inspected.get("stale",true) or inspected.source_sha256!=expected.source_sha256 \
		or int(inspected.generation)!=int(expected.generation) or _region()!=Compiler.rect(expected.region) \
		or library.get_module(match_value.module_id).get("content_sha256")!=match_value.module_sha256:
		_clear_next_parts("Source, region or library content changed. Inspect native targets and search again.")
		return
	_describe_next_part(current[0])
	next_parts_summary.text="Actual native source rechecked. This fitting suggestion remains unapproved; review the snap controls and propose it explicitly."
	search.text=str(match_value.module_id)
	part_filter.select(0)
	_refresh_modules()
	if _selected_module().get("content_sha256")!=match_value.module_sha256: _clear_next_parts("Selected library part changed."); return
	for index: int in source_connector.item_count:
		if source_connector.get_item_metadata(index)==match_value.source_connector:
			source_connector.select(index)
			module_view.selected_connector=str(match_value.source_connector)
			module_view.queue_redraw()
	var found_target:=false
	for index: int in _snap_inventory.get("targets",[]).size():
		var target: Dictionary=_snap_inventory.targets[index]
		if str(target.module_instance)==str(match_value.target.instance) and str(target.id)==str(match_value.target.connector):
			target_connector.select(index)
			found_target=true
			break
	if not found_target: _clear_next_parts("The selected native target is no longer available. Inspect again."); return
	_snap_toggle.button_pressed=true
	find_snap_poses()
	var chosen:=-1
	for index: int in _snap_candidates.size():
		if _snap_candidates[index].placement.origin==match_value.candidate.placement.origin and _snap_candidates[index].placement.transform==match_value.candidate.placement.transform:
			chosen=index
			break
	if chosen<0: _note("The suggested pose no longer fits current controls. Inspect the search reason and choose a fresh match."); return
	snap_list.select(chosen)
	_describe_snap_candidate(chosen)
	_describe_snap_target()
	_note("Matching source, inspected target and pose are ready. Propose selected snapped placement, then inspect and approve its native stage.")
	await _reveal_module_control(snap_button)

func _build_stages() -> void:
	var body := VBoxContainer.new()
	body.name = "Construction"
	tabs.add_child(body)
	_construction_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_construction_note)
	_stage_tools=VBoxContainer.new()
	body.add_child(_stage_tools)
	var top := _row(_stage_tools)
	for family: String in Examples.families(): example.add_item(family)
	for family: String in ModuleCompositions.families(): example.add_item(family)
	example.tooltip_text = "Six typed side elevations and three compositions of harvested starter parts. Build the starter library before loading a modular example."
	example.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(example)
	_button(top,"Load example",load_example)
	_button(top,"Import typed plan…",func() -> void: _choose_file("import_plan"))
	var large:=_row(_stage_tools)
	for family: String in Flagships.families():
		var extent: Vector2i=Flagships.extent(family)
		flagship.add_item("%s · %d × %d" % [Flagships.TITLES[family],extent.x,extent.y])
		flagship.set_item_metadata(flagship.item_count-1,family)
	flagship.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	large.add_child(flagship)
	_button(large,"Load flagship tasks",load_flagship,"Load a finite hierarchy into the existing World. A smaller World is refused; use ordinary New to choose the stated size first. Loading does not construct or erase geometry.")
	var workshop := HFlowContainer.new()
	_stage_tools.add_child(workshop)
	_button(workshop,"Load delegated workshop",load_delegated_workshop,"Load a finite proposal with three bounded local workers. Requires a 512 × 512 World and the curated parts; nothing is approved or constructed.")
	workshop_revision_button=_button(workshop,"Propose clear access gallery",revise_workshop_gallery,"Replace the selected workshop access proposal with a side gallery around the protected passage. Preview and approval remain separate.")
	workshop_recovery_button=_button(workshop,"Propose recovery from stopped trial",recover_workshop,"Requires the current workshop's acknowledged partial cladding receipt and an unchanged native region. Loading recovery does not apply it.")
	var split := HSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(split)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 310
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(left)
	stage_list.custom_minimum_size.y = 84
	stage_list.item_selected.connect(func(index: int) -> void:
		var answer: Dictionary = _actions().select(index)
		if answer.ok: _last_stage = ""; _refresh_session())
	left.add_child(stage_list)
	var details_scroll := ScrollContainer.new()
	details_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	details_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(details_scroll)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details_scroll.add_child(details)
	_show_stage_details.text="Inspect / revise stage details"
	details.add_child(_show_stage_details)
	_stage_details=VBoxContainer.new()
	details.add_child(_stage_details)
	_show_stage_details.toggled.connect(func(value: bool) -> void: _stage_details.visible=value; stage_list.visible=workflow_mode!="rapid" or value; evidence_text.visible=value)
	_stage_details.hide()
	_label(_stage_details,"Stage intent")
	stage_intent.custom_minimum_size.y = 70
	stage_intent.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_stage_details.add_child(stage_intent)
	var region := HFlowContainer.new()
	_stage_details.add_child(region)
	for spec: Array in [["X",0,2047,0],["Y",0,2047,0],["W",1,512,128],["H",1,512,128]]:
		stage_region.append(_spin(region,spec[0],spec[1],spec[2],spec[3]))
	stage_brief.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.add_child(stage_brief)
	stage_parts.custom_minimum_size.y = 80
	details.add_child(stage_parts)
	stage_advanced.text = "Advanced typed stage · optional paged editor"
	stage_advanced.toggled.connect(func(value: bool) -> void:
		stage_editor.visible=value
		if value and not session.plan.is_empty(): stage_editor.text=JSON.stringify(session.stage(),"  "))
	_stage_details.add_child(stage_advanced)
	_stage_details.add_child(stage_editor)
	stage_editor.hide()
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(right)
	result_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(result_tabs)
	source_view = _result_pane("Inspected source",source_label)
	preview_view = _result_pane("Zero-write projection",preview_label)
	native_view = _result_pane("Native result",native_label)
	source_label.text = "No actual native region inspected yet. Inspect + preview captures its material identities without writes."
	preview_label.text = "No current approval preview."
	native_label.text = "No verified native result retained for this stage."
	evidence_text.editable = false
	evidence_text.custom_minimum_size.y = 64
	evidence_text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	right.add_child(evidence_text)
	var actions := HFlowContainer.new()
	body.add_child(actions)
	prepare_local_button=_button(actions,"Prepare local job",prepare_local_job,"For a ready delegated task, inspect its actual source and prepare a finite procedural proposal. Preview and approval remain separate owner decisions.")
	prepare_local_button.disabled=true
	preview_button=_button(actions,"Inspect + zero-write preview",preview_stage)
	approve_button=_button(actions,"Approve stage",approve_stage)
	_button(actions,"Revise stage",revise_stage)
	_button(actions,"Skip stage",func() -> void: _actions().skip())
	_button(actions,"Stop / cancel",stop_all)
	next_stage_button=_button(actions,"Next stage",_select_next_stage)
	_button(actions,"Choose next part",continue_assembly)

func _result_pane(name_text: String, label: Label) -> Control:
	var body := VBoxContainer.new()
	body.name=name_text
	result_tabs.add_child(body)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.max_lines_visible = 4
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	body.add_child(label)
	var view := View.new()
	view.custom_minimum_size = Vector2(280,160)
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(view)
	_view_controls(body,view)
	return view

func _build_references() -> void:
	var body := VBoxContainer.new()
	body.name = "References"
	tabs.add_child(body)
	var row := _row(body)
	reference_query.placeholder_text = "Architectural intent, family, space, material or connection"
	reference_query.text = "industrial hangar open central space supports service galleries"
	reference_query.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(reference_query)
	_button(row,"Retrieve design cards",retrieve)
	reference_text.editable = false
	reference_text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	reference_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(reference_text)
	_label(body,"References guide intent. A card or Gold recommendation never proves native admission or physical acceptance.")

func _note(value: String) -> void:
	status.text = value
	status.tooltip_text = value

func _result(answer: Dictionary) -> bool:
	_note(str(answer.get("reason","Done." if answer.get("ok",false) else "Request refused.")))
	return answer.get("ok",false)

func _region() -> Rect2i:
	return Rect2i(int(area_fields[0].value),int(area_fields[1].value),int(area_fields[2].value),int(area_fields[3].value))

func _tags() -> Array:
	var values: Array = []
	for tag: String in module_tags.text.split(",",false):
		if not tag.strip_edges().is_empty(): values.append(tag.strip_edges())
	return values

func _metadata() -> Dictionary:
	var id := module_name.text.to_lower().strip_edges().replace(" ","-")
	var pattern := RegEx.create_from_string("[^a-z0-9_-]")
	id = pattern.sub(id,"",true).left(40)
	if id.is_empty(): id="native-part"
	id += "-"+str(Time.get_ticks_usec())
	return {"id":id,"name":module_name.text.strip_edges(),"tags":_tags(),"part_type":Module.PART_TYPES[module_kind.selected],
		"allowed_transforms":Module.TRANSFORMS.duplicate() if allow_turns.button_pressed else ["identity"],
		"provenance":{"semantic_declarations":"User-selected type/tags and transformations; attachment/support meaning is not inferred."}}

func _refresh_modules() -> void:
	if not is_instance_valid(modules): return
	var previous := ""
	var selection := modules.get_selected_items()
	if not selection.is_empty() and selection[0]<module_ids.size(): previous=module_ids[selection[0]]
	var filters := {}
	if part_filter.selected>0: filters.part_type = Module.PART_TYPES[part_filter.selected-1]
	var found: Array = library.search(search.text,filters)
	modules.clear()
	module_ids.clear()
	_thumbnail_epoch += 1
	_thumbnail_queue.clear()
	for item: Dictionary in found:
		module_ids.append(item.id)
		var index := modules.add_item("%s · %d × %d\n%s · %s" % [item.name,item.extent[0],item.extent[1],item.part_type.replace("_"," "),"native observed" if item.get("native_readback_verified",false) else "stored geometry"])
		modules.set_item_tooltip(index,"%s\n%s\nThumbnail: sampled material identities. Select for exact geometry and authored connection guides." % [item.id,", ".join(item.tags)])
		var key: String = item.get("geometry_sha256",item.get("content_sha256",""))
		if _thumbnail_cache.has(key): modules.set_item_icon(index,_thumbnail_cache[key])
		else: _thumbnail_queue.append({"index":index,"id":item.id,"key":key,"epoch":_thumbnail_epoch})
	set_process(not _thumbnail_queue.is_empty())
	if not found.is_empty():
		var chosen := maxi(0,module_ids.find(previous))
		modules.select(chosen); _select_module(chosen)
	else:
		inspect.text = "Harvest a completed native Batch tile or a World region. Imported modules require fresh native admission."
		module_summary.text = inspect.text
		_selected_content=""
		module_view.set_result(null,Vector2i.ZERO,PackedByteArray(),"No selected native module")
		module_view.set_semantics({})
	_placement_controls_changed()

func _schedule_search() -> void:
	_search_timer.start()

func _process(_delta: float) -> void:
	_next_thumbnail()

func _next_thumbnail() -> void:
	if _thumbnail_queue.is_empty() or not is_inside_tree(): set_process(false); return
	var task: Dictionary = _thumbnail_queue.pop_front()
	if int(task.epoch)==_thumbnail_epoch:
		var value := library.get_module(task.id)
		if not value.is_empty():
			var extent := Vector2i(int(value.extent[0]),int(value.extent[1]))
			var cells := Marshalls.base64_to_raw(value.geometry.cells_base64)
			if cells.size()==extent.x*extent.y*2:
				var ratio := minf(80.0/extent.x,56.0/extent.y)
				var size := Vector2i(maxi(1,roundi(extent.x*ratio)),maxi(1,roundi(extent.y*ratio)))
				var sample := PackedByteArray()
				sample.resize(size.x*size.y*2)
				# At most 4,480 samples per frame, independent of module area.
				for y: int in size.y:
					for x: int in size.x:
						var sx := mini(extent.x-1,floori(float(x)*extent.x/size.x))
						var sy := mini(extent.y-1,floori(float(y)*extent.y/size.y))
						sample.encode_u16((y*size.x+x)*2,cells.decode_u16((sy*extent.x+sx)*2))
				var texture := ImageTexture.create_from_image(Controller.material_image(sample,size))
				if _thumbnail_cache.size()>=128: _thumbnail_cache.erase(_thumbnail_cache.keys()[0])
				_thumbnail_cache[task.key]=texture
				if task.index<modules.item_count and module_ids[task.index]==task.id: modules.set_item_icon(task.index,texture)
	if _thumbnail_queue.is_empty(): set_process(false)

func _material_name(identity: int) -> String:
	var index := Setup.MATERIALS.find(identity)
	return "%s (%d)" % [Setup.MATERIAL_NAMES[index],identity] if index>=0 else "Material %d" % identity

func _build_palette(module: Dictionary) -> void:
	for child: Node in palette_controls.get_children(): child.queue_free()
	palette_choices.clear()
	palette.text="{}"
	for role: Dictionary in module.roles:
		var group := VBoxContainer.new()
		palette_controls.add_child(group)
		_label(group,role.name)
		var choice := OptionButton.new()
		choice.add_item("Keep original")
		choice.set_item_metadata(0,-1)
		for identity: int in role.compatible_materials:
			choice.add_item(_material_name(identity))
			choice.set_item_metadata(choice.item_count-1,identity)
			choice.set_item_disabled(choice.item_count-1,identity not in Setup.MATERIALS)
		choice.item_selected.connect(func(_index: int) -> void: _palette_changed())
		group.add_child(choice)
		palette_choices[role.name]=choice
	if module.roles.is_empty(): _label(palette_controls,"No authored material roles. Define roles in Edit module semantics to enable substitution.")

func _palette_changed() -> void:
	var value := {}
	for role: String in palette_choices:
		var choice: OptionButton=palette_choices[role]
		if choice.selected>0: value[role]=int(choice.get_item_metadata(choice.selected))
	palette.text=JSON.stringify(value)

func edit_semantics() -> void:
	var value := _selected_module()
	if value.is_empty(): _note("Select a module to edit its authored declarations."); return
	module_semantics.open_module(value)

func _selected_module() -> Dictionary:
	var selected_items := modules.get_selected_items()
	if selected_items.is_empty() or selected_items[0]>=module_ids.size(): return {}
	return library.get_module(module_ids[selected_items[0]])

func _select_module(index: int) -> void:
	if index<0 or index>=module_ids.size(): return
	var value := library.get_module(module_ids[index])
	var checked := Module.validate(value)
	if not checked.ok: _result(checked); return
	var content_changed: bool=_selected_content!=value.content_sha256
	if content_changed:
		module_view.set_result(ImageTexture.create_from_image(Controller.material_image(checked.cells,checked.extent)),checked.extent,checked.cells,"Exact stored native material identities · authored guides are separate")
		module_view.set_semantics(value)
		module_view.fit()
		_build_palette(value)
		source_connector.clear()
		for connector: Dictionary in value.attachments:
			source_connector.add_item("%s · %s · %s" % [connector.id,connector.kind,", ".join(connector.compatibility)])
			source_connector.set_item_metadata(source_connector.item_count-1,connector.id)
		if source_connector.item_count==0: source_connector.add_item("No authored or inferred connectors"); source_connector.set_item_metadata(0,"")
		source_connector.disabled=value.attachments.is_empty()
		_selected_content=value.content_sha256
	var summary := Module.summary(value)
	for item: Dictionary in library.summaries():
		if item.id==value.id: summary=item; break
	# This compatibility value is deliberately bounded; no provenance or geometry
	# documents are sent to a TextEdit during ordinary selection/receipt updates.
	inspect.text = JSON.stringify({"id":value.id,"name":value.name,"extent":value.extent,
		"native_readback_verified":summary.get("native_readback_verified",false),"content_sha256":value.content_sha256})
	var source_status:="Stored geometry and historical provenance. This manifest has no current-session native replay."
	if value.provenance.get("kind","")=="unexecuted-typed-recipe-projection": source_status="UNEXECUTED TEMPLATE · code-projected material geometry. No native harvest or completed placement is claimed."
	if summary.get("native_readback_verified",false): source_status="Current-session exact native observation / replay. Physical owner acceptance is separate."
	module_summary.text = "%s · %d × %d cells · %d connector(s) · %d clearance(s)\n%s\nContent %s · geometry %s" % [value.name,value.extent[0],value.extent[1],value.attachments.size(),value.clearances.size(),source_status,str(value.content_sha256).left(12),str(value.geometry.sha256).left(12)]
	keep.editable=not value.variation_regions.is_empty()
	keep.tooltip_text="Only explicitly authored variable geometry may be thinned; fixed geometry and connector faces are preserved." if keep.editable else "This part declares no variable geometry. Its exact cells are retained."
	if not keep.editable: keep.value=1.0
	module_name.text = value.name
	module_tags.text = ", ".join(value.tags)
	module_kind.select(Module.PART_TYPES.find(value.part_type))
	for i: int in transform.item_count: transform.set_item_disabled(i,Module.TRANSFORMS[i] not in value.allowed_transforms)
	if content_changed or transform.selected<0 or Module.TRANSFORMS[transform.selected] not in value.allowed_transforms:
		transform.select(Module.TRANSFORMS.find(value.allowed_transforms[0]))
	_placement_controls_changed()
	if content_changed: _invalidate_snap_poses()

func harvest_region() -> void:
	if session.busy() or _harvesting: _note("Wait for the current architecture action."); return
	_harvesting = true
	var epoch := _epoch
	var metadata := _metadata()
	var captured: Dictionary = await wb.capture_batch_source(_region())
	_harvesting = false
	if epoch!=_epoch: _note("Harvest cancelled; no module was added."); return
	if not _result(captured): return
	var harvested: Dictionary = library.harvest_capture(captured,metadata)
	if _result(harvested):
		_refresh_modules()
		var saved: Dictionary = library.save()
		if saved.ok: _note("Native region harvested and saved with exact material geometry. Name/tags are authored declarations; attachments remain undeclared.")
		else: _note("Native module is available in this session, but saving failed: "+str(saved.get("reason","unknown write failure")))

func harvest_tile(tile: Dictionary) -> Dictionary:
	if session.busy() or _harvesting: return {"ok":false,"reason":"Wait for the current architecture action."}
	var answer: Dictionary = library.harvest_tile(tile,_metadata())
	if _result(answer):
		_refresh_modules()
		var saved: Dictionary = library.save()
		if not saved.ok: return {"ok":false,"reason":"Module harvested into this session, but persistence failed: "+str(saved.get("reason","unknown write failure"))}
		tabs.current_tab = 0
	return answer

func harvest_selected_tile() -> void:
	if not is_instance_valid(wb.batch_lab): _note("Open Batch Lab and select a completed native tile first."); return
	var panel: Window = wb.batch_lab
	if panel.blind: _note("Leave blinded comparison before harvesting a named module."); return
	harvest_tile(panel.controller.tiles[panel.selected])

func annotate_module() -> void:
	var module := _selected_module()
	if module.is_empty(): _note("Select a module first."); return
	if _result(library.annotate(module.id,module_name.text.strip_edges(),_tags())):
		_refresh_modules()
		_result(library.save())

func save_modules() -> void:
	if not _result(library.save()): return
	if OS.has_feature("web"):
		var error: Error = preload("res://scripts/web_file_transfer.gd").download_file(
			self,Library.DEFAULT_PATH,"architecture-modules.json","application/json")
		if error != OK: _note("Architecture library download failed: " + error_string(error)); return
		preload("res://scripts/web_platform.gd").ensure(get_tree()).flush_user_storage()
		_note("Complete Architecture library download requested. Browser storage sync was requested separately; retain the downloaded library for a portable copy.")
	else:
		preload("res://scripts/export_path_actions.gd").show_for(status,Library.DEFAULT_PATH)

func add_curated_templates() -> void:
	if session.busy() or _harvesting or _building_starters: _note("Wait for the current architecture action."); return
	var epoch:=_epoch
	_note("Preparing forty original and two connected source templates. No native construction occurs.")
	await get_tree().process_frame
	var projected: Dictionary=Catalogue.template_library()
	if not _result(projected): return
	var connected: Dictionary=WorkflowParts.template_library()
	if not _result(connected): return
	var templates: Array=projected.library.all()+connected.library.all()
	var added:=0; var existing:=0
	for module: Dictionary in templates:
		if epoch!=_epoch: break
		if not library.get_module(module.id).is_empty(): existing+=1; continue
		if library.add(module).ok: added+=1
		await get_tree().process_frame
	_refresh_modules()
	_update_assembly_recipe()
	var saved: Dictionary=library.save()
	_note("%d curated source templates added; %d existing module identities preserved. Templates are unexecuted until exact native replay. %s" % [added,existing,"Saved." if saved.ok else "Save failed: "+str(saved.get("reason","unknown write failure"))])

func build_starter_parts() -> void:
	if session.busy() or _harvesting or _building_starters: _note("Wait for the current architecture action."); return
	_building_starters = true
	var epoch := _epoch
	var recipes: Array = preload("res://scripts/batch_lab/native_module_examples.gd").recipes()
	_starter_controller = Controller.new()
	add_child(_starter_controller)
	_starter_controller.configure_grid(4,2)
	for i: int in recipes.size():
		var config: Dictionary = Controller.defaults()
		config.extent = recipes[i].extent.duplicate()
		config.source_region = [0,0,64,64]
		config.materials = [0,7,28,58]
		config.operations = recipes[i].operations.duplicate(true)
		if not _starter_controller.configure_tile(i,config).ok:
			_starter_controller.queue_free(); _starter_controller=null; _building_starters=false
			_note("A starter recipe failed validation; the existing library is retained.")
			return
	_starter_controller.start()
	_note("Building eight starter parts in independent native Worlds. Stop remains available under Construction.")
	var deadline := Time.get_ticks_msec()+180000
	while _starter_controller.is_running() and Time.get_ticks_msec()<deadline:
		if epoch!=_epoch: _starter_controller.stop()
		await get_tree().process_frame
	if _starter_controller.is_running():
		_starter_controller.stop()
		while _starter_controller.is_running(): await get_tree().process_frame
	var added := 0
	var refused := 0
	var existing := 0
	if epoch==_epoch:
		for i: int in recipes.size():
			if not library.get_module(recipes[i].metadata.id).is_empty(): existing+=1; continue
			var answer: Dictionary = library.harvest_tile(_starter_controller.tiles[i],recipes[i].metadata,Module.rect(recipes[i].harvest_region))
			if answer.ok: added += 1
			else: refused += 1
	_starter_controller.queue_free()
	_starter_controller=null
	_building_starters=false
	_refresh_modules()
	var save_reason := ""
	if added>0:
		var saved: Dictionary = library.save()
		if not saved.ok: save_reason=" Saving failed; modules remain in this session only: "+str(saved.get("reason","unknown write failure"))
	_note("Starter native construction: %d parts harvested; %d already present; %d refused. Cancelled work is not added.%s" % [added,existing,refused,save_reason])

func stop_all() -> void:
	_epoch += 1
	if is_instance_valid(art_proposal_mount): art_proposal_mount.cancel("Architecture owner stopped the proposal request")
	_actions().cancel()
	if is_instance_valid(detail_panel): detail_panel.discard()
	_snap_candidates.clear(); _snap_request.clear(); snap_list.clear()
	_clear_next_parts("Cancelled. Inspect native targets again before choosing a match.")
	if is_instance_valid(_starter_controller): _starter_controller.stop()

func propose_placement() -> void:
	if session.busy() or _harvesting: _note("Wait for the current architecture action."); return
	var module := _selected_module()
	if module.is_empty(): _note("Select a native module first."); return
	var palette_value: Variant = JSON.parse_string(palette.text)
	if not palette_value is Dictionary: _note("Palette substitutions use a role-to-material object."); return
	var region := _region()
	var selected_transform: String = Module.TRANSFORMS[transform.selected]
	var size: Vector2i = Module.transformed_size(Vector2i(int(module.extent[0]),int(module.extent[1])),selected_transform)
	var stage := Compiler.stage_defaults("place-"+module.id,region)
	stage.intent = "Place reusable native "+module.name+" with explicit transformation and palette."
	for row: int in int(rows.value):
		for column: int in int(columns.value):
			stage.modules.append({"module_id":module.id,"module_sha256":module.content_sha256,"placement":{
				"origin":[int(origin_fields[0].value)+column*(size.x+int(gap.value)),int(origin_fields[1].value)+row*(size.y+int(gap.value))],
				"transform":selected_transform,"palette":palette_value.duplicate(),"variation":{"seed":int(seed.value)+row*int(columns.value)+column,"keep_fraction":keep.value}}})
	var proposal := {"format":Compiler.FORMAT,"id":"module-placement-"+str(Time.get_ticks_usec()),"intent":stage.intent,"stages":[stage]}
	if _result(_actions().load_plan(proposal)):
		_last_stage = ""
		tabs.current_tab = 1
		_refresh_session()
		_note("Placement proposed. No native writes. Inspect + zero-write preview is the next action.")

func load_example() -> void:
	if session==null or example.item_count==0: return
	var selected_family := example.get_item_text(example.selected)
	var candidate: Dictionary = ModuleCompositions.plan(selected_family,library) if selected_family in ModuleCompositions.families() else Examples.plan(selected_family)
	if candidate.is_empty():
		_note("This modular example needs the eight starter part identities. Build 8 starter parts in Modules, or import their native library, then load the example again.")
		return
	if _result(_actions().load_plan(candidate)):
		_last_stage = ""
		_refresh_session()

func load_flagship() -> void:
	if not is_instance_valid(workflow) or session.busy(): _note("Wait for the current architecture action and its host workflow."); return
	if flagship.selected<0: return
	var family: String=flagship.get_item_metadata(flagship.selected)
	var required: Vector2i=Flagships.extent(family)
	if wb==null or not wb.get("applied") is Dictionary or wb.applied.is_empty(): _note("Open an installed World before choosing a flagship."); return
	var actual:=Setup.extent_of(wb.applied)
	if actual.x<required.x or actual.y<required.y:
		_note("This flagship requires at least %d × %d cells; the current World is %d × %d. Save your start, then use ordinary New to choose that size. No World was changed." % [required.x,required.y,actual.x,actual.y]); return
	var built: Dictionary=Flagships.build(family,library,int(seed.value))
	if not _result(built): return
	if _result(workflow.load_campaign(built.campaign)):
		_last_stage=""; _refresh_session(); workflow_panel.refresh(); tabs.current_tab=3
		_note("Flagship task hierarchy loaded. Review each bounded stage and its actual native source before approving construction.")

func load_delegated_workshop() -> void:
	if _harvesting or not is_instance_valid(workflow): _note("Wait for the installed authoring host."); return
	if wb==null or not wb.get("applied") is Dictionary or wb.applied.is_empty(): _note("Open an installed World before loading the workshop."); return
	var actual: Vector2i=Setup.extent_of(wb.applied)
	if actual.x<512 or actual.y<512: _note("The delegated workshop needs a World of at least 512 × 512. Save your start and use ordinary New first. No World was changed."); return
	var built: Dictionary=HierarchyDemo.build(library)
	if not built.get("ok",false): _note(str(built.get("reason","Missing curated parts."))+" Use Add curated templates or import the matching qualified catalogue first."); return
	if _result(workflow.load_campaign(built.campaign)):
		_last_stage=""; _refresh_session(); workflow_panel.refresh(); tabs.current_tab=3
		_note("Delegated workshop proposal loaded. Review the task tree, prepare each ready local job, then preview and approve each stage explicitly.")

func revise_workshop_gallery() -> void:
	if _harvesting or not is_instance_valid(workflow): return
	var answer: Dictionary=workflow.revise_workshop_gallery()
	if answer.get("ok",false): _last_stage=""
	_refresh_session(); _result(answer)
	if answer.get("ok",false): _note("Clear access gallery proposed. Inspect its new zero-write preview, then approve this revision explicitly.")

func recover_workshop() -> void:
	if _harvesting or not is_instance_valid(workflow): return
	var answer: Dictionary=await workflow.propose_workshop_recovery()
	if answer.get("ok",false): _last_stage=""
	_refresh_session(); _result(answer)
	if answer.get("ok",false): workflow_panel.refresh(); tabs.current_tab=3; _note("Fresh recovery proposed from the exact stopped native result. Earlier history remains retained. Preview and approve each recovery stage explicitly.")

func prepare_local_job() -> void:
	if _harvesting: _note("Wait for native harvest."); return
	if not is_instance_valid(workflow): _note("The host workflow is unavailable."); return
	var answer: Dictionary=await workflow.prepare_selected_job()
	if answer.get("ok",false): _last_stage=""
	_refresh_session()
	if answer.get("ok",false):
		_note("Local job prepared from the actual inspected World. No native work was queued. Inspect + zero-write preview, then approve this stage to construct.")
	else: _note(str(answer.get("reason","Local preparation refused.")))

func preview_stage() -> void:
	if _harvesting: _note("Wait for native harvest."); return
	var answer: Dictionary = await _actions().preview_selected()
	if answer.get("ok",false):
		var preview: Dictionary = answer.preview
		var region: Rect2i = Compiler.rect(preview.region)
		preview_view.set_result(ImageTexture.create_from_image(Controller.material_image(preview.projected_cells,region.size)),region.size,
			preview.projected_cells,"Zero-write projection; not applied native geometry")
		preview_view.fit()
		preview_label.text = "ZERO-WRITE PREVIEW · %d native cell checks · %d distinct cells · %d changes\nProjection only. Approve to construct; physics is not simulated here." % [preview.budget.checked_cells,preview.budget.unique_cells,preview.budget.changed_cells]
		result_tabs.current_tab=1
		_refresh_result_views(true)
	_refresh_session()

func approve_stage() -> void:
	if _harvesting: _note("Wait for native harvest."); return
	await _actions().approve()
	_refresh_session()

func revise_stage() -> void:
	var value: Variant
	if stage_advanced.button_pressed:
		var parsed: Dictionary = stage_editor.parsed()
		if not _result(parsed): return
		value=parsed.value
	else:
		value=session.stage().duplicate(true)
		if value.is_empty(): _note("Select a stage to revise."); return
		if stage_intent.text.length()>4096: _note("Stage intent must fit 4,096 characters."); return
		value.intent=stage_intent.text.strip_edges()
		value.region=[]
		for field: SpinBox in stage_region: value.region.append(int(field.value))
	if _result(_actions().revise(value)): _last_stage=""; _refresh_session()

func _schedule_session_refresh() -> void:
	if _refresh_scheduled: return
	_refresh_scheduled=true
	call_deferred("_refresh_session")

func _refresh_session() -> void:
	_refresh_scheduled=false
	if session==null or stage_list==null: return
	var summary: Dictionary = session.summary()
	var coordinated: Dictionary=workflow.summary() if is_instance_valid(workflow) else {}
	if is_instance_valid(prepare_local_button): prepare_local_button.disabled=not coordinated.get("can_prepare_local_job",false)
	var selected_state: Dictionary=summary.stages[summary.selected] if summary.get("selected",-1)>=0 and summary.selected<summary.stages.size() else {}
	var workshop_current: bool=coordinated.get("campaign",{}).get("campaign_id","")=="delegated-workshop" and not session.busy()
	if is_instance_valid(workshop_revision_button): workshop_revision_button.disabled=not (workshop_current and selected_state.get("id")=="access-gallery" and selected_state.get("state")!="completed")
	if is_instance_valid(workshop_recovery_button): workshop_recovery_button.disabled=not (workshop_current and selected_state.get("id")=="cladding-trial" and selected_state.get("state")=="partial")
	_note(str(summary.message))
	var list_identity:=str(summary.plan_id)+"/"+str(summary.stages.map(func(item: Dictionary) -> String: return str(item.id)))
	var scroll_value:=stage_list.get_v_scroll_bar().value
	if list_identity!=_stage_list_identity:
		stage_list.clear()
		for item: Dictionary in summary.stages: stage_list.add_item(str(item.title)+" · "+str(item.state))
		_stage_list_identity=list_identity
	else:
		for index: int in summary.stages.size(): stage_list.set_item_text(index,str(summary.stages[index].title)+" · "+str(summary.stages[index].state))
	if not summary.stages.is_empty():
		# ItemList.select cancels a pending draw-time ensure-visible request.
		# A passive refresh must not reselect the same row after explicit navigation.
		if stage_list.get_selected_items()!=PackedInt32Array([int(summary.selected)]):
			stage_list.select(summary.selected)
		stage_list.get_v_scroll_bar().value=scroll_value
		var selected: Dictionary = summary.stages[summary.selected]
		var identity := "%d/%s" % [int(summary.revision),str(selected.id)]
		if identity!=_last_stage:
			var value: Dictionary=session.stage()
			stage_intent.text=str(value.get("intent",""))
			for i: int in 4: stage_region[i].value=value.region[i]
			stage_parts.clear()
			for placement: Dictionary in value.get("modules",[]):
				stage_parts.add_item("%s · %s at %s" % [placement.module_id,placement.placement.get("transform","identity"),str(placement.placement.get("origin",[]))])
			if selected.module_count==0: stage_parts.add_item("%d typed native operation(s)" % int(selected.operation_count))
			if stage_advanced.button_pressed: stage_editor.text=JSON.stringify(value,"  ")
			_last_stage = identity
		var budget: Dictionary=selected.host_budget
		stage_brief.text="%d module(s) · %d typed operation(s)\nDependencies: %s\n%s" % [selected.module_count,selected.operation_count,
			"none" if selected.depends_on.is_empty() else ", ".join(selected.depends_on),
			"Blocked by: "+", ".join(selected.blocked_by) if not selected.blocked_by.is_empty() else "Dependencies currently satisfied."]
		if not budget.is_empty(): stage_brief.text+="\nHost compilation: %d native checks · %d changed cells · %d scan bound" % [budget.get("checked_cells",0),budget.get("changed_cells",0),budget.get("conservative_scan_bound",0)]
		elif selected.state=="completed": stage_brief.text+="\nStage verified. Native result shows actual counts; choose another part or next stage."
		else: stage_brief.text+="\nNo current host budget. Inspect + preview computes actual footprint and cost."
		if coordinated.get("prepared_local_job",false): stage_brief.text+="\nLOCAL JOB PREPARED · source-bound proposal only; preview and approval are still required."
		elif coordinated.get("can_prepare_local_job",false): stage_brief.text+="\nReady delegated task. Prepare local job before previewing its actual proposed geometry."
		var result: Dictionary=selected.native_result
		evidence_text.text="Selected stage: %s · %s\n" % [selected.id,selected.state]
		if not str(result.get("result_sha256","")).is_empty():
			evidence_text.text+="Retained native %s · %d checked · %d changed\nResult %s\n%s" % [result.status,result.checked_cells,result.changed_cells,str(result.result_sha256).left(20),
				"Matches this stage recipe; later World edits may differ." if result.same_stage else "Historical recipe identity differs from the current proposal."]
		else: evidence_text.text+="No retained exact native result for this stage. Proposed and queued work is not completed construction."
		var view_state := "%s/%s/%s" % [identity,selected.preview_sha256,result.get("result_sha256","")]
		if view_state!=_last_view_state:
			_refresh_result_views()
			_last_view_state=view_state
	if not summary.has_current_preview:
		preview_label.text = "NO CURRENT APPROVAL PREVIEW · retained projection is historical. Completed stages need no new preview; a new or revised stage needs inspection before approval."
	_refresh_workflow_strip()

func _refresh_workflow_strip() -> void:
	if session==null or not is_instance_valid(next_action_button): return
	var summary: Dictionary=session.summary()
	var selected: Dictionary=summary.stages[summary.selected] if summary.get("selected",-1)>=0 and summary.selected<summary.stages.size() else {}
	var state: String=str(selected.get("state","idle"))
	var native: Dictionary=selected.get("native_result",{})
	var verified: bool=state=="completed" and native.get("same_stage",false) and native.get("status")=="completed" and not str(native.get("result_sha256","")).is_empty()
	var current_preview: bool=summary.get("has_current_preview",false) and state=="previewed"
	var canonical: String={"proposed":"idle","inspecting":"preview","previewed":"construction_approval","queued":"execution","partial":"failed"}.get(state,state)
	if session.get("_verifying")==true: canonical="verification"
	var present:=CreativeWorkflow.presentation(canonical,{"proposal_admitted":not selected.is_empty(),"preview_ready":current_preview,"native_verified":verified,"native_changed":native.get("changed_cells",0)})
	workflow_heading.text=str(present.label)
	var stage_position:="Stage %d/%d" % [summary.selected+1,summary.stages.size()] if not selected.is_empty() else "No construction proposal"
	var next_text:=""
	_next_action="preview"
	next_action_button.disabled=authoring_busy()
	if selected.is_empty():
		workflow_heading.text="Choose a module or describe your intent"
		next_text="Add curated templates in Modules, then choose a part or multipart recipe and set its allowed World region."
		_next_action="choose_part"
	elif authoring_busy():
		next_text="Wait for native acknowledgement. Stop / cancel is always available; construction is incremental."
		if _rechecking_match:
			workflow_heading.text="Rechecking actual native source"
			next_text="The selected library match is being checked against a fresh material capture. No construction is occurring. Stop / cancel discards this review."
		_next_action="wait"
	elif verified:
		workflow_heading.text="Native result verified · %d changed cells" % int(native.changed_cells)
		next_text="The exact retained readback matches this stage. Undo/Redo changes native history."
		_next_action="next_stage" if summary.selected+1<summary.stages.size() else ("continue_native" if session.plan.has("recipe_id") else "choose_part")
		if _next_action=="continue_native": next_text+=" Inspect an installed contact to choose the next compatible part."
	elif state=="partial":
		workflow_heading.text="Construction stopped with a retained native prefix"
		next_text="Inspect actual changed cells and the refusal. Use Undo or revise explicitly; do not assume rollback."
		_next_action="inspect_result"
	elif current_preview:
		var budget: Dictionary=selected.get("host_budget",{})
		next_text="Zero-write preview predicts %d changes from %d checked cells. Approve only this stage; actual results follow native readback." % [budget.get("changed_cells",0),budget.get("checked_cells",0)]
		_next_action="approve"
	elif state in ["refused","cancelled"]:
		next_text="%s Review the blocker or revise the stage, then inspect a fresh preview. No new approval is retained." % ("Cancelled." if state=="cancelled" else "Refused.")
	elif state=="proposed" and int(summary.revision)==_history_review_revision and native.get("status")=="completed" and native.get("same_stage",false):
		workflow_heading.text="Earlier native result retained · inspect current material"
		next_text="This stage's completion was invalidated by history or source changes. Inspect installed contacts before continuing; its old approval is not restored."
		_next_action="continue_native"
	elif not selected.get("blocked_by",[]).is_empty():
		next_text="This stage depends on: %s. Select and verify its prerequisites before continuing." % ", ".join(selected.blocked_by)
		next_action_button.disabled=true
	else:
		workflow_heading.text="Proposal admitted · awaiting inspection"
		next_text="Inspect the native source and zero-write preview. A proposal has not written any cells."
	var coordinated: Dictionary=workflow.summary() if is_instance_valid(workflow) else {}
	if not authoring_busy() and coordinated.get("can_prepare_local_job",false):
		next_text="This delegated stage first needs a bounded local proposal from its inspected source."
		_next_action="prepare_local"
	workflow_next.text=stage_position+" · "+next_text
	var captions:={"preview":"Inspect + zero-write preview","approve":"Approve this native stage","next_stage":"Inspect next stage","choose_part":"Choose next part","continue_native":"Inspect installed parts for continuation","wait":"Waiting for native acknowledgement…","inspect_result":"Inspect partial native result","prepare_local":"Prepare bounded local job"}
	next_action_button.text="Choose a part" if selected.is_empty() and _next_action=="choose_part" else str(captions.get(_next_action,"Inspect proposal"))
	_construction_note.text=stage_position+" · "+str(selected.get("title","Choose a part in Modules or an offline example in Advanced tools."))+"
"+next_text
	if is_instance_valid(preview_button):
		preview_button.disabled=authoring_busy() or selected.is_empty() or state=="completed" or not selected.get("blocked_by",[]).is_empty()
		preview_button.tooltip_text="Already verified; choose another part or next stage." if state=="completed" else "Inspect current materials and calculate a zero-write projection."
	if is_instance_valid(approve_button):
		approve_button.disabled=authoring_busy() or not current_preview
		approve_button.tooltip_text="A fresh admitted zero-write preview is required." if not current_preview else "Authorize only this exact stage. The native owner rechecks source and constraints."
	if is_instance_valid(next_stage_button): next_stage_button.disabled=authoring_busy() or summary.selected+1>=summary.stages.size()

func _perform_next_action() -> void:
	match _next_action:
		"preview": tabs.current_tab=1; await preview_stage()
		"approve": tabs.current_tab=1; await approve_stage()
		"next_stage": _select_next_stage()
		"choose_part": await continue_assembly()
		"continue_native": await inspect_next_parts()
		"prepare_local": tabs.current_tab=1; await prepare_local_job()
		"inspect_result":
			tabs.current_tab=1
			result_tabs.current_tab=2
			_show_stage_details.button_pressed=true
			_note("Review the retained native prefix and its reason. Undo, or revise the bounded stage before another fresh preview and approval.")

func _select_next_stage() -> void:
	if session==null or session.plan.is_empty() or authoring_busy(): return
	if _actions().select(mini(session.selected+1,session.plan.stages.size()-1)).ok:
		_last_stage=""
		tabs.current_tab=1
		_refresh_session()
		# Explicit navigation reveals its destination; passive refreshes keep the
		# owner's existing stage-list scroll position.
		stage_list.ensure_current_is_visible()

func continue_assembly() -> void:
	if authoring_busy(): _note("Wait for native acknowledgement before choosing the next part."); return
	tabs.current_tab=0
	search.clear()
	part_filter.select(0)
	_refresh_modules()
	search.grab_focus()
	_note("Choose a part or assembly recipe. Continue from native part finds fitting library parts from freshly inspected contacts; each stage still needs preview and approval.")
	await _reveal_module_control(search)

func _refresh_result_views(force := false) -> void:
	var inspected: Dictionary=session.inspection_view()
	if inspected.get("ok",false):
		var source_key := "%s/%s" % [inspected.source_sha256,str(inspected.region)]
		if force or source_key!=_last_source:
			var region:=Compiler.rect(inspected.region)
			source_view.set_result(ImageTexture.create_from_image(Controller.material_image(inspected.cells,region.size)),region.size,inspected.cells,"Actual inspected native snapshot; not a live feed")
			source_view.fit()
			_last_source=source_key
		source_label.text="%s · region %s · generation %d\nNative source %s. Captured material snapshot; physics and later edits may differ." % ["STALE INSPECTION" if inspected.stale else "INSPECTED NATIVE SOURCE",str(inspected.region),int(inspected.generation),str(inspected.source_sha256).left(16)]
	else: source_label.text=str(inspected.get("reason","No inspected native source."))
	var retained: Dictionary=session.native_result_view()
	if retained.get("ok",false):
		var result_key := "%s/%s/%s/%s" % [retained.stage_id,retained.source_sha256,str(retained.generation),str(retained.native_receipts_sha256)]
		if result_key!=_last_native:
			var region:=Compiler.rect(retained.region)
			native_view.set_result(ImageTexture.create_from_image(Controller.material_image(retained.cells,region.size)),region.size,retained.cells,"Verified native material result retained at stage retirement")
			native_view.fit()
			_last_native=result_key
			if session.stage_state() in ["completed","partial","cancelled"]: result_tabs.current_tab=2
		native_label.text="RETAINED NATIVE %s · %d checked · %d changed\nExact result %s. Recorded at stage retirement; later World state may differ." % [str(retained.status).to_upper(),int(retained.checked_cells),int(retained.changed_cells),str(retained.source_sha256).left(16)]
	else:
		native_label.text=str(retained.get("reason","No retained native result for this stage."))
		if not _last_native.is_empty(): native_view.set_result(null,Vector2i.ONE,PackedByteArray(),"No native result for selected stage"); _last_native=""

func retrieve() -> void:
	var script: Script = load("res://scripts/batch_lab/architectural_retrieval.gd")
	if script==null: _note("Architectural design-card retrieval is unavailable in this source."); return
	var result: Dictionary = script.retrieve({"text":reference_query.text,"limit":4},library.summaries())
	if not _result(result): return
	reference_text.text = str(result.get("context_text",JSON.stringify(result.get("context_pack",{}),"  ")))
	_note("Retrieved a bounded context pack. Native compatibility and owner acceptance remain separate from design guidance.")

func _history(redo: bool) -> void:
	if session.busy() or _harvesting: _note("Stop and wait for native acknowledgement before history changes."); return
	if wb.paint_editor==null: _note("Ordinary Workbench history is unavailable."); return
	var accepted: bool = wb.paint_editor.redo() if redo else wb.paint_editor.undo()
	if accepted:
		_clear_next_parts("Native history changed. Wait for acknowledgement, then inspect targets again.")
		session.preview.clear()
		_history_review_revision=int(session.summary().revision)
		# A previous stage receipt remains historical evidence, while dependencies
		# must be re-established after the owner edits its authored geometry.
		for identity: String in session.states:
			if session.states[identity]=="completed": session.states[identity]="proposed"
		_refresh_session()
		_note("Ordinary native history requested. Wait for acknowledgement. Retained receipts describe earlier construction; dependencies need fresh inspection.")
	else: _note(wb.message)

func _choose_file(action: String) -> void:
	if session.busy() or _harvesting: _note("Wait for the current architecture action."); return
	if OS.has_feature("web"):
		var transfer := preload("res://scripts/web_file_transfer.gd")
		if action in ["save_session","export_module","save_decisions"]:
			var staged := transfer.temporary_path()
			if staged.has("error"): _note(str(staged.error)); return
			_apply_file(staged.path,action)
			if FileAccess.file_exists(staged.path):
				var error: Error = transfer.download_file(self,staged.path,"architecture-" + action.trim_prefix("save_").trim_prefix("export_") + ".json","application/json")
				_note("Browser download requested for " + action.replace("_"," ") + "." if error == OK else "Browser download failed: " + error_string(error))
				DirAccess.remove_absolute(staged.path)
		else:
			var maximum: int = Compiler.MAX_INPUT_BYTES if action == "import_plan" else Library.MAX_FILE_BYTES
			var error: Error = transfer.request(self,".json,application/json",maximum,
				_browser_file_selected.bind(action),_note)
			if error != OK: _note("Browser file selection unavailable: " + error_string(error))
		return
	_action = action
	_file.file_mode = FileDialog.FILE_MODE_SAVE_FILE if action in ["save_session","export_module","save_decisions"] else FileDialog.FILE_MODE_OPEN_FILE
	_file.title = action.replace("_"," ").capitalize()
	_file.popup_centered_ratio(0.8)

func _file_selected(path: String) -> void:
	_apply_file(path,_action)

func _apply_file(path: String, action: String) -> void:
	match action:
		"save_session":
			if _result(session.save_session(path)) and not OS.has_feature("web"):
				preload("res://scripts/export_path_actions.gd").show_for(status,path)
		"open_session":
			var opened: Dictionary=workflow.open_session(path) if is_instance_valid(workflow) and workflow.has_method("open_session") else session.open_session(path)
			if _result(opened):
				if is_instance_valid(workflow) and not workflow.has_method("open_session"): workflow.load_plan(session.plan)
				_last_stage=""; _refresh_session()
		"save_decisions":
			if not is_instance_valid(workflow): _note("Planning adapter is unavailable."); return
			if _result(Library._atomic_write(path,workflow.export_history(),64*1024*1024)):
				preload("res://scripts/export_path_actions.gd").show_for(status,path)
		"open_decisions":
			if not is_instance_valid(workflow): _note("Planning adapter is unavailable."); return
			var loaded:=Library._read_json(path,64*1024*1024)
			if _result(loaded) and _result(workflow.open_history(loaded.value)): _last_stage=""; _refresh_session(); tabs.current_tab=3
		"import_module":
			if _result(library.import_module(path)): _refresh_modules(); _result(library.save())
		"import_library":
			if _result(library.load_library(path)): _selected_content=""; _refresh_modules(); _result(library.save())
		"export_module":
			var module := _selected_module()
			if module.is_empty(): _note("Select a module first.")
			elif _result(library.export_module(module.id,path)):
				preload("res://scripts/export_path_actions.gd").show_for(status,path)
		"import_plan":
			var file := FileAccess.open(path,FileAccess.READ)
			if file==null or file.get_length()>Compiler.MAX_INPUT_BYTES: _note("Plan is unavailable or exceeds 2 MiB."); return
			var value: Variant = JSON.parse_string(file.get_as_text())
			file.close()
			if _result(_actions().load_plan(value)): _last_stage=""; _refresh_session(); tabs.current_tab=1

func _close() -> void:
	stop_all()
	hide()

func _browser_file_selected(_filename: String, bytes: PackedByteArray, action: String) -> void:
	if session.busy() or _harvesting: _note("Selected file was not applied: wait for the current architecture action."); return
	var staged := preload("res://scripts/web_file_transfer.gd").stage_bytes(bytes)
	if staged.has("error"): _note(str(staged.error)); return
	_apply_file(staged.path,action)
	DirAccess.remove_absolute(staged.path)
