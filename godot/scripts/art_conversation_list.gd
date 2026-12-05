extends VBoxContainer
## Keep the complete prepared caption catalogue separate from the bounded
## engine ItemList. Every turn remains addressable by its absolute index.
signal item_selected(index: int)
const ROWS_PER_PAGE := 128
var rows := PackedStringArray()
var viewport := ItemList.new()
var previous_turns := Button.new()
var next_turns := Button.new()
var jump_turn := LineEdit.new()
var range_label := Label.new()
var navigation := VBoxContainer.new()
var page_start := 0
var selected := -1
var expected_count := 0
var item_count: int:
	get: return rows.size()

func _ready() -> void:
	viewport.size_flags_vertical = Control.SIZE_EXPAND_FILL
	viewport.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	viewport.item_selected.connect(_select_visible)
	add_child(viewport)
	var buttons := HBoxContainer.new()
	previous_turns.text = "<"
	previous_turns.tooltip_text = "Previous conversation turns"
	previous_turns.pressed.connect(_change_window.bind(-1))
	buttons.add_child(previous_turns)
	next_turns.text = ">"
	next_turns.tooltip_text = "Next conversation turns"
	next_turns.pressed.connect(_change_window.bind(1))
	buttons.add_child(next_turns)
	jump_turn.placeholder_text = "Turn #"
	jump_turn.tooltip_text = "Enter an absolute conversation turn number"
	jump_turn.custom_minimum_size.x = 55
	jump_turn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	jump_turn.max_length = 8
	jump_turn.set_meta("workbench_numeric_field",true)
	jump_turn.text_submitted.connect(_jump)
	buttons.add_child(jump_turn)
	navigation.add_child(buttons)
	range_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	navigation.add_child(range_label)
	add_child(navigation)
	refresh_navigation()

func clear() -> void:
	rows.clear()
	page_start = 0
	selected = -1
	expected_count = 0
	viewport.clear()

func begin_population(count: int, selected_index: int) -> void:
	clear()
	expected_count = count
	if selected_index >= 0:
		page_start = (selected_index / ROWS_PER_PAGE) * ROWS_PER_PAGE
	refresh_navigation()

func add_item(caption: String) -> void:
	var index := rows.size()
	rows.append(caption)
	if index >= page_start and index < page_start+ROWS_PER_PAGE:
		viewport.add_item(caption)

func get_item_text(index: int) -> String:
	return rows[index]

func set_item_text(index: int, caption: String) -> void:
	if index < 0 or index >= rows.size(): return
	rows[index] = caption
	var local := index-page_start
	if local >= 0 and local < viewport.item_count:
		viewport.set_item_text(local,caption)

func refresh_navigation() -> void:
	navigation.visible = expected_count > ROWS_PER_PAGE
	previous_turns.disabled = page_start == 0 or page_start-ROWS_PER_PAGE >= rows.size()
	next_turns.disabled = page_start+ROWS_PER_PAGE >= rows.size()
	jump_turn.editable = not rows.is_empty()
	var end := mini(page_start+ROWS_PER_PAGE,rows.size())
	var visible_range := "%d–%d" % [page_start+1,end] if end > page_start else "Preparing turn list"
	range_label.text = "%s / %d" % [visible_range,expected_count]
	if rows.size() < expected_count:
		range_label.text += " · %d prepared" % rows.size()

func _show_page(start: int) -> void:
	page_start = clampi(start,0,maxi(0,((rows.size()-1)/ROWS_PER_PAGE)*ROWS_PER_PAGE))
	viewport.clear()
	for index: int in range(page_start,mini(page_start+ROWS_PER_PAGE,rows.size())):
		viewport.add_item(rows[index])
	if selected >= page_start and selected < page_start+viewport.item_count:
		viewport.select(selected-page_start)
	refresh_navigation()

func _change_window(direction: int) -> void:
	var target := page_start+direction*ROWS_PER_PAGE
	if target >= 0 and target < rows.size(): _show_page(target)

func _jump(value: String) -> void:
	if not value.strip_edges().is_valid_int(): return
	var index := int(value)-1
	if index < 0 or index >= rows.size(): return
	select(index)
	ensure_current_is_visible()
	item_selected.emit(index)

func _select_visible(index: int) -> void:
	var absolute := page_start+index
	if absolute < 0 or absolute >= rows.size(): return
	selected = absolute
	item_selected.emit(absolute)

func select(index: int) -> void:
	if index < 0 or index >= rows.size(): return
	selected = index
	if index < page_start or index >= page_start+viewport.item_count:
		_show_page((index/ROWS_PER_PAGE)*ROWS_PER_PAGE)
	viewport.select(index-page_start)

func ensure_current_is_visible() -> void:
	if selected >= page_start and selected < page_start+viewport.item_count:
		viewport.ensure_current_is_visible()
