extends "res://tests/test_deckwalker_input.gd"

# Shoot from an occupied Afterimage mount. A live mask contact, not the
# projectile launch alone, must account for a bounded rig impulse.
var contacts: Array[Dictionary] = []


func collect(hit: Dictionary) -> void:
	contacts.append(hit)


func _compare(enabled: bool) -> bool:
	var start := _fixture()
	start.actors[1].spawn = [313,266]
	start.deckwalker.kit.items = ["impact_slug"]
	start.actors[0].control.usable_index = Start.Kit.first_index(start.deckwalker.kit)
	start.deckwalker.industry = Start.Industry.fresh()
	start.deckwalker.industry.hits = enabled
	start.deckwalker.industry.tools.heads.impact_slug = {"damage":30}
	if not check(ui.apply(start),"apply"): return false
	if not await until(paused_publication,"play ready"): return false
	ui._set_view(Vector2(120,180),Vector2i(320,180))
	ui.set_camera(1)
	contacts.clear()
	var session: Node = host.physical_actor_session
	session.industry_impact.connect(collect)
	if not check(ui.toggle_pause(),"resume"): return false
	if not await advance("settle",54): return false
	if not check(host._actor_window_has_focus() and not host._actor_input_rearm,"armed shooter"): return false
	print("SIGHT ",_item().aim_direction," ",_item().muzzle)
	_press(KEY_Y,true)
	if not await advance("press",3): return false
	_press(KEY_Y,false)
	var first := physical_tick()
	if not await until(func() -> bool:
		return physical_tick()>=first+44,"flight"): return false
	print("IMPACT ",enabled," ",contacts," ",_item().last_receipt)
	check(_item().accepted_uses==1 and _item().last_receipt.get("reason")=="launched","one accepted launch")
	if not check(contacts.size()==1,"one body contact"): return false
	var hit: Dictionary = contacts[0]
	check(hit.damage==30 and hit.target==1 and hit.owner==0,"foreign actor only")
	check(hit.impulse.length()<=48.0 and (hit.impulse.x>0)==enabled,"bounded optional impulse")
	var source: int = session.industry_tick
	session.accept_equipment_feedback({"run_id":session.run_id,"epoch":session.epoch,"tick":hit.tick,"hits_last":[hit]})
	check(session.industry_tick==source and session.industry_hits.is_empty() and contacts.size()==1,"stale signal cannot apply twice")
	return check(ui.toggle_pause(),"pause")


func exercise() -> bool:
	if not await until(paused_publication,"initial"): return false
	if not await _compare(false): return false
	return await _compare(true)
