extends SceneTree

const Platform = preload("res://scripts/web_platform.gd")
const Setup = preload("res://scripts/workbench_setup.gd")

class ObservationBridge:
	extends RefCounted
	var _initialized := true
	var _body_rids: Array[RID] = []

class ObservationOwner:
	extends RefCounted
	var bridge := ObservationBridge.new()

var checks := 0
var failures := 0

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var absent: Dictionary = Platform._actor_physics_observation(null)
	check(absent.available and absent.total_bodies == 0 and not absent.owner_present,
		"No actor owner is explicitly zero owned bodies.")
	var owner := ObservationOwner.new()
	var space := PhysicsServer2D.space_create()
	var shape := PhysicsServer2D.rectangle_shape_create()
	PhysicsServer2D.shape_set_data(shape,Vector2(4,7))
	for index: int in range(65):
		var body := PhysicsServer2D.body_create()
		PhysicsServer2D.body_set_space(body,space)
		PhysicsServer2D.body_set_mode(body,PhysicsServer2D.BODY_MODE_RIGID)
		PhysicsServer2D.body_add_shape(body,shape)
		PhysicsServer2D.body_set_state(body,PhysicsServer2D.BODY_STATE_SLEEPING,true)
		owner.bridge._body_rids.append(body)
	var observed: Dictionary = Platform._actor_physics_observation(owner)
	check(observed.available and observed.total_bodies == 65 and observed.observed_bodies == 64
		and observed.truncated and observed.parts.size() == 64,"Actual RID reads respect the 64-part observation bound.")
	check(observed.sleeping_bodies == 64 and observed.awake_bodies == 0
		and observed.unavailable_states == 0,"Sleeping uses actual server states.")
	var retained := true
	for rid: RID in owner.bridge._body_rids:
		retained = retained and bool(PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_SLEEPING))
	check(retained,"Observing existing RIDs does not wake them.")
	owner.bridge._initialized = false
	check(not Platform._actor_physics_observation(owner).available,"Uninitialized bridge is unavailable, not zero bodies.")
	for rid: RID in owner.bridge._body_rids: PhysicsServer2D.free_rid(rid)
	owner.bridge._body_rids.clear()
	PhysicsServer2D.free_rid(shape)
	PhysicsServer2D.free_rid(space)
	var fixture_count := 0
	for path: String in OS.get_cmdline_user_args():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		var error := Setup.validate(data)
		check(error.is_empty(),"Ordinary authored start validates: %s / %s" % [path,error])
		fixture_count += 1
	print(JSON.stringify({"schema":"cybersand-web-actor-observation-contract-v1",
		"checks":checks,"failures":failures,"fixture_files_validated":fixture_count,
		"scope":"Actual PhysicsServer2D read-only sleep-state and bound checks plus ordinary Setup.validate. No browser or performance claim."}))
	quit(0 if failures == 0 else 1)
