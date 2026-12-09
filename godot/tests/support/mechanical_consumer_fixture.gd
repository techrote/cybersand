extends RefCounted

const Semantic = preload("res://scripts/rapier_semantic_reconstruction.gd")
const Adapter = preload("res://scripts/mechanical_consumer_adapter.gd")
const DT: float = 1.0 / 60.0
var candidate: RefCounted
var adapter: RefCounted
var world_generation: int = 1
var roster_revision: int = 1
var _tree: SceneTree

static func body(id: int, position: Vector2, inertia: float = 20.0,
		fixed: bool = false, com: Vector2 = Vector2(0.25, -0.5)) -> Dictionary:
	return {"id": id, "rest_pose": Transform2D(0.0, position), "pose": Transform2D(0.0, position),
		"velocity": Vector2.ZERO, "omega": 0.0, "sleeping": false, "can_sleep": false,
		"static": fixed, "mass": 2.0, "inertia": inertia, "com": com, "gravity": 0.0,
		"linear_damp": 0.0, "angular_damp": 0.0, "friction": 0.2, "bounce": 0.0,
		"layer": 0, "mask": 0, "ccd": 0,
		"shapes": [{"kind": "rectangle", "data": Vector2(8, 6), "pose": Transform2D.IDENTITY, "disabled": false}]}

static func pin(a: int, b: int, anchor_a: Vector2, anchor_b: Vector2) -> Dictionary:
	return {"id": 501, "kind": "pin", "a": a, "b": b, "anchor_a": anchor_a,
		"anchor_b": anchor_b, "collisions_disabled": true,
		"parameters": {"softness": 0.0, "lower": -0.5, "upper": 0.5,
			"motor_velocity": 0.0, "limit_enabled": false, "motor_enabled": false}}

static func description(bodies: Array, joints: Array = []) -> Dictionary:
	return {"schema": 1, "source_generation": 0, "source_step": 0,
		"fixed_delta": DT, "bodies": bodies, "joints": joints}

func setup(tree: SceneTree, spec: Dictionary) -> Dictionary:
	_tree = tree
	candidate = Semantic.new()
	var staged: Dictionary = candidate.stage(tree, spec)
	if not staged.ok:
		return staged
	var activated: Dictionary = candidate.activate()
	if not activated.ok:
		return activated
	world_generation = candidate.generation()
	adapter = Adapter.new()
	return adapter.bind(candidate._owner, candidate.capture, identity)

func identity() -> Dictionary:
	return {"world_generation": world_generation, "roster_revision": roster_revision}

func state(id: int) -> Dictionary:
	var rid: RID = candidate._bodies[id].get_rid()
	return {"pose": PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM),
		"linear": PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
		"angular": float(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)),
		"sleeping": bool(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING))}

func deliver(sample: Dictionary, intents: Array) -> Dictionary:
	var plan: Dictionary = adapter.prepare(sample.ticket, intents)
	if not plan.ok:
		return plan
	var submitted: Dictionary = adapter.submit(sample.ticket)
	if not submitted.ok:
		return submitted
	var advanced: Dictionary = candidate.advance()
	return {"ok": bool(advanced.get("accepted", false)), "plan": plan,
		"submitted": submitted, "advanced": advanced}

func retire() -> Dictionary:
	if adapter != null:
		adapter.retire()
	var result: Dictionary = candidate.retire() if candidate != null else {}
	for _turn: int in range(3):
		if result.get("complete", false):
			break
		await _tree.process_frame
		result = candidate.retire()
	return result
