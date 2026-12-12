extends "res://tests/test_rapier_publication_frontier.gd"

# Reuse every independent field/immutability witness in the retained frontier
# fixture, while changing real server mass before steps and inside a contact
# callback. Scene property caches intentionally retain their initial values.
var mass_revisions: int = 0
var mass_callback_revisions: int = 0


func complete_turn(label: String) -> void:
	var completed: Dictionary = session.observe()
	for slot: int in range(bodies.size()):
		var rid: RID = bodies[slot].get_rid()
		var sleeping: bool = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING)
		PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_MASS,
			2.25 + float(slot) + float(mass_revisions % 4) * 0.5)
		if sleeping:
			PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING, true)
	mass_revisions += 1
	check(session.observe() == completed, label + " pending mass cannot rewrite prior completed publication")
	super.complete_turn(label)


func during_contact(other: Node) -> void:
	super.during_contact(other)
	for slot: int in range(bodies.size()):
		var rid: RID = bodies[slot].get_rid()
		var sleeping: bool = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING)
		PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_MASS, 8.25 + float(slot))
		if sleeping:
			PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING, true)
	mass_callback_revisions += 1


func run() -> void:
	super.run()
	check(mass_revisions > 0 and mass_callback_revisions > 0,
		"mass edits execute before steps and in actual query-flush contact callbacks")
	print("RAPIER_MASS_PUBLICATION ", JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures,
		"mass_revisions":mass_revisions,"mass_callback_revisions":mass_callback_revisions,
		"scope":"authoritative completed mass observation; raw changes do not grant native response authority"}))
	quit(0 if failures.is_empty() else 1)
