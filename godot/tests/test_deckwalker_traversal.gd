extends "res://tests/test_player_acrobat_physics.gd"

# Pinned Rapier and the same chassis, controller, gravity and geometry as
# Workbench. No scripted poses, synthetic sensor hits or extra simulation.
const WorkbenchBridge = preload("res://scripts/workbench_physics_bridge.gd")
const Cast = preload("res://scripts/workbench_actor_catalog.gd")
const Field = preload("res://scripts/deckwalker_traversal_field.gd")
const Handling = preload("res://scripts/deckwalker_handling.gd")
var field: RefCounted


func surface(role: String, x: int, y: int, w: int, h: int = 2) -> Dictionary:
	return {"phase":"attached","source":{"traversal":role},"box":Rect2i(x,y,w,h)}


func install(fronts: Dictionary, profile := "original") -> void:
	field = Field.new()
	field.sync(owner,fronts)
	rig.enable_traversal(field)
	rig._player_controller.configure(profile,Handling.stock().get(profile,{}))


func cleanup() -> void:
	field.sync(owner,{})
	await close_fixture()


func test_stack(profile: String) -> void:
	if not setup(false,Vector2(120,209)): return
	var fronts := {"upper":surface("drop",60,204,180),"lower":surface("deck",60,220,180)}
	install(fronts,profile)
	await process_frame
	settle()
	var floor_level: float = rig.centre().y
	expect(rig.observation().traversal.surface == "lower",profile+" · solid from above, passes the upper lip from below")
	var apex := floor_level
	for i: int in 130:
		var view := step({"primary":i < 55})
		apex = minf(apex,view.position.y)
	var view: Dictionary = rig.observation()
	var landing_level: float = view.position.y
	expect(apex < 195.0 and landing_level < floor_level-13 and view.traversal.surface == "upper",profile+" · jumps through underside then rests on one-way deck")
	expect(view.traversal.drop and view.grounded,profile+" · authored drop available")
	var result := step({"primary":true,"move":Vector2.DOWN})
	expect(result.velocity.y > 0.0 and result.traversal.dropping == "upper",profile+" · drop preempts burst")
	for i: int in 72: step({"primary":true,"move":Vector2.DOWN})
	expect(rig.observation().player_movement.stance == "standing",profile+" · drop chord stays consumed through landing")
	view = step()
	expect(view.traversal.surface == "lower" and not view.traversal.drop and view.position.y < 215,profile+" · lower lip still collides under held drop")
	var stable: int = field.surfaces.upper.body.get_instance_id()
	field.retire("lower")
	for i: int in 32: view = step()
	expect(view.position.y > floor_level+6 and not view.grounded and view.traversal.surface == "",profile+" · destroyed deck loses support")
	expect(field.surfaces.upper.body.get_instance_id() == stable,profile+" · unrelated collider unchanged")
	metrics[profile] = [floor_level,apex,landing_level,view.position.y]
	await cleanup()


func test_ladder() -> void:
	if not setup(true,Vector2(120,209)): return
	install({"rope":surface("ladder",117,170,6,50),"lip":surface("drop",90,168,60)},"arcade")
	settle()
	expect(rig.observation().traversal.can_climb,"ladder within reach")
	for i in 35: step({"move":Vector2.UP})
	var gripping := step()
	expect(gripping.traversal.climbing and gripping.position.y < 196.0,"bounded climbing impulse")
	var hold_height: float = gripping.position.y
	for i in 16: gripping = step()
	expect(absf(gripping.position.y-hold_height) < 1.0,"idle grips hold under gravity")
	for i in 12: gripping = step({"move":Vector2.DOWN})
	expect(gripping.position.y > hold_height+4.0,"controlled descent")
	for i in 108: step({"move":Vector2.UP})
	for i in 34: step()
	var finish: Dictionary = rig.observation()
	expect(finish.traversal.surface == "lip" and not finish.traversal.climbing,"climb through lip and dismount")
	metrics.ladder = [hold_height,gripping.position.y,finish.position.y]
	await cleanup()


func test_moving() -> void:
	if not setup(false,Vector2(120,208)): return
	var support := RigidBody2D.new()
	support.mass = 500.0
	support.gravity_scale = 0.0
	support.position = Vector2(120,223)
	support.linear_velocity = Vector2(18,3)
	support.angular_velocity = 0.05
	support.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	support.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = Vector2(128,6)
	support.add_child(shape)
	owner.add_child(support)
	install({},"arcade")
	for i in 70: step()
	var riding: Dictionary = rig.observation()
	var departure := step({"primary":true})
	expect(riding.traversal.support == "moving" and riding.traversal.velocity.x > 15.0,"translating and rotating support sensed")
	expect(riding.position.x > 130 and absf(riding.traversal.relative_velocity.x) < 5.0,"idle does not brake against the world")
	expect(departure.velocity.x > 12 and departure.velocity.y < -48,"jump preserves platform carry")
	metrics.moving = [riding.traversal.velocity,riding.velocity,departure.velocity]
	support.free()
	await cleanup()


