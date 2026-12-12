extends SceneTree

const FaultOwner = preload("res://tests/fixtures/rapier_owned_fault_session.gd")
const Owner = preload("res://scripts/rapier_owned_session.gd")
var checks: int = 0
var failures: Array[String] = []

func _initialize() -> void: run.call_deferred()
func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error("COMPATIBILITY_RETIREMENT: " + label)

func run() -> void:
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	var body := RigidBody2D.new()
	var collision := CollisionShape2D.new()
	collision.shape = RectangleShape2D.new()
	body.add_child(collision)
	view.add_child(body)
	var bodies: Array[RigidBody2D] = [body]
	var sizes := PackedVector2Array([Vector2(20,20)])
	var owner := FaultOwner.new()
	check(owner.initialize_compatibility(view.world_2d.space,bodies,sizes) == OK,"compatibility session admits")
	owner.refuse_release_count = 1
	owner.shutdown_compatibility()
	var pending: Dictionary = owner.terrain_resource_accounting()
	check(not owner.is_initialized() and pending.unreleased.size() == 1,"actual refused default terrain RID remains after authority closes")
	check(owner._compatibility_mode,"compatibility cleanup retains its route while its resource lease remains")
	check(not owner.step_compatibility().accepted,"retained cleanup route grants no integration authority")
	var other := Owner.new()
	check(other.initialize_compatibility(view.world_2d.space,bodies,sizes) == ERR_ALREADY_IN_USE,
		"second compatibility claimant cannot reuse pending old resource lifetime")
	check(other.initialize_owned(view.world_2d.space,bodies,sizes,PackedInt64Array([1])) == ERR_ALREADY_IN_USE,
		"owned claimant cannot reuse pending compatibility resource lifetime")
	other.shutdown()
	check((get_meta(Owner.LEASES_META,{}) as Dictionary).size() == 1,"failed claimant cannot erase retained lease")
	owner.shutdown_compatibility()
	var final: Dictionary = owner.terrain_resource_accounting()
	check(final.unreleased.is_empty() and final.created_bodies == final.released_bodies
		and final.registered_bodies == 0 and final.registered_shapes == 0,"same compatibility API retries and actually retires raw RID")
	check(final.release_failures == 1 and not owner._compatibility_mode,"final receipt keeps exact refusal and closes compatibility cleanup route")
	check((get_meta(Owner.LEASES_META,{}) as Dictionary).is_empty(),"actual final cleanup releases old lease")
	check(owner.manual_step_count() == 0,"refusal and cleanup perform no hidden physical step")
	# Preserve usable shutdown for the uncorrected control only after recording
	# its exact refusal/retry failures. This cannot satisfy the earlier oracle.
	if not final.unreleased.is_empty():
		owner._compatibility_mode = true
		owner.shutdown_compatibility()
	check(other.initialize_owned(view.world_2d.space,bodies,sizes,PackedInt64Array([1])) == OK,
		"fresh owned session can acquire the same space after real retirement")
	other.shutdown()
	owner.shutdown_compatibility()
	check((get_meta(Owner.LEASES_META,{}) as Dictionary).is_empty(),"idempotent old cleanup cannot disturb final exact lease zero")
	view.free()
	print("RAPIER_COMPATIBILITY_RETIREMENT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"pending":pending,"final":final}))
	quit(0 if failures.is_empty() else 1)
