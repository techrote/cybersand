extends Node

const Districts = preload("res://scripts/depth/strata_native_districts.gd")

# Value-only UI. The ordinary Workbench controller owns preview and commit.
var controller: Node
var _ids: Array[String] = []
var _family := OptionButton.new()
var _seed := SpinBox.new()
var _extent := OptionButton.new()
var _density := OptionButton.new()
var _spacing := OptionButton.new()
var _palette := OptionButton.new()
var _variation := CheckBox.new()
var _depth := CheckBox.new()
var _native_sampler := CheckBox.new()
var _capability := Label.new()
var _preview := TextureRect.new()
var _receipt := Label.new()
var _commit := Button.new()
var _token := ""
var _setting := false
var _install_confirmation := ConfirmationDialog.new()
var _install_token := ""

func _choice(parent: Control, label: String, control: OptionButton, choices: Array) -> void:
	var heading := Label.new()
	heading.text = label
	parent.add_child(heading)
	for item: String in choices: control.add_item(item)
	parent.add_child(control)
	control.item_selected.connect(func(_index: int) -> void: _invalidate())

func mount(mediator: Node, tabs: TabContainer) -> void:
	controller = mediator
	var scroll := ScrollContainer.new()
	scroll.name = "Native districts"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	var label := Label.new()
	label.text = "Native GEN-007 district composition"
	rows.add_child(label)
	var family_label := Label.new()
	family_label.text = "Environment family"
	rows.add_child(family_label)
	_family.name = "StrataDistrictFamily"
	for entry: Dictionary in controller.native_worldgen_catalogue():
		_ids.append(str(entry.id))
		_family.add_item(str(entry.title))
		_family.set_item_tooltip(_family.item_count-1,str(entry.description))
	rows.add_child(_family)
	_native_sampler.name = "StrataNativeHierarchy"
	_native_sampler.text = "Use native hierarchy (experimental)"
	_native_sampler.disabled = not Districts.native_sampler_available()
	_native_sampler.tooltip_text = "Six structural programmes with complementary upper districts. Requires strata_district v1 in the native runtime."
	rows.add_child(_native_sampler)
	_capability.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(_capability)
	_seed.name = "StrataDistrictSeed"
	_seed.min_value = 0
	_seed.max_value = 2147483647
	_seed.step = 1
	var seed_label := Label.new()
	seed_label.text = "Seed"
	rows.add_child(seed_label)
	rows.add_child(_seed)
	_choice(rows,"Canvas extent",_extent,["1536 × 1024 · compact","2048 × 1536 · standard","2048 × 2048 · maximum"])
	_choice(rows,"Composition density",_density,["Two macro districts","Three macro districts","Extra upper districts where admitted"])
	_choice(rows,"Structural spacing",_spacing,["Compact bays","Family spacing","Wide bays"])
	_choice(rows,"Structural palette",_palette,["Family materials","Steel / glass","Stone / glass","Basalt / mineral glass"])
	_variation.text = "Seeded district offsets"
	_depth.text = "Additional layered environmental detail"
	rows.add_child(_variation)
	rows.add_child(_depth)
	var request := Button.new()
	request.text = "Generate read-only material schematic"
	rows.add_child(request)
	_preview.custom_minimum_size = Vector2(384,160)
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rows.add_child(_preview)
	_receipt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(_receipt)
	_commit.text = "Install reviewed replacement…"
	_commit.disabled = true
	rows.add_child(_commit)
	_install_confirmation.name = "StrataDistrictReplacementConfirmation"
	_install_confirmation.title = "Install reviewed replacement?"
	_install_confirmation.dialog_autowrap = true
	_install_confirmation.ok_button_text = "Replace authored scene"
	_install_confirmation.transient = true
	_install_confirmation.exclusive = true
	add_child(_install_confirmation)
	_install_confirmation.confirmed.connect(_confirm_install)
	_install_confirmation.canceled.connect(func() -> void: _install_token = "")
	var note := Label.new()
	note.text = "Preview is a material-ID schematic, not the final rendered view. Install replaces your authored start; save existing work first. Actual layered editing, native import and history remain in the ordinary Workbench. This preview does not produce the wide 8192 × 512 / 8192 × 1024 Panorama shapes."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(note)
	_family.item_selected.connect(func(_index: int) -> void: _reset())
	_seed.value_changed.connect(func(_v: float) -> void: _invalidate())
	_variation.toggled.connect(func(_v: bool) -> void: _invalidate())
	_depth.toggled.connect(func(_v: bool) -> void: _invalidate())
	_native_sampler.toggled.connect(func(_v: bool) -> void:
		_refresh_sampler_controls()
		_invalidate())
	request.pressed.connect(_generate)
	_commit.pressed.connect(_install)
	_reset()
	_refresh_sampler_controls()

