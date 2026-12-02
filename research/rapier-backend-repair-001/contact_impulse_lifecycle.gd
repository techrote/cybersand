extends "res://backend_probe_base.gd"

const DT := 1.0 / 60.0

func vec(value: Vector2) -> Array:
	return [value.x, value.y]

func observe(subject: RID, other: RID) -> Dictionary:
	return {"state":state_of(subject),
		"total":vec(ClassDB.class_call_static(SERVER, &"body_get_total_contact_impulse", subject)),
		"pair":vec(ClassDB.class_call_static(SERVER, &"bodies_get_contact_impulse", subject, other)),
		"friction":ClassDB.class_call_static(SERVER, &"body_get_total_friction_impulse", subject)}

func falling(friction: float, reporting: int, missing_floor: bool) -> Dictionary:
	config = {"friction":friction,"restitution":0.0,"can_sleep":false}
	make_space(1200.0)
	var floor := body(rectangle(Vector2(512.0, 0.5)), Vector2(0.0, 128.0), false)
	var subject := body(rectangle(Vector2(4.0, 4.0)), Vector2(0.0, 120.0), true, 2.0)
	PhysicsServer2D.body_set_max_contacts_reported(floor, 0)
	PhysicsServer2D.body_set_max_contacts_reported(subject, reporting)
	PhysicsServer2D.body_set_state(subject, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2(100.0, 0.0))
	if missing_floor:
		PhysicsServer2D.body_set_collision_layer(floor, 0)
		PhysicsServer2D.body_set_collision_mask(floor, 0)
	var rows: Array = []
	for tick in range(18):
		var before := state_of(subject)
		step(DT)
		rows.append({"tick":tick,"before":before,"completed":observe(subject,floor)})
	cleanup()
	return {"kind":"gravity_friction","friction":friction,"reporting":reporting,"missing_floor":missing_floor,"mass":2.0,"gravity":1200.0,"dt":DT,"rows":rows,"retired_resources":resources.size(),"retired_space":not space.is_valid()}

func lifetime(treatment: String) -> Dictionary:
	config = {"friction":0.0,"restitution":0.0,"can_sleep":false}
	make_space(0.0)
	var wall := body(rectangle(Vector2(0.5, 16.0)), Vector2(128.0, 0.0), false)
	var shape := rectangle(Vector2.ONE)
	var subject := body(shape, Vector2(16.0, 0.0))
	PhysicsServer2D.body_set_max_contacts_reported(wall,0)
	PhysicsServer2D.body_set_max_contacts_reported(subject,0)
	PhysicsServer2D.body_set_continuous_collision_detection_mode(subject,PhysicsServer2D.CCD_MODE_CAST_SHAPE)
	PhysicsServer2D.body_set_state(subject,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,Vector2(12000.0,0.0))
	step(DT)
	step(DT)
	var impact := observe(subject,wall)
	var after_mutation: Dictionary
	var admitted_new_body := false
	if treatment == "sleep":
		PhysicsServer2D.body_set_state(subject,PhysicsServer2D.BODY_STATE_CAN_SLEEP,true)
		PhysicsServer2D.body_set_state(subject,PhysicsServer2D.BODY_STATE_SLEEPING,true)
	elif treatment == "remove_shapes":
		PhysicsServer2D.body_clear_shapes(subject)
	elif treatment == "body_reuse":
		resources.erase(subject)
		PhysicsServer2D.free_rid(subject)
		subject = body(shape,Vector2(16.0,0.0))
		PhysicsServer2D.body_set_max_contacts_reported(subject,0)
		admitted_new_body = true
	elif treatment == "world_reuse":
		cleanup()
		make_space(0.0)
		wall = body(rectangle(Vector2(0.5,16.0)),Vector2(128.0,0.0),false)
		subject = body(rectangle(Vector2.ONE),Vector2(16.0,0.0))
		PhysicsServer2D.body_set_max_contacts_reported(wall,0)
		PhysicsServer2D.body_set_max_contacts_reported(subject,0)
		admitted_new_body = true
	after_mutation = observe(subject,wall)
	step(DT)
	var next := observe(subject,wall)
	cleanup()
	return {"kind":"retirement","treatment":treatment,"impact":impact,"after_mutation":after_mutation,"new_body":admitted_new_body,"next":next,"retired_resources":resources.size(),"retired_space":not space.is_valid()}

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=1:
		quit(2)
		return
	var cases: Array=[]
	for friction in [0.0,0.5]:
		for reporting in [0,32]:
			cases.append(falling(friction,reporting,false))
	cases.append(falling(0.5,0,true))
	for treatment in ["sleep","remove_shapes","body_reuse","world_reuse"]:
		cases.append(lifetime(treatment))
	var result:={"schema":"contact-impulse-lifetime/v1","cases":cases,"failures":failures,
		"engine_sha256":FileAccess.get_sha256(OS.get_executable_path()),"fixture_sha256":FileAccess.get_sha256(get_script().resource_path)}
	var file:=FileAccess.open(args[0],FileAccess.WRITE)
	if file==null:
		quit(2)
		return
	file.store_string(JSON.stringify(result));file.close()
	print("CONTACT_IMPULSE_LIFETIME ",JSON.stringify({"cases":cases.size(),"failures":failures}))
	quit(0 if failures.is_empty() else 1)
