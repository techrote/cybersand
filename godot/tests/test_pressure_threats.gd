extends "res://tests/test_deckwalker_input.gd"

const Combat = preload("res://scripts/pressure_combat.gd")
const Threats = preload("res://scripts/pressure_threats.gd")
const Author = preload("res://scripts/pressure_threat_panel.gd")

var roster := Threats.new()
var jobs := 0
var wounds := 0
var contacts: Array = []
var hulls: Array = []


func _schema() -> void:
	var district := Threats.district()
	var actors := []
	for u: Dictionary in district.units:
		var actor := Setup.instance("acrobat",u.id,Vector2(280,266))
		if actors.is_empty(): actor.erase("control")
		Threats.prepare(actor,u.kind)
		actors.append(actor)
	check(Threats.problem(district,actors,1).is_empty(),"three assigned policy rigs")
	check(Threats.canonical(JSON.parse_string(JSON.stringify(district)))==district,"opponents reopen exactly")
	for bad: Dictionary in [{"health":0},{"health":1.1},{"shots":33},{"notice":385},{"jobs":-1},{"jobs":4},
			{"id":1},{"id":9},{"kind":"unknown"},{"extra":true}]:
		var copy := district.duplicate(true)
		copy.units[0].merge(bad,true)
		check(not Threats.problem(copy,actors,1).is_empty(),"bad roster refused")
	actors[0].control.policy = "fixture"
	check(not Threats.problem(district,actors,1).is_empty(),"cannot lease existing scripted actor")
	var editor := Author.new()
	root.add_child(editor)
	editor.configure(Threats.fresh(),actors,1)
	editor._actor.select(1)
	editor._kind.select(1)
	editor._arm()
	check(editor._actor.get_selected_id()==8 and editor._kind.selected==1,"show selected role after arming")
	check(Threats.problem(editor.value,actors,1).is_empty() and editor.value.units.size()==1,"arm policy explicitly")
	editor._remove(editor.value.units[0])
	check(editor.value.units.is_empty() and actors.size()==3,"disarm without deleting a body")
	editor.queue_free()


func _dispatch() -> void:
	if not is_instance_valid(host) or host.paused: return
	var session: Node = host.physical_actor_session
	wounds += roster.step(session,ui.pilot_id(),jobs)


func _start(kind: String, x: int, gate: int = 0, shots: int = 2, health: int = 40) -> bool:
	var config := _fixture()
	config.actors[1].spawn = [x,266]
	config.actors.append(Setup.instance("midge",3,Vector2(383,285)))
	config.next_id = 4
	Combat.equip(config.deckwalker,config.actors[0])
	config.deckwalker.pressure = preload("res://scripts/pressure_campaign.gd").fresh()
	Threats.prepare(config.actors[1],kind)
	var data := Threats.fresh()
	var role := Threats.unit(2,kind)
	role.jobs = gate
	role.shots = shots
	role.health = health
	data.units = [role]
	if not check(ui.apply(config),"fixture / "+str(ui.message)): return false
	if not await until(paused_publication,"opponents enrolled"): return false
	var session: Node = host.physical_actor_session
	check(session.pressure_active,"optional contact target frame enabled")
	session.industry_impact.connect(func(hit: Dictionary) -> void: contacts.append(hit))
	roster.reset(data,1)
	wounds = 0
	jobs = 0
	contacts.clear()
	hulls.clear()
	return check(ui.toggle_pause(),"begin encounter")


func _report(stage: String) -> void:
	var u: Dictionary = roster.snapshot().units[0]
	var v: Dictionary = ui.actor_observation(2)
	print("THREATS ",stage," ",u," muzzle ",v.equipment.muzzle," aim ",v.equipment.aim_direction,
		" ready ",v.equipment.ready," last ",v.equipment.last_receipt," wounds ",wounds," hits ",contacts)


func exercise() -> bool:
	if not await until(paused_publication,"initial"): return false
	_schema()
	roster.mount(ui)
	roster.craft_hit.connect(func(id: int, n: float) -> void: hulls.append([id,n]))
	physics_frame.connect(_dispatch)
	if not await _start("warden",238): return false
	if not await advance("wrist alignment",35): return false
	_report("arrival")
	check(roster.snapshot().units[0].active,"approach wakes warden")
	if not check(ui.pilot_instance(3),"pilot another rig"): return false
	if not await advance("incoming",156): return false
	_report("defence")
	check(wounds>0 and ui.pilot_id()==3 and ui.deckwalker.health<3,"real runner contact while piloting Midge")
	var u: Dictionary = roster.snapshot().units[0]
	check(u.accepted==2 and u.shots==0 and u.state=="empty","spent after two accepted shots")
	if not check(ui.toggle_pause(),"pause"): return false
	if not await until(paused_publication,"drained"): return false
	if not await _start("seeker",205,1,3): return false
	if not await advance("patrol dormant",38): return false
	check(roster.snapshot().units[0].state=="waiting" and ui.actor_observation(2).last_sequence<1,"no global countdown")
	var session: Node = host.physical_actor_session
	var view: Dictionary = session.workbench_policy_observation(2)
	var claim: Dictionary = session.make_command(view,view.last_sequence+1,{"move":Vector2.ZERO},12)
	check(session.submit_workbench_policy(2,claim),"another policy holds the actor")
	jobs = 1
	if not await advance("existing lease",5): return false
	check(ui.actor_observation(2).last_sequence==claim.sequence,"opponent cannot steal another live lease")
	if not await advance("pursuit",77): return false
	_report("pursuit")
	u = roster.snapshot().units[0]
	check(u.active and u.position.x>221,"seeker approaches under lease after job")
	if not check(ui.toggle_pause(),"pause pursuit"): return false
	if not await until(paused_publication,"after pursuit"): return false
	if not await _start("skipper",244,0,3): return false
	if not await advance("hop",52): return false
	_report("hop")
	u = roster.snapshot().units[0]
	check(u.active and u.next_jump>0,"skipper requests a supported jump")
	if not check(ui.toggle_pause(),"pause skipper"): return false
	if not await until(paused_publication,"before counter"): return false
	if not await _start("warden",313,1,3,12): return false
	if not await advance("player aim",55): return false
	_press(KEY_Y,true)
	if not await advance("counter",3): return false
	_press(KEY_Y,false)
	if not await advance("resolve",38): return false
	_report("defeat")
	u = roster.snapshot().units[0]
	check(u.health==0 and u.state=="down","accepted player payload defeats opponent")
	jobs = 1
	if not await advance("after defeat",62): return false
	check(roster.snapshot().units[0].accepted==0,"defeated rig stays physical and idle")
	physics_frame.disconnect(_dispatch)
	return true
