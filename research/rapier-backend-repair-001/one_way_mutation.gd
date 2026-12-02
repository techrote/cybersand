extends "res://backend_probe_base.gd"

const DT := 1.0 / 60.0
var semantic_steps := 0

func step(dt: float) -> int:
	semantic_steps += 1
	return super.step(dt)

func run() -> void:
	config = {"friction":0.0,"restitution":0.0,"can_sleep":false}
	var rows: Array = []
	for cycle in range(2):
		for dual: bool in [false, true]:
			for operation: String in ["solid", "authored", "late_enable", "late_disable", "toggle", "reenable_shape", "repeat_enable"]:
				for direction: float in [-1.0, 1.0]:
					for delay: int in [0, 5]:
						rows.append(specimen(cycle, dual, operation, direction, delay))
	var file := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	if file == null:
		push_error("Cannot retain one-way mutation observations")
		quit(2)
		return
	file.store_string(JSON.stringify({"schema":"rapier-one-way-mutation/v1", "rows":rows,
		"failures":failures,"semantic_steps":semantic_steps,"world_lifetimes":rows.size(),
		"engine_sha256":FileAccess.get_sha256(OS.get_executable_path()),
		"fixture_sha256":FileAccess.get_sha256("res://one_way_mutation.gd")}))
	file.close()
	quit(0 if failures.is_empty() else 1)

func specimen(cycle: int, dual: bool, operation: String, direction: float, delay: int) -> Dictionary:
	var first_step := semantic_steps
	make_space(0.0)
	var shared_shape := rectangle(Vector2(40.0, 2.0))
	var ground := body(shared_shape, Vector2.ZERO, false)
	var target_index := 1 if dual else 0
	var target_x := 100.0 if dual else 0.0
	if dual:
		PhysicsServer2D.body_add_shape(ground, shared_shape, Transform2D(0.0, Vector2(100.0, 0.0)))
	if operation in ["authored", "late_disable", "repeat_enable"]:
		PhysicsServer2D.body_set_space(ground, RID())
		PhysicsServer2D.body_set_shape_as_one_way_collision(ground, target_index, true, 1.0)
		PhysicsServer2D.body_set_space(ground, space)
	if operation == "reenable_shape":
		PhysicsServer2D.body_set_shape_disabled(ground, target_index, true)
	step(DT)
	var ball_shape := circle(5.0)
	var mover := body(ball_shape, Vector2(target_x, -30.0 * direction))
	var free := body(ball_shape, Vector2(100000.0, -30.0 * direction))
	PhysicsServer2D.body_set_collision_layer(free, 0)
	PhysicsServer2D.body_set_collision_mask(free, 0)
	var solid := body(ball_shape, Vector2(0.0, -30.0 * direction)) if dual else RID()
	for rid: RID in [mover, free, solid]:
		if rid.is_valid():
			PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2(0.0, 120.0 * direction))
			PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING, false)
	var authored := {"mover":state_of(mover),"free":state_of(free),"solid":state_of(solid) if solid.is_valid() else []}
	var approach: Array = []
	for index in range(delay):
		step(DT)
		approach.append({"mover":state_of(mover),"free":state_of(free),"solid":state_of(solid) if solid.is_valid() else []})
	var before := {"mover":state_of(mover),"free":state_of(free),"solid":state_of(solid) if solid.is_valid() else []}
	match operation:
		"late_enable", "repeat_enable":
			PhysicsServer2D.body_set_shape_as_one_way_collision(ground, target_index, true, 1.0)
		"late_disable":
			PhysicsServer2D.body_set_shape_as_one_way_collision(ground, target_index, false, 1.0)
		"toggle":
			for enabled: bool in [true, false, true]:
				PhysicsServer2D.body_set_shape_as_one_way_collision(ground, target_index, enabled, 1.0)
		"reenable_shape":
			PhysicsServer2D.body_set_shape_as_one_way_collision(ground, target_index, true, 1.0)
			PhysicsServer2D.body_set_shape_disabled(ground, target_index, false)
	var after := {"mover":state_of(mover),"free":state_of(free),"solid":state_of(solid) if solid.is_valid() else []}
	var trajectory: Array = []
	for index in range(40):
		step(DT)
		trajectory.append({"step":index + 1,"mover":state_of(mover),"free":state_of(free),
			"solid":state_of(solid) if solid.is_valid() else [],"contact":contact_of(mover),
			"energy":float(ClassDB.class_call_static(SERVER, &"body_get_kinetic_energy", mover))})
	cleanup()
	return {"cycle":cycle,"dual":dual,"operation":operation,"direction":direction,"delay":delay,
		"target_index":target_index,"target_x":target_x,"authored":authored,"approach":approach,
		"before":before,"after":after,"trajectory":trajectory,"steps":semantic_steps - first_step,
		"retired_resources":resources.size(),"retired_space":not space.is_valid()}
