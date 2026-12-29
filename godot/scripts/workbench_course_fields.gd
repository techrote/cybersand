extends RefCounted

# Both course editors stage the same optional fields. Survey links use the
# authored name, never an index that could silently move to another target.
const Setup = preload("res://scripts/workbench_setup.gd")
var reply := LineEdit.new()
var brief := LineEdit.new()
var powered := CheckBox.new()
var survey := OptionButton.new()
var _surveys: Array = []


func _init() -> void:
	reply.max_length = 100
	reply.placeholder_text = "On success · optional"
	reply.tooltip_text = "Radio reply on completing this step. The final reply stays up."
	reply.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brief.max_length = 100
	brief.placeholder_text = "Radio line · optional"
	brief.tooltip_text = "Hint, order or punchline shown during this step. Up to 100 characters."
	brief.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	powered.focus_mode = Control.FOCUS_NONE
	survey.tooltip_text = "Choose a Fieldwork survey. Unlink this step before moving or renaming its target."


func populate(row: Dictionary, surveys: Array) -> void:
	reply.text = row.get("reply","")
	brief.text = row.get("brief","")
	powered.set_pressed_no_signal(row.get("powered",false))
	_set_surveys(surveys,row.get("survey",""))


func _set_surveys(rows: Array, wanted: String) -> void:
	_surveys = rows
	survey.clear()
	var counts := {}
	for item: Dictionary in rows: counts[item.label] = counts.get(item.label,0)+1
	var chosen := -1
	for item: Dictionary in rows:
		var index := survey.item_count
		survey.add_item(item.label)
		survey.set_item_metadata(index,item.label)
		if counts[item.label] > 1:
			survey.set_item_disabled(index,true)
			survey.set_item_tooltip(index,"Give each survey a unique name in Fieldwork.")
		elif item.label == wanted or (wanted.is_empty() and chosen < 0):
			chosen = index
	survey.select(chosen)
	survey.disabled = rows.is_empty()
	if chosen < 0: survey.text = "No surveys" if survey.disabled else "Choose a survey"


func sync_surveys(rows: Array) -> void:
	# Fieldwork replaces the array on commit. Keep unrelated draft edits
	# when surveys change without replacing the World.
	if is_same(rows,_surveys) or (rows.is_empty() and _surveys.is_empty()): return
	_set_surveys(rows,_survey_label())


func _survey_label() -> String:
	return "" if survey.selected < 0 else str(survey.get_item_metadata(survey.selected))


func survey_region() -> Array:
	# Keep the Studio draft independent of the applied start.
	return [] if survey.selected < 0 else _surveys[survey.selected].region.duplicate()


func choose_driver(effect: String, roster: Array, subject: int) -> void:
	powered.visible = effect in ["mark","pause","pilot","carry"]
	powered.disabled = true
	for a: Dictionary in roster:
		if a.id == subject:
			powered.disabled = not Setup.route_power_allowed(effect,a.model)
			break
	if powered.disabled:
		powered.set_pressed_no_signal(false)
		powered.text = "Power · pick driver" if subject == 0 else "Power unavailable"
		powered.tooltip_text = "Choose a specific tracked vehicle, boat or powered PixelFlyer to require propulsion."
	else:
		powered.text = "Require power"
		powered.tooltip_text = "Require this pilot to drive, thrust or fly. Drifting into the zone alone won't count."


func draft(label: String, effect: String, subject: int, peer: int, area: Array) -> Dictionary:
	var data := {"label":label,"action":effect,"actor":subject,"target":peer if Setup.route_uses_target(effect) else 0}
	if effect == "survey":
		data.actor = 0
		data.survey = _survey_label()
		data.region = survey_region()
	else:
		data.region = area.duplicate()
		if powered.button_pressed and not powered.disabled: data.powered = true
	if not reply.text.is_empty(): data.reply = reply.text
	if not brief.text.is_empty(): data.brief = brief.text
	return data
