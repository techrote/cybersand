extends RefCounted

# Copies existing publication values only. No World, physics owner, scheduler,
# measurement clock or mutable runtime handle crosses this helper.
const Snapshot = preload("res://scripts/simulation_snapshot.gd")
const SCHEMA := "pixelflyers-timing-observation-v1"
const MAX_EXACT_INTEGER := 9007199254740991
const IDENTITY_FIELDS := ["snapshot_serial","world_generation","rigid_epoch","native_tick",
	"observed_usec","snapshot_published_usec","worker_handoff_usec","physics_handoff_usec",
	"first_physics_handoff_usec","native_started_usec","native_completed_usec",
	"native_world_generation","native_body_sample","native_body_publication","native_lateness_usec"]

static func snapshot_fields(snapshot: Snapshot, observed_usec: int) -> Dictionary:
	if snapshot==null or observed_usec<0 or observed_usec>MAX_EXACT_INTEGER: return {}
	var result: Dictionary = {}
	for item: Array in [["render_exchange_usec",snapshot.render_exchange_time_ms],
			["hard_surface_packet_usec",snapshot.hard_surface_packet_time_ms],
			["snapshot_publication_usec",snapshot.snapshot_publication_time_ms]]:
		var duration: float = float(item[1])*1000.0
		if is_finite(duration) and duration>=0.0: result[item[0]] = duration
	var identity: Dictionary = {"schema":SCHEMA,"snapshot_serial":snapshot.serial,
		"world_generation":snapshot.physics_world_generation,"rigid_epoch":snapshot.rigid_body_epoch,
		"native_tick":snapshot.tick_index,"snapshot_paused":snapshot.paused,
		"observed_usec":observed_usec,"snapshot_published_usec":snapshot.published_usec,
		"worker_handoff_usec":snapshot.worker_handoff_usec,"physics_handoff_usec":snapshot.physics_handoff_usec,
		"first_physics_handoff_usec":snapshot.first_physics_handoff_usec,
		"native_started_usec":snapshot.last_native_tick_started_usec,
		"native_completed_usec":snapshot.last_native_tick_completed_usec,
		"native_world_generation":snapshot.last_native_tick_world_generation,
		"native_body_sample":snapshot.last_native_tick_body_sample,
		"native_body_publication":snapshot.last_native_tick_body_publication,
		"native_lateness_usec":snapshot.last_native_tick_lateness_usec}
	result["timing"] = copied_identity(identity)
	return result

# Bounded export copy. Derived age/validity is recomputed from copied source
# clocks, never trusted from supplied telemetry or interpreted as a new tick.
static func copied_identity(value: Variant) -> Dictionary:
	if not value is Dictionary or value.get("schema","")!=SCHEMA: return {}
	var result: Dictionary = {"schema":SCHEMA}
	for key: String in IDENTITY_FIELDS:
		var item: Variant = value.get(key)
		if item is int and item>=-1 and item<=MAX_EXACT_INTEGER: result[key] = item
	if value.get("snapshot_paused") is bool: result["snapshot_paused"] = value.snapshot_paused
	var world_generation: int = int(result.get("world_generation",-1))
	var started: int = int(result.get("native_started_usec",-1))
	var completed: int = int(result.get("native_completed_usec",-1))
	var published: int = int(result.get("snapshot_published_usec",-1))
	var handoff: int = int(result.get("worker_handoff_usec",-1))
	var observed: int = int(result.get("observed_usec",-1))
	var valid: bool = world_generation>=0 and int(result.get("native_world_generation",-1))==world_generation \
		and int(result.get("native_tick",0))>0 and started>=0 and completed>0 and completed>=started \
		and published>=completed and handoff>=published and observed>=handoff
	result["native_completion_valid"] = valid
	if valid: result["native_age_usec"] = observed-completed
	return result
