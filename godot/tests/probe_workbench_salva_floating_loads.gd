extends "res://tests/test_workbench_salva_physics.gd"

# Adverse physical characterization, not a required CI pass. Ordinary Workbench
# stock bodies differ only by an existing mass control. The sinking-to-floor
# predicate is retained even if the selected fluid response prevents contact.
func body_values() -> Array[Dictionary]:
	var values: Array[Dictionary] = []
	for body: RigidBody2D in host.physical_actor_session.bodies():
		var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
		var velocity: Vector2 = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		values.append({"x":pose.origin.x,"y":pose.origin.y,"angle":pose.get_rotation(),
			"velocity":str(velocity),"mass":PhysicsServer2D.body_get_param(body.get_rid(),PhysicsServer2D.BODY_PARAM_MASS)})
	return values

func floating_loads() -> void:
	if not await environment("sandbox"): return
	var generation: int = host.latest_snapshot.physics_world_generation
	var setup := SetupData.fresh(PackedInt32Array(bench.applied.liquid_policy),Vector2i(512,512))
	setup.edits = [[60,420,392,16,58],[60,100,16,320,58],[436,100,16,320,58],
		[168,228,176,8,58]]
	var light := SetupData.instance(SetupData.BARREL,1,Vector2(190,220))
	var heavy := SetupData.instance(SetupData.BARREL,2,Vector2(320,220))
	heavy.options.mass_multiplier = 64.0
	setup.actors = [light,heavy]
	setup.next_id = 3
	setup.selected = 1
	if not expect(bench.apply(setup),"ordinary authored floating-load setup accepted"): return
	if not await until(func() -> bool: return installed() and host.latest_snapshot.physics_world_generation!=generation \
		and bench.salva.is_enabled() and host.workbench_salva.telemetry().mutation_ready,
		"native reservoir and both passive bodies installed"): return
	bench._set_view(Vector2.ZERO,Vector2i(512,512))
	if not expect(bench.salva.author_job({"tool":"Rectangle","anchor":Vector2i(80,288),
		"cursor":Vector2i(431,415),"radius":0,"material":3}),"ordinary Water authoring fills the native reservoir"): return
	var population: int = fluid().count
	expect(population==704,"finite liquid source contains 704 external particles")
	var held := await mechanical_run(120)
	var supported := body_values()
	if not expect(supported.size()==2,"both existing Workbench bodies share the physical owner"): return
	expect(absf(float(supported[0].y)-221.0)<2.0 and absf(float(supported[1].y)-221.0)<2.0,
		"native support holds both loads above the liquid")
	await capture("floating-loads-supported")
	var edited := await gate_edit(Rect2i(168,228,176,8))
	var wet_intervals := int(OS.get_environment("SALVA_FLOATING_INTERVALS")) if OS.has_environment("SALVA_FLOATING_INTERVALS") else 360
	var wet := await mechanical_run(wet_intervals)
	var released := body_values()
	expect(float(released[0].y)<365.0,"light stock body is supported above the native basin floor")
	expect(float(released[1].y)>400.0,"heavier stock body reaches the submerged native basin floor")
	expect(float(released[1].y)-float(released[0].y)>40.0,"same geometry has distinct loaded immersion")
	expect(int(fluid().count)==population,"floating and sinking preserve the particle population")
	await capture("floating-loads-released")
	expect(bench.salva.clear_liquid(),"matched dry control requests particle retirement")
	await mechanical_run(1)
	expect(int(fluid().count)==0,"dry control observes confirmed retirement")
	var dry_run := await mechanical_run(180)
	var dry := body_values()
	expect(float(dry[0].y)>405.0 and float(dry[1].y)>405.0,
		"both same bodies reach native floor after the supporting liquid retires")
	await capture("floating-loads-dry")
	physical_records.append({"case":"ordinary_workbench_floating_loads","particles":population,
		"supported":supported,"released":released,"dry":dry,"native_edit":edited,"held":held,"wet":wet,"dry_run":dry_run,
		"scope":"existing passive barrel geometry; physical mass and coefficient are solver units, not native SI calibration"})

func run() -> void:
	qualification_marker = "WORKBENCH_SALVA_FLOATING_LOADS"
	receipt_name = "workbench-salva-floating-loads.json"
	root.size = Vector2i(1280,800)
	root.gui_embed_subwindows = true
	output = OS.get_environment("CYBERSAND_TEST_ARTIFACT_DIR")
	if output.is_empty(): output = ProjectSettings.globalize_path("user://workbench-salva-floating-loads")
	DirAccess.make_dir_recursive_absolute(output)
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	await until(func() -> bool: return host.shared_workbench!=null,"ordinary Workbench opens")
	bench = host.shared_workbench
	if await until(installed,"native World installs"): await floating_loads()
	await finish()