func _refresh_sampler_controls() -> void:
	var native := _native_sampler.button_pressed
	var labels: Array = ["Two lower districts","Three lower + two upper districts","Three lower + three upper districts"] if native else ["Two macro districts","Three macro districts","Extra upper districts where admitted"]
	for index: int in 3: _density.set_item_text(index,labels[index])
	if _native_sampler.disabled:
		_capability.text = "Legacy GEN-007 module pairs active. Native hierarchy is unavailable in this runtime."
	elif native:
		_capability.text = "Native hierarchy active: family-specific bay proportions, upper structures and rear connecting galleries."
	else:
		_capability.text = "Legacy GEN-007 module pairs active. Enable native hierarchy to explore the additional structural families."

func _invalidate() -> void:
	if _setting: return
	_token = ""
	_install_token = ""
	if _install_confirmation.visible: _install_confirmation.hide()
	_preview.texture = null
	_commit.disabled = true
	_receipt.text = "Generate a fresh preview of the selected controls."
	if is_instance_valid(controller): controller.clear_native_worldgen_preview()

func _reset() -> void:
	if _ids.is_empty(): return
	_setting = true
	var value: Dictionary = controller.native_worldgen_defaults(_ids[_family.selected])
	_seed.set_value_no_signal(float(value.seed))
	_extent.select(int(value.extent))
	_density.select(int(value.density)-1)
	_spacing.select(int(value.spacing))
	_palette.select(0)
	_variation.set_pressed_no_signal(bool(value.variation))
	_depth.set_pressed_no_signal(bool(value.depth_detail))
	# The initial value is legacy. Preserve an explicit native choice while
	# switching families so comparing their structures does not deselect it.
	if _native_sampler.disabled: _native_sampler.set_pressed_no_signal(false)
	_setting = false
	_refresh_sampler_controls()
	_invalidate()

func _generate() -> void:
	if _ids.is_empty() or not is_instance_valid(controller): return
	_invalidate()
	var options := {"seed":int(_seed.value),"extent":_extent.selected,"density":_density.selected+1,
		"spacing":_spacing.selected,"variation":_variation.button_pressed,
		"palette":["family","steel","stone","basalt"][_palette.selected],"depth_detail":_depth.button_pressed,
		"native_sampler":_native_sampler.button_pressed}
	var result: Dictionary = controller.preview_native_worldgen(_ids[_family.selected],options)
	if result.has("error"):
		_receipt.text = str(result.error)
		return
	_token = str(result.token)
	_preview.texture = ImageTexture.create_from_image(result.image)
	var m: Dictionary = result.manifest
	var native_us := 0
	for timing: Dictionary in result.timing.regions: native_us += int(timing.native_execution_us)
	_receipt.text = "%s\n%d native districts · %d sampled cells · %d chunks\n%.1f ms native generation · %.1f ms complete recipe\n%s" % [
		"Native hierarchy" if options.native_sampler else "Legacy module pairs",
		m.regions.size(),m.native_cells,m.native_chunks,float(native_us)/1000.0,
		float(result.timing.recipe_us)/1000.0,JSON.stringify(options)]
	_commit.disabled = false

func _install() -> void:
	if _token.is_empty(): return
	_install_token = _token
	_install_confirmation.dialog_text = "Install the reviewed native district schematic?\nUnsaved edits and live progression will be replaced.\nCancel keeps the current World and the reviewed preview.\nSave start retains authored work, not evolved simulation."
	_install_confirmation.popup_centered_clamped(Vector2i(600,230),0.9)
	_install_confirmation.get_cancel_button().grab_focus()


func _confirm_install() -> void:
	var token := _install_token
	_install_token = ""
	if token.is_empty() or not is_instance_valid(controller): return
	_token = ""
	_commit.disabled = true
	if controller.commit_native_worldgen(token):
		_receipt.text = "Reviewed native district replacement submitted to ordinary Workbench."
	else:
		_receipt.text = controller.status_text()
