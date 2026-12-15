extends SceneTree

# TRACKED-GROUND-002: track runs coupled to yielding soil, bounded to the native
# six-station / twelve-row seam, and their persistence across architectures.
# Part A drives the raycast model with synthetic contacts (deterministic).
# Part B uses the ordinary production runtime at 1/60 s.
const RaycastTrack = preload("res://track_lab/models/raycast_track.gd")
const Runtime = preload("res://scripts/pixeltanks/pixeltanks_runtime.gd")
const Definitions = preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
const GROUND_Y: float = 100.0
var checks := 0
var failures := 0

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("TRACK_RUNS_TERRAIN "+label)
	print("TRACK_RUNS_TERRAIN_CHECK ",label," ",ok)

func _initialize() -> void:
	_run.call_deferred()

# --- Part A: synthetic contacts --------------------------------------------
var face: Dictionary = {}
var ground_native: bool = true
var stair_step: bool = false # short probes above a riser find the next tread

# Station rays point straight down and meet level ground. Inclined run rays
# meet the configured face at 60% of their search length, or nothing.
func provider(from: Vector2, to: Vector2) -> Dictionary:
	var d: Vector2 = to - from
	if absf(d.x) < 0.05 * absf(d.y) and d.length() < 5.0:
		# Riser probe: a staircase has the next tread one cell above the contact.
		return {"position": Vector2(from.x, to.y - 2.5), "normal": Vector2.UP, "source": "rapier", "support": 1.0, "friction": 1.0} if stair_step else {}
	if absf(d.x) < 0.05 * absf(d.y):
		return {"position": Vector2(from.x, GROUND_Y), "normal": Vector2.UP, "support": 1.0, "friction": 1.0,
			"source": "cellular" if ground_native else "rapier", "displaceable": ground_native, "material_id": 2 if ground_native else -1}
	if face.is_empty(): return {}
	var hit: Dictionary = face.duplicate(true)
	hit["position"] = from + d * 0.6
	return hit

func model(chassis: RigidBody2D, host: Node2D, extra: Dictionary = {}) -> RefCounted:
	var track: RefCounted = RaycastTrack.new()
	var config: Dictionary = {"wheel_count": 4, "mount_span": 30.0, "chassis_size": Vector2(40, 10), "radius": 4.5,
		"travel": 10.0, "rest_length": 7.0, "mass_total": 6.0, "gravity": 156.0, "spring_rate": 70.0, "damping": 0.0,
		"terrain_mu": 0.95, "approach_angle": 40.0}
	config.merge(extra, true)
	track.configure(host, chassis, config)
	return track

func run_load(track: RefCounted, chassis: RigidBody2D, operating: Dictionary) -> Dictionary:
	PhysicsServer2D.body_set_state(chassis.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, Vector2(50, GROUND_Y - 12.0)))
	track.step(1.0 / 60.0, {"left": 0.0, "right": 0.0}, Callable(self, "provider"), operating)
	var load := 0.0
	var suppressed := ""
	for row: Dictionary in track.approach_rows():
		load += float(row.normal_load)
		if not str(row.get("approach_suppressed", "")).is_empty(): suppressed = str(row.approach_suppressed)
	return {"load": load, "suppressed": suppressed, "terrain": track.terrain_rows(), "rows": track.diagnostics()}

