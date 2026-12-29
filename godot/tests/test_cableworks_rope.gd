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
	var miss := command({"primary": true, "aim": Vector2.LEFT, "cw_tuning":{"cast":0.05}})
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
	var release := command({"cw_slot": 2, "cw_tuning":{"rehook":0.033}})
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


func new_hold() -> void:
	rig.cancel()
	for tick: int in 6: command({})
	place(START)


func reach_and_assist() -> void:
	new_hold()
	# The direct ray passes two cells left of the beam at y=158. A real
	# sample three degrees inside the optional cone can still reach steel.
	var edge := Vector2(-32,-58)
	var raw := command({"aim":edge})
	check(not raw.cable.next.is_finite() and not raw.cable.next_assisted,"no automatic aim correction")
	check(raw.cable.clear_end.is_equal_approx(START+edge.normalized()*112),"empty sight stops at Free range")
	var packet := {"aim":edge,"cw_tuning":{"assist":6.0}}
	var preview := command(packet)
	check(preview.cable.next_assisted and preview.cable.next.x > 120.0,"visible assisted target")
	check(not preview.cable.clear_end.is_finite() and is_equal_approx(preview.cable.catch_distance,START.distance_to(preview.cable.next)),"assisted preview replaces range cap with a real distance")
	packet.primary = true
	var saved := command(packet)
	check(saved.cable.assisted and saved.rope_attached and saved.anchor == preview.cable.next,"preview and acquisition agree")
	check(saved.ray_queries <= rig.MAX_RAYS,"cone respects sensor budget")
	command({})
	var fresh := command({"primary":true,"aim":Vector2.UP,"cw_tuning":{"assist":6.0,"buffer":0.0}})
	check(not fresh.cable.assisted and fresh.anchor == Vector2(150,158),"direct hit wins and zero buffer still casts")
	check(fresh.cable.sampled and fresh.cable.catch_distance == 58 and not fresh.cable.latched, "measured direct hold")
	command({"cw_tuning":{"rehook":0.05}})
	var queued := command({"primary":true,"aim":Vector2.UP,"cw_tuning":{"buffer":0.09}})
	check(queued.cable.buffered > 0.0 and not queued.rope_attached,"queue during cooldown")
	for i in 4: command({"primary":true,"aim":Vector2.LEFT})
	check(rig.anchor == Vector2(150,158),"buffer holds press direction through a mouse reversal")
	command({"cw_tuning":{"rehook":0.05}})
	for i in 5: command({"primary":true,"aim":Vector2.UP,"cw_tuning":{"buffer":0.0}})
	check(not rig.rope_attached,"zero buffer discards blocked press")

	new_hold()
	place(Vector2(150,267))
	var far := command({"primary":true,"aim":Vector2.UP})
	check(far.rope_attached and far.cable.payout == 109.0,"Free reaches past the reference horizon")
	var smaller := command({"primary":true,"cw_slot":2,"cw_tuning":{"reach":48.0}})
	check(smaller.rope_attached and smaller.cable.payout == 109.0 and smaller.cable.pull == Vector2.ZERO,"shorter live range does not yank an existing hold")
	var pay := command({"primary":true,"reel":-1.0,"cw_tuning":{"reach":48.0}})
	check(pay.cable.payout == 109.0 and pay.cable.limited,"no further payout beyond new reach")
	var haul := command({"primary":true,"reel":1.0,"cw_tuning":{"reach":48.0,"winch":300.0}})
	check(haul.cable.payout > 106.0 and haul.tension <= 300.01,"reel rate and force cap still enforced")
	command({"cw_slot":1})


func three_lips() -> void:
	new_hold()
	bridge.rebuild_hard_surface_colliders_from_rectangles(PackedInt32Array(BAY))
	bridge.step()
	place(START)
	var cast := {"primary":true,"aim":Vector2(30,-58),"cw_tuning":{"unwrap":0.041}}
	command(cast)
	place(Vector2(230,216))
	command(cast)
	var graze := Vector2(200.4,190)
	place(graze)
	check(command(cast).cable.pivots.size() == 1,"grazing lip debounced")
	place(Vector2(202,190))
	command(cast)
	place(graze)
	command(cast)
	check(command(cast).cable.pivots.size() == 1,"blocked reversal resets clear time")
	check(command(cast).cable.pivots.is_empty(),"confirmed tangent unwinds")
	place(Vector2(230,216))
	command(cast)
	place(Vector2(222,169))
	command(cast)
	bridge.rebuild_hard_surface_colliders_from_rectangles(PackedInt32Array(BAY + [206,158,10,16]))
	bridge.step()
	place(Vector2(222,169))
	var triple := command(cast)
	print("CW_TRIPLE ",triple.cable," queries ",triple.ray_queries)
	check(triple.cable.pivots.size() == 3 and triple.cable.points.size() == 5,"third live bend")
	check(triple.ray_queries <= rig.MAX_RAYS and triple.cable.pull.is_zero_approx(),"bounded slack route")
	bridge.rebuild_hard_surface_colliders_from_rectangles(PackedInt32Array(BAY + [206,158,10,22]))
	bridge.step()
	var blocked := command(cast)
	check(not blocked.rope_attached and blocked.cable.event == "broken" and blocked.cable.pull.is_zero_approx(),"fourth turn fails visibly without stale pull")
	bridge.rebuild_hard_surface_colliders_from_rectangles(PackedInt32Array(RAIL))
	bridge.step()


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


func brake_on_moving_deck() -> void:
	new_hold()
	var deck := RigidBody2D.new()
	var collider := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(60, 8)
	collider.shape = rect
	deck.add_child(collider)
	deck.position = START + Vector2(0, 11.7)
	deck.gravity_scale = 0.0
	deck.mass = 1.0
	deck.inertia = 16.0
	root.add_child(deck)
	bridge.step()
	place(START)
	var rid := deck.get_rid()
	PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2(4, 0))
	PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.2)
	var stop := command({"cw_slot":3, "move":Vector2.DOWN})
	check(stop.cable.braced and rig._support.get("rid") == rid, "Hauler braces against a dynamic deck")
	check(is_equal_approx(absf(stop.cable.slip), 4.8), "slip includes motion at the rotating contact")
	var velocity: Vector2 = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var spin: float = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
	var chassis: Vector2 = PhysicsServer2D.body_get_state(rig.bodies()[0].get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var contact := velocity.x + 4.0 * spin
	print("CW_DECK slip ", absf(stop.cable.slip), " -> ", absf(chassis.x - contact), " impulse ", stop.applied_impulse)
	check(absf(chassis.x - contact) < 0.01, "brake arrests slip without reversing it")
	check(absf((velocity.x - 4.0) * deck.mass + chassis.x * rig._total_mass) < 0.01, "brake conserves linear momentum")
	deck.free()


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
		reach_and_assist()
		three_lips()
		moving_hook()
		brake_on_moving_deck()
	bridge.shutdown()
	rig.close()
	rig.free()
	await process_frame
	print("Cableworks rig: %d assertions, %d failures" % [checks, failed])
	quit(0 if failed == 0 else 1)
