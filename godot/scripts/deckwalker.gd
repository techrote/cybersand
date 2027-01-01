extends HBoxContainer

# Workbench owns this strip. Only an installed start adds play state.
const Start = preload("res://scripts/deckwalker_start.gd")
const Handling = Start.Handling
const Kit = Start.Kit
const Cable = preload("res://scripts/cableworks_catalog.gd")
const REACH := 31.0
var camera := Handling.new()
var wb: Control
var panel: Window
var lab: Window
var pressure := preload("res://scripts/pressure_game.gd").new()
var industry_view := preload("res://scripts/industry_overlay.gd").new()
var _status := Label.new()
var _tool := Label.new()
var _pass: Button
var _swap: Button
var _restart: Button
var _config := {}
var _session := 0
var _epoch := -1
var _step := -1
var _origin := -1
var _descent := PackedFloat32Array([0,0,0,0])
var _hurt := -1
var _damage_tick := -1
var _last_id := 0
var _notice := ""
var _notice_until := 0
var _peer := 0
var _rides := PackedInt64Array()
var _refresh_at := 0
var health := 0
var failed := ""
var checkpoint := ""


func mount(bench: Control) -> void:
	wb = bench
	name = "Deckwalker"
	hide()
	wb.add_child(self)
	pressure.mount(self)
	wb.actions.register_action("drive.deckwalker","Deckwalker · Start and controls",
		"Player spawn, Arcade and Physical handling, kit, decks and course. Ctrl+Shift+D",open)
	wb._button(self,"Deckwalker",open).tooltip_text = "Ctrl+Shift+D · Author this start and remap controls"
	wb.actions.register_action("drive.equipment_lab","Equipment Lab","Edit heads, resources, installations, grip and contracts. Ctrl+Shift+E while paused or piloting the runner",open_lab)
	wb._button(self,"Equipment",open_lab).tooltip_text = "Tools, stock, machines and contracts · Ctrl+Shift+E while paused or piloting the runner"
	_swap = wb._button(self,"A/B",compare)
	_swap.tooltip_text = "Backslash swaps Arcade and Physical without restarting or changing equipment"
	for label: Label in [_status,_tool]:
		label.clip_text = true
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_child(label)
	_status.modulate = Color("8ae5d7")
	_tool.size_flags_stretch_ratio = 2.2
	industry_view.mount(wb,self)
	_pass = wb._button(self,"Transfer · `",transfer)
	_pass.tooltip_text = "Take control of a nearby rig. Each body stays where it is."
	_restart = wb._button(self,"Again",retry)
	_restart.tooltip_text = "Rebuild the authored start. Discard live damage, movement and inventory."


func installed() -> void:
	_config = wb.applied.get("deckwalker",{})
	pressure.install(_config)
	industry_view.reset(_config.has("industry"))
	wb.foreground.fade = _config.get("fade",false)
	_step = -1
	_origin = -1
	_hurt = -1
	_last_id = 0
	_notice = ""
	_peer = 0
	_refresh_at = 0
	checkpoint = ""
	failed = ""
	if is_instance_valid(panel): panel.hide()
	if is_instance_valid(lab): lab.hide()
	var session: Node = wb.host.physical_actor_session
	visible = false
	if session == null: return
	session.deckwalker = not _config.is_empty()
	session.gameplay = {}
	if not session.deckwalker: return
	_rides.clear()
	for actor: Dictionary in wb.applied.actors:
		if actor.model in Cable.NAMES or actor.model == "swinger": _rides.append(actor.id)
	_session = session.get_instance_id()
	_epoch = session.epoch
	var slot: int = session.slot_for_instance(_config.actor)
	var industry: Dictionary = _config.get("industry",{})
	session.industry_contact = industry.get("hits",false)
	if not Start.Industry.Grip.install(wb,industry.get("grip",{})):
		wb.refuse("Industry grip rejected by the current rig.")
		return
	if not Kit.configure(session,slot,_config.kit,industry):
		wb.refuse("Deckwalker loadout rejected by the physical mount.")
		return
	Handling.apply(session,_config.handling,_config.actor)
	var runner = session._rigs[slot]
	runner.enable_traversal(wb.foreground.traversal)
	if runner._traversal!=null:
		runner._traversal.assisted_catch = session.pressure_active and industry.get("grip",{}).get("assist",false)
	health = _config.health
	refresh()