func part_a() -> void:
	var host := Node2D.new()
	root.add_child(host)
	var chassis := RigidBody2D.new()
	chassis.freeze = true
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(40, 10)
	shape.shape = rect
	chassis.add_child(shape)
	chassis.transform = Transform2D(0.0, Vector2(50, GROUND_Y - 12.0))
	host.add_child(chassis)
	var on := {"approach_run": 1.0, "approach_reach": 1.0}
	var soil := {"normal": Vector2(-0.6, -0.8), "support": 1.0, "friction": 1.0, "source": "cellular", "displaceable": true, "material_id": 2}
	# Support multiplier: half support, half the run spring (damping zero, frozen chassis).
	face = soil.duplicate()
	var full: Dictionary = run_load(model(chassis, host), chassis, on)
	face = soil.duplicate(); face.support = 0.5
	var half: Dictionary = run_load(model(chassis, host), chassis, on)
	expect(full.load > 1.0 and absf(half.load / full.load - 0.5) < 0.02, "soft native support halves the run spring (%.1f vs %.1f)" % [half.load, full.load])
	# Native hull bearing inside the hull: no second strut reaction; outside: loaded.
	face = soil.duplicate(); face.native_granular_bearing = true
	var outside: Dictionary = run_load(model(chassis, host), chassis, on)
	expect(outside.load > 1.0 and outside.suppressed.is_empty(), "bearing soil outside the hull still loads the run")
	var bearing_track: RefCounted = model(chassis, host, {"chassis_size": Vector2(60, 40)})
	var inside: Dictionary = run_load(bearing_track, chassis, on)
	expect(inside.load == 0.0 and inside.suppressed == "native_bearing", "native hull bearing inside the hull suppresses the run")
	# Near-vertical soil face: no native footprint, so no load. Rigid face: loaded.
	face = soil.duplicate(); face.normal = Vector2(-1.0, -0.1)
	var steep: Dictionary = run_load(model(chassis, host), chassis, on)
	expect(steep.load == 0.0 and steep.suppressed == "near_vertical_face", "near-vertical soil face bears no run load")
	face.source = "rapier"; face.displaceable = false
	var wall: Dictionary = run_load(model(chassis, host), chassis, on)
	expect(wall.load == 0.0 and wall.suppressed == "near_vertical_face", "a near-vertical rigid riser does not push the run back")
	stair_step = true
	var stair: Dictionary = run_load(model(chassis, host), chassis, on)
	expect(stair.load > 1.0 and stair.suppressed.is_empty(), "a one-cell riser of a stepped slope bears the run as slope")
	stair_step = false
	# Rigid-only fallback keeps inclined native concrete (not displaceable).
	face = soil.duplicate(); face.displaceable = false; face.material_id = 58
	var rigid_concrete := on.duplicate(); rigid_concrete["approach_terrain"] = "rigid"
	var concrete: Dictionary = run_load(model(chassis, host), chassis, rigid_concrete)
	expect(concrete.load > 1.0 and concrete.suppressed.is_empty(), "rigid-only mode keeps inclined native concrete")
	# Rigid-only fallback ignores soil, keeps rigid.
	face = soil.duplicate()
	var rigid_on := on.duplicate(); rigid_on["approach_terrain"] = "rigid"
	var rigid_soil: Dictionary = run_load(model(chassis, host), chassis, rigid_on)
	expect(rigid_soil.load == 0.0 and rigid_soil.suppressed == "rigid_only", "rigid-only mode drops runs on soil")
	# Terrain projection: twelve-row seam, run folded into the end station.
	face = soil.duplicate()
	var off: Dictionary = run_load(model(chassis, host), chassis, {})
	var fused: Dictionary = run_load(model(chassis, host), chassis, on)
	var terrain: Array = fused.terrain
	expect(off.terrain.size() == 8 and terrain.size() == 8, "terrain rows stay at stations x 2 (%d)" % terrain.size())
	var station_load := 0.0
	var terrain_load := 0.0
	for row: Dictionary in off.terrain: station_load += float(row.normal_load)
	for row: Dictionary in terrain: terrain_load += float(row.normal_load)
	var front: Dictionary = terrain[6]
	expect(str(front.get("approach_fused", "")) == "spanned" and terrain[6].position == terrain[7].position and terrain[6].normal_load == terrain[7].normal_load,
		"front station patch spans wheel and run, paired left/right")
	expect(absf(terrain_load - station_load - fused.load) < 0.01, "terrain rows carry station plus run load exactly (%.2f = %.2f + %.2f)" % [terrain_load, station_load, fused.load])
	expect(absf(Vector2(front.tangent).x) >= 0.25 and Vector2(front.footprint).x * absf(Vector2(front.tangent).x) <= 128.0, "fused patch stays within the native projection bounds")
	ground_native = false
	var replaced: Dictionary = run_load(model(chassis, host), chassis, on)
	expect(str(replaced.terrain[6].get("approach_fused", "")) == "replaced" and bool(replaced.terrain[6].native_support), "run on soil becomes the native patch of a rigid-footed station")
	ground_native = true
	# Soft engagement: configured value snaps; a live change ramps at 4/s.
	var ramp: RefCounted = model(chassis, host)
	run_load(ramp, chassis, on)
	expect(is_equal_approx(float(ramp.diagnostics().approach_engaged), 1.0), "construction starts at the configured strength")
	run_load(ramp, chassis, {"approach_run": 0.0})
	expect(absf(float(ramp.diagnostics().approach_engaged) - (1.0 - 4.0 / 60.0)) < 0.001, "a live change ramps instead of stepping")
	host.queue_free()

# --- Part B: production runtime --------------------------------------------
func make(definition: Dictionary, environment: String = "granular") -> Node:
	var runtime: Node = Runtime.new()
	root.add_child(runtime)
	runtime.configure({"vehicle": str(definition.id), "architecture": str(definition.track_architecture), "definition": definition,
		"environment": environment, "extent": Vector2i(1024, 512), "workers": 1})
	return runtime

