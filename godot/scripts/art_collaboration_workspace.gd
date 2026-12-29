extends VBoxContainer
## Presentation only. The owning Art panel supplies copied context/proposals and
## consumes explicit actions. No transport, credentials, World or executor lives here.
signal request_submitted(mode: String, prompt: String, brief: Dictionary, context_options: Dictionary)
signal preview_requested
signal approve_requested
signal skip_requested
signal cancel_requested
signal brief_applied(brief: Dictionary)
signal context_refresh_requested(options: Dictionary)
signal conversation_requested
signal example_requested(example_id: String)
signal selection_requested(kind: String)
signal proposal_correction_submitted(text: String)
signal questions_resolved
signal workflow_mode_changed(mode: String)
signal history_requested(kind: String)
signal notebook_requested
signal notebook_save_requested(proposal_digest: String, label: String)
signal notebook_reuse_requested(entry_id: String, align_to_region: bool)
signal notebook_delete_requested(entry_id: String)
signal plan_review_requested
signal plan_approval_requested(fingerprint: String)
signal plan_review_cancelled
signal stage_preview_requested(index: int, proposal_generation: int)
signal stage_preview_cleared
signal inspection_requested(ordinal: int, proposal_generation: int, jump: bool)

const PAGE_CHARACTERS := 4096
const MAX_PROMPT_CHARACTERS := 4096
const MAX_BRIEF_CHARACTERS := 4096
const MAX_CONTEXT_CHARACTERS := 131072
const MAX_PROPOSAL_CHARACTERS := 262144
const MAX_MESSAGE_MATCHES := 128
const SEARCH_CHARACTERS_PER_SLICE := 8192
const SEARCH_BUDGET_USEC := 2000
const MODES := ["discuss", "propose", "develop", "review"]
const MODE_LABELS := ["Discuss", "Propose", "Develop", "Review"]
const BoundedEdit = preload("res://scripts/art_conversation_text_edit.gd")
const Workflow = preload("res://scripts/creative_workflow_policy.gd")

var mode := OptionButton.new()
var request_state := Label.new()
var provider_status := Label.new()
var tabs := TabContainer.new()
var prompt := BoundedEdit.new()
var send_button := Button.new()
var stop_button := Button.new()
var notice := Label.new()
var search := LineEdit.new()
var messages := ItemList.new()
var message_text := TextEdit.new()
var message_page := Label.new()
var message_previous := Button.new()
var message_next := Button.new()
var search_notice := Label.new()
var objective := BoundedEdit.new()
var style := LineEdit.new()
var complexity := OptionButton.new()
var variation := SpinBox.new()
var destructive := CheckBox.new()
var pinned := BoundedEdit.new()
var palette := LineEdit.new()
var palette_picker := OptionButton.new()
var preserve := ItemList.new()
var focus_bounded := Button.new()
var brief_notice := Label.new()
var brief_apply := Button.new()
var brief_cancel := Button.new()
var proposal_title := Label.new()
var proposal_summary := TextEdit.new()
var stages := ItemList.new()
var proposal_page := Label.new()
var proposal_previous := Button.new()
var proposal_next := Button.new()
var approve_button := Button.new()
var revise_button := Button.new()
var skip_button := Button.new()
var preview_button := Button.new()
var proposal_copy := Button.new()
var revision_history := OptionButton.new()
var context_text := TextEdit.new()
var visual_context := TextureRect.new()
var visual_caption := Label.new()
var context_page := Label.new()
var context_previous := Button.new()
var context_next := Button.new()
var native_context := CheckBox.new()
var knowledge_context := CheckBox.new()
var recent_context := CheckBox.new()
var image_context := CheckBox.new()
var image_scope := OptionButton.new()
var authorize := CheckBox.new()
var examples := OptionButton.new()
var workflow_picker := OptionButton.new()
var workflow_label := Label.new()
var proposal_navigation := Button.new()
var review_button := Button.new()
var context_cancel := Button.new()
var approval_reason := Label.new()
var stage_toggle := CheckButton.new()
var stage_lens_actions := HFlowContainer.new()
var stage_preview_button := Button.new()
var whole_preview_button := Button.new()
var next_stage_inspect := Button.new()
var preview_caption := Label.new()
var inspect_cells := CheckButton.new()
var cell_row := HFlowContainer.new()
var cell_previous: Button
var cell_next: Button
var cell_number := SpinBox.new()
var cell_jump: Button
var cell_details := Label.new()
var operation_inspector := preload("res://scripts/art_batch_operation_inspector.gd").new()
var _cell_count := 0
var full_plan_toggle := CheckButton.new()
var questions_label := Label.new()
var resolve_button := Button.new()
var correction_button := Button.new()
var recovery_label := Label.new()
var correction_dialog := ConfirmationDialog.new()
var correction_edit := BoundedEdit.new()
var undo_button := Button.new()
var redo_button := Button.new()
var notebook_button := Button.new()
var notebook_dialog := AcceptDialog.new()
var notebook_list := ItemList.new()
var notebook_details := TextEdit.new()
var notebook_name := LineEdit.new()
var notebook_alignment := OptionButton.new()
var notebook_save := Button.new()
var notebook_reuse := Button.new()
var notebook_remove := Button.new()
var notebook_message := Label.new()
var plan_review_button := Button.new()
var plan_dialog := ConfirmationDialog.new()
var plan_review_text := TextEdit.new()
var plan_exact_details := CheckButton.new()
var _plan_review_value: Dictionary = {}
var _material_names: Dictionary = {}
var _notebook_entries: Array = []
var _notebook_ok := true
var _plan_fingerprint := ""
var _workflow_evidence_text := ""
var _workflow_mode := Workflow.DEFAULT_MODE
var _disclosure_ready := false
var _proposal_generation := -1
var _displayed_digest := ""
var _selected_stage_id := ""
var _inspected_revision_id := ""
var _recovery_text := ""
var _displayed_value: Dictionary = {}

var _ready_done := false
var _busy := false
var _can_approve := false
var _can_skip := false
var _brief: Dictionary = {}
var _brief_loading := false
var _preserve: Array = []
var _proposal: Dictionary = {}
var _proposal_text := ""
var _proposal_page_index := 0
var _proposal_json := ""
var _context: Dictionary = {}
var _context_full_text := ""
var _context_json := ""
var _context_page_index := 0
var _turns: Array = []
var _conversation_revision := -1
var _message_indices: Array[int] = []
var _message_index := -1
var _message_page_index := 0
var _search_generation := 0
var _search_cursor := -1
var _search_offset := 0
var _search_query := ""
var _search_loading := false
var _revision_values: Array = []
var last_search_slice_usec := 0
var max_search_slice_usec := 0

func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var header := HBoxContainer.new()
	for item: Dictionary in Workflow.modes(): workflow_picker.add_item(str(item.label))
	workflow_picker.fit_to_longest_item = false
	workflow_picker.custom_minimum_size.x = 120
	workflow_picker.item_selected.connect(func(index: int) -> void: set_workflow_mode(Workflow.MODE_IDS[index]))
	header.add_child(workflow_picker)
	for label: String in MODE_LABELS: mode.add_item(label)
	mode.item_selected.connect(_mode_changed)
	header.add_child(mode)
	provider_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	provider_status.clip_text = true
	provider_status.text = "Uses Art's configured provider"
	header.add_child(provider_status)
	add_child(header)
	var progress := HBoxContainer.new()
	workflow_label.text = "Ready to begin"
	workflow_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	workflow_label.clip_text = true
	progress.add_child(workflow_label)
	proposal_navigation.text = "View proposal"
	proposal_navigation.disabled = true
	proposal_navigation.pressed.connect(func() -> void: tabs.current_tab = 2)
	progress.add_child(proposal_navigation)
	notebook_button.text = "Saved proposals…"
	notebook_button.tooltip_text = "Keep reusable typed geometry locally. Reuse always observes and validates the current World."
	notebook_button.pressed.connect(_open_notebook)
	progress.add_child(notebook_button)
	add_child(progress)
	request_state.text = "Idle · no request sent"
	request_state.max_lines_visible = 2
	request_state.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	request_state.tooltip_text = request_state.text
	request_state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(request_state)
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(tabs)
	_build_conversation()
	_build_brief()
	_build_proposal()
	_build_context()
	prompt.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	prompt.custom_minimum_size.y = 48
	prompt.placeholder_text = "Discuss this World, propose a change, or refine the current proposal…"
	_bound_edit(prompt, MAX_PROMPT_CHARACTERS)
	add_child(prompt)
	var actions := HBoxContainer.new()
	send_button.text = "Send discussion"
	send_button.pressed.connect(_send)
	actions.add_child(send_button)
	stop_button.text = "Stop"
	stop_button.disabled = true
	stop_button.pressed.connect(func() -> void: cancel_requested.emit())
	actions.add_child(stop_button)
	var originals := Button.new()
	originals.text = "Conversation…"
	originals.tooltip_text = "Open complete original messages in Art's existing editable, paged conversation."
	originals.pressed.connect(func() -> void: conversation_requested.emit())
	actions.add_child(originals)
	examples.add_item("Offline examples…")
	examples.fit_to_longest_item = false
	examples.clip_text = true
	examples.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	examples.item_selected.connect(func(index: int) -> void:
		if index > 0: example_requested.emit(str(examples.get_item_metadata(index)))
		examples.select(0))
	actions.add_child(examples)
	add_child(actions)
	notice.max_lines_visible = 2
	notice.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice.text = "Discuss and preview never draw. Native construction needs explicit stage or finite-plan approval."
	notice.tooltip_text = notice.text
	add_child(notice)
	_ready_done = true
	set_brief(_brief)
	set_workflow_mode(Workflow.DEFAULT_MODE)
	_build_correction_dialog()
	_build_notebook_dialog()
	_build_plan_dialog()
	resized.connect(_sync_compact_layout)
	_sync_compact_layout()

