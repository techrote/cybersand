extends SceneTree

# FRAGMENT-CONTACT-004: backend-level activation contract for coherent material
# fragments. A fragment is reserved frozen with collision layer/mask 0, enters
# the space, then becomes rigid with layer/mask 1 while already resting on
# static terrain. Requesting sleep in that same transition left the selected
# backend without a terrain contact for some rotated fragments (the TIMBER-337
# one-cell Wood child at rotation -3.122 rad): once woken it fell straight
# through the floor. The owner therefore activates awake and honours the native
# sleeping request after one completed rigid step. This test proves the
# corrected sequence rests in every shape/rotation/gap case and reports (without
# asserting, since a backend fix may remove it) the legacy hazard.

const FLOOR := Rect2(128, 464, 64, 8)
const ROTATION := -3.1224806
var checks: int = 0
var failures: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		failures.append(label)
		push_error("MATERIAL_ACTIVATION_SLEEP_CONTACT " + label)
	return value

func make_floor() -> StaticBody2D:
	var node := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = FLOOR.size
	shape.shape = rect
	shape.position = FLOOR.get_center()
	node.add_child(shape)
	root.add_child(node)
	return node

# Mirrors _reserve_material_body: frozen, layer/mask 0, CCD cast-shape, unit mass.
func make_fragment(size: Vector2, origin: Vector2, flipped: bool) -> RigidBody2D:
	var node := RigidBody2D.new()
	node.freeze = true
	node.collision_layer = 0
	node.collision_mask = 0
	node.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	node.max_contacts_reported = 32
	node.mass = 1.0
	var material := PhysicsMaterial.new()
	material.friction = 0.78
	node.physics_material_override = material
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	shape.position = size * 0.5
	node.add_child(shape)
	node.transform = Transform2D(ROTATION, origin + size) if flipped else Transform2D(0.0, origin)
	return node

func drop(size: Vector2, gap: float, flipped: bool, deferred: bool) -> Dictionary:
	var floor_node := make_floor()
	for _i: int in 3: await physics_frame
	var node := make_fragment(size, Vector2(140.0, FLOOR.position.y - size.y - gap), flipped)
	root.add_child(node)
	await physics_frame
	node.freeze = false
	node.collision_layer = 1
	node.collision_mask = 1
	node.sleeping = not deferred
	await physics_frame
	if deferred: node.sleeping = true
	var start_y: float = node.global_position.y
	var floor_frames: int = 0
	for i: int in 180:
		if i == 30: node.sleeping = false # a neighbour wakes it
		await physics_frame
		var state := PhysicsServer2D.body_get_direct_state(node.get_rid())
		for c: int in state.get_contact_count():
			if state.get_contact_collider_object(c) == floor_node: floor_frames += 1
	var result: Dictionary = {"size":[size.x,size.y],"gap":gap,"flipped":flipped,"deferred":deferred,
		"drop":node.global_position.y - start_y,"floor_contact_frames":floor_frames}
	node.free()
	floor_node.free()
	return result

func run() -> void:
	var rows: Array[Dictionary] = []
	var hazard: int = 0
	for size: Vector2 in [Vector2(1,1), Vector2(3,3), Vector2(8,2), Vector2(2,5)]:
		for gap: float in [0.0, 2.0]:
			for flipped: bool in [false, true]:
				var corrected: Dictionary = await drop(size, gap, flipped, true)
				var legacy: Dictionary = await drop(size, gap, flipped, false)
				rows.append(corrected); rows.append(legacy)
				var label: String = "%dx%d gap %.0f %s" % [size.x, size.y, gap, "flipped" if flipped else "upright"]
				check(float(corrected.drop) <= gap + 0.25, "corrected activation rests on terrain: " + label + " drop " + str(corrected.drop))
				check(int(corrected.floor_contact_frames) > 0, "corrected activation obtains a terrain contact: " + label)
				if float(legacy.drop) > FLOOR.size.y: hazard += 1
	print("MATERIAL_ACTIVATION_SLEEP_CONTACT ", JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures,
		"legacy_sleep_in_transition_fell_through":hazard,"rows":rows,
		"engine":PhysicsServer2D.get_class(),"physics_engine":ProjectSettings.get_setting("physics/2d/physics_engine")}))
	quit(0 if failures.is_empty() else 1)