func _current() -> bool:
	var session: Node = wb.host.physical_actor_session
	return not _config.is_empty() and is_instance_valid(session) and session.get_instance_id() == _session and session.epoch == _epoch


func _near(id: int, pos: Vector2) -> int:
	var best := REACH * REACH
	var found := 0
	if id != int(_config.actor):
		var runner: Variant = wb.goal.accepted_root(_config.actor)
		return _config.actor if runner is Vector2 and pos.distance_squared_to(runner) <= best else 0
	for ride: int in _rides:
		var point: Variant = wb.goal.accepted_root(ride)
		if not point is Vector2: continue
		var distance := pos.distance_squared_to(point)
		if distance <= best:
			best = distance
			found = ride
	return found


func transfer() -> bool:
	if not _current() or not failed.is_empty() or wb.busy() or wb.host.paused: return false
	if wb.host.workbench_mechanical_active() and not wb.host.workbench_mechanics.settle_for_pause(): return false
	var id: int = wb.pilot_id()
	var pos: Variant = wb.goal.accepted_root(id)
	var peer := _near(id,pos) if pos is Vector2 else 0
	if peer == 0: return wb.refuse("Move within 31 cells of a cable rig or the runner.")
	if not wb.pilot_instance(peer): return false
	return true


func changed_pilot() -> void:
	pressure.fleet.changed_pilot()
	if not _current(): return
	_peer = 0
	_last_id = 0
	_refresh_at = 0
	wb.host.physical_actor_session.gameplay = {}


func _tell(text: String) -> void:
	_notice = text
	_notice_until = Time.get_ticks_msec()+1600
	_refresh_at = 0


# Only accepted, consecutive roots can generate an impact. Re-acquiring
# control, editing a pose or skipping a step clears the previous velocity.
func completed_step(liquid := {}) -> void:
	if not _current() or wb.host.paused or not failed.is_empty(): return
	var session: Node = wb.host.physical_actor_session
	if session.tick <= _step: return
	var id: int = wb.pilot_id()
	var pos: Variant = wb.goal.accepted_root(id)
	var runner: Variant = wb.goal.accepted_root(_config.actor) if session.pressure_active else pos
	if session._suspended or session._manipulated_actor >= 0 or not runner is Vector2 \
			or not wb.actor_interaction.placement.is_empty():
		_last_id = 0
		_peer = 0
		return
	var now: int = session.tick
	if _origin < 0: _origin = now
	var consecutive: bool = now == _step+1 and id == _last_id
	_step = now
	_last_id = id
	_peer = _near(id,pos) if pos is Vector2 else 0
	var unsafe_descent := false
	var damage := industry_view.step(session,consecutive,id==_config.actor)
	if session.pressure_active: damage = pressure.step(session,id,runner,liquid)
	if _config.health > 0 and (id == _config.actor or session.pressure_active):
		if damage>0 and (_config.industry.hits or (session.pressure_active and pressure.cause!="Payload hit")) and now>=_hurt:
			health = maxi(0,health-damage)
			_hurt = now+42
			_damage_tick = now
			_tell((pressure.cause if session.pressure_active else "Payload hit")+" · −%d" % damage)
		# An articulated landing can take several solver intervals. Require
		# actual bearing and compare descent relative to this contact point.
		var rig: Node = session._rigs[session.slot_for_instance(_config.actor)]
		var velocity: float = rig._velocities[0].y
		if not consecutive: _descent.fill(velocity)
		var support: Dictionary = rig._support
		var floor_speed: float = support.get("velocity",Vector2.ZERO).y
		var impact: float = maxf(maxf(_descent[0],_descent[1]),maxf(_descent[2],_descent[3])) - floor_speed
		var landed: bool = support.get("normal",Vector2.ZERO).y < -0.35 and velocity - floor_speed < 25.0
		# The runner can cross the exit one interval before the articulated
		# feet take the impact. Wait for contact or a controlled recovery.
		unsafe_descent = not landed and impact>_config.impact
		if landed: _descent.fill(velocity)
		else: _descent[now%4] = velocity
		if consecutive and landed and impact > _config.impact and now >= _hurt:
			health = maxi(0,health - 1)
			_hurt = now+42
			_damage_tick = now
			_tell("Hard landing · −1")
		if health == 0: failed = "Out of health"
		elif _config.recovery > 0 and health < _config.health and now-_damage_tick >= _config.recovery*60:
			health += 1
			_damage_tick = now
			_tell("Recovered +1")
	if not pressure.won and _config.seconds > 0 and now-_origin >= _config.seconds*60 and \
			(wb.route._rows.is_empty() or wb.route.progress < wb.route._rows.size()):
		failed = "Time up"
	if session.pressure_active and failed.is_empty() and not unsafe_descent: pressure.resolve(now)
	if not failed.is_empty():
		_stop.call_deferred(_session,_epoch)
		_refresh_at = 0


