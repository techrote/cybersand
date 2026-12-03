
# Added to the exact donor shared-space fixture. Raw shard RID custody remains
# with its donor owner; the selected production adapter alone advances the space.
const SelectedHost = preload("res://qualification/downstream_route.gd")
var selected_host: RefCounted
var selected_view: SubViewport
var selected_completed_steps: int = 0

func selected_space() -> RID:
	selected_view = SubViewport.new()
	selected_view.world_2d = World2D.new()
	root.add_child(selected_view)
	var body := RigidBody2D.new()
	body.position = Vector2(-1000, -1000)
	body.gravity_scale = 0.0
	body.collision_mask = 0
	var collision := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(2, 2)
	collision.shape = rectangle
	body.add_child(collision)
	selected_view.add_child(body)
	var registered: Array[RigidBody2D] = [body]
	selected_host = SelectedHost.new()
	_expect(selected_host.initialize(selected_view.world_2d.space, registered,
		PackedVector2Array([Vector2(2, 2)])) == OK, "selected host acquires the existing space")
	var competing := SelectedHost.new()
	_expect(competing.initialize(selected_view.world_2d.space, registered,
		PackedVector2Array([Vector2(2, 2)])) == ERR_ALREADY_IN_USE,
		"borrowed shard space retains exactly one registered step owner")
	return selected_view.world_2d.space

func selected_step() -> void:
	var before: int = selected_host.manual_step_count()
	selected_host.step()
	_expect(selected_host.manual_step_count() == before + 1,
		"selected host completes exactly one real borrowed-space step")
	selected_completed_steps += selected_host.manual_step_count() - before
	if selected_host.production_owner_active():
		var observed: Dictionary = selected_host.observe()
		_expect(observed.step == before + 1 and observed.body_ids.size() == 1,
			"completed host observation retains its explicit registered-body scope")

func selected_close() -> void:
	selected_host.shutdown()
	selected_view.free()
	_expect((get_meta(&"_cybersand_physics_space_leases_v1", {}) as Dictionary).is_empty(),
		"borrower and host close their distinct resource custody")