func close(runtime: Node) -> void:
	runtime.close()
	runtime.free()

func part_b() -> void:
	# Unsupported authored keys are refused before construction.
	for architecture: String in ["sampled", "linked_tracks"]:
		var definition: Dictionary = Definitions.entry("scout", architecture)
		expect(Definitions.validate(definition).is_empty(), architecture+" authored definition is valid")
		for key: String in ["approach_run", "approach_angle", "approach_reach", "approach_terrain"]:
			var candidate: Dictionary = definition.duplicate(true)
			candidate[key] = "coupled" if key == "approach_terrain" else 0.5 if key != "approach_angle" else 40.0
			expect(not Definitions.validate(candidate).is_empty(), architecture+" refuses authored "+key)
		var refused: Node = Runtime.new()
		root.add_child(refused)
		var bad: Dictionary = definition.duplicate(true)
		bad["approach_run"] = 0.5
		expect(not refused.configure({"vehicle": "scout", "architecture": architecture, "definition": bad, "environment": "granular",
			"extent": Vector2i(1024, 512), "workers": 1}), architecture+" runtime refuses an authored track run")
		refused.free()
	var raycast: Dictionary = Definitions.entry("scout", "raycast_virtual")
	var candidate: Dictionary = raycast.duplicate(true)
	candidate.approach_terrain = "sideways"
	expect(not Definitions.validate(candidate).is_empty(), "unknown approach_terrain refused")
	# Fresh-runtime continuation for all three architectures.
	for architecture: String in ["raycast_virtual", "linked_tracks", "sampled"]:
		var definition: Dictionary = Definitions.entry("scout", architecture)
		if architecture == "raycast_virtual": definition.approach_run = 0.25
		var source: Node = make(definition)
		if architecture == "raycast_virtual": expect(source.vehicle.set_approach_run(0.75), "live strength changes on raycast")
		for i: int in range(90): source.step({"drive": 0.4}, true)
		source.paused = true
		var state: Dictionary = source.capture_state()
		expect(bool(state.get("ok", false)), architecture+" captures continuation: "+str(state.get("reason", "")))
		var expected_run: float = 0.75 if architecture == "raycast_virtual" else 0.0
		expect(is_equal_approx(source.vehicle.approach_run(), expected_run), architecture+" live strength %.2f" % source.vehicle.approach_run())
		close(source)
		var fresh: Node = Runtime.new()
		root.add_child(fresh)
		expect(fresh.restore_state(state), architecture+" restores into a fresh runtime: "+str(fresh.last_error))
		if fresh.active():
			expect(is_equal_approx(fresh.vehicle.approach_run(), expected_run), architecture+" restored strength %.2f" % fresh.vehicle.approach_run())
			for i: int in range(30): fresh.step({"drive": 0.4}, true)
			expect(not fresh.failed, architecture+" continues after restore")
			fresh.paused = true
			var again: Dictionary = fresh.capture_state()
			expect(bool(again.get("ok", false)) and is_equal_approx(float(again.vehicle.get("approach_run", definition.get("approach_run", 0.0))), expected_run),
				architecture+" re-captures the same strength")
		close(fresh)
	# Granular bank with coupled runs: run load on soil reaches the terrain rows.
	var coupled: Node = make(Definitions.entry("scout", "raycast_virtual"))
	expect(coupled.vehicle.set_approach_run(1.0), "runs on for the coupled bank")
	var forwarded := 0.0
	var unforwarded := 0.0
	var worst_rows := 0
	for i: int in range(720):
		coupled.step({"brake": true} if i < 120 else {"drive": 0.65}, true)
		if coupled.failed: break
		var lab: Dictionary = coupled.observation(false).vehicle.track_lab
		forwarded += float(lab.get("approach_soil_forwarded", 0.0))
		unforwarded += float(lab.get("approach_soil_unforwarded", 0.0))
		worst_rows = maxi(worst_rows, coupled.vehicle.raycast_contact_rows().size())
	expect(not coupled.failed, "coupled bank completes without native refusal: "+str(coupled.last_error))
	expect(worst_rows == 8, "terrain rows never exceed the station seam (%d)" % worst_rows)
	expect(forwarded > 100.0 * unforwarded, "run load on soil reaches the terrain (forwarded %.0f, unforwarded %.0f)" % [forwarded, unforwarded])
	close(coupled)

func _run() -> void:
	part_a()
	part_b()
	print("TRACK_RUNS_TERRAIN_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(1 if failures else 0)
