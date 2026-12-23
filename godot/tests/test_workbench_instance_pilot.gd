extends "res://tests/test_workbench_session_lifetime.gd"

# Use the normal Pilot signal, authoring transaction and persistent instance
# IDs. The inherited fixture only supplies OS focus on a headless run.
func choose(id: int) -> bool:
	var picker: OptionButton = ui._roster
	var row := picker.get_item_index(id)
	if row < 0: return false
	picker.select(row)
	picker.item_selected.emit(row)
	return ui.pilot_id() == id and picker.get_selected_id() == id

func exercise() -> bool:
	var picker: OptionButton = ui._roster
	if "--pilot-by-instance" in OS.get_cmdline_user_args(): root.size = Vector2i(1280,720)
	if not check(ui.yard.create("quay"),"create the ordinary Transfer Quay"): return false
	if not await until(paused_publication,"quay ready"): return false
	if not check(ui.select_instance(2) and ui.duplicate_selected(Vector2(598,192)),
			"duplicate on the hard platform / "+ui.message): return false
	if not await until(paused_publication,"duplicate installed"): return false
	if not check(ui.applied.actors.size()==4 and ui.actor(ui.applied,4).get("model")==Tracked.ID,
			"second Scout has a distinct identity"): return false
	var layout: Node = ui.workspace_layout
	layout.set_collapsed(false)
	layout.tabs.current_tab = 1
	await process_frame
	await process_frame
	var toggle: CheckBox = layout.installed_pilots
	var instance_mode := "--pilot-by-instance" in OS.get_cmdline_user_args()
	var original := identity()
	var active: int = ui.pilot_id()
	if not check(toggle.button_pressed==instance_mode and toggle.is_visible_in_tree() and picker.is_visible_in_tree(),
			"installed picker mode and controls are visible"): return false
	toggle.button_pressed = not instance_mode
	if not check(ui._pilot_by_instance!=instance_mode and ui.pilot_id()==active and identity()==original
			and (picker.item_count>5 if instance_mode else picker.item_count==5),"changing lists retains control and bodies"): return false
	toggle.button_pressed = instance_mode
	if not check(ui.pilot_id()==active and identity()==original,"restoring list keeps current actor"): return false
	if not instance_mode:
		await capture("model-pilot")
		if not check(ui._roster_models.count(Tracked.ID)==1 and picker.item_count>5 and ui.pilot_model(Tracked.ID)
				and ui.pilot_id()==2,"off keeps the catalogue and first matching Scout"): return false
		evidence.append({"role":"catalogue","pilot":ui.pilot_id(),"entries":picker.item_count})
		return true
	if not check(picker.item_count==5 and picker.get_item_index(2)>0 and picker.get_item_index(4)>0
			and picker.get_item_text(picker.get_item_index(2)).begins_with("#2 ")
			and picker.get_item_text(picker.get_item_index(4)).begins_with("#4 "),"two named Scout options"): return false
	var cast := identity()
	await capture("twin-pilots")
	if not check(choose(4) and ui.select_instance(2) and picker.get_selected_id()==4,
			"inspection leaves the actual pilot alone"): return false
	if not check(ui.step_once() and not choose(2) and picker.get_selected_id()==4 and ui.pilot_id()==4,
			"pending Step restores the admitted pilot"): return false
	if not await until(paused_publication,"one accepted Step"): return false
	if not check(ui.toggle_pause(),"Play"): return false
	if not await advance("settle",70): return false
	var start := Vector2(ui.body_state(2).position.x,ui.body_state(4).position.x)
	key(KEY_D,true)
	if not await advance("drive second Scout",54): return false
	var driven := Vector2(ui.body_state(2).position.x,ui.body_state(4).position.x)
	var session: Node = host.physical_actor_session
	var previous: Dictionary = session.workbench_control(4)
	if not check(choose(2) and session.workbench_control(4).lease_remaining==0,
			"fresh instance selected and prior lease released"): return false
	var admitted: int = session.workbench_control(2).accepted
	if not await advance("key still held",8): return false
	check(session.workbench_control(2).accepted==admitted,"no held-key carry")
	key(KEY_D,false)
	if not await advance("rearm",6): return false
	key(KEY_D,true)
	if not await advance("drive first Scout",54): return false
	key(KEY_D,false)
	var finish := Vector2(ui.body_state(2).position.x,ui.body_state(4).position.x)
	evidence.append({"start":start,"after_second":driven,"after_first":finish,"second_commands":previous.accepted,
		"first_commands":session.workbench_control(2).accepted-admitted})
	if not check(driven.y>start.y+5.0 and absf(driven.x-start.x)<2.0 and finish.x>driven.x+5.0,
			"each chassis responds separately / "+str(evidence.back())): return false
	if not check(choose(1) and choose(3) and ui.select_instance(2),"pilot Wisp while inspecting Scout"): return false
	for code: Key in [KEY_B,KEY_G]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = true
		if not check(ui.pixelflyers_key(event) and "#3" in ui.message,"no Burst or Drain under the Wisp pilot"): return false
	if not check(choose(0) and ui.pilot_id()==0 and identity()==cast,
			"boat, flyer and observer retain the same worker, World and bodies"): return false
	if not check(ui.toggle_pause(),"pause after handoff"): return false
	if not await until(paused_publication,"paused for removal"): return false
	if not check(ui.select_instance(2) and ui.remove_selected(),"remove the earlier Scout"): return false
	if not await until(paused_publication,"retained cast ready"): return false
	if not check(picker.get_selected_id()==0 and ui.pilot_id()==0 and ui.pilot_slot==-1,
			"Observer survives a retained edit"): return false
	if not check(picker.get_item_index(2)==-1 and picker.get_item_index(4)==3 and choose(4),
			"sparse id 4 still addresses the surviving Scout"): return false
	if not check(ui.selected_id()==4 and ui.pilot_slot==host.physical_actor_session.slot_for_instance(4),
			"picker ID resolves to current live slot"): return false
	if not check(ui.remove_selected(),"remove pilot"): return false
	if not await until(paused_publication,"pilot removal published"): return false
	if not check(picker.get_selected_id()==0 and ui.pilot_id()==0 and ui.pilot_slot==-1,
			"removing the current pilot cannot acquire another"): return false
	await capture("observer")
	var controller := Catalog.control_for(ui.actor(ui.applied,1))
	controller.source = "scripted"
	controller.enabled = false
	controller.decision_ticks = 9
	var before := identity()
	if not check(ui.set_actor_control(1,controller) and choose(1) and ui.hand_back_pilot()
			and ui.pilot_id()==0 and Catalog.control_for(ui.actor(ui.applied,1))==controller
			and not host.physical_actor_session.workbench_control(1).enabled and before==identity(),
			"hand back the identical stopped script, not an enabled replacement"): return false
	if not check(choose(1) and ui._pilot_returns.has(1),"take over stopped controller again"): return false
	var updated := controller.duplicate(true)
	updated.source = "passive"
	updated.enabled = true
	if not check(ui.set_actor_control(1,updated) and not ui._pilot_returns.has(1) and ui.pilot_id()==0,
			"explicit edit retires a transient return target"): return false
	if not check(choose(1) and ui.hand_back_pilot() and Catalog.control_for(ui.actor(ui.applied,1))==updated,
			"new hand-back target replaces old script"): return false
	evidence.append({"role":"installed","observer":ui.pilot_id(),"removed":4,"controller":updated})
	return true
