extends "res://tests/test_deckwalker_play.gd"

# A short handoff on the real western landing. No test-only rig, pose
# change, pilot override or injected contact.
func exercise() -> void:
	var session: Node = host.physical_actor_session
	if not check(session.industry_actor==0 and bench.pilot_id()==1,"Industry runner"): return
	var control := session.get_instance_id()
	var rig: Node = session._rigs[0]
	var wrist: RID = rig._parts[rig._mounts[0].held_part].get_rid()
	if not check(bench.toggle_pause(),"start"): return
	if not await turns(24): return
	controller.turn_finished.connect(record)
	if "--map=equipment-lab" in OS.get_cmdline_user_args():
		await _lab()
		return
	check(bench.actor_observation(2).has("cable"),"ordinary cable rig alongside")
	tap(KEY_BACKSLASH)
	tap(KEY_N)
	if not await turns(15): return
	key(KEY_G,true)
	if not await turns(12): return
	var hand: Dictionary = bench.actor_observation(1).grip
	records.append({"runner":bench.goal.accepted_root(1),"grip":hand,"status":bench.actor_observation(1).equipment.state})
	check(hand.get("kind")=="tool" and hand.held,"re-grip the same tool")
	check(rig.equipment_mount_state().reattach_ready,"assisted grip brings head within mount reach")
	await capture("industry-pickup")
	tap(KEY_QUOTELEFT)
	if not await turns(5): return
	check(bench.pilot_id()==2 and session.workbench_control(2).lease_remaining==0,"G remains disarmed through transfer")
	check(not bench.actor_observation(1).grip.held and session.workbench_control(1).lease_remaining==0,"pilot loses grip and lease")
	check(not host.industry_pulse("machine_repair"),"no runner pulse on guest rig")
	key(KEY_G,false)
	if not await turns(4): return
	tap(KEY_QUOTELEFT)
	if not await turns(5): return
	check(bench.pilot_id()==1 and rig._parts[rig._mounts[0].held_part].get_rid()==wrist,"return to the existing body")
	key(KEY_G,true)
	key(KEY_SHIFT,true)
	if not await turns(5): return
	var runner: Dictionary = bench.actor_observation(1)
	check(runner.grip.braced and runner.player_movement.profile=="physical","brace in Physical")
	check(bench.toggle_pause() and not host.industry_pulse("machine_use"),"no paused machine commands")
	check(not rig._industry.observation().held,"pause cancels hand contact")
	key(KEY_G,false)
	key(KEY_SHIFT,false)
	check(session.get_instance_id()==control,"same integrated session")
	times.sort()
	if not times.is_empty():
		records.append({"samples":times.size(),"median_us":times[times.size()/2],"p95_us":times[int(times.size()*0.95)]})


func _lab() -> void:
	# The native Water wash first releases the salt collar. Allow time for
	# the bounded Solid survey and the physical landing on the deck.
	if not await turns(26): return
	var hand: Dictionary = bench.actor_observation(1).grip
	if not check(hand.candidate.get("kind")=="shard" and hand.candidate.available,"reachable shard / "+str(hand)): return
	var id: int = hand.candidate.id
	var before: Dictionary = controller.material.body_summary(id)
	key(KEY_G,true)
	key(KEY_W,true)
	if not await turns(4): return
	key(KEY_W,false)
	hand = bench.actor_observation(1).grip
	check(hand.mode=="haul" and hand.refusal=="Drag only","heavy load resists lift")
	key(KEY_SHIFT,true)
	key(KEY_D,true)
	if not await turns(22): return
	hand = bench.actor_observation(1).grip
	var after: Dictionary = controller.material.body_summary(id)
	check(hand.held and hand.id==id and hand.mode=="push","retain the starter load / "+str(hand))
	check(after.structural>160 and after.position_x>before.position_x+0.5,"push the real spool")
	await capture("industry-lab-load")
	key(KEY_G,false)
	key(KEY_SHIFT,false)
	key(KEY_D,false)
	if not await turns(8): return
	check(not bench.actor_observation(1).grip.held,"let go")
	records.append({"body":id,"mass":hand.mass,"travel":after.position_x-before.position_x})
