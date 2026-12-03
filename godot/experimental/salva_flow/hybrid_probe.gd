extends Node
## Frozen, isolated native World / actual Salva handoff specimen.
## Not a live coupled solver or a production persistence route.
const SERVER := &"RapierPhysicsServer2D"
const RADIUS_SETTING := "physics/rapier/fluid/fluid_particle_radius_2d"
const EXTENT := Vector2i(64, 64)
const TILE := Vector2i(4, 4)
const A := Vector2i(8, 8)
const B := Vector2i(16, 8)
const C := Vector2i(24, 8)
const BLOCKED := Vector2i(32, 8)
const WATER := 3
const STONE := 13
const CAPACITY := 1
const DT := 1.0 / 60.0
var native: RefCounted
var fluid: Node2D
var private_view: SubViewport
var space := RID()
var old_radius: Variant
var owns_setting := false
var fault := ""
var unit := 0
var baseline := 0
var escrow := 0
var expected_particles := 0
var steps := 0
var receipts: Array[Dictionary] = []
var refusal_checks := 0
var transfers := 0

func _ready() -> void:
	_run.call_deferred()

func _exit_tree() -> void:
	if owns_setting:
		ProjectSettings.set_setting(RADIUS_SETTING, old_radius)

func _hold(reason: String) -> bool:
	if fault.is_empty():
		fault = reason
	return false

func _native_quantity(origin: Vector2i = Vector2i.ZERO, extent: Vector2i = EXTENT) -> int:
	if native == null:
		return -1
	var data: Dictionary = native.call("water_experiment_observation", origin, extent)
	if not data.has("water_integer") or int(data.get("water_overfill", -1)) != 0:
		_hold("Native quantity readback unavailable or pressure overfill present")
		return -1
	return int(data.water_integer)

func _particle_count() -> int:
	if not is_instance_valid(fluid):
		return -1
	var values: PackedVector2Array = fluid.call("get_points")
	for value in values:
		if not value.is_finite():
			_hold("Nonfinite particle readback")
			return -1
	return values.size()

func _tile_is(origin: Vector2i, material: int) -> bool:
	if not Rect2i(Vector2i.ZERO, EXTENT).encloses(Rect2i(origin, TILE)):
		return false
	for y in range(origin.y, origin.y + TILE.y):
		for x in range(origin.x, origin.x + TILE.x):
			if int(native.call("stored_material_at", x, y)) != material:
				return false
			if int(native.call("rigid_body_id_at", x, y)) != 0:
				return false
	return true

func _witness(stage: String) -> bool:
	var quantity := _native_quantity()
	var count := _particle_count()
	var ok := quantity >= 0 and count >= 0 and escrow >= 0 and count == expected_particles \
		and quantity + count * unit + escrow == baseline and fault.is_empty()
	receipts.append({"stage": stage, "native_quantity": quantity,
		"particle_count": count, "particle_quantity_nominal": count * unit,
		"escrow_quantity": escrow, "expected_total": baseline, "ok": ok,
		"native_tick": int(native.call("get_tick_index")), "mechanical_steps": steps})
	if not ok:
		_hold("Conservation/readback mismatch at " + stage)
	return ok

func _to_particle(source: Vector2i) -> bool:
	# Preflight is nonmutating. An unavailable destination never debits native Water.
	if not fault.is_empty() or expected_particles >= CAPACITY or escrow != 0:
		return false
	if not _tile_is(source, WATER) or _native_quantity(source, TILE) != unit:
		return false
	var before := _native_quantity()
	if before < 0 or _particle_count() != expected_particles:
		return _hold("Pre-debit readback mismatch")
	var erased := bool(native.call("water_experiment_erase_rect", source, TILE))
	var after := _native_quantity()
	if after < 0 or before - after < 0 or before - after > unit:
		return _hold("Ambiguous native debit; no particle creation")
	escrow += before - after
	if not erased or escrow != unit or not _tile_is(source, 0):
		_witness("partial_native_debit")
		return _hold("Incomplete debit retained in escrow")
	if not _witness("native_debit"):
		return false
	# One particle represents the nominal volume of a 4x4 cell tile at a
	# laboratory spatial scale of three physics pixels per native cell.
	# This is a chosen quantity conversion, not a calibrated Salva volume.
	fluid.call("add_points_and_velocities", PackedVector2Array([Vector2(120, 80)]),
		PackedVector2Array([Vector2(0, 60)]))
	var count := _particle_count()
	if count == expected_particles + 1:
		expected_particles += 1
		escrow -= unit
	else:
		_witness("ambiguous_particle_admission")
		return _hold("Particle admission refused or ambiguous; retain custody")
	transfers += 1
	return _witness("particle_admission")

func _to_native(target: Vector2i) -> bool:
	# The native diagnostic owner is frozen and private; the target remains
	# reserved by this serial operation until retirement and fill complete.
	if not fault.is_empty() or expected_particles != 1 or escrow != 0:
		return false
	if not _tile_is(target, 0) or _native_quantity(target, TILE) != 0:
		return false
	var before := _native_quantity()
	if before < 0 or _particle_count() != expected_particles:
		return _hold("Pre-retirement readback mismatch")
	fluid.call("delete_points", PackedInt32Array([0]))
	if _particle_count() != expected_particles:
		return _hold("Unexpected pre-step removal semantics")
	if not _witness("retirement_pending"):
		return false
	_step()
	if _particle_count() != 0:
		return _hold("Deferred particle retirement not confirmed")
	expected_particles = 0
	escrow += unit
	if not _witness("particle_retirement"):
		return false
	if not _tile_is(target, 0):
		return _hold("Target changed while retirement pending")
	var filled := bool(native.call("water_experiment_fill_rect", target, TILE, 255, 0))
	var after := _native_quantity()
	if after < 0 or after - before < 0 or after - before > unit:
		return _hold("Ambiguous native credit")
	escrow -= after - before
	if not filled or escrow != 0 or not _tile_is(target, WATER) \
			or _native_quantity(target, TILE) != unit:
		_witness("partial_native_credit")
		return _hold("Incomplete native credit; residual remains in escrow")
	transfers += 1
	return _witness("native_credit")