func publish() -> void:
	if not _current(): return
	var session: Node = wb.host.physical_actor_session
	session.gameplay = {"runner":_config.actor,"pilot":_last_id,"step":_step,
		"health":health,"max_health":_config.health,"failure":failed,
		"checkpoint":checkpoint,"stage":wb.route.progress,"total":wb.route._rows.size(),
		"nearby_pilot":_peer,"handling":_config.handling.profile,
		"objective":wb.route._rows[wb.route.progress].action if wb.route.progress < wb.route._rows.size() else "",
		"remaining_steps":maxi(0,_config.seconds*60 - (_step - _origin)) if _config.seconds > 0 else -1}

	if session.pressure_active: session.gameplay["pressure"] = pressure.snapshot()


func recover(label: String) -> void:
	if not _current(): return
	health = _config.health
	checkpoint = label
	_tell("Checkpoint · "+label)


func _stop(session: int, epoch: int) -> void:
	if _current() and _session == session and _epoch == epoch and not failed.is_empty():
		if not wb.host.paused: wb.toggle_pause()
		wb.message = failed+" · Again rebuilds the authored start."


func retry() -> bool:
	if wb.busy(): return wb.refuse("Wait for the current transaction.")
	if not wb.host.paused and not wb.toggle_pause(): return false
	return wb.restore_start()


func compare() -> bool:
	if not _current() or wb.pilot_id()!=_config.actor or wb.busy(): return false
	return tune(Handling.compare(_config.handling))


func tune(value: Dictionary) -> bool:
	if not _current() or not Handling.valid(value): return false
	if _config.handling.bindings != value.bindings: wb._cancel()
	_config.handling = value.duplicate(true)
	Handling.apply(wb.host.physical_actor_session,_config.handling,_config.actor)
	_refresh_at = 0
	return true


func key_input(event: InputEvent) -> bool:
	if event is InputEventJoypadMotion: return Handling.key_input(wb,event)
	if not (event is InputEventKey or event is InputEventJoypadButton): return false
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit or not wb.host._actor_window_has_focus(): return false
	if event is InputEventKey and event.pressed and not event.echo and not (event.alt_pressed or event.meta_pressed):
		if event.ctrl_pressed and event.shift_pressed and event.keycode == KEY_Q:
			if wb.host.paused or (_current() and wb.pilot_id()==_config.actor): return pressure.open()
		if event.ctrl_pressed and event.shift_pressed and event.keycode == KEY_D: return open()
		if event.ctrl_pressed and event.shift_pressed and event.keycode == KEY_E:
			# Other pilots can combine pump, brace and trim in flight or at sea.
			if wb.host.paused or (_current() and wb.pilot_id() == _config.actor): return open_lab()
			return false
		if not _config.is_empty() and not event.ctrl_pressed:
			if event.keycode == KEY_BACKSLASH: return compare()
			if event.keycode == KEY_QUOTELEFT and not wb.host._actor_input_rearm: return transfer()
	if event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_Y and not _config.is_empty():
		var pads := Input.get_connected_joypads()
		if not pads.is_empty() and event.device == pads[0] and not wb.host._actor_input_rearm: return transfer()
	return Handling.key_input(wb,event)