func set_workflow_mode(value: String) -> void:
	var profile := Workflow.profile(value)
	_workflow_mode = str(profile.id)
	workflow_picker.select(Workflow.MODE_IDS.find(_workflow_mode))
	workflow_picker.tooltip_text = str(profile.description)
	stage_toggle.button_pressed = bool(profile.show_stage_details)
	full_plan_toggle.visible = _workflow_mode == "rapid"
	full_plan_toggle.set_pressed_no_signal(_workflow_mode != "rapid")
	stages.visible = stage_toggle.button_pressed
	stage_lens_actions.visible = stage_toggle.button_pressed
	skip_button.visible = bool(profile.show_advanced)
	authorize.visible = bool(profile.show_advanced)
	mode.visible = _workflow_mode in ["structured","advanced"]
	plan_review_button.visible = _workflow_mode in ["rapid","guided"]
	mode.select(MODES.find(str(profile.request_mode)))
	_mode_changed(mode.selected)
	if not _proposal.is_empty(): _show_proposal(_displayed_value if not _displayed_value.is_empty() else _proposal)
	workflow_mode_changed.emit(_workflow_mode)

func _build_correction_dialog() -> void:
	correction_dialog.title = "Local proposal correction · no model request"
	correction_dialog.ok_button_text = "Revalidate locally"
	correction_dialog.size = Vector2i(720,520)
	correction_dialog.min_size = Vector2i(420,300)
	var box := VBoxContainer.new()
	correction_dialog.add_child(box)
	_label(box,"Edit the typed proposal. Revalidation preserves all native bounds, palette, protection and source checks. The earlier admitted proposal remains available if this edit fails.")
	correction_edit.custom_minimum_size = Vector2(400,300)
	correction_edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	correction_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_bound_edit(correction_edit,131072)
	box.add_child(correction_edit)
	correction_dialog.confirmed.connect(func() -> void: proposal_correction_submitted.emit(correction_edit.text))
	add_child(correction_dialog)

func _open_correction() -> void:
	if _busy or revision_history.selected > 0: return
	correction_edit.text = _recovery_text if not _recovery_text.is_empty() else _proposal_json
	correction_dialog.popup_centered_clamped(Vector2i(720,520),0.9)

func set_recovery(text: String, reason: String) -> void:
	_recovery_text = text if text.to_utf8_buffer().size() <= 131072 else ""
	recovery_label.text = reason+"\nCorrect locally with no HTTP; failed edits preserve the earlier proposal." if not reason.is_empty() else ""
	recovery_label.visible = not reason.is_empty()
	if not reason.is_empty(): tabs.current_tab = 2

func show_conversation() -> void:
	tabs.current_tab = 0

func cancel_disclosure() -> void:
	authorize.button_pressed = false
	_disclosure_ready = false
	_sync_send_caption()

func _sync_compact_layout() -> void:
	# At the ordinary Art minimum, keep a usable scrolling page between the
	# fixed actions. Complete request/notice values remain in their tooltips.
	var visible_lines := 1 if size.y < 400.0 else 2
	for label: Label in [request_state, notice]:
		if label.max_lines_visible != visible_lines: label.max_lines_visible = visible_lines
	approval_reason.max_lines_visible = visible_lines
	approval_reason.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	prompt.custom_minimum_size.y = 32 if size.y < 400.0 else 48

