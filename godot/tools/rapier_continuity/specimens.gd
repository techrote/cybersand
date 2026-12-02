extends RefCounted
const Candidate = preload("res://tools/rapier_continuity/semantic_candidate.gd")
const CASES := ["moving", "rest", "stack", "slope", "compound", "pins"]

static func frontier(generation: int, step: int) -> Dictionary:
	return {"generation": generation, "native_tick": 0, "physics_step": step, "published_step": step,
		"native_pending": false, "response_pending": false, "commands_pending": false,
		"terrain_pending": false, "geometry_pending": false, "query_pending": false, "replacing": false}

static func box(id: int, position: Vector2, half: Vector2, dynamic: bool = true, angle: float = 0.0) -> Dictionary:
	var transform := Transform2D(angle, position)
	return {"id": id, "mode": "rigid" if dynamic else "static", "rest": transform, "pose": transform,
		"velocity": Vector2.ZERO, "omega": 0.0, "sleep": false, "can_sleep": dynamic, "mass": 2.0,
		"inertia": 2.0 * (half.x * half.x + half.y * half.y) / 3.0, "com": Vector2.ZERO,
		"gravity": 1.0, "linear_damp": 0.03, "angular_damp": 0.04, "friction": 0.75, "bounce": 0.03,
		"layer": 1, "mask": 1, "ccd": 0, "revision": 1,
		"shapes": [{"half": half, "local": Transform2D.IDENTITY}]}

static func make(case_name: String) -> Dictionary:
	var b: Array = []
	var pins: Array = []
	b.append(box(1, Vector2(320, 350), Vector2(300, 12), false, 0.12 if case_name == "slope" else 0.0))
	match case_name:
		"moving":
			var body := box(2, Vector2(120, 100), Vector2(18, 12))
			body.gravity = 0.0
			body.velocity = Vector2(25, 0)
			body.omega = 0.5
			body.can_sleep = false
			b.append(body)
		"rest":
			b.append(box(2, Vector2(320, 315), Vector2(18, 22)))
		"stack":
			for i in range(4):
				b.append(box(i + 2, Vector2(320, 320 - i * 37), Vector2(24, 18)))
		"slope":
			b.append(box(2, Vector2(320, 290), Vector2(23, 16), true, 0.12))
		"compound":
			var body := box(2, Vector2(300, 230), Vector2(36, 8))
			body.shapes.append({"half": Vector2(8, 20), "local": Transform2D(0.0, Vector2(-28, -12))})
			body.mass = 3.0
			body.inertia = 1800.0
			body.com = Vector2(-6, -3)
			body.omega = 0.6
			body.revision = 2
			b.append(body)
		"pins":
			b.append(box(2, Vector2(320, 85), Vector2(10, 10), false))
			b.append(box(3, Vector2(342, 126), Vector2(12, 40), true, -0.5))
			b.append(box(4, Vector2(380, 199), Vector2(12, 35), true, -0.5))
			for endpoints in [[2, 3, Vector2(322, 90)], [3, 4, Vector2(360, 163)]]:
				var a: Dictionary = b[endpoints[0] - 1]
				var z: Dictionary = b[endpoints[1] - 1]
				pins.append({"id": pins.size() + 1, "a": a.id, "b": z.id,
					"anchor_a": a.rest.affine_inverse() * endpoints[2],
					"anchor_b": z.rest.affine_inverse() * endpoints[2], "disable_collision": true})
		_:
			return {}
	var units := [{"id": 1, "owner": 0, "material": 3, "quantity": 255, "temperature": 20.0}]
	for body in b:
		if body.mode == "rigid":
			units.append({"id": body.id + 10, "owner": body.id, "material": 3, "quantity": 128, "temperature": 32.0})
	return {"frontier": frontier(1, 0), "bodies": b, "pins": pins, "material_units": units}
