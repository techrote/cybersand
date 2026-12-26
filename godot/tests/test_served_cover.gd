extends SceneTree
## A cover the physics server holds alone must be the cover it was asked for, however it
## changes, and must be gone with its body.
const ServedCover = preload("res://scripts/served_cover.gd")
var checks := 0
var failures: Array[String] = []


func check(value: bool, label: String) -> bool:
	checks += 1
	if not value: failures.append(label); push_error("SERVED_COVER: "+label)
	return value


func _init() -> void: run.call_deferred()


func boxes(flat: PackedInt32Array) -> Array:
	var out := []
	for at: int in range(0,flat.size(),4): out.append(Vector4i(flat[at],flat[at+1],flat[at+2],flat[at+3]))
	return out


func sorted(flat: PackedInt32Array) -> Array:
	var out := boxes(flat)
	out.sort()
	return out


# What the server itself says it holds, in its own order.
func held(body: RID) -> Array:
	var out := []
	for index: int in PhysicsServer2D.body_get_shape_count(body):
		var half: Vector2 = PhysicsServer2D.shape_get_data(PhysicsServer2D.body_get_shape(body,index))
		var corner: Vector2 = PhysicsServer2D.body_get_shape_transform(body,index).origin-half
		out.append(Vector4i(Vector2i(corner.round()).x,Vector2i(corner.round()).y,int(half.x*2),int(half.y*2)))
	return out


func run() -> void:
	if not check(ServedCover.available(),"the library offers it"): return finish()
	var native: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	var dice := RandomNumberGenerator.new()
	dice.seed = 1226
	for moving: bool in [false,true]:
		var body: PhysicsBody2D = RigidBody2D.new() if moving else StaticBody2D.new()
		if moving: (body as RigidBody2D).freeze = true
		root.add_child(body)
		ServedCover.keep(body)
		var placed := PackedInt32Array()
		var wanted := PackedInt32Array()
		var right := true
		var kept := true
		for turn: int in 60:
			# Some stay, some go, some come, and now and then all of them.
			var next := PackedInt32Array()
			for box: Vector4i in boxes(wanted):
				if turn%20 != 19 and dice.randf() < 0.8: next.append_array(PackedInt32Array([box.x,box.y,box.z,box.w]))
			for k: int in dice.randi_range(0,9): next.append_array(PackedInt32Array([dice.randi_range(-40,400),k*50+dice.randi_range(0,9),dice.randi_range(1,64),dice.randi_range(1,40)]))
			var before := {}
			for index: int in PhysicsServer2D.body_get_shape_count(body.get_rid()): before[held(body.get_rid())[index]] = PhysicsServer2D.body_get_shape(body.get_rid(),index)
			placed = native.cover_install(body.get_rid(),placed,next)
			wanted = next
			right = right and boxes(placed) == held(body.get_rid()) and sorted(placed) == sorted(wanted)
			for index: int in PhysicsServer2D.body_get_shape_count(body.get_rid()):
				var box: Vector4i = held(body.get_rid())[index]
				if before.has(box): kept = kept and before[box] == PhysicsServer2D.body_get_shape(body.get_rid(),index)
		check(right,"the server holds what was asked for, in the order that was given back")
		check(kept,"a rectangle in both covers is the same shape after as before")
		# As the ordinary route makes them, node by node.
		var twin := StaticBody2D.new()
		root.add_child(twin)
		for box: Vector4i in boxes(placed):
			var shape := CollisionShape2D.new()
			shape.shape = RectangleShape2D.new()
			(shape.shape as RectangleShape2D).size = Vector2(box.z,box.w)
			shape.position = Vector2(box.x,box.y)+Vector2(box.z,box.w)*0.5
			twin.add_child(shape)
		check(held(twin.get_rid()) == held(body.get_rid()),"and it is what scene nodes would have made")
		await physics_frame
		ServedCover.drop(body)
		check(PhysicsServer2D.body_get_shape_count(body.get_rid()) == 0,"without its keeper a body holds none")
		native.cover_install(body.get_rid(),PackedInt32Array(),placed)
		ServedCover.keep(body)
		body.free()
		twin.free()
		await physics_frame
	finish()


func finish() -> void:
	print("SERVED_COVER ",JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
