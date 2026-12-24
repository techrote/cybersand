extends RefCounted

## The crew of a theatre tier: ordinary Workbench machines in the same World as
## the tower, each under a small driver of its own. A driver only holds the
## controls a player would, for as long as its program says. It never sets a
## position or a speed, so whatever the wreck does to a machine really happens
## to it. Any of them can be taken over from the Actors panel at any time.
const Setup = preload("res://scripts/workbench_setup.gd")
const Catalog = preload("res://scripts/workbench_actor_catalog.gd")
const PowerTune = preload("res://scripts/workbench_power_tune.gd")
const PRODUCER := &"human"
const LEASE := 6

var members: Array = []
var log: Array = []        # One row a turn: [turn, for each member [x, y, turn angle, vx, vy, spin, what it was doing]]
var refused := {}


## The members as actors of an ordinary start.
static func enlist(doc: Dictionary, rows: Array) -> void:
	for row: Dictionary in rows:
		var model := str(row.model)
		var at := Vector2(float(row.at[0]),float(row.at[1]))
		if row.get("stands",false): at.y -= Catalog.bounds(model).end.y+1.0
		var actor: Dictionary = Setup.instance(model,doc.actors.size()+1,at)
		var control: Dictionary = Catalog.control_for(actor)
		control.source = "human" # The keyboard only ever reaches the one that is piloted.
		actor["control"] = control
		if row.has("heavier") and actor.has("pixelflyers"):
			# An aircraft carries its own numbers: the same machine, heavy enough to matter.
			var state: Dictionary = actor.pixelflyers
			state.structure.mass_scale = float(state.structure.mass_scale)*float(row.heavier)
			state.flight.max_thrust = float(state.flight.max_thrust)*float(row.get("stronger",row.heavier))
			state.flight.torque = float(state.flight.torque)*float(row.heavier)
		if row.get("tune","") != "" and PowerTune.offers(model): actor.options["tune"] = str(row.tune)
		doc.actors.append(actor)
	doc.next_id = doc.actors.size()+1


func muster(rows: Array) -> void:
	members = rows.duplicate(true)
	log.clear()
	refused.clear()


func step(session: Node, turn: int, piloted: int = 0) -> void:
	var line: Array = [turn]
	for index: int in members.size():
		var member: Dictionary = members[index]
		var slot: int = session.slot_for_instance(index+1)
		if slot < 0: continue
		var state: Dictionary = session.workbench_actor_state(index+1)
		var task: Dictionary = {}
		for row: Dictionary in member.program: if turn >= int(row.from) and turn < int(row.until): task = row
		var doing := str(task.get("do","rest"))
		line.append([state.position.x,state.position.y,state.rotation,state.linear_velocity.x,state.linear_velocity.y,state.angular_velocity,doing])
		if piloted == index+1 or str(session._definitions[slot].producer) != str(PRODUCER): continue # Somebody has taken the controls.
		if not session.submit_local(slot,_controls(member,task,state),PRODUCER,LEASE):
			var why: String = str(session.last_error)
			refused[why] = int(refused.get(why,0))+1
	log.append(line)


func _controls(member: Dictionary, task: Dictionary, state: Dictionary) -> Dictionary:
	var way := Vector2(float(task.get("way",[0,0])[0]),float(task.get("way",[0,0])[1]))
	match str(member.kind):
		"tracks": return {"move":way,"tracks":{}}
		"flywheel": return {"move":way,"primary":way != Vector2.ZERO}
		"hover":
			var post := Vector2(float(task.get("to",member.at)[0]),float(task.get("to",member.at)[1]))
			return {"move":((post-Vector2(state.position))/24.0).limit_length(1.0)}
		"lander":
			# Point the engine where the push is wanted, with enough up to stay there.
			var target := Vector2(float(task.get("to",member.at)[0]),float(task.get("to",member.at)[1]))
			var off: Vector2 = target-Vector2(state.position)
			var speed := Vector2(state.linear_velocity)
			var most := float(task.get("force",220.0))
			# Height first: a push that climbs over what it should push is no push.
			var push := Vector2(clampf(off.x*2.0-speed.x*1.6,-most,most),clampf(off.y*9.0-speed.y*5.0,-220.0,220.0)-float(state.gravity))
			var lean: float = angle_difference(float(state.rotation)-PI*0.5,push.angle())
			return {"pixelflyers":{"thrust":clampf(push.length()/(380.0*float(member.get("stronger",1.0))/float(member.get("heavier",1.0))),0.0,1.0) if absf(lean) < 1.3 else 0.0,
				"torque":clampf(lean*3.0-float(state.angular_velocity)*0.6,-1.0,1.0)}}
	return {"move":way}
