extends SceneTree
const Specimen = preload("res://scripts/mechanical_material_flight_specimen.gd")
var failures: Array[String] = []
var checks: int = 0
func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok: failures.append(why)
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	var specimen: RefCounted = Specimen.new()
	var admission: Dictionary = specimen.initialize(self, 1, 4)
	check(admission.get("ok", false), "actual native admission")
	if admission.get("ok", false):
		var capture: Dictionary = specimen.owner.capture_for_commands()
		check(capture.get("ok", false), "actual owner capture")
		var pristine: Dictionary = specimen.owner.consumer_material_frame()
		var bodies: Array = specimen.owner.consumer_material_bodies()
		check(not bodies.is_empty() and bodies == pristine.shards, "detached narrow view agrees")
		bodies[0]["material_revision"] = int(bodies[0].material_revision) + 91
		bodies[0]["mass"] = -20.0
		var material_bytes: PackedByteArray = bodies[0].materials
		material_bytes.fill(0)
		bodies[0]["materials"] = material_bytes
		bodies.clear()
		check(specimen.owner.consumer_material_frame() == pristine, "narrow nested and packed mutation isolated")
		var broad: Dictionary = specimen.owner.consumer_material_frame()
		broad.shards[0]["roles"] = PackedByteArray()
		if broad.get("world_material_counts", []).size() > 7:
			broad.world_material_counts[7] = 999
		broad.shards.clear()
		check(specimen.owner.consumer_material_frame() == pristine, "full view mutation isolated")
		check(specimen.owner.consumer_material_bodies() == pristine.shards, "narrow view remains intact")
		var actual: Dictionary = specimen.material_snapshot(false)
		check(actual.shards[0].materials == pristine.shards[0].materials, "native inventory unchanged")
		check(actual.shards[0].mass == 280.0 and actual.shards[0].structural == 280, "native mass and Wood unchanged")
		var recapture: Dictionary = specimen.owner.capture_for_commands()
		check(recapture.get("ok", false) and recapture.consumer_frontier == capture.consumer_frontier, "fresh native and property frontier unchanged")
		check(specimen.turn({}).get("ok", false), "actual ordinary turn after malicious view mutation")
	check(specimen.retire().get("complete", false), "natural retirement")
	print("MECHANICAL_MATERIAL_VIEW_ISOLATION ", JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
