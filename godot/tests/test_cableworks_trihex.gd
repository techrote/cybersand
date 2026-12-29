extends SceneTree

const Rig = preload("res://scripts/physical_actor_rig.gd")
const Catalog = preload("res://scripts/physical_actor_catalog.gd")
const Equipment = preload("res://scripts/physical_usable_equipment.gd")
const Trihex = preload("res://scripts/cableworks_trihex.gd")
const Bridge = preload("res://scripts/rapier_physics_bridge.gd")
const DT := 1.0 / 60.0

var checks := 0
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("TRIHEX " + reason)

func run() -> void:
	play(false)
	play(true)
	await process_frame
	print("Trihex %d checks, %d failures" % [checks, failed])
	quit(0 if failed == 0 else 1)

func play(throat: bool) -> void:
	var rig := Rig.new()
	root.add_child(rig)
	var model := Equipment.definition(Trihex.definition(Catalog.entry(&"scrabbler")))
	var start := Vector2(98,216)
	check(rig.configure(model,start) == OK, "rig configuration")
	check(rig.bodies().size() == 7 and rig.physical_joint_count() == 6,"six working hinges, integral mount")
	if rig._player_controller == null: rig._player_controller = Trihex.new()
	var bridge := Bridge.new()
	check(bridge.initialize(rig.get_world_2d().space, rig.bodies(), rig.body_sizes()) == OK, "bridge")
	var terrain := PackedInt32Array([12,230,256,8])
	if throat: terrain.append_array([72,197,50,10,78,207,6,2,87,228,5,2])
	else: terrain.append_array([40,150,160,8])
	check(bridge.rebuild_hard_surface_colliders_from_rectangles(terrain) > 0,"terrain")
	bridge.step()
	var phases: Array[String] = []
	var highest := start.y
	var max_feet := 0
	var hit := false
	var lip := false
	var caught := false
	var dual := false
	var grip := false
	var released := false
	var spin := 0.0
	for tick in 144:
		var move := Vector2.ZERO
		if throat and tick >= 18 and tick < 28: move = Vector2.DOWN
		if tick == 33: move = Vector2(-0.66,-0.74)
		if tick >= 55 and tick < 70 and throat: move = Vector2.DOWN
		if tick == 70 and throat: move = Vector2(0.66,-0.74)
		if tick >= 70 and tick < 100 and throat and tick != 70: move = Vector2.RIGHT
		var packet := {"move":move,"aim":Vector2(-0.4,-0.91) if tick in [55,56] else Vector2.UP,"primary":throat and ((tick >= 20 and tick < 28) or (tick >= 57 and tick < 68))}
		rig.advance(packet,DT)
		var view := rig.observation()
		var state: Dictionary = view.player_movement
		if not state.phase in phases: phases.append(state.phase)
		max_feet = maxi(max_feet,state.feet)
		highest = minf(highest,view.position.y)
		hit = hit or state.struck
		lip = lip or state.lip == 2
		caught = caught or (tick >= 55 and state.claw == 2 and state.hold.y <= 209.5 and state.grip_impulse.length() > 0.0)
		grip = grip or (state.claw >= 0 and state.grip_impulse.length() > 0.001)
		dual = dual or (state.claw >= 0 and view.rope_attached)
		released = released or (tick > 70 and state.claw == -1 and not view.rope_attached)
		if tick >= 70 and tick < 85: spin = maxf(spin,absf(view.angular_velocity))
		if tick in [31,45,55,70,85,120]: print("TRIHEX ",tick," ",view.position," ",state.phase," feet ",state.feet," lip ",state.lip," claw ",state.claw," reserve ",state.reserve)
		bridge.step()
		rig.complete_step()
	print("TRIHEX throat=",throat," phases=",phases, " high=",highest, " grip=",grip," dual=",dual," spin=",spin," end=",rig.centre())
	check(max_feet >= 2, "two contacting feet")
	check(rig.fault.is_empty(),"finite Rapier movement")
	if throat:
		check(hit and lip and "scrabble" in phases,"real lower link contact with maintenance lip changes stance")
		check(caught,"S holds the underside with the reaching foot")
		check(grip and dual and released,"independent short grip, rope and release")
		check("twist" in phases and spin > 0.2,"second press rotates under contact")
	else:
		for phase in ["coil","kick","burst","tuck","reach"]: check(phase in phases,"open "+phase)
		check(start.y - highest > 19.0,"committed open takeoff")
	bridge.shutdown()
	rig.close()
	rig.free()
