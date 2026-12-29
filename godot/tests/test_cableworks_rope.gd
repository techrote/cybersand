extends SceneTree

# Isolated motor receipts. The comparison bay separately checks the real
# material owner. No private replacement controller or point-mass model.
const Rig = preload("res://scripts/physical_actor_rig.gd")
const Catalog = preload("res://scripts/physical_actor_catalog.gd")
const Bridge = preload("res://scripts/rapier_physics_bridge.gd")
const DT := 1.0 / 60.0
const START := Vector2(150, 216)
const RAIL := [120, 150, 155, 8]
const BAY := [120, 150, 155, 8, 192, 158, 10, 18]

var rig := Rig.new()
var bridge := Bridge.new()
var checks := 0
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("CABLE: " + reason)


func command(packet: Dictionary) -> Dictionary:
	rig.advance(packet, DT)
	return rig.observation()


# Set up known positions on the actual server to isolate topology transitions
# from subsequent integration, drag, gravity, and joint response.
func place(at: Vector2) -> void:
	rig.refresh_observation()
	var delta := at - rig.centre()
	for body: RigidBody2D in rig.bodies():
		var rid := body.get_rid()
		var pose: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
		pose.origin += delta
		PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM, pose)
		PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2.ZERO)
	rig.refresh_observation()


func around_lip() -> void:
	var cast := {"primary": true, "aim": Vector2(30, -58)}
	var miss := command({"primary": true, "aim": Vector2.LEFT})
	check(not miss.rope_attached and miss.cable.event == "miss" and miss.applied_impulse == Vector2.ZERO, "miss is passive")
	command({})
	for tick: int in 4:
		command(cast)
	check(rig.rope_attached and rig.anchor.distance_to(Vector2(180, 158)) < 0.1, "fresh press buffered through miss")
	place(Vector2(230, 216))
	var wrap := command(cast)
	check(wrap.rope_attached and wrap.cable.pivots.size() == 1, "caught a real lip")
	if not wrap.rope_attached or wrap.cable.pivots.size() != 1:
		print("CW_WRAP_FAILURE ", wrap.cable)
		return
	var pivot: Vector2 = wrap.cable.pivots[0]
	var length := rig.centre().distance_to(pivot) + pivot.distance_to(rig.anchor)
	check(pivot.distance_to(Vector2(192, 176)) < 0.5 and is_equal_approx(wrap.cable.length, length), "length through actual corner")
	check(wrap.cable.pull.normalized().is_equal_approx(rig.centre().direction_to(pivot)), "impulse along first segment")
	check(wrap.cable.points == PackedVector2Array([rig.centre(), pivot, rig.anchor]), "rendered path")
	for slot: int in [2, 3, 1]:
		var change := command({"primary": true, "cw_jet": 1, "cw_slot": slot})
		check(change.rope_attached and change.cable.slot == slot and change.cable.jet == 0 \
			and change.cable.reserve == wrap.cable.reserve and change.anchor == wrap.anchor \
			and change.rope_length == wrap.rope_length and change.cable.pivots == wrap.cable.pivots, "taut switch %d" % slot)
	place(Vector2(222, 169))
	var chain := command(cast)
	check(chain.rope_attached and chain.cable.pivots.size() == 2 and chain.cable.points.size() == 4, "both lower corners")
	check(chain.cable.pull == Vector2.ZERO and chain.cable.length < chain.rope_length, "slack wrapped line is passive")
	print("CW_CHAIN ",chain.cable)
	place(START)
	command(cast) # Unwind one lip at a time.
	var free := command(cast)
	check(free.rope_attached and free.cable.pivots.is_empty() and free.cable.pull == Vector2.ZERO, "clear unwrap without kick")
	var release := command({"cw_slot": 2})
	check(not release.rope_attached and release.cable.event == "release" and release.applied_impulse == Vector2.ZERO, "release on same tick as swap")
	command(cast) # Inside rehook window.
	command({"primary":true,"cw_slot":3})
	for i in 5: command(cast)
	check(not rig.rope_attached,"held cast buffer cleared on swap")
	command({"cw_slot":2})
	var jet := command({"cw_jet": -1})
	check(jet.cable.jet == -1 and jet.cable.reserve == 2.0 and jet.applied_impulse.x < 0, "fresh left jet")
	for slot: int in [3, 1, 2]:
		check(command({"cw_slot": slot}).cable.reserve == 2.0, "reserve carried")
	command({"cw_slot": 1})
	command(cast)
	place(Vector2(230, 216))
	check(command(cast).cable.pivots.size() == 1, "bent again")
	bridge.rebuild_hard_surface_colliders_from_rectangles(PackedInt32Array(RAIL))
	bridge.step()
	var gone := command(cast)
	check(not gone.rope_attached and gone.cable.event == "broken" and gone.cable.pull == Vector2.ZERO, "destroyed lip cannot pull")
	print("CW_WRAP ", wrap.cable)


func moving_hook() -> void:
	var load := RigidBody2D.new()
	var collider := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(12, 8)
	collider.shape = rect
	load.add_child(collider)
	load.position = Vector2(200, 216)
	load.gravity_scale = 0.0
	load.mass = 0.7
	load.inertia = 12.0
	root.add_child(load)
	bridge.step()
	rig.cancel()
	place(START)
	for tick: int in 4:
		command({})
	var hit := command({"primary": true, "aim": Vector2.RIGHT})
	check(hit.cable.moving and rig.held_body() == load, "hook captures body")
	var pose := Transform2D(0.25, Vector2(205, 220))
	PhysicsServer2D.body_set_state(load.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, pose)
	bridge.step()
	var pull := command({"primary": true, "reel": 1.0})
	check(pull.rope_attached and pull.anchor.is_equal_approx(pose * Vector2(hit.cable.local)), "translation and rotation")
	check(pull.cable.pull.x > 0.0 and pull.cable.pull.is_equal_approx(-pull.cable.reaction), "equal opposing impulses")
	var velocity: Vector2 = PhysicsServer2D.body_get_state(load.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	check(velocity.x < 0.0, "real load accelerated")
	load.collision_layer = 0
	var retired := command({"primary": true, "reel": 1.0})
	check(not retired.rope_attached and rig.held_body() == null and retired.cable.pull == Vector2.ZERO, "retired body cannot pull")
	print("CW_HOOK ", pull.cable, " velocity ", velocity)
	load.free()


func run() -> void:
	root.add_child(rig)
	var model: Dictionary = Catalog.entry(&"swinger")
	model.id = &"cw_pure"
	check(rig.configure(model, START) == OK, "configure")
	check(bridge.initialize(rig.get_world_2d().space, rig.bodies(), rig.body_sizes()) == OK, "bridge")
	check(bridge.rebuild_hard_surface_colliders_from_rectangles(PackedInt32Array(BAY)) == 2, "terrain")
	bridge.step()
	place(START)
	if failed == 0:
		around_lip()
		moving_hook()
	bridge.shutdown()
	rig.close()
	rig.free()
	await process_frame
	print("Cableworks rig: %d assertions, %d failures" % [checks, failed])
	quit(0 if failed == 0 else 1)