func _tab(title_text: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.name = title_text
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.add_child(box)
	return box

func _scroll(parent: Control) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	parent.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	return box

func _label(parent: Control, text: String) -> Label:
	var value := Label.new()
	value.text = text
	value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(value)
	return value

func _button(parent: Control, text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func _reader(parent: Control, editor: TextEdit) -> void:
	editor.editable = false
	editor.add_theme_color_override("font_readonly_color", Color(0.88,0.92,0.96))
	editor.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	editor.size_flags_vertical = Control.SIZE_EXPAND_FILL
	editor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(editor)

func _pages(parent: Control, previous: Button, current: Label, next: Button, callback: Callable) -> void:
	var row := HBoxContainer.new()
	previous.text = "Previous part"
	previous.pressed.connect(callback.bind(-1))
	row.add_child(previous)
	current.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	current.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	current.clip_text = true
	row.add_child(current)
	next.text = "Next part"
	next.pressed.connect(callback.bind(1))
	row.add_child(next)
	parent.add_child(row)

func _build_conversation() -> void:
	var box := _tab("Conversation")
	search.placeholder_text = "Search this session's complete messages"
	search.max_length = 256
	search.text_changed.connect(func(_value: String) -> void: _rebuild_messages())
	box.add_child(search)
	search_notice.clip_text = true
	box.add_child(search_notice)
	var body := _scroll(box)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	messages.custom_minimum_size.y = 64
	messages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	messages.item_selected.connect(_message_selected)
	body.add_child(messages)
	message_text.custom_minimum_size.y = 64
	_reader(body, message_text)
	_pages(box, message_previous, message_page, message_next, _message_change_page)

func _build_brief() -> void:
	var box := _tab("Creative brief")
	var body := _scroll(box)
	_label(body, "Session brief · Apply pins the next request's creative constraints.")
	_label(body, "Objective")
	objective.custom_minimum_size.y = 64
	objective.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_bound_edit(objective, MAX_BRIEF_CHARACTERS)
	body.add_child(objective)
	var row := HBoxContainer.new()
	_label(row, "Style")
	style.max_length = 128
	style.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	style.placeholder_text = "e.g. industrial, monumental, organic"
	row.add_child(style)
	body.add_child(row)
	row = HBoxContainer.new()
	_label(row, "Complexity")
	for label: String in ["Sparse", "Balanced", "Dense"]: complexity.add_item(label)
	row.add_child(complexity)
	_label(row, "Variation")
	variation.min_value = 0
	variation.max_value = 1
	variation.step = 0.05
	variation.value = 0.25
	row.add_child(variation)
	destructive.text = "Allow destructive edits"
	destructive.tooltip_text = "Permission is still limited by the native authoring owner. Unavailable overwrite operations refuse."
	row.add_child(destructive)
	body.add_child(row)
	_label(body, "Allowed palette · material IDs separated by commas; empty uses current Art material.")
	palette.max_length = 256
	palette.placeholder_text = "58, 59"
	body.add_child(palette)
	var palette_row := HBoxContainer.new()
	palette_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	palette_picker.fit_to_longest_item = false
	palette_picker.clip_text = true
	palette_picker.add_item("Choose a material…")
	palette_row.add_child(palette_picker)
	_button(palette_row, "Add material", func() -> void:
		if palette_picker.selected > 0:
			var id := str(palette_picker.get_item_id(palette_picker.selected))
			palette.text = id if palette.text.strip_edges().is_empty() else palette.text + ", " + id)
	body.add_child(palette_row)
	_label(body, "Pinned constraints · one per line, up to 16; preserved across proposal revisions.")
	pinned.custom_minimum_size.y = 64
	pinned.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_bound_edit(pinned, 8192)
	body.add_child(pinned)
	_label(body, "Preserve these native rectangles")
	preserve.custom_minimum_size.y = 56
	body.add_child(preserve)
	var selection_actions := HFlowContainer.new()
	focus_bounded.text = "Focus 256 × 256"
	focus_bounded.tooltip_text = "Ask the Workbench owner for a bounded native region centred in the current view. The reported bounds are clipped to the World; no native write occurs."
	focus_bounded.pressed.connect(func() -> void: selection_requested.emit("bounded"))
	selection_actions.add_child(focus_bounded)
	_button(selection_actions, "Focus viewport", func() -> void: selection_requested.emit("viewport"))
	_button(selection_actions, "Use selection", func() -> void: selection_requested.emit("focus"))
	_button(selection_actions, "Protect selection", func() -> void: selection_requested.emit("preserve"))
	_button(selection_actions, "Remove protection", _remove_preserve)
	body.add_child(selection_actions)
	brief_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	brief_notice.max_lines_visible = 2
	box.add_child(brief_notice)
	row = HBoxContainer.new()
	brief_apply.text = "Apply brief"
	brief_apply.pressed.connect(_apply_brief)
	row.add_child(brief_apply)
	brief_cancel.text = "Cancel edits"
	brief_cancel.pressed.connect(func() -> void: set_brief(_brief); brief_notice.text = "Unapplied edits discarded.")
	row.add_child(brief_cancel)
	box.add_child(row)

func _build_proposal() -> void:
	var box := _tab("Proposal")
	proposal_title.text = "No proposal yet"
	proposal_title.clip_text = true
	box.add_child(proposal_title)
	var body := _scroll(box)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	revision_history.fit_to_longest_item = false
	revision_history.clip_text = true
	revision_history.item_selected.connect(_show_revision)
	body.add_child(revision_history)
	body.add_child(operation_inspector)
	operation_inspector.mount(_material_label)
	plan_review_button.text = "Review remaining plan…"
	plan_review_button.tooltip_text = "Review exact remaining stages and bounds, then separately approve this finite sequence. Each stage still requires fresh native validation and actual readback."
	plan_review_button.disabled = true
	plan_review_button.pressed.connect(func() -> void:
		if not _busy and bool(_proposal.get("can_review_plan",false)) and revision_history.selected == 0: plan_review_requested.emit())
	body.add_child(plan_review_button)
	full_plan_toggle.text = "Show complete proposal and preview"
	full_plan_toggle.toggled.connect(func(_enabled: bool) -> void:
		_selected_stage_id = ""
		if not _displayed_value.is_empty(): _show_proposal(_displayed_value))
	body.add_child(full_plan_toggle)
	stage_toggle.text = "Inspect individual stages"
	stage_toggle.toggled.connect(func(enabled: bool) -> void:
		stages.visible = enabled
		stage_lens_actions.visible = enabled
		if not enabled:
			_selected_stage_id = ""
			if not _displayed_value.is_empty(): _show_proposal(_displayed_value))
	body.add_child(stage_toggle)
	stages.custom_minimum_size.y = 40
	stages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stages.item_selected.connect(_show_stage)
	body.add_child(stages)
	stage_preview_button.text = "Preview selected stage"
	stage_preview_button.tooltip_text = "Show this stage's original prediction after its predecessors. Selection never changes native execution order."
	stage_preview_button.pressed.connect(func() -> void:
		var selected := stages.get_selected_items()
		if not stage_preview_button.disabled and not selected.is_empty():
			stage_preview_requested.emit(selected[0],int(_proposal.get("proposal_generation",-1))))
	stage_lens_actions.add_child(stage_preview_button)
	whole_preview_button.text = "Whole-plan preview"
	whole_preview_button.pressed.connect(func() -> void:
		if not whole_preview_button.disabled: stage_preview_requested.emit(-1,int(_proposal.get("proposal_generation",-1))))
	stage_lens_actions.add_child(whole_preview_button)
	next_stage_inspect.text = "Inspect next stage"
	next_stage_inspect.pressed.connect(func() -> void:
		var next := int(_proposal.get("current_stage",0))
		if next_stage_inspect.disabled or next < 0 or next >= stages.item_count: return
		stages.select(next)
		_show_stage(next)
		if not stage_preview_button.disabled:
			stage_preview_requested.emit(next,int(_proposal.get("proposal_generation",-1))))
	stage_lens_actions.add_child(next_stage_inspect)
	body.add_child(stage_lens_actions)
	preview_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	preview_caption.max_lines_visible = 2
	preview_caption.text = "Prepare a proposal to inspect its zero-write prediction."
	body.add_child(preview_caption)
	_build_cell_inspector(body)
	recovery_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	recovery_label.hide()
	body.add_child(recovery_label)
	questions_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	questions_label.hide()
	body.add_child(questions_label)
	resolve_button.text = "Accept listed questions as assumptions"
	resolve_button.tooltip_text = "Explicit owner decision only. No native fact or construction approval is created; the revised proposal must pass preview again."
	resolve_button.pressed.connect(func() -> void:
		if not _busy and bool(_proposal.get("can_resolve",false)) and revision_history.selected == 0: questions_resolved.emit())
	resolve_button.hide()
	body.add_child(resolve_button)
	proposal_summary.custom_minimum_size.y = 96
	_reader(body, proposal_summary)
	_pages(body, proposal_previous, proposal_page, proposal_next, _proposal_change_page)
	approval_reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	approval_reason.max_lines_visible = 2
	box.add_child(approval_reason)
	var row := HBoxContainer.new()
	preview_button.text = "Refresh preview"
	preview_button.pressed.connect(func() -> void: preview_requested.emit())
	row.add_child(preview_button)
	approve_button.text = "Approve next stage"
	approve_button.disabled = true
	approve_button.pressed.connect(func() -> void:
		if not _busy and _can_approve and revision_history.selected == 0: approve_requested.emit())
	row.add_child(approve_button)
	revise_button.text = "Revise"
	revise_button.pressed.connect(func() -> void:
		mode.select(2)
		_mode_changed(2)
		prompt.grab_focus())
	row.add_child(revise_button)
	skip_button.text = "Skip"
	skip_button.disabled = true
	skip_button.pressed.connect(func() -> void:
		if not _busy and _can_skip and revision_history.selected == 0: skip_requested.emit())
	row.add_child(skip_button)
	proposal_copy.text = "Copy"
	proposal_copy.tooltip_text = "Copy the complete structured proposal. This does not approve or execute it."
	proposal_copy.pressed.connect(func() -> void:
		if not _proposal_json.is_empty(): DisplayServer.clipboard_set(_proposal_json))
	row.add_child(proposal_copy)
	box.add_child(row)
	var recovery_actions := HFlowContainer.new()
	correction_button.text = "Edit / revalidate locally"
	correction_button.pressed.connect(_open_correction)
	recovery_actions.add_child(correction_button)
	undo_button.text = "Undo"
	undo_button.pressed.connect(func() -> void: if not _busy: history_requested.emit("undo"))
	recovery_actions.add_child(undo_button)
	redo_button.text = "Redo"
	redo_button.pressed.connect(func() -> void: if not _busy: history_requested.emit("redo"))
	recovery_actions.add_child(redo_button)
	# Secondary recovery tools scroll with detail, leaving native approval pinned.
	body.add_child(recovery_actions)

func _build_context() -> void:
	var box := _tab("Context")
	var body := _scroll(box)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var options := HFlowContainer.new()
	native_context.text = "Native cells"
	native_context.button_pressed = true
	options.add_child(native_context)
	knowledge_context.text = "Approved knowledge"
	options.add_child(knowledge_context)
	recent_context.text = "Session decisions"
	recent_context.button_pressed = true
	options.add_child(recent_context)
	image_context.text = "Rendered image"
	options.add_child(image_context)
	image_scope.add_item("Selected region")
	image_scope.add_item("Current viewport")
	options.add_child(image_scope)
	for toggle: CheckBox in [native_context, knowledge_context, recent_context, image_context]:
		toggle.toggled.connect(func(_on: bool) -> void: _invalidate_disclosure())
	image_scope.item_selected.connect(func(_index: int) -> void: _invalidate_disclosure())
	body.add_child(options)
	visual_context.custom_minimum_size.y = 128
	visual_context.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	visual_context.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	visual_context.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	visual_context.hide()
	body.add_child(visual_context)
	visual_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	visual_caption.max_lines_visible = 3
	visual_caption.hide()
	body.add_child(visual_caption)
	# The Workbench can scale an embedded Art window below 1:1. Retain a
	# readable disclosure surface beneath the lifecycle rows at ordinary size;
	# additional explanation and imagery scroll inside this existing page.
	context_text.custom_minimum_size.y = 256
	_reader(body, context_text)
	_pages(body, context_previous, context_page, context_next, _context_change_page)
	_label(body,"All parts belong to this one disclosure. Review once, then Approve and send once. Native construction always needs its own approval.")
	authorize.text = "I reviewed this context and allow it to be sent"
	authorize.tooltip_text = "Applies to the next explicit Send only. Native observations and rendered appearance are identified separately."
	box.add_child(authorize)
	var row := HBoxContainer.new()
	review_button.text = "Review context again"
	review_button.pressed.connect(_review_context)
	row.add_child(review_button)
	context_cancel.text = "Cancel request"
	context_cancel.pressed.connect(func() -> void:
		cancel_disclosure()
		_set_notice("Context review cancelled. The admitted proposal and acknowledged native results remain available.")
		if not _busy: tabs.current_tab = 2 if not _proposal.is_empty() else 0
		cancel_requested.emit())
	row.add_child(context_cancel)
	_button(row, "Copy context", func() -> void:
		if not _context_json.is_empty(): DisplayServer.clipboard_set(_context_json))
	box.add_child(row)

func _bound_edit(edit: Variant, limit: int) -> void:
	edit.set_meta("accepted_text", "")
	edit.intercept_paste = func(value: String, caret_index: int, _whole_line: bool, _one_line_each: bool) -> bool:
		var replaced: int = edit.get_selected_text(caret_index).length() if edit.has_selection(caret_index) else 0
		if edit.text.length() - replaced + value.length() > limit:
			_set_notice("This field admits %d characters. Paste was refused; existing text is unchanged." % limit)
			return true
		return false
	edit.text_changed.connect(func() -> void:
		if edit.text.length() > limit:
			var prior: String = str(edit.get_meta("accepted_text", ""))
			edit.text = prior
			_set_notice("This field admits %d characters; excess input was refused." % limit)
		else:
			edit.set_meta("accepted_text", edit.text))

func _mode_changed(index: int) -> void:
	_sync_send_caption()
	match MODES[clampi(index, 0, 3)]:
		"discuss": prompt.placeholder_text = "Ask about the admitted World context or discuss an idea…"
		"propose": prompt.placeholder_text = "Describe a construction. The proposal will need your review…"
		"develop": prompt.placeholder_text = "Refine the current proposal: taller, simpler, a different material…"
		"review": prompt.placeholder_text = "Review completed native work and suggest the next improvement…"

func _sync_send_caption() -> void:
	send_button.text = "Approve and send" if _disclosure_ready else "Review context"
	send_button.tooltip_text = "One explicitly authorized "+MODES[clampi(mode.selected,0,3)]+" request. Native construction is separately approved." if _disclosure_ready else "Prepare and inspect the exact context; this action sends no HTTP."

func _review_context() -> void:
	if _busy: return
	cancel_disclosure()
	tabs.current_tab = 3
	context_refresh_requested.emit(context_options())

func _send() -> void:
	if _busy: return
	if prompt.text.strip_edges().is_empty():
		_set_notice("Write a request first.")
		return
	if prompt.text.length() > MAX_PROMPT_CHARACTERS:
		_set_notice("The request is too long.")
		return
	if _brief_dirty():
		_set_notice("Apply or cancel the creative brief edits before sending.")
		tabs.current_tab = 1
		return
	if not _disclosure_ready and not authorize.button_pressed:
		_review_context()
		return
	var options := context_options()
	# This button is itself the one-shot owner authorization after the review.
	options.external_authorized = true
	_disclosure_ready = false
	_sync_send_caption()
	request_submitted.emit(MODES[mode.selected], prompt.text, _brief.duplicate(true), options)
	authorize.button_pressed = false

func context_options() -> Dictionary:
	return {"native": native_context.button_pressed, "knowledge": knowledge_context.button_pressed,
		"recent": recent_context.button_pressed, "image": image_context.button_pressed,
		"image_scope": "selected" if image_scope.selected == 0 else "viewport",
		"external_authorized": authorize.button_pressed,
		"inspected_digest": str(_context.get("digest", ""))}

func _invalidate_disclosure() -> void:
	authorize.button_pressed = false
	_disclosure_ready = false
	_sync_send_caption()
	if tabs.current_tab == 3: _set_notice("Next-request disclosure changed. Review it before sending. The admitted proposal keeps its own capture.")

func set_provider_capabilities(value: Dictionary) -> void:
	var label := str(value.get("label", "Art provider"))
	var category := str(value.get("endpoint_category", value.get("category", "unverified endpoint")))
	provider_status.text = label + " · " + category
	provider_status.tooltip_text = "Uses the existing Art provider and credentials.\n" + JSON.stringify(value, "\t")

func set_request_state(value: Variant, busy: bool = false) -> void:
	var state: Dictionary = value if value is Dictionary else {"message": str(value), "busy": busy}
	_busy = bool(state.get("busy", busy))
	request_state.text = str(state.get("message", state.get("status", "Idle"))).left(512)
	request_state.tooltip_text = str(state.get("message", state.get("status", "Idle")))
	send_button.disabled = _busy
	stop_button.disabled = not _busy and not bool(state.get("can_stop", false))
	approve_button.disabled = _busy or not _can_approve or revision_history.selected > 0
	skip_button.disabled = _busy or not _can_skip or revision_history.selected > 0
	examples.disabled = _busy
	notebook_button.disabled = _busy
	notebook_save.disabled = _busy or not _notebook_ok or _displayed_digest.is_empty()
	notebook_reuse.disabled = _busy or not _notebook_ok or notebook_list.get_selected_items().is_empty()
	notebook_remove.disabled = notebook_reuse.disabled
	plan_review_button.disabled = _busy or revision_history.selected > 0 or not bool(_proposal.get("can_review_plan",false))
	review_button.disabled = _busy
	correction_button.disabled = _busy or (_proposal_json.is_empty() and _recovery_text.is_empty()) or revision_history.selected > 0
	undo_button.disabled = _busy
	redo_button.disabled = _busy
	_sync_stage_preview_controls()
	if state.get("workflow") is Dictionary:
		var workflow: Dictionary = state.workflow
		var sent := int(state.get("model_request_count",0))
		workflow_label.text = str(workflow.get("label","Ready to begin"))+" · %d request%s sent" % [sent,"" if sent==1 else "s"]
		workflow_label.tooltip_text = str(workflow.get("summary",""))
		var evidence_text := str(workflow.get("evidence_text",""))
		if sent>0 and not bool(workflow.get("evidence",{}).get("request_dispatched",false)):
			evidence_text = evidence_text.replace("Request: not dispatched","Next request: not dispatched")
		_workflow_evidence_text = evidence_text
		_set_notice(evidence_text)

func set_brief(value: Dictionary) -> void:
	_brief = value.duplicate(true)
	if not _ready_done: return
	_brief_loading = true
	objective.text = str(_brief.get("objective", ""))
	style.text = str(_brief.get("style", ""))
	complexity.select(maxi(0, ["sparse", "balanced", "dense"].find(str(_brief.get("complexity", "balanced")))))
	variation.value = float(_brief.get("variation", 0.25))
	destructive.button_pressed = bool(_brief.get("allow_destructive", false))
	var pins: Array[String] = []
	for item: Variant in _brief.get("pinned_constraints", []): pins.append(str(item))
	pinned.text = "\n".join(pins)
	var ids: Array[String] = []
	for item: Variant in _brief.get("palette", []): ids.append(str(item))
	palette.text = ", ".join(ids)
	_preserve = _brief.get("preserve", []).duplicate(true)
	_rebuild_preserve()
	brief_notice.text = "Brief applies within this game session. A new session begins without execution approvals."
	_brief_loading = false

func _draft_brief() -> Dictionary:
	var answer := _brief.duplicate(true)
	answer.objective = objective.text
	answer.style = style.text
	answer.complexity = ["sparse", "balanced", "dense"][complexity.selected]
	answer.variation = variation.value
	answer.allow_destructive = destructive.button_pressed
	answer.pinned_constraints = []
	for line: String in pinned.text.split("\n"):
		if not line.strip_edges().is_empty(): answer.pinned_constraints.append(line.strip_edges())
	answer.palette = []
	if not palette.text.strip_edges().is_empty():
		for token: String in palette.text.split(","):
			var id_text := token.strip_edges()
			if not id_text.is_valid_int(): return {"ui_error": "Palette entries must be material IDs separated by commas."}
			var id := int(id_text)
			if id < 0 or id > 65535: return {"ui_error": "Material IDs must be within 0–65535; the host checks actual availability."}
			if not answer.palette.has(id): answer.palette.append(id)
	answer.preserve = _preserve.duplicate(true)
	return answer

func _brief_dirty() -> bool:
	if _brief_loading: return false
	var draft := _draft_brief()
	var canonical := _brief.duplicate(true)
	for entry: Array in [["objective", ""], ["style", ""], ["complexity", "balanced"], ["variation", 0.25],
		["allow_destructive", false], ["pinned_constraints", []], ["palette", []], ["preserve", []]]:
		if not canonical.has(entry[0]): canonical[entry[0]] = entry[1]
	return draft != canonical

func _apply_brief() -> void:
	var draft := _draft_brief()
	if draft.has("ui_error"):
		brief_notice.text = str(draft.ui_error)
		return
	if draft.objective.length() > MAX_BRIEF_CHARACTERS or draft.pinned_constraints.size() > 16 or draft.palette.size() > 32 or draft.preserve.size() > 32:
		brief_notice.text = "Brief capacity exceeded: objective 4096 characters, 16 pins, 32 materials and 32 protected rectangles."
		return
	for constraint: String in draft.pinned_constraints:
		if constraint.length() > 512:
			brief_notice.text = "Each pinned constraint admits at most 512 characters."
			return
	set_brief(draft)
	authorize.button_pressed = false
	brief_applied.emit(draft.duplicate(true))
	brief_notice.text = "Brief applied. Earlier proposal approvals must be checked against these constraints."

func add_preserved_region(region: Variant) -> void:
	var rect: Array = []
	if region is Rect2i: rect = [region.position.x, region.position.y, region.size.x, region.size.y]
	elif region is Array and region.size() == 4: rect = region.duplicate()
	if rect.size() != 4 or int(rect[2]) <= 0 or int(rect[3]) <= 0:
		_set_notice("Select a nonempty native rectangle first.")
		return
	if _preserve.size() >= 32:
		_set_notice("The brief already has 32 protected rectangles.")
		return
	if not _preserve.has(rect): _preserve.append(rect)
	_rebuild_preserve()
	brief_notice.text = "Protection added to the brief draft. Apply it to pin the constraint."

func _rebuild_preserve() -> void:
	preserve.clear()
	for rect: Array in _preserve:
		if rect.size() == 4: preserve.add_item("x %s · y %s · %s × %s cells" % rect)

func _remove_preserve() -> void:
	var selected := preserve.get_selected_items()
	if selected.is_empty(): return
	_preserve.remove_at(int(selected[0]))
	_rebuild_preserve()

func set_context_inspection(value: Dictionary) -> void:
	_context = value.duplicate(true)
	authorize.button_pressed = false
	var inspector: Variant = value.get("inspector", value)
	_context_json = JSON.stringify(inspector, "\t")
	_context_full_text = "Readable summary. Copy context retains the complete admitted JSON, including nested detail.\n\n" + _readable(inspector)
	if _context_json.length() > MAX_CONTEXT_CHARACTERS or _context_full_text.length() > MAX_CONTEXT_CHARACTERS:
		_context_full_text = "Context inspector exceeded its display contract. No disclosure authorization is available."
		_context_json = ""
		_context = {}
	_context_page_index = 0
	_render_page(_context_full_text, _context_page_index, context_text, context_page, context_previous, context_next)
	# Preparing future context after admission/readback is not owner review.
	_disclosure_ready = bool(value.get("review_requested",false)) and not _context.is_empty() and not str(_context.get("digest","")).is_empty()
	_sync_send_caption()
	if _disclosure_ready: tabs.current_tab = 3
	context_page.tooltip_text = "Pagination of one disclosure, not separate requests or approvals."

func set_proposal(value: Dictionary, lineage: Array = []) -> void:
	var previous_digest := str(_proposal.get("proposal_digest",JSON.stringify(_proposal.get("proposal",{})).sha256_text()))
	var historical_key := ""
	if revision_history.selected > 0 and revision_history.selected <= _revision_values.size():
		historical_key = _revision_key(_revision_values[revision_history.selected-1])
	_proposal = value.duplicate(true)
	_proposal_json = JSON.stringify(value.get("proposal", value), "\t")
	if _proposal_json.length() > MAX_PROPOSAL_CHARACTERS:
		_proposal = {}
		_proposal_json = ""
		_can_approve = false
		_can_skip = false
		approve_button.disabled = true
		skip_button.disabled = true
		_set_notice("Proposal exceeds the UI contract; the original message remains in Conversation.")
		return
	_can_approve = bool(value.get("can_approve", false))
	_can_skip = bool(value.get("can_skip", false))
	_revision_values = lineage.slice(maxi(0, lineage.size() - 64)).duplicate(true)
	revision_history.clear()
	revision_history.add_item("Current proposal")
	var retained_revision := 0
	for item: Dictionary in _revision_values:
		revision_history.add_item(str(item.get("label", item.get("id", "Earlier revision"))).left(128))
		if not historical_key.is_empty() and _revision_key(item) == historical_key:
			retained_revision = revision_history.item_count-1
	revision_history.select(retained_revision)
	operation_inspector.set_history(retained_revision > 0)
	_show_proposal(value if retained_revision == 0 else _revision_values[retained_revision-1].get("snapshot",_revision_values[retained_revision-1]))
	set_preview_inspection(str(value.get("preview_inspection","Prediction is available after complete preview.")) if retained_revision == 0 else "Earlier revision: read-only geometry; no current-source overlay or native approval.")
	proposal_navigation.disabled = false
	proposal_navigation.text = "View proposal"
	proposal_navigation.tooltip_text = "%d admitted stages and zero-write preview; conversation alone is not construction." % value.get("stages",[]).size()
	preview_button.disabled = _busy or not bool(value.get("can_refresh",true)) or retained_revision > 0
	preview_button.tooltip_text = "Refresh the original zero-write preview." if not preview_button.disabled else "After verified construction, approve the next stage directly. Refresh applies only before stage 1 on its original source."
	resolve_button.visible = not value.get("proposal",{}).get("unresolved",[]).is_empty()
	resolve_button.disabled = _busy or not bool(value.get("can_resolve",false)) or retained_revision > 0
	questions_label.visible = resolve_button.visible
	questions_label.text = "Owner decisions / uncertainty (not native facts)\n"+_readable(value.get("proposal",{}).get("unresolved",[]))
	approval_reason.text = "Earlier revisions are read-only. Return to Current proposal for construction." if retained_revision > 0 else str(value.get("approval_reason",""))
	if approval_reason.text.is_empty() and _can_approve:
		approval_reason.text = "Next: approve stage %d/%d. This writes native materials incrementally; Stop and Undo remain available." % [int(value.get("current_stage",0))+1,value.get("stages",[]).size()]
	var current_digest := str(value.get("proposal_digest",JSON.stringify(value.get("proposal",{})).sha256_text()))
	if previous_digest != current_digest and bool(Workflow.profile(_workflow_mode).auto_focus_proposal): tabs.current_tab = 2
	set_request_state({"message": request_state.text, "busy": _busy})

func _revision_key(item: Dictionary) -> String:
	var snapshot: Dictionary = item.get("snapshot",item)
	return str(snapshot.get("proposal_digest",JSON.stringify(snapshot.get("proposal",snapshot)).sha256_text()))

func _show_proposal(value: Dictionary) -> void:
	var actual: Dictionary = value.get("proposal", value)
	var digest := str(value.get("proposal_digest",JSON.stringify(actual).sha256_text()))
	var same_revision := digest == _displayed_digest
	var old_page := _proposal_page_index if same_revision else 0
	var old_scroll := proposal_summary.scroll_vertical if same_revision else 0.0
	var list_scroll := stages.get_v_scroll_bar().value if same_revision else 0.0
	var selected_id := _selected_stage_id if same_revision else ""
	_displayed_digest = digest
	_displayed_value = value.duplicate(true)
	# Copy follows the displayed revision and contains its reusable typed payload.
	# Host budgets, preview estimates and receipts remain inspection data.
	_proposal_json = JSON.stringify(actual, "\t")
	if _proposal_json.length() > MAX_PROPOSAL_CHARACTERS: _proposal_json = ""
	proposal_copy.disabled = _proposal_json.is_empty()
	proposal_title.text = str(actual.get("title", "Authoring proposal")).left(256)
	proposal_title.tooltip_text = str(actual.get("title", "Authoring proposal"))
	stages.clear()
	var list: Array = value.get("stages", actual.get("stages", []))
	var retained_stage := -1
	for stage: Dictionary in list:
		var state := str(value.get("stage_status",{}).get(str(stage.get("id","")),"proposed"))
		var next := " · NEXT" if stages.item_count == int(value.get("current_stage",-1)) else ""
		stages.add_item("%s · %s · %s%s" % [str(stage.get("id", "")), str(stage.get("title", "Stage")).left(100),state,next])
		var detail := stage.duplicate(true)
		for prediction: Dictionary in value.get("preview",{}).get("stages",[]):
			if str(prediction.get("id","")) == str(stage.get("id","")):
				for key: String in ["requested","predicted_changed","predicted_unchanged","conflicts","introduced","removed"]:
					if prediction.has(key): detail[key] = prediction[key]
		for receipt: Dictionary in value.get("native_results",[]):
			if str(receipt.get("stage","")) == str(stage.get("id","")): detail.native_result = receipt.duplicate(true)
		stages.set_item_metadata(stages.item_count - 1, detail)
		if str(stage.get("id","")) == selected_id: retained_stage = stages.item_count-1
	stages.get_v_scroll_bar().value = list_scroll
	_proposal_text = str(actual.get("summary", "Review the proposed native changes."))
	_proposal_text += "\n\n%d ordered native stage%s" % [list.size(), "" if list.size() == 1 else "s"]
	_proposal_text += "\n\nHost-computed scope\n" + _readable(value.get("budget", {}))
	if not value.get("diff", {}).is_empty():
		_proposal_text += "\n\nChanges from the previous proposal\n" + _readable(value.get("diff", {}))
	if not value.get("warnings", []).is_empty():
		_proposal_text += "\n\nReview before approval\n" + _readable(value.get("warnings", []))
	if not str(value.get("error", "")).is_empty():
		_proposal_text += "\n\nRefused\n" + str(value.error)
	_proposal_text += "\n\nPreview legend: cyan additions · amber replacements · red removals. Estimates are not completed work. Native approval may cover one stage or an explicitly reviewed finite plan; every stage still needs verified native readback."
	if value.has("preview"): _proposal_text += "\n\nNative preview\n" + (_readable(value.preview) if _workflow_mode=="advanced" else _preview_overview(value))
	if not value.get("native_results",[]).is_empty(): _proposal_text += "\n\nActual native results (not predictions)\n"+(_readable(value.native_results) if _workflow_mode=="advanced" else _native_overview(value.native_results))
	if _workflow_mode == "rapid" and not full_plan_toggle.button_pressed and selected_id.is_empty():
		var current := int(value.get("current_stage",0))
		_proposal_text = str(actual.get("summary",""))+"\n\n%d stages · %d expanded operations · %d candidate cells\n" % [list.size(),int(value.get("budget",{}).get("operations",0)),int(value.get("budget",{}).get("candidate_cells",0))]
		if current < list.size():
			var next_stage: Dictionary = list[current]
			_proposal_text += "NEXT · stage %d/%d · %s\n" % [current+1,list.size(),str(next_stage.get("title",next_stage.get("id","")))]
			var predictions: Array = value.get("preview",{}).get("stages",[])
			if current < predictions.size(): _proposal_text += "Predicted: %d requested · %d changed cells.\n" % [int(predictions[current].get("requested",0)),int(predictions[current].get("predicted_changed",0))]
		else: _proposal_text += "All stages completed; see native result and Undo/Redo.\n"
		_proposal_text += "Approve each stage separately, or review and approve the finite remaining plan. Actual material readback verifies every stage before continuation.\nCyan additions · amber replacements · red removals.\nEnable complete proposal or Inspect stages for detail."
	if not same_revision and stage_toggle.button_pressed and not list.is_empty():
		retained_stage = clampi(int(value.get("current_stage",0)),0,list.size()-1)
	if retained_stage >= 0:
		stages.select(retained_stage)
		_show_stage(retained_stage)
	else: _selected_stage_id = ""
	_proposal_page_index = clampi(old_page,0,maxi(0,ceili(float(_proposal_text.length())/PAGE_CHARACTERS)-1))
	_render_page(_proposal_text, _proposal_page_index, proposal_summary, proposal_page, proposal_previous, proposal_next)
	proposal_summary.scroll_vertical = old_scroll

func _show_revision(index: int) -> void:
	operation_inspector.set_history(index > 0)
	_selected_stage_id = ""
	if index <= 0:
		_show_proposal(_proposal)
		approve_button.disabled = _busy or not _can_approve
		skip_button.disabled = _busy or not _can_skip
		plan_review_button.disabled = _busy or not bool(_proposal.get("can_review_plan",false))
		set_preview_inspection(str(_proposal.get("preview_inspection","Prediction hidden; choose a current-stage preview.")))
		_sync_stage_preview_controls()
		approval_reason.text = str(_proposal.get("approval_reason",""))
		_set_notice(_workflow_evidence_text)
		return
	var item: Dictionary = _revision_values[index - 1]
	_show_proposal(item.get("snapshot", item))
	approve_button.disabled = true
	skip_button.disabled = true
	plan_review_button.disabled = true
	stage_preview_cleared.emit()
	set_preview_inspection("Earlier revision: read-only geometry; no current-source overlay or native approval.")
	_sync_stage_preview_controls()
	approval_reason.text = "Earlier revisions are read-only. Return to Current proposal for construction."
	_set_notice("Viewing an earlier proposal. Historical revisions do not carry execution approval.")

func _show_stage(index: int) -> void:
	if index < 0 or index >= stages.item_count: return
	var stage: Dictionary = stages.get_item_metadata(index)
	_selected_stage_id = str(stage.get("id",""))
	_proposal_text = str(stage.get("title", "Construction stage")) + "\n"
	_proposal_text += "Stage " + str(stage.get("id", "")) + "\n"
	_proposal_text += "State: "+str(_displayed_value.get("stage_status",{}).get(_selected_stage_id,"proposed"))+"\n"
	var next_stage := int(_displayed_value.get("current_stage",0))
	_proposal_text += "Inspecting stage %d. " % [index+1]
	if next_stage >= stages.item_count:
		_proposal_text += "All native stages have verified receipts; the current source still matches.\n" if bool(_displayed_value.get("source_current",false)) else "All original stages have verified receipts; later history or edits require a fresh inspection of current material.\n"
	else:
		_proposal_text += "Native approval targets stage %d. Inspection does not change execution order.\n" % [next_stage+1]
	if not stage.get("depends_on", []).is_empty():
		_proposal_text += "After: " + _readable(stage.depends_on) + "\n"
	_proposal_text += "\nHost budget\n" + _readable(stage.get("budget", {}))
	for key: String in ["scope", "bounds", "materials", "protected_conflicts", "requested", "predicted_changed", "predicted_unchanged", "conflicts", "introduced", "removed"]:
		if stage.has(key):
			var shown := _region_label(stage[key]) if key in ["scope","bounds"] else (_material_list(stage[key]) if key=="materials" else _readable(stage[key]))
			_proposal_text += "\n\n" + key.replace("_", " ").capitalize() + "\n" + shown
	var geometry: Array = stage.get("operations", [])
	if not geometry.is_empty():
		_proposal_text += "\n\n%d native geometry operation%s" % [geometry.size(), "" if geometry.size() == 1 else "s"]
		for operation: Dictionary in geometry.slice(0, 16):
			_proposal_text += "\n• " + str(operation.get("shape", "operation")).capitalize() + " · " + _material_label(int(operation.get("material",-1)))
		if geometry.size() > 16: _proposal_text += "\nAdditional operations remain in the complete copied proposal."
	_proposal_text += "\n\nThese are proposed changes. Only the native owner can confirm completion."
	if stage.has("native_result"):
		_proposal_text += "\n\nActual native result / readback\n"+_readable(stage.native_result)
	_proposal_page_index = 0
	_render_page(_proposal_text, 0, proposal_summary, proposal_page, proposal_previous, proposal_next)
	_sync_stage_preview_controls()

func set_receipt(value: Dictionary) -> void:
	_set_notice("Native result · %s · %s changed · %s" % [str(value.get("status", "unknown")),
		str(value.get("changed", "?")), str(value.get("reason", "")).left(240)])
	set_request_state({"message": notice.text, "busy": bool(value.get("active", false))})

func set_examples(values: Array) -> void:
	examples.clear()
	examples.add_item("Offline examples…")
	for value: Dictionary in values:
		examples.add_item(str(value.get("title", value.get("id", "Example"))).left(96))
		examples.set_item_metadata(examples.item_count - 1, str(value.get("id", "")))

func set_conversation(turns: Array, revision: int = -1) -> void:
	if revision >= 0 and revision == _conversation_revision and turns.size() == _turns.size(): return
	_conversation_revision = revision
	# Read-only shallow snapshot: never deep-copy multi-megabyte strings for a view.
	_turns = turns.duplicate()
	_rebuild_messages()

func _rebuild_messages() -> void:
	if not _ready_done: return
	_search_generation += 1
	_search_cursor = _turns.size() - 1
	_search_offset = 0
	_search_query = search.text.strip_edges()
	_message_indices.clear()
	messages.clear()
	_message_index = -1
	message_text.text = ""
	_search_loading = true
	_search_slice.call_deferred(_search_generation)

func _search_slice(generation: int) -> void:
	if generation != _search_generation or not is_inside_tree(): return
	var began := Time.get_ticks_usec()
	var scanned := 0
	while _search_cursor >= 0 and _message_indices.size() < MAX_MESSAGE_MATCHES:
		var turn: Dictionary = _turns[_search_cursor]
		var content: String = str(turn.get("content", ""))
		var match_found := _search_query.is_empty()
		var finished_entry := match_found
		if not match_found:
			# Overlap by query length preserves matches crossing page boundaries.
			var length := mini(4096, maxi(0, content.length() - _search_offset))
			var part := content.substr(_search_offset, length + _search_query.length())
			match_found = part.containsn(_search_query) or str(turn.get("role", "")).containsn(_search_query)
			_search_offset += length
			scanned += maxi(1, length)
			finished_entry = match_found or _search_offset >= content.length()
		if match_found:
			_message_indices.append(_search_cursor)
			messages.add_item("%d · %s · %s" % [_search_cursor + 1, str(turn.get("role", "message")),
				content.left(96).replace("\n", " ").replace("\r", " ")])
		if finished_entry:
			_search_cursor -= 1
			_search_offset = 0
		if Time.get_ticks_usec() - began >= SEARCH_BUDGET_USEC or scanned >= SEARCH_CHARACTERS_PER_SLICE or messages.item_count % 32 == 0 and messages.item_count > 0:
			break
	last_search_slice_usec = Time.get_ticks_usec() - began
	max_search_slice_usec = maxi(max_search_slice_usec, last_search_slice_usec)
	_search_loading = _search_cursor >= 0 and _message_indices.size() < MAX_MESSAGE_MATCHES
	search_notice.text = "%d matching messages%s" % [_message_indices.size(),
		" · searching complete text…" if _search_loading else (" · newest 128; refine search" if _search_cursor >= 0 else " · complete")]
	if _search_loading:
		await get_tree().process_frame
		if generation == _search_generation: _search_slice(generation)
	elif not _message_indices.is_empty():
		messages.select(0)
		_message_selected(0)

func _message_selected(index: int) -> void:
	if index < 0 or index >= _message_indices.size(): return
	_message_index = _message_indices[index]
	_message_page_index = 0
	_show_message()

func _show_message() -> void:
	if _message_index < 0 or _message_index >= _turns.size(): return
	var text := str(_turns[_message_index].get("content", ""))
	_render_page(text, _message_page_index, message_text, message_page, message_previous, message_next)

func _message_change_page(direction: int) -> void:
	if _message_index < 0 or _message_index >= _turns.size(): return
	var text := str(_turns[_message_index].get("content", ""))
	_message_page_index = clampi(_message_page_index + direction, 0, maxi(0, ceili(float(text.length()) / PAGE_CHARACTERS) - 1))
	_show_message()

func _proposal_change_page(direction: int) -> void:
	_proposal_page_index = clampi(_proposal_page_index + direction, 0, maxi(0, ceili(float(_proposal_text.length()) / PAGE_CHARACTERS) - 1))
	_render_page(_proposal_text, _proposal_page_index, proposal_summary, proposal_page, proposal_previous, proposal_next)

func _context_change_page(direction: int) -> void:
	_context_page_index = clampi(_context_page_index + direction, 0, maxi(0, ceili(float(_context_full_text.length()) / PAGE_CHARACTERS) - 1))
	_render_page(_context_full_text, _context_page_index, context_text, context_page, context_previous, context_next)

func _render_page(text: String, index: int, editor: TextEdit, label: Label, previous: Button, next: Button) -> void:
	var count := maxi(1, ceili(float(text.length()) / PAGE_CHARACTERS))
	editor.text = text.substr(index * PAGE_CHARACTERS, PAGE_CHARACTERS)
	label.text = "Part %d / %d" % [index + 1, count]
	previous.disabled = index <= 0
	next.disabled = index + 1 >= count

func _set_notice(value: String) -> void:
	notice.text = value.left(512)
	notice.tooltip_text = value

func set_material_options(values: Array) -> void:
	palette_picker.clear()
	_material_names.clear()
	palette_picker.add_item("Choose a material…", -1)
	for value: Dictionary in values:
		var id := int(value.get("id", -1))
		if id >= 0:
			_material_names[id] = str(value.get("name","Material"))
			palette_picker.add_item("%s (%d)" % [_material_names[id], id], id)
	palette_picker.select(0)

func _readable(value: Variant, depth: int = 0) -> String:
	if depth >= 5: return "More detail is retained in the complete structured copy."
	if value is Dictionary:
		var lines: Array[String] = []
		for key: Variant in value:
			lines.append(str(key).replace("_", " ").capitalize() + ": " + _readable(value[key], depth + 1))
		return "\n".join(lines) if not lines.is_empty() else "None"
	if value is Array or value is PackedStringArray:
		var lines: Array[String] = []
		for item: Variant in value: lines.append("• " + _readable(item, depth + 1))
		return "\n".join(lines) if not lines.is_empty() else "None"
	if value is bool: return "Yes" if value else "No"
	return str(value)

func set_visual_context(capture: Image, caption: String) -> void:
	authorize.button_pressed = false
	visual_context.texture = null
	visual_context.hide()
	visual_caption.hide()
	if capture == null or capture.is_empty(): return
	if capture.get_width() > 1024 or capture.get_height() > 1024:
		_set_notice("Visual context exceeds the bounded preview contract.")
		return
	visual_context.texture = ImageTexture.create_from_image(capture)
	visual_context.show()
	visual_caption.text = caption.left(256) + "\nRendered appearance; native material observations remain separate."
	visual_caption.tooltip_text = caption
	visual_caption.show()


func _build_notebook_dialog() -> void:
	notebook_dialog.title = "Saved Art proposals · local typed geometry"
	notebook_dialog.ok_button_text = "Close"
	notebook_dialog.min_size = Vector2i(420,380)
	var box := VBoxContainer.new()
	notebook_dialog.add_child(box)
	_label(box,"Saved proposals contain geometry and authored text only. Reuse captures the current region, applies the current palette and protection, and creates a new zero-write preview. It does not restore a World or any previous approval.")
	notebook_list.custom_minimum_size.y = 90
	notebook_list.item_selected.connect(_show_notebook_entry)
	box.add_child(notebook_list)
	notebook_details.custom_minimum_size.y = 100
	_reader(box,notebook_details)
	notebook_alignment.add_item("Use original coordinates")
	notebook_alignment.add_item("Align original region to selected region")
	notebook_alignment.tooltip_text = "Translation only; no scaling or region expansion. The saved footprint must fit the selected authorization region."
	box.add_child(notebook_alignment)
	var reuse_row := HFlowContainer.new()
	notebook_reuse.text = "Reuse with fresh preview"
	notebook_reuse.pressed.connect(func() -> void:
		var selected := notebook_list.get_selected_items()
		if not _busy and not selected.is_empty() and _notebook_ok:
			notebook_reuse_requested.emit(str(_notebook_entries[selected[0]].id),notebook_alignment.selected==1))
	reuse_row.add_child(notebook_reuse)
	notebook_remove.text = "Remove saved entry"
	notebook_remove.tooltip_text = "Remove this notebook entry only. Current geometry, native World and history are unchanged."
	notebook_remove.pressed.connect(func() -> void:
		var selected := notebook_list.get_selected_items()
		if not _busy and not selected.is_empty() and _notebook_ok:
			notebook_delete_requested.emit(str(_notebook_entries[selected[0]].id)))
	reuse_row.add_child(notebook_remove)
	box.add_child(reuse_row)
	var save_row := HBoxContainer.new()
	notebook_name.placeholder_text = "Name for the displayed proposal"
	notebook_name.max_length = 128
	notebook_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_row.add_child(notebook_name)
	notebook_save.text = "Save displayed proposal"
	notebook_save.pressed.connect(func() -> void:
		if not _busy and _notebook_ok and not _displayed_digest.is_empty():
			notebook_save_requested.emit(_displayed_digest,notebook_name.text))
	save_row.add_child(notebook_save)
	box.add_child(save_row)
	notebook_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(notebook_message)
	add_child(notebook_dialog)

func _open_notebook() -> void:
	if _busy: return
	notebook_name.text = str(_displayed_value.get("proposal",{}).get("title","")).left(128)
	notebook_requested.emit()
	notebook_dialog.popup_centered_clamped(Vector2i(680,560),0.9)

func set_notebook(value: Dictionary, message: String = "") -> void:
	var prior := ""
	var selected := notebook_list.get_selected_items()
	if not selected.is_empty() and selected[0] < _notebook_entries.size():
		prior = str(_notebook_entries[selected[0]].id)
	_notebook_ok = bool(value.get("ok",false))
	_notebook_entries = value.get("entries",[]).duplicate(true) if _notebook_ok else []
	notebook_list.clear()
	var retained := -1
	for entry: Dictionary in _notebook_entries:
		notebook_list.add_item(str(entry.label)+" · %d stages" % entry.proposal.stages.size())
		if str(entry.id)==prior: retained = notebook_list.item_count-1
	notebook_button.text = "Saved proposals (%d)…" % _notebook_entries.size()
	notebook_message.text = message if not message.is_empty() else \
		("%d / 24 saved locally · no external transmission, World snapshot or construction permission." % _notebook_entries.size() if _notebook_ok else str(value.get("error","Notebook unavailable.")))
	notebook_details.text = "Save the displayed admitted proposal to reuse its typed geometry in this or another session." if _notebook_entries.is_empty() else ""
	if not _notebook_entries.is_empty():
		notebook_list.select(maxi(0,retained))
		_show_notebook_entry(maxi(0,retained))
	notebook_save.disabled = _busy or not _notebook_ok or _displayed_digest.is_empty()
	notebook_reuse.disabled = _busy or not _notebook_ok or _notebook_entries.is_empty()
	notebook_remove.disabled = notebook_reuse.disabled

func _show_notebook_entry(index: int) -> void:
	if index < 0 or index >= _notebook_entries.size(): return
	var entry: Dictionary = _notebook_entries[index]
	var proposal: Dictionary = entry.proposal
	notebook_details.text = str(entry.label)+"\n"+str(proposal.get("summary",""))+"\n\nOriginal region · "+str(proposal.region)+"\n"
	for stage: Dictionary in proposal.stages:
		notebook_details.text += "• "+str(stage.title)+" · %d typed operations\n" % stage.operations.size()
	notebook_details.text += "\nSaved "+str(entry.saved_at_utc)+" UTC · geometry "+str(entry.id).left(12)+"\nFresh admission will enforce current native source, palette, protection and bounds. Existing native construction is not undone."
	notebook_reuse.disabled = _busy or not _notebook_ok
	notebook_remove.disabled = notebook_reuse.disabled

func _build_plan_dialog() -> void:
	plan_dialog.title = "Review finite native construction"
	plan_dialog.min_size = Vector2i(420,340)
	var box := VBoxContainer.new()
	plan_dialog.add_child(box)
	_label(box,"This approval covers only the stages below, for at most two minutes. Each stage checks the actual World and verifies native readback before continuing. Stop retains acknowledged work and retires the remainder. There is no automatic rollback, retry or model request.")
	plan_exact_details.text = "Show exact source, hashes and stage identities"
	plan_exact_details.toggled.connect(func(_enabled: bool) -> void: _render_plan_review())
	box.add_child(plan_exact_details)
	plan_review_text.custom_minimum_size = Vector2(380,260)
	_reader(box,plan_review_text)
	plan_dialog.confirmed.connect(func() -> void:
		var fingerprint := _plan_fingerprint
		_plan_fingerprint = ""
		plan_dialog.hide()
		if not fingerprint.is_empty() and not _busy: plan_approval_requested.emit(fingerprint))
	plan_dialog.canceled.connect(func() -> void:
		_plan_fingerprint = ""
		plan_review_cancelled.emit())
	add_child(plan_dialog)

func show_plan_review(review: Dictionary) -> void:
	_plan_fingerprint = str(review.get("fingerprint",""))
	_plan_review_value = review.duplicate(true)
	plan_exact_details.set_pressed_no_signal(false)
	_render_plan_review()
	plan_review_text.scroll_vertical = 0.0
	plan_dialog.ok_button_text = "Approve %d remaining stages" % int(review.get("stage_count",0))
	plan_dialog.get_ok_button().disabled = _plan_fingerprint.is_empty()
	plan_dialog.popup_centered_clamped(Vector2i(720,580),0.9)

func _material_label(id: int) -> String:
	return "%s (%d)" % [str(_material_names.get(id,"Material")),id]

func _material_list(values: Array) -> String:
	var labels: Array[String] = []
	for value: Variant in values: labels.append(_material_label(int(value)))
	return ", ".join(labels) if not labels.is_empty() else "None"

func _region_label(value: Variant) -> String:
	if value is Rect2i:
		return "x %d, y %d · %d × %d native cells" % [value.position.x,value.position.y,value.size.x,value.size.y]
	if value is Array and value.size()==4:
		return "x %d, y %d · %d × %d native cells" % [int(value[0]),int(value[1]),int(value[2]),int(value[3])]
	return _readable(value)

func _render_plan_review() -> void:
	var review := _plan_review_value
	if review.is_empty(): return
	var lines: Array[String] = [str(review.get("title","Finite native plan"))]
	lines.append("%d remaining stages · starts at stage %d of %d" % [int(review.get("stage_count",0)),int(review.get("start_index",0))+1,int(review.get("total_stage_count",0))])
	lines.append("\nPredicted across stages: %d cell changes from %d requests." % [int(review.get("predicted_changed",0)),int(review.get("requested_cells",0))])
	lines.append("Execution bounds: %d native operations · at most %d raster candidates · 120 seconds." % [int(review.get("operations",0)),int(review.get("candidate_cells",0))])
	lines.append("\nAllowed construction region: "+_region_label(review.get("scope",[])))
	if review.get("capture_region",review.get("scope",[])) != review.get("scope",[]):
		lines.append("Read-only observation: "+_region_label(review.capture_region))
	lines.append("Permitted materials: "+_material_list(review.get("allowed_materials",[])))
	lines.append("Destructive permission: "+("enabled, within the existing native source policy" if bool(review.get("allow_destructive",false)) else "disabled"))
	var guards: Array = review.get("protected_regions",[])
	lines.append("Protected regions: "+("none" if guards.is_empty() else str(guards.size())))
	for guard: Variant in guards: lines.append("  • "+_region_label(guard))
	lines.append("\nORDERED NATIVE STAGES")
	for stage: Dictionary in review.get("stages",[]):
		lines.append("\n%d. %s" % [int(stage.get("index",0))+1,str(stage.get("title",stage.get("id","")))])
		lines.append("   %d operation%s · %d predicted changes / %d requested cells" % [int(stage.get("operations",0)),"" if int(stage.get("operations",0))==1 else "s",int(stage.get("predicted_changed",0)),int(stage.get("requested_cells",0))])
		lines.append("   Footprint: "+_region_label(stage.get("bounds",[])))
		if stage.get("scope",[]) != review.get("scope",[]): lines.append("   Allowed region: "+_region_label(stage.get("scope",[])))
		var dependencies: Array = stage.get("depends_on",[])
		if not dependencies.is_empty(): lines.append("   Requires verified: "+", ".join(PackedStringArray(dependencies)))
	lines.append("\nThese are predictions. Actual receipts verify each stage before continuation. Construction is incremental; ordinary Undo/Redo remains available.")
	if plan_exact_details.button_pressed:
		lines.append("\nEXACT REVIEW IDENTITIES AND NATIVE BOUNDS\n"+_readable(review))
	plan_review_text.text = "\n".join(lines)

func retire_plan_review() -> void:
	_plan_fingerprint = ""
	plan_dialog.hide()


func set_preview_inspection(message: String) -> void:
	preview_caption.text = message.left(512)
	preview_caption.tooltip_text = message

func _build_cell_inspector(parent: Control) -> void:
	inspect_cells.tooltip_text = "Step through changes in the displayed prediction or recorded conflicts. Inspecting a cell never approves a stage."
	inspect_cells.toggled.connect(func(active: bool) -> void:
		_sync_cell_visibility()
		_request_cell(int(cell_number.value)-1 if active else -1))
	parent.add_child(inspect_cells)
	cell_previous = _button(cell_row,"‹",func() -> void: cell_number.value -= 1)
	cell_previous.tooltip_text = "Previous cell"
	cell_number.min_value = 1
	cell_number.custom_minimum_size.x = 94
	cell_number.tooltip_text = "Enter a cell number to jump through the list."
	cell_number.value_changed.connect(func(value: float) -> void: _request_cell(int(value)-1))
	cell_row.add_child(cell_number)
	cell_next = _button(cell_row,"›",func() -> void: cell_number.value += 1)
	cell_next.tooltip_text = "Next cell"
	cell_jump = _button(cell_row,"Go to cell",func() -> void: _request_cell(int(cell_number.value)-1,true))
	cell_jump.tooltip_text = "Centre the Workbench camera here. Previous view returns to the old position."
	parent.add_child(cell_row)
	cell_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(cell_details)
	_sync_cell_visibility()

func _sync_cell_visibility() -> void:
	inspect_cells.visible = not _busy and revision_history.selected == 0 and _cell_count > 0
	cell_row.visible = inspect_cells.visible and inspect_cells.button_pressed
	cell_details.visible = cell_row.visible

func _request_cell(ordinal: int, jump: bool = false) -> void:
	if not inspect_cells.visible or (ordinal >= 0 and not cell_row.visible): return
	inspection_requested.emit(ordinal, int(_proposal.get("proposal_generation",-1)), jump)

func set_cell_review(count: int, total_conflicts: int = 0, stage: int = -1, ordinal: int = 0) -> void:
	_cell_count = count
	_sync_cell_visibility()
	if count == 0:
		cell_details.text = ""
		return
	var scope := "whole plan" if stage < 0 else "stage %d" % (stage + 1)
	inspect_cells.text = "Inspect %d changes · %s" % [count, scope]
	if total_conflicts > 0:
		inspect_cells.text = "Inspect %d of %d conflicts" % [count, total_conflicts]
	# Neither changing predictions nor clamping the cursor issues a navigation request.
	cell_number.set_value_no_signal(1)
	cell_number.max_value = count
	cell_number.set_value_no_signal(ordinal + 1)
	cell_previous.disabled = ordinal == 0
	cell_next.disabled = ordinal + 1 >= count

func describe_cell(cell: Dictionary, problem: String = "") -> void:
	if cell.is_empty(): return
	var before := _material_label(int(cell.before)) if int(cell.before) >= 0 else "Unknown"
	var after := _material_label(int(cell.desired))
	var outcome := "Predicted" if not cell.has("reason") else "Blocked · %s" % str(cell.stage)
	cell_details.text = "%s · (%d, %d) · %s → %s" % [outcome,cell.x,cell.y,before,after]
	if cell.has("reason"): cell_details.text += "\n" + str(cell.reason)
	if not problem.is_empty(): cell_details.text += "\n" + problem
	cell_details.tooltip_text = cell_details.text
	cell_jump.disabled = int(cell.before) < 0

func _sync_stage_preview_controls() -> void:
	_sync_cell_visibility()
	var allowed := not _busy and revision_history.selected == 0 and bool(_proposal.get("can_stage_preview",false))
	stage_preview_button.disabled = not allowed or stages.get_selected_items().is_empty()
	whole_preview_button.disabled = not allowed
	next_stage_inspect.disabled = _busy or revision_history.selected > 0 or \
		int(_proposal.get("current_stage",0)) >= stages.item_count or stages.item_count == 0
	var reason := "Requires a complete geometry preview on the current native source; historical revisions and stale captures cannot supply it."
	if not allowed:
		stage_preview_button.tooltip_text = reason
		whole_preview_button.tooltip_text = reason
	else:
		stage_preview_button.tooltip_text = "Inspect only the selected stage's predicted changes; this does not select an execution target."
		whole_preview_button.tooltip_text = "Inspect the complete original prediction. Verified native results remain separate."



func _preview_overview(value: Dictionary) -> String:
	var prediction: Dictionary = value.get("preview",{})
	if prediction.is_empty(): return "A complete zero-write preview is not ready."
	var lines: Array[String] = ["%s · %d requested cells · %d predicted cell changes" % [str(prediction.get("status","not ready")),int(prediction.get("requested",0)),int(prediction.get("predicted_changed",0))]]
	var names := {}
	for stage: Dictionary in value.get("stages",[]): names[str(stage.get("id",""))] = str(stage.get("title",stage.get("id","")))
	for stage: Dictionary in prediction.get("stages",[]):
		var id := str(stage.get("id",""))
		lines.append("• %s · %d requested / %d predicted changes" % [str(names.get(id,id)),int(stage.get("requested",0)),int(stage.get("predicted_changed",0))])
	if not str(prediction.get("error","")).is_empty(): lines.append("Review required: "+str(prediction.error))
	if int(prediction.get("conflict_count",0))>0:
		lines.append("%d native conflicts. Correct the proposal; owner uncertainty acceptance cannot waive them." % int(prediction.conflict_count))
	lines.append("These are predictions from copied native materials. Inspect individual stages for footprints and material names. Advanced retains exact source/hash detail.")
	return "\n".join(lines)

func _native_overview(results: Array) -> String:
	var lines: Array[String] = []
	for receipt: Dictionary in results:
		lines.append("• %s · %s · %d actual changes · %d excluded / %d refused · %s" % [str(receipt.get("stage","stage")),str(receipt.get("status","unknown")),int(receipt.get("changed",0)),int(receipt.get("excluded",0)),int(receipt.get("refused",0)),"VERIFIED at capture" if bool(receipt.get("verified",false)) else "NOT VERIFIED"])
	lines.append("These are acknowledged changes from this admission, retained after Undo/Redo or later edits. Current-source verification is reported above; receipts do not assert current occupancy.")
	return "\n".join(lines)
