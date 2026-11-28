extends SceneTree

const PublicationCounter = preload("res://scripts/snapshot_publication_counter.gd")
const EXTENT := Vector2i(128, 128)
const OLD_EPOCH := 4
const NEW_EPOCH := 5
var checks := 0
var failures := 0


func require(condition: bool, detail: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("COUPLING_PUBLICATION_SERIAL: " + detail)


func _initialize() -> void:
	# Execute the actual owner methods without its background thread so that
	# retirement lands deterministically between the two admission predicates.
	var worker := CyberSimulationWorker.new()
	if not worker._world.has_method(&"diagnostic_reset") \
			or not worker._world.diagnostic_reset({"extent":EXTENT,"workers":1}):
		push_error("COUPLING_PUBLICATION_SERIAL: native World required")
		quit(1)
		return
	worker._workbench_extent = EXTENT
	worker._combined_physics_publication = false
	worker._running = true
	worker._paused = false
	worker.set_physical_actor_epoch(OLD_EPOCH)
	worker._workbench_sample = {"epoch":OLD_EPOCH,"states":PackedFloat32Array()}
	worker._publish_snapshot(0.0, false, 0, true, PackedFloat32Array(), OLD_EPOCH)
	var first := worker.take_latest_snapshot(0)
	var early := worker.take_latest_physics_snapshot()
	require(first != null and early != null and first != early and early.serial == first.serial,
		"early physics and full snapshots reserve one identity")
	if first == null or early == null:
		worker._running = false
		quit(1)
		return
	var counter := PublicationCounter.new()
	require(counter.observe(first.serial) and counter.coalesced == 0, "initial publication is contiguous")
	worker.set_physical_actor_epoch(NEW_EPOCH)
	require(not worker._publish_coupling_completion(OLD_EPOCH), "retired coupling packet refused")
	require(worker.take_latest_physics_snapshot() == null and worker.take_latest_snapshot(0) == first,
		"retirement preserves the full snapshot and leaves the physical mailbox empty")
	var after_refusal := worker._snapshot_serial
	require(after_refusal == first.serial, "refusal consumes no serial")

	# The worker loop falls back to a full snapshot of the original turn.
	worker._publish_snapshot(0.0, false, 0, false, PackedFloat32Array(), OLD_EPOCH)
	var fallback := worker.take_latest_snapshot(first.serial)
	require(fallback != null and worker.take_latest_physics_snapshot() == null,
		"full fallback publishes while its retired early companion stays refused")
	if fallback == null:
		worker._running = false
		quit(1)
		return
	require(counter.observe(fallback.serial) and counter.coalesced == 0,
		"no missed publication reported for the refused packet")
	worker._workbench_sample = {"epoch":NEW_EPOCH,"states":PackedFloat32Array()}
	worker._publish_snapshot(0.0, false, 0, false, PackedFloat32Array(), NEW_EPOCH)
	var current := worker.take_latest_snapshot(fallback.serial)
	early = worker.take_latest_physics_snapshot()
	require(current != null and early != null and early.serial == current.serial
		and current.serial == fallback.serial + 1, "new owner admits a contiguous early/full pair")
	if current == null:
		worker._running = false
		quit(1)
		return
	var full_consumer := PublicationCounter.new()
	full_consumer.last_serial = current.serial
	require(worker._publish_coupling_completion(NEW_EPOCH), "current coupling packet admitted")
	var coupling := worker.take_latest_physics_snapshot()
	require(coupling != null and coupling.serial == current.serial + 1
		and worker.take_latest_snapshot(0) == current, "coupling-only packet owns exactly one identity")
	worker._publish_snapshot(0.0, false, 0, false, PackedFloat32Array(), NEW_EPOCH)
	var next := worker.take_latest_snapshot(current.serial)
	require(next != null and full_consumer.observe(next.serial) and full_consumer.coalesced == 1,
		"a consumer skipping a real coupling publication still counts the gap")
	worker._running = false
	print("COUPLING_PUBLICATION_SERIAL ", JSON.stringify({"checks":checks,"failures":failures,
		"first":first.serial,"after_refusal":after_refusal,"fallback":fallback.serial,
		"paired":current.serial,"coupling":coupling.serial if coupling != null else -1,
		"false_coalesced":counter.coalesced,"actual_coalesced":full_consumer.coalesced}))
	quit(int(failures > 0))