func test_cables() -> void:
	for model: String in Cast.Cableworks.NAMES:
		rig = Rig.new()
		owner.add_child(rig)
		expect(rig.configure(Cast.definition(model),Vector2(120,196)) == OK,model+" configures")
		bridge = Bridge.new()
		expect(bridge.initialize(owner.get_world_2d().space,rig.bodies(),rig.body_sizes()) == OK,model+" uses the bridge")
		field = Field.new()
		field.sync(owner,{"platform":surface("drop",50,220,140),"ladder":surface("ladder",116,153,8,67)})
		rig.enable_traversal(field)
		settle()
		var view: Dictionary = rig.observation()
		expect(view.traversal.surface == "platform" and view.position.y < 218,model+" rides the lip")
		expect(not view.traversal.drop and not view.traversal.can_climb,model+" retains its own controls")
		for tick: int in 6: view = step({"move":Vector2.DOWN})
		expect(view.has("cable") and not view.traversal.climbing and view.position.y < 222,model+" still has its own motor")
		metrics[model] = [view.position.y,view.traversal.support]
		await cleanup()


func test_mantle() -> void:
	if not setup(true,Vector2(120,209)): return
	install({"ledge":surface("deck",127,209,110)},"arcade")
	settle()
	var before: Dictionary = rig.observation()
	expect(before.traversal.ledge == 1,"right lip within reach")
	var grab := step({"move":Vector2(1,-1)})
	expect(grab.velocity.y < -30.0 and grab.traversal.mantle == 1,"intentional reach gives a bounded lift")
	for tick: int in 16: step({"move":Vector2.RIGHT})
	for tick: int in 66: step()
	var top: Dictionary = rig.observation()
	expect(top.traversal.surface == "ledge","mantle lands without a pose write")
	metrics.mantle = [before.position,grab.velocity,top.position]
	await cleanup()


func test_rotation_refresh() -> void:
	var pose := Transform2D(0.6, Vector2(120,208))
	var radial := Transform2D(pose.x*1.00002,pose.y*1.00002,pose.origin)
	expect(WorkbenchBridge.needs_rotation_refresh(radial),"proper radial drift eligible before refusal")
	for bad: Transform2D in [pose,Transform2D(radial.x,pose.y,pose.origin),
			Transform2D(radial.x,radial.y+radial.x*0.00001,pose.origin),
			Transform2D(radial.x,-radial.y,pose.origin),
			Transform2D(radial.x,radial.y,Vector2(INF,0)),
			Transform2D(pose.x*1.00006,pose.y*1.00006,pose.origin)]:
		expect(not WorkbenchBridge.needs_rotation_refresh(bad),"never repair a scaled, skewed, refused or unchanged pose")

	# A small angular velocity held over many turns isolates the roundoff
	# seen on the loaded hook arm after handing off in the Annex.
	var arm := RigidBody2D.new()
	arm.gravity_scale = 0.0
	arm.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	arm.angular_damp = 0.0
	arm.transform = pose
	arm.angular_velocity = 0.0005
	arm.can_sleep = false
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = Vector2(6,4)
	arm.add_child(shape)
	owner.add_child(arm)
	var parts: Array[RigidBody2D] = [arm]
	var workbench := WorkbenchBridge.new()
	expect(workbench.initialize(owner.get_world_2d().space,parts,PackedVector2Array([shape.shape.size])) == OK,"long-running arm uses Workbench owner")
	var peak := 0.0
	var refreshed := 0
	for tick: int in 6500:
		workbench.step()
		if (tick+1)%32 != 0: continue
		var state := PhysicsServer2D.body_get_direct_state(arm.get_rid())
		var before := state.transform
		var speed := state.angular_velocity
		var velocity := state.linear_velocity
		peak = maxf(peak,absf(before.x.length_squared()-1.0))
		workbench.refresh_rotations_before_step()
		if not WorkbenchBridge.needs_rotation_refresh(before): continue
		refreshed += 1
		var after := PhysicsServer2D.body_get_direct_state(arm.get_rid())
		expect(absf(after.transform.x.length_squared()-1.0) < 0.000001 and after.transform.origin == before.origin
			and is_equal_approx(after.transform.get_rotation(),before.get_rotation()),"reprojection preserves origin and angle")
		expect(after.angular_velocity == speed and after.linear_velocity == velocity,"reprojection preserves momentum")
	expect(peak < WorkbenchBridge.RIGID_BASIS_TOLERANCE,"long-running arm remains strictly admissible")
	metrics.rotation = {"peak":peak,"refreshed":refreshed}
	workbench.shutdown()
	arm.free()


func run() -> void:
	owner = Node2D.new()
	root.add_child(owner)
	for profile: String in ["original","arcade","physical"]: await test_stack(profile)
	await test_ladder()
	await test_moving()
	await test_mantle()
	await test_cables()
	test_rotation_refresh()
	owner.free()
	await process_frame
	print("DECKWALKER_TRAVERSAL ",metrics)
	print("DECKWALKER_TRAVERSAL %d assertions · %d failures" % [assertions,failures])
	quit(0 if failures == 0 else 1)
