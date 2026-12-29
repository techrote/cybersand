extends PanelContainer

# Small increments for a live A/B experiment. This is part of the pilot
# strip, so opening it never steals keyboard focus or changes input leases.
const Settings = preload("res://scripts/cableworks_settings.gd")
const COMMON := {
	"reach":["Reach",4.0,"cells"], "reel":["Reel",5.0,"cells/s"],
	"pump":["Pump",20.0,"cells/s²"], "assist":["Assist",1.0,"°"]}
const EXTRA := {
	"cw_pure":{"stiffness":["Stiffness",1.0,"1/s"],"damping":["Damping",0.05,"×"]},
	"cw_sidejet":{"jet":["Jet",5.0,"cells/s"],"recharge":["Recharge",0.1,"shots/s"]},
	"cw_hauler":{"brake":["Brake",50.0,"cells/s²"],"winch":["Pull",100.0,"cells/s²"]},
	"cw_winchbug":{"traction":["Traction",0.05,""],"brake":["Brake",50.0,"cells/s²"]},
	"cw_trihex":{"gyro":["Gyro",0.1,"×"],"aggression":["Scrabble",0.1,"×"],"burn":["Burn",0.01,"s"]}}

var strip: Control
var profile := ""
var bank := false
var before := {}
var rows := {}
var undo: Button

func mount(owner_strip: Control) -> void:
	strip = owner_strip
	top_level = true
	z_index = 50
	strip.style_popup(self)
	strip.add_child(self)
	hide()

func toggle() -> void:
	if visible:
		hide()
		return
	profile = strip._profile
	if profile not in Settings.IDS: return
	bank = strip.bank_b
	before = _values()
	rows.clear()
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var column := VBoxContainer.new()
	add_child(column)
	var bar := HBoxContainer.new()
	column.add_child(bar)
	var heading := Label.new()
	heading.text = " %s · %s " % ["B" if bank else "A",strip.TITLES[Settings.IDS.find(profile)]]
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	bar.add_child(heading)
	undo = _key(bar,"Undo",_restore)
	undo.tooltip_text = "Restore this ride to the values at opening."
	_key(bar,"Done",hide)
	var grid := GridContainer.new()
	grid.columns = 4
	column.add_child(grid)
	var specs := COMMON.duplicate()
	specs.merge(EXTRA[profile])
	for key: String in specs:
		var spec: Array = specs[key]
		var name_label := Label.new()
		name_label.text = " "+spec[0]
		grid.add_child(name_label)
		var value := Label.new()
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.custom_minimum_size.x = 100
		value.add_theme_color_override("font_color",Color("70e5cf"))
		grid.add_child(value)
		var minus := _key(grid,"−",_adjust.bind(key,-spec[1]))
		var plus := _key(grid,"+",_adjust.bind(key,spec[1]))
		var bounds: Vector2 = Settings.BOUNDS[key]
		value.tooltip_text = "%s–%s %s · step %s" % [bounds.x,bounds.y,spec[2],spec[1]]
		rows[key] = {"value":value,"unit":spec[2],"minus":minus,"plus":plus}
	_update()
	show()
	reset_size()
	_update_position()
	if not strip.resized.is_connected(_update_position): strip.resized.connect(_update_position)

func _update_position() -> void:
	if visible: position = strip.global_position + Vector2(strip.size.x-size.x,strip.size.y)

func _key(parent: Control, label: String, action: Callable) -> Button:
	var button: Button = strip.wb._button(parent,label,action)
	button.focus_mode = FOCUS_NONE
	button.custom_minimum_size.x = 30
	return button

func _values() -> Dictionary:
	return Settings.resolve(profile,{"cw_tuning":strip.tuning.get(profile,{})})

func _current() -> bool:
	return is_visible_in_tree() and strip.bank_b == bank and profile == strip._profile

func _adjust(key: String, change: float) -> void:
	if not _current(): return
	var bounds: Vector2 = Settings.BOUNDS[key]
	var tune := _values()
	tune[key] = clampf(snappedf(tune[key]+change,0.001),bounds.x,bounds.y)
	strip.tuning[profile] = tune
	_update()

func _restore() -> void:
	if not _current(): return
	strip.tuning[profile] = before.duplicate()
	_update()

func _update() -> void:
	var tune := _values()
	undo.disabled = before == tune
	for key: String in rows:
		var row: Dictionary = rows[key]
		var bounds: Vector2 = Settings.BOUNDS[key]
		row.value.text = "%s %s" % [String.num(tune[key],3),row.unit]
		row.minus.disabled = tune[key] <= bounds.x
		row.plus.disabled = tune[key] >= bounds.y
