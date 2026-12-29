extends SceneTree

# Headless owner-boundary checks on a real, ordinary native Workbench.
const Writer = preload("res://scripts/workbench_frontier_writer.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Contract = preload("res://scripts/microscenario_contract.gd")
const DAM = "res://tests/fixtures/lcb/lcb.dam.water.freemass.reference.v1.json"
const SIZE := Vector2i(2048, 512)
const GENERATION := 27
const FIRST := Rect2i(0, 0, 128, 512)
var world: Variant
var bridge: Variant
var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("WB_FRONTIER_WRITER " + label)


func construct(epoch: int) -> bool:
	var checked: Dictionary = Contract.validate(Contract.parse(FileAccess.get_file_as_string(DAM)).definition)
	var settings := {"workbench_extent":SIZE, "workbench_response":"LA-SELECTIVE",
		"workbench_sample":{"session":epoch, "epoch":epoch, "states":PackedFloat64Array(),
			"geometry":PackedFloat64Array(), "bodies":[]},
		"region":PackedInt32Array([0,0,SIZE.x,SIZE.y]), "intent":"exploratory",
		"definition_hash":checked.hash, "initial_bodies":PackedFloat32Array(),
		"workbench_worker_threads":1}
	var token: int = bridge.prepare_liquid_world(world, PackedInt32Array([0,200,1,1,Setup.WALL]),
		checked.transport.packed, PackedInt32Array(checked.definition.water_semantics),
		PackedInt32Array(), bridge.default_liquid_policy(), settings)
	if token <= 0 or not bridge.commit_liquid_world(world, token):
		check(false, "Ordinary construction failed " + str(bridge.get_last_error()))
		return false
	return true


func run() -> void:
	if not ClassDB.class_exists(&"CyberDemoBridge") or not ClassDB.class_exists(&"CyberNativeCellWorld"):
		check(false, "Source-matched native runtime required")
		quit(1)
		return
	world = ClassDB.instantiate(&"CyberNativeCellWorld")
	bridge = ClassDB.instantiate(&"CyberDemoBridge")
	var writer := Writer.new()
	check(not writer.bind(world, GENERATION, SIZE).ok, "Bare World refused")
	if not construct(1):
		quit(1)
		return
	check(not writer.bind(world, GENERATION, Vector2i(4096,512)).ok, "Mismatched canvas refused")
	if not writer.bind(world, GENERATION, SIZE).ok:
		check(false, "Actor-free Workbench binding")
		quit(1)
		return
	var session: int = world.get_liquid_policy_session_generation()
	var revision: int = world.revision
	var bad: Array = [[0,0,1,1,Setup.WALL]]
	bad.resize(Writer.MAX_RUNS + 1)
	check(not writer.begin(FIRST, bad).ok, "Bound the number of rectangles")
	check(not writer.begin(FIRST, [[0,0,128,65,Setup.WALL]]).ok, "Bound the addressed cells")
	check(not writer.begin(FIRST, [[0,0,1,1,0]]).ok, "No erase recipe")
	check(not writer.begin(FIRST, [[0.0,0,1,1,Setup.WALL]]).ok, "No implicit truncation")
	check(not writer.begin(FIRST, [[127,0,2,1,Setup.WALL]]).ok, "No seam clipping")
	check(not writer.begin(Rect2i(1,0,128,512), []).ok, "Grid alignment")
	check(not writer.begin(FIRST, [[1,1,2,2,Setup.WALL],[2,2,2,2,Setup.SAND]]).ok \
		and world.revision == revision, "Malformed packets leave no prefix")

	# Includes an explicitly erased cell as well as a guard crossing the seam.
	writer.protect(Rect2i(15,200,2,1))
	writer.protect(Rect2i(124,201,8,1))
	var runs := [[0,200,128,64,Setup.BASALT]]
	var result := writer.begin(FIRST, runs)
	runs[0][4] = Setup.CHALK
	check(result.ok and result.status == "writing" and world.revision == revision, "Preflight only")
	check(not writer.begin(FIRST, []).ok, "No pending cursor replacement")
	result = writer.pump(world, GENERATION)
	check(result.ok and result.status == "writing" and result.step_checked <= Writer.MAX_STEP_CELLS \
		and result.step_checked > 0 and world.tick_index == 0 and world.revision == revision + result.step_written,
		"First pump is bounded and does not advance the clock")
	world.paint_disc(32,240,0,Setup.MARBLE)
	world.paint_disc(31,260,0,Setup.WALL)
	world.paint_disc(31,260,0,0)
	writer.protect(Rect2i(31,260,4,1))
	check(world.simulation_tick(), "Ordinary native tick between pumps")
	var bounded := true
	for i: int in 256:
		if result.status != "writing": break
		revision = world.revision
		result = writer.pump(world, GENERATION)
		bounded = bounded and result.step_checked > 0 and result.step_checked <= Writer.MAX_STEP_CELLS \
			and world.revision == revision + result.step_written and world.tick_index == 1
	check(bounded and result.ok and result.status == "complete" and result.pumps >= 16,
		"Every pump respects the cap, edit receipt and native clock")
	check(result.checked == Writer.MAX_CELLS and result.written == 8180 and result.protected == 10 \
		and result.occupied == 2 and result.skipped == 12, "Each destination accounted once")
	check(world.stored_material_at(0,200) == Setup.WALL and world.stored_material_at(32,240) == Setup.MARBLE \
		and world.stored_material_at(31,260) == 0 and world.stored_material_at(16,200) == 0,
		"Protect existing material, new paint and intentional Empty")
	check(world.stored_material_at(127,263) == Setup.BASALT and world.get_liquid_policy_session_generation() == session,
		"Copied recipe reached the last cell without reinstallation")
	print("WB_FRONTIER_TILE ", result)
	world.paint_disc(3,200,0,0)
	check(not writer.begin(FIRST, runs).ok and world.stored_material_at(3,200) == 0, "Revisit preserves edits")
	result = writer.begin(Rect2i(128,0,128,512), [[128,201,8,1,Setup.BASALT]])
	result = writer.pump(world, GENERATION)
	check(result.ok and result.written == 4 and result.protected == 4 \
		and world.stored_material_at(131,201) == 0 and world.stored_material_at(132,201) == Setup.BASALT,
		"Protected cells on both sides of the seam")
	result = writer.begin(Rect2i(256,0,128,512), [])
	check(result.ok and result.status == "complete" and result.checked == 0 and result.pumps == 0,
		"Empty tile completes immediately")
	writer.begin(Rect2i(384,0,128,512), [[384,0,128,8,Setup.WALL]])
	var prefix := writer.pump(world, GENERATION)
	revision = world.revision
	result = writer.pump(world, GENERATION + 1)
	check(not result.ok and result.status == "partial" and result.written == prefix.written \
		and world.revision == revision and not writer.pump(world, GENERATION).ok, "Stale owner stops exactly at the prefix")
	var stale := Writer.new()
	check(stale.bind(world, GENERATION, SIZE).ok and stale.begin(FIRST, runs).ok, "Stage stale native identity control")
	if construct(2):
		revision = world.revision
		result = stale.pump(world, GENERATION)
		check(not result.ok and result.status == "refused" and result.written == 0 and world.revision == revision,
			"Adapter reuse cannot disguise a changed native session")
	print("WB_FRONTIER_WRITER ",JSON.stringify({"checks":checks,"failures":failures}))
	quit(int(not failures.is_empty()))