func _step() -> void:
	ClassDB.class_call_static(SERVER, &"space_step", space, DT)
	ClassDB.class_call_static(SERVER, &"space_flush_queries", space)
	steps += 1

func _finish(ok: bool) -> void:
	var native_final := _native_quantity() if native != null else -1
	var count := _particle_count() if is_instance_valid(fluid) else -1
	var result := {"status": "PASS" if ok and fault.is_empty() else "FAIL",
		"fault": fault, "baseline": baseline, "native_final": native_final,
		"particle_count_final": count, "escrow_final": escrow,
		"quantity_per_particle_nominal": unit, "transfers": transfers,
		"refusal_checks": refusal_checks, "steps": steps, "receipts": receipts,
		"scope": "actual frozen native diagnostic World + actual Salva; nominal 4x4 cell tile per particle; no native ticks or momentum conservation"}
	print("SALVA_HYBRID_RESULT " + JSON.stringify(result))
	get_tree().quit(0 if result.status == "PASS" else 1)

func _run() -> void:
	if not ClassDB.class_exists(&"CyberNativeCellWorld") or not ClassDB.class_exists(&"Fluid2D") \
			or not ClassDB.class_exists(SERVER):
		_hold("Selected native or fluid class unavailable")
		_finish(false)
		return
	native = ClassDB.instantiate(&"CyberNativeCellWorld") as RefCounted
	if native == null or not bool(native.call("diagnostic_reset", {"extent": EXTENT, "workers": 1})):
		_hold("Native diagnostic World admission failed")
		_finish(false)
		return
	# The diagnostic fill/erase interfaces can overwrite materials, so only
	# this checked private fixture is authorised. No native simulation ticks.
	if not _tile_is(A, 0) or not _tile_is(B, 0) or not _tile_is(C, 0) or not _tile_is(BLOCKED, 0):
		_hold("Diagnostic World is not empty at registered sites")
		_finish(false)
		return
	if not bool(native.call("water_experiment_fill_rect", A, TILE, 255, 0)) \
			or not bool(native.call("water_experiment_fill_rect", B, TILE, 255, 0)) \
			or not bool(native.call("diagnostic_fill_rect", BLOCKED, Vector2i.ONE, STONE, 0)):
		_hold("Native fixture construction failed")
		_finish(false)
		return
	unit = _native_quantity(A, TILE)
	baseline = _native_quantity()
	if unit <= 0 or unit % 16 != 0 or baseline != 2 * unit or _native_quantity(B, TILE) != unit:
		_hold("Native quantity lattice or source construction mismatch")
		_finish(false)
		return
	old_radius = ProjectSettings.get_setting(RADIUS_SETTING, null)
	ProjectSettings.set_setting(RADIUS_SETTING, 6.0)
	owns_setting = true
	private_view = SubViewport.new()
	private_view.size = Vector2i(256, 256)
	private_view.world_2d = World2D.new()
	private_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(private_view)
	space = private_view.world_2d.space
	PhysicsServer2D.space_set_active(space, false)
	fluid = ClassDB.instantiate(&"Fluid2D") as Node2D
	if fluid == null:
		_hold("Fluid population creation failed")
		_finish(false)
		return
	fluid.set("density", 1000.0)
	fluid.set("lifetime", 0.0)
	fluid.set("debug_draw", false)
	private_view.add_child(fluid)
	fluid.set_process(false)
	if absf(float(fluid.get("radius")) - 6.0) > 0.001 or not _witness("initial"):
		_finish(false)
		return
	# Negative empty-source control. Refusal must preserve combined inventory.
	if _to_particle(C) or not _witness("empty_source_refused"):
		_finish(false)
		return
	refusal_checks += 1
	if not _to_particle(A):
		_finish(false)
		return
	if _to_particle(B) or not _witness("capacity_refused") or _native_quantity(B, TILE) != unit:
		_finish(false)
		return
	refusal_checks += 1
	if _to_native(BLOCKED) or not _witness("occupied_target_refused") \
			or int(native.call("stored_material_at", BLOCKED.x, BLOCKED.y)) != STONE:
		_finish(false)
		return
	refusal_checks += 1
	for i in range(12):
		_step()
	if not _witness("particles_after_motion") or not _to_native(C):
		_finish(false)
		return
	if not _to_particle(C) or not _to_native(A):
		_finish(false)
		return
	if not _to_particle(A) or not _to_native(C):
		_finish(false)
		return
	_finish(_native_quantity() == baseline and _particle_count() == 0 and escrow == 0 \
		and transfers == 6 and refusal_checks == 3 and int(native.call("get_tick_index")) == 0 \
		and _native_quantity(B, TILE) == unit and _native_quantity(C, TILE) == unit \
		and int(native.call("stored_material_at", BLOCKED.x, BLOCKED.y)) == STONE)
