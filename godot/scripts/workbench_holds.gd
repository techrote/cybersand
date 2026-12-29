extends HBoxContainer

# A hold pauses play when an actor turn or a World replacement was refused.
# Continue rebuilds every actor where it stands, through the ordinary retained
# edit, so the cells stay and no refused motion is replayed. Refused actor turns
# can do this by themselves a few times. A World that stopped, or a Structures
# lease, still needs Restore start: there is no healthy owner to continue with.
const PATH := "user://workbench-holds.cfg"
const LIMIT := 3
const WINDOW_MS := 30000

var wb: Control
var automatic := false
var continuing := false # one retained replacement may pass the held-owner checks
var recoveries := 0
var _fresh := false
var _resume := false
var _attempts: Array[int] = []
var _button := Button.new()
var _auto := CheckBox.new()


func mount(workbench: Control) -> void:
	wb = workbench
	name = "WorkbenchHolds"
	visible = false
	_button.text = "Continue anyway"
	_button.focus_mode = Control.FOCUS_NONE
	_button.pressed.connect(func() -> void: resume_held())
	add_child(_button)
	_auto.text = "Recover automatically"
	_auto.tooltip_text = "Rebuild the actors in place and carry on when an actor turn is refused. At most %d times in %d seconds." % [LIMIT,WINDOW_MS/1000]
	_auto.focus_mode = Control.FOCUS_NONE
	_auto.toggled.connect(set_automatic)
	add_child(_auto)
	var saved := ConfigFile.new()
	automatic = bool(saved.get_value("holds","automatic",true)) if saved.load(PATH) == OK else true
	# Test scripts keep the hold, so a recovery can never hide a fault from them.
	if wb.get_tree().get_script() != null or "--strict-holds" in OS.get_cmdline_user_args(): automatic = false
	_auto.set_pressed_no_signal(automatic)
	_register()


func _register() -> void:
	wb.actions.register_action("hold.continue","Continue anyway · leave a hold","Keep the World and rebuild every actor where it stands.",resume_held)
	wb.actions.register_action("hold.automatic","Recover from holds automatically · "+("On" if automatic else "Off"),_auto.tooltip_text,
		func() -> bool: set_automatic(not automatic); return true)


func set_automatic(value: bool) -> void:
	automatic = value
	_auto.set_pressed_no_signal(value)
	_register()
	var saved := ConfigFile.new()
	saved.set_value("holds","automatic",value)
	if saved.save(PATH) != OK: wb.refuse("Could not save the hold setting. It applies until you close Workbench.")


func noted(was_playing: bool) -> void:
	_fresh = true
	_resume = was_playing
	continuing = false


# Empty when Continue can work. Otherwise the reason only Restore start helps.
func blocked() -> String:
	if wb.host.simulation_worker.has_failed(): return "The native World stopped. Restore start."
	if wb.host.workbench_mechanical_active() or wb._mechanical_owner_retired(): return "Structures holds this World. Restore start."
	if wb.applied.is_empty(): return "There is no installed session to continue."
	if not wb.adoption_hold.is_empty() and Vector2i(wb.host.simulation_worker.paint_state().get("extent",Vector2i.ZERO)) != wb.host.world_extent:
		return "The newer World is not a Workbench canvas of this size. Restore start."
	return ""


func resume_held(play: bool = _resume) -> bool:
	if wb._held_owner_reason().is_empty(): return wb.refuse("Nothing is held.")
	if continuing: return wb.refuse("Already continuing.")
	var reason := blocked()
	if not reason.is_empty(): return wb.refuse(reason)
	if not wb.adoption_hold.is_empty() and not wb.host.adopt_current_workbench_world(): return wb.refuse("Wait for the newer World to publish, then try again.")
	continuing = true
	if not wb.apply(wb.applied,true,0,false,play):
		continuing = false
		return false
	wb.message = "Continuing · rebuilding actors in place"
	return true


func poll() -> void:
	var held: bool = not wb._held_owner_reason().is_empty()
	if continuing and wb.host.pending_microscenario_apply.is_empty() and wb.pixel_flight.pending.is_empty():
		continuing = false
		if not held:
			recoveries += 1
			wb.message = "Continued · World kept, actors rebuilt in place"
	visible = held and not continuing
	if not visible: return
	var reason := blocked()
	_button.disabled = not reason.is_empty()
	_button.tooltip_text = reason if _button.disabled else "Keep the World and rebuild every actor where it stands."
	if not automatic or not _fresh or not wb.adoption_hold.is_empty() or _button.disabled: return
	_fresh = false
	var now := Time.get_ticks_msec()
	_attempts = _attempts.filter(func(at: int) -> bool: return now-at < WINDOW_MS)
	if _attempts.size() >= LIMIT:
		wb.refuse("Held again after %d automatic recoveries. Continue anyway, or Restore start." % LIMIT)
		return
	_attempts.append(now)
	resume_held()
