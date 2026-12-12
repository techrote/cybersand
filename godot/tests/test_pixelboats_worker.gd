extends SceneTree

# Mailbox ownership regression: a queued request is not an applied setting;
# paused application cannot advance Water, and old-generation work cannot touch
# the replacement World. The real native actuator has its own bridge regression.
const Worker = preload("res://scripts/simulation_worker.gd")
var checks := 0
var failures := 0

class DriverWorld:
	extends RefCounted
	var settings := {"enabled":false}
	var applications := 0
	var ticks := 0
	func set_water_driver(value: Dictionary) -> Dictionary:
		applications += 1
		if float(value.get("amplitude",0.0)) > 64.0:
			return {"accepted":false,"refusal":"out of range","applied":settings.duplicate()}
		settings.merge(value,true)
		return {"accepted":true,"refusal":"","applied":settings.duplicate()}
	func water_driver_before_tick() -> void:
		if settings.get("enabled",false): ticks += 1

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("PIXELBOATS_WORKER: " + label)

func run() -> void:
	var worker := Worker.new()
	var world := DriverWorld.new()
	worker._world = world
	worker._workbench_extent = Vector2i(128,96)
	check(worker.queue_water_driver({"enabled":true}) == 0,"stopped owner refuses")
	worker._running = true
	var configuration := {"enabled":true,"region":Rect2i(10,30,4,16),"period_ticks":120,
		"amplitude":8.0,"current":0.0,"restart":true}
	var first: int = worker.queue_water_driver(configuration,worker._world_generation)
	configuration.amplitude = 99.0
	check(first > 0 and world.applications == 0,"admission is copied and does not mutate native state")
	worker._consume_workbench_emissions(true,{})
	check(world.applications == 1 and world.ticks == 0,"paused boundary applies settings without a Water step")
	check(float(world.settings.amplitude) == 8.0,"caller mutation cannot alter an admitted request")
	check(worker._water_driver_receipt.accepted and worker._water_driver_receipt.request_id == first,
		"acknowledgment binds native result to request ID")
	worker._consume_workbench_emissions(false,{})
	check(world.ticks == 1,"an admitted running boundary advances the driver once")
	var rejected: int = worker.queue_water_driver({"amplitude":65.0})
	worker._consume_workbench_emissions(true,{})
	check(rejected > first and not worker._water_driver_receipt.accepted
		and float(world.settings.amplitude) == 8.0,"native refusal remains explicit and transactional")
	var old_generation: int = worker._world_generation
	var retired: int = worker.queue_water_driver({"current":4.0},old_generation)
	var before: int = world.applications
	worker._world_generation += 1
	worker._consume_workbench_emissions(true,{})
	check(retired > rejected and world.applications == before and not worker._water_driver_receipt.accepted,
		"retired request never reaches replacement native owner")
	check(worker._water_driver_receipt.world_generation == old_generation,"retired receipt retains original generation")
	check(worker.queue_water_driver({"enabled":true},old_generation) == 0,"stale Main generation refuses at admission")
	check(worker.queue_water_driver({"amplitude":NAN}) == 0
		and worker.queue_water_driver({"current":INF}) == 0
		and worker.queue_water_driver({"region":[1,2,3,4]}) == 0
		and worker.queue_water_driver({"unknown":{"nested":"payload"}}) == 0,
		"nonfinite, nested and wrong-type commands cannot enter bounded queue")
	for index in 8:
		check(worker.queue_water_driver({"current":float(index)}) > 0,"bounded queue admits slot %d" % index)
	check(worker.queue_water_driver({"current":0.0}) == 0,"ninth request explicitly refuses")
	worker._consume_workbench_emissions(true,{})
	check(worker._water_driver_requests.is_empty(),"one boundary drains bounded queue")
	worker._persistent_lease = true
	check(worker.queue_water_driver({"enabled":true}) == 0,"persistent lease refuses live forcing commands")
	worker._persistent_lease = false
	worker._world_change_inflight = true
	check(worker.queue_water_driver({"enabled":true}) == 0,"replacement in flight refuses commands")
	worker._world_change_inflight = false
	worker._running = false
	worker._world = null
	print("PIXELBOATS_WORKER: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