func open_lab() -> bool:
	if not wb.applied.has("deckwalker"): return open()
	if wb.busy(): return wb.refuse("Wait for the installed start.")
	if not wb.host.paused and not wb.toggle_pause(): return false
	if not is_instance_valid(lab):
		lab = preload("res://scripts/industry_lab.gd").new()
		lab.mount(self)
	return lab.present()


func open() -> bool:
	if wb.applied.is_empty() or wb.busy(): return wb.refuse("Wait for the installed start.")
	if not wb.host.paused and not wb.toggle_pause(): return false
	if not is_instance_valid(panel):
		panel = preload("res://scripts/deckwalker_panel.gd").new()
		panel.mount(self)
	return panel.present()


func refresh() -> void:
	if wb.workspace_layout != null: pressure.refresh()
	visible = not _config.is_empty() and (_config.hud or not failed.is_empty()) \
		and wb.workspace_layout != null and not wb.workspace_layout.canvas_only
	if not visible or not _current(): return
	var now := Time.get_ticks_msec()
	if now < _refresh_at: return
	_refresh_at = now+85
	var pilot: int = wb.pilot_id()
	var runner: bool = pilot == _config.actor
	_pass.visible = _peer != 0 and not wb.host.paused
	_swap.visible = runner
	_swap.text = _config.handling.profile.capitalize()+"  A/B"
	_restart.visible = wb.host.paused and (not wb.breakable.awake or pressure.config.get("mission",false))
	var view: Dictionary = wb.actor_observation(pilot) if runner else {}
	var state := "Paused · P" if wb.host.paused else str(view.get("player_movement",{}).get("mode","Pilot")).capitalize()
	industry_view.update_hud(view.get("equipment",{}),runner)
	var hand: Dictionary = view.get("grip",{})
	if not wb.host.paused and not hand.is_empty():
		if hand.held or hand.braced: state = str(hand.mode).capitalize()
		elif hand.wet: state += " · wet"
		if hand.get("refusal","") not in ["","ready","idle","released","cancelled"] and not hand.held:
			state += " · "+str(hand.refusal).replace("_"," ")
	if _config.health > 0: state += ("   HP %d/%d" if OS.has_feature("web") else "   ♥ %d/%d") % [health,_config.health]
	if _config.seconds > 0: state += "   %ds" % maxi(0,_config.seconds-int((_step-_origin)/60.0))
	if now < _notice_until: state = _notice
	if not failed.is_empty(): state = failed+" · retry from start"
	_status.text = state
	_status.tooltip_text = state
	_tool.text = Kit.summary(view.get("equipment",{})) if runner else "Return within 31 cells of the runner to transfer"
	if runner and not view.get("equipment",{}).get("interaction",{}).is_empty():
		_tool.text += " [%s]" % Handling.caption(_config.handling,"interact")
		var near: Dictionary = view.equipment.interaction
		if near.get("kind")=="hopper":
			_tool.text += " · %d/%d" % [near.stored,near.capacity]
	elif runner and wb.host.paused and not _config.kit.items.is_empty():
		_tool.text += "    %s use" % Handling.caption(_config.handling,"trigger")
		if _config.kit.items.size()>1: _tool.text += "   %s cycle" % Handling.caption(_config.handling,"cycle")
	if pressure.fleet.enlisted(pilot): _tool.text = pressure.fleet.hint(pilot)
	_tool.tooltip_text = _tool.text + "\n" + Kit.inspect(view.get("equipment",{}),_config.handling) if runner else _tool.text
	_status.modulate = Color("ff9b82") if not failed.is_empty() else Color("8ae5d7")
