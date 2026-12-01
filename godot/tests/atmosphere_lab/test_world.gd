extends SceneTree
const World = preload("res://scripts/atmosphere_lab/atmosphere_world.gd")
const Specimens = preload("res://scripts/atmosphere_lab/specimens.gd")
var checks: int = 0
var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition: failures.append(message)

func _run() -> void:
	for info: Dictionary in Specimens.catalogue():
		var world = World.new()
		var specimen: Dictionary = Specimens.make(info.id)
		check(world.configure(specimen.config), "configure " + str(info.id))
		var admitted: bool = true
		for receipt: Dictionary in Specimens.seed(world, specimen): admitted = admitted and bool(receipt.accepted)
		check(admitted, "seed " + str(info.id))
		var advanced: bool = true
		for i: int in 90:
			for receipt: Dictionary in Specimens.drive(world, info.id): admitted = admitted and bool(receipt.accepted)
			advanced = advanced and world.advance()
		check(advanced and world.tick == 90, "90 sequential ticks " + str(info.id))
		check(admitted, "scheduled sources " + str(info.id))
		var sample: Dictionary = world.sample(Vector2(1000, 550))
		check(sample.valid and sample.velocity.is_finite(), "finite neutral query " + str(info.id))
		check(is_equal_approx(float(sample.vertical_flow), -float(sample.velocity.y)), "positive lift sign " + str(info.id))
		check(sample.density > 0.0 and sample.density <= 4.0, "density bound " + str(info.id))
		check(sample.humidity_proxy >= 0.0 and sample.humidity_proxy <= 1.0, "humidity bound " + str(info.id))
		var transmission: float = world.transmittance(Vector2(760, 550), Vector2(1250, 550))
		check(is_finite(transmission) and transmission >= 0.0 and transmission <= 1.0, "sightline proxy " + str(info.id))
		var diag: Dictionary = world.diagnostics()
		check(diag.clouds.active_cells == 640 and diag.cache.samples == 247, "fixed active field budget " + str(info.id))
		check(diag.plumes.particle_count <= 1024 and diag.plumes.source_count <= 32, "fixed particulate budget " + str(info.id))
		check(diag.clouds.native_material_writes == 0 and diag.plumes.native_material_writes == 0, "native ownership " + str(info.id))
	var a = World.new()
	var b = World.new()
	var forest: Dictionary = Specimens.make("forest_fire")
	a.configure(forest.config); b.configure(forest.config)
	Specimens.seed(a, forest); Specimens.seed(b, forest)
	for i: int in 180:
		Specimens.drive(a, "forest_fire"); Specimens.drive(b, "forest_fire")
		a.advance(); b.advance()
	check(a.clouds.state_digest() == b.clouds.state_digest(), "same-runtime scalar replay")
	check(a.plumes.snapshot_particles() == b.plumes.snapshot_particles(), "same-runtime puff replay")
	check(a.sample(Vector2(980, 650)) == b.sample(Vector2(980, 650)), "same-runtime rich query replay")
	var old_digest: String = a.clouds.state_digest()
	check(not a.configure({"clouds": {"grid_width": 999}}), "invalid replacement refused")
	check(a.tick == 180 and a.clouds.state_digest() == old_digest, "invalid replacement preserves live owners")
	check(not a.focus(Vector2(NAN, 0)) and not a.sample(Vector2(INF, 0)).valid, "non-finite world inputs refused")
	check(not a.emit({"kind": "unowned_material"}).accepted, "unknown kind refused")
	check(a.focus(Vector2(8000, 512)), "far destination focus")
	check(a.advance(), "advance after destination focus")
	check(a.diagnostics().clouds.active_cells == 640 and a.diagnostics().cache.samples == 247, "no world-width allocation")
	var budget = World.new(); budget.configure({})
	var all_admitted: bool = true
	for i: int in 64: all_admitted = all_admitted and bool(budget.emit({"kind": "vapour", "position": Vector2(1024, 512), "radius": 32.0, "amount": 0.001}).accepted)
	check(all_admitted, "64 bounded attempts admitted")
	check(not budget.emit({"kind": "vapour", "position": Vector2(1024, 512), "radius": 32.0, "amount": 0.001}).accepted, "65th attempt refused")
	budget.advance()
	check(budget.emit({"kind": "vapour", "position": Vector2(1024, 512), "radius": 32.0, "amount": 0.001}).accepted, "budget resets each semantic tick")
	var direct = World.new(); var cached = World.new()
	direct.configure({"velocity_mode": "analytic"}); cached.configure({})
	var matching: bool = true
	for i: int in 30:
		direct.advance(); cached.advance()
		matching = matching and direct.air_sample(Vector2(911, 433)).velocity == cached.air_sample(Vector2(911, 433)).velocity
	check(matching, "aircraft velocity query independent of transport approximation")
	var broken = World.new(); broken.configure({})
	broken.plumes.advance(broken.wind.velocity, 1)
	check(not broken.advance() and broken.quarantined, "desynchronized owner quarantines world")
	check(not broken.air_sample(Vector2.ZERO).valid and not broken.advance(), "quarantined state cannot publish or advance")
	check(broken.configure({}) and broken.advance(), "explicit replacement recovers quarantine")
	print("ATMOSPHERE_TEST:" + JSON.stringify({"suite": "world", "checks": checks, "failures": failures, "passed": failures.is_empty(), "receipts": {"specimens": 13, "replay_ticks": 180, "forces_applied": 0}}))
	quit(0 if failures.is_empty() else 1)
