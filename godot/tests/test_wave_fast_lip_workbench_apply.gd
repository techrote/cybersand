extends SceneTree

# Wave fast lip drain (2026-12-04): the Water panel's Fast lip drain preset
# stages gameplay Wave with coast 256, three rounds, double-speed throws and
# 1024 throws per tick. Apply must reach the native World with those values,
# a 32768-slot Ballistic pool, and the World must then run.
const Watchdogs = preload("res://tests/support/ci_execution_policy.gd")
const WaterPanel = preload("res://scripts/workbench_water_spray_panel.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const SELECTED := {"workbench_wave_coast":256,"workbench_wave_substeps":3,
	"workbench_wave_spill_launch_speed":512,"workbench_wave_spill_launch_budget":1024}

# Presentation-only adverse controls run synchronously against detached copied
# snapshots. They never replace or mutate the authoritative native World.
class PerformanceHost extends Control:
	var latest_snapshot: CyberSimulationSnapshot
	var frame_time_ms := 16.0
	var upload_time_ms := 0.25
	var paused := false
	var pending_microscenario_apply := {}

var main: Control
var panel
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _require(ok: bool, reason: String) -> bool:
	if not ok:
		failures.append(reason)
		push_error("WAVE_FAST_LIP: " + reason)
	return ok


func _until(predicate: Callable, reason: String, expect_refusal: bool = false) -> bool:
	var deadline_ms: int = Time.get_ticks_msec() + mini(Watchdogs.milliseconds("complex_fixture_seconds"), 120000)
	while not predicate.call() and Time.get_ticks_msec() < deadline_ms:
		if not expect_refusal and not str(main.microscenario_error).is_empty(): break
		await process_frame
	var matched := bool(predicate.call())
	if not matched:
		print("WAVE_FAST_LIP_READBACK ",JSON.stringify({"generation":_generation(),"pending":not main.pending_microscenario_apply.is_empty(),"wave":_wave(),"error":str(main.microscenario_error)}))
	return _require(matched, "unmatched native result: " + reason + "; " + str(main.microscenario_error))


func _installed() -> bool:
	return panel != null and not panel.applied.is_empty() and not panel.busy() \
		and main.pending_microscenario_apply.is_empty()


func _wave() -> Dictionary:
	return main.tower_context.get("wave_flow", {})


func _generation() -> int:
	return int(main.latest_snapshot.render_world_generation) if main.latest_snapshot != null else -1


func _water_is(family: String, variant: String) -> bool:
	for row: Dictionary in main.tower_context.get("liquid_solver_policy",{}).get("assignments",[]):
		if int(row.get("material",-1)) == Setup.WATER:
			return row.get("applied_family","") == family and row.get("applied_variant","") == variant
	return false


func _pf_bulk_applied() -> bool:
	var w := _wave()
	var c: Dictionary = w.get("construction_options",{})
	return _installed() and w.has("enabled") and not bool(w.enabled) \
		and _water_is("pressure_flow_v1","cached_dormant") \
		and c.get("pressure_bulk_transport") == true and int(c.get("pressure_bulk_ballistic_pour",-1)) == 8 \
		and c.get("pressure_bulk_inertia") == true and int(c.get("pressure_gas_cadence",-1)) == 1 \
		and int(w.get("spill",{}).get("parcels_capacity",0)) == 32768


func _ordinary_wave_applied() -> bool:
	var w := _wave()
	var defaults: Dictionary = ClassDB.class_call_static(&"CyberNativeCellWorld",&"gameplay_water_options")
	var s: Dictionary = w.get("spill",{})
	return _installed() and _water_is("freemass_v1","reference") and w.get("enabled") == true \
		and int(w.get("substeps",-1)) == int(defaults.get("workbench_wave_substeps",-2)) \
		and int(w.get("parameters",{}).get("coast",-1)) == int(defaults.get("workbench_wave_coast",-2)) \
		and s.get("enabled") == true and s.get("parcels") == true \
		and int(s.get("launch_budget",-1)) == int(defaults.get("workbench_wave_spill_launch_budget",-2)) \
		and int(s.get("parcels_capacity",0)) == 4096


func _raw_wave_applied() -> bool:
	var w := _wave()
	var s: Dictionary = w.get("spill",{})
	return _installed() and _water_is("freemass_v1","reference") and w.get("enabled") == true \
		and int(w.get("substeps",-1)) == 1 and int(w.get("parameters",{}).get("coast",-1)) == 16 \
		and s.get("enabled") == false and s.get("parcels") == false \
		and int(s.get("parcels_capacity",-1)) == 0 \
		and w.get("construction_options",{}).get("workbench_ballistic") == false


func _fast_lip_applied() -> bool:
	var w := _wave()
	var spill: Dictionary = w.get("spill", {})
	return _installed() and _water_is("freemass_v1","reference") and bool(w.get("enabled", false)) and int(w.get("substeps", 0)) == 3 \
		and int(w.get("parameters", {}).get("coast", -1)) == 256 and bool(spill.get("parcels", false)) \
		and int(spill.get("launch_speed", 0)) == 512 and int(spill.get("launch_budget", 0)) == 1024 \
		and spill.get("enabled") == true and int(spill.get("parcels_capacity", 0)) == 32768


func _performance_lifecycle_controls() -> void:
	var live_host: Control = panel.host
	var probe := PerformanceHost.new()
	var sample := CyberSimulationSnapshot.new()
	sample.backend_name = "native-phased"
	sample.render_world_generation = 42
	sample.tick_index = 100
	probe.latest_snapshot = sample
	panel.host = probe
	panel._refresh_performance({})
	_require(float(panel._performance_tick_hz) < 0.0,"new generation starts rate sampling")
	panel._performance_started_usec = Time.get_ticks_usec()-2000000
	panel._performance_tick = 90
	panel._refresh_performance({})
	_require(absf(float(panel._performance_tick_hz)-5.0) < 0.05,"tick rate uses completed ticks per wall second")
	probe.paused = true
	panel._refresh_performance({})
	_require(float(panel._performance_tick_hz) == 0.0,"paused rate is zero")
	probe.paused = false
	sample.backend_name = "gdscript-serial-fallback"
	panel._refresh_performance({})
	_require(float(panel._performance_tick_hz) < 0.0 and panel._performance.text.contains("gdscript-serial-fallback"),"backend replacement resets rate and labels scalar")
	_require(not panel._performance.text.contains("native-"),"scalar counters are never labelled native")
	sample.render_world_generation = 43
	sample.tick_index = 0
	panel._refresh_performance({})
	_require(float(panel._performance_tick_hz) < 0.0,"World replacement resets rate")
	sample.simulation_failed = true
	panel._refresh_performance({})
	_require(float(panel._performance_tick_hz) == 0.0,"failed World stops rate")
	probe.latest_snapshot = null
	panel._refresh_performance({})
	_require(panel._performance_started_usec == 0 and panel._performance.text.contains("waiting"),"missing snapshot clears old performance")
	panel.host = live_host
	panel._performance_generation = -1
	panel._refresh_performance(main.tower_context)
	probe.free()
	panel.water_spray._refresh_wave({})
	_require(panel.water_spray._pf_transport_applied.text.contains("unavailable"),"missing native readback clears applied PF values")
	var failed_context: Dictionary = main.tower_context.duplicate(true)
	failed_context.wave_flow.healthy = false
	panel.water_spray._refresh_wave(failed_context)
	_require(panel.water_spray._pf_transport_applied.text.contains("LAST COMPLETED"),"failed PF readback is labelled historical")
	panel.water_spray._refresh_wave(main.tower_context)
	print("WAVE_FAST_LIP stage: performance lifecycle controls complete")


func _retained_quantity(label: String) -> void:
	var receipt: Dictionary = main.tower_context.get("liquid_construction_receipt",{}).get("workbench_conversion",{})
	_require(int(receipt.get("water_before",0)) > 0 and int(receipt.get("water_before",-1)) == int(receipt.get("water_after",-2)),label+" retains nonempty Water quantity")
	_require(int(receipt.get("clipped_material_cells",-1)) == 0,label+" clips no material cells")
	print("WAVE_FAST_LIP_INVENTORY ",JSON.stringify({"transition":label,"generation":_generation(),"before":receipt.get("water_before"),"after":receipt.get("water_after"),"clipped":receipt.get("clipped_material_cells")}))


func _stage_pf_reference() -> void:
	panel.water_spray._choose_studio_solver(4)
	panel.water_spray._pf_bulk.button_pressed = true
	# Exercise the numeric control itself; it must reach the real native World.
	panel.water_spray._pf_pour_rate.value = 8
	panel.water_spray._pf_inertia.button_pressed = true


func _run() -> void:
	root.size = Vector2i(1280, 720)
	change_scene_to_file("res://feature_launcher.tscn")
	await scene_changed
	current_scene.launch("shared_workbench")
	await scene_changed
	main = current_scene
	panel = main.shared_workbench
	if not await _until(_installed, "initial workbench"):
		quit(1)
		return
	await _until(_ordinary_wave_applied,"unflagged gameplay Wave and bounded ordinary parcel pool")
	# Nonempty, still-representable authored Water is the positive conversion
	# fixture. Evolved Wave overfill is tested separately as a retained refusal.
	if _require(panel.load_water_comparison("lip-006"),"load retained-cell reservoir"):
		await _until(_ordinary_wave_applied,"ordinary Wave reservoir installed")
	var quantity := str(_wave().get("water_quantity","0"))
	_require(int(quantity)>0,"nonempty retained-cell reservoir")
	var was_collapsed: bool = panel.workspace_layout.collapsed
	panel.workspace_layout.set_collapsed(true)
	var water_button: Button = panel.workspace_layout._buttons.get("Water Lab…")
	_require(water_button != null and water_button.is_visible_in_tree(),"Water Lab remains visible with control shelf collapsed")
	if water_button != null: water_button.pressed.emit()
	_require(panel.water_lab.window.visible,"ordinary Water Lab action opens its real controls")
	panel.water_lab.window.hide()
	_require(panel._performance.is_visible_in_tree(),"performance remains visible with controls collapsed")
	panel.workspace_layout.set_collapsed(was_collapsed)
	_require(WaterPanel.FAST_LIP_DRAIN == SELECTED,"fast lip bundle changed")
	var before := _generation()
	panel.water_spray.stage_fast_lip_drain()
	_require(_generation() == before and _ordinary_wave_applied(),"staging does not replace native World")
	for key: String in SELECTED:
		_require(int(main.workbench_water_options.get(key,-1)) == int(SELECTED[key]),"not staged: "+key)
	_require(bool(main.workbench_water_options.get("workbench_wave_flow",false)),"Wave not staged")
	_require(bool(main.workbench_water_options.get("workbench_wave_spill_parcels",false)),"spill release not staged")
	if _require(panel.water_spray._apply_wave(),"Fast Lip Apply queued"):
		await _until(func() -> bool: return _generation()>before and _fast_lip_applied(),"native Fast Lip configuration")
		_retained_quantity("Gameplay → Fast Lip")
		_require(str(_wave().get("water_quantity","")) == quantity,"Fast Lip retains reservoir quantity")
		print("WAVE_FAST_LIP_CONFIG ",JSON.stringify({"coast":_wave().get("parameters",{}).get("coast"),"rounds":_wave().get("substeps"),"speed":_wave().get("spill",{}).get("launch_speed"),"budget":_wave().get("spill",{}).get("launch_budget"),"capacity":_wave().get("spill",{}).get("parcels_capacity"),"generation":_generation()}))
	before = _generation()
	_stage_pf_reference()
	_require(_fast_lip_applied() and _generation() == before,"PF selection remains staged")
	if _require(panel.water_spray._apply_wave(),"PF bulk Apply queued"):
		await _until(func() -> bool: return _generation()>before and _pf_bulk_applied(),"actual PF bulk inertia and numeric pour8 replacement")
		_retained_quantity("Fast Lip → PF bulk inertia")
		print("WAVE_FAST_LIP_PF ",JSON.stringify(_wave().get("construction_options",{})))
	before = _generation()
	panel.water_spray.stage_fast_lip_drain()
	_require(_pf_bulk_applied() and _generation() == before,"return to Wave remains staged")
	if _require(panel.water_spray._apply_wave(),"return to Fast Lip Apply queued"):
		await _until(func() -> bool: return _generation()>before and _fast_lip_applied(),"actual return to Fast Lip Wave")
		_retained_quantity("PF bulk inertia → Fast Lip")
	before = _generation()
	for index: int in WaterPanel.WAVE_PRESETS.size():
		if WaterPanel.WAVE_PRESETS[index].get("gameplay",false): panel.water_spray._select_wave_preset(index)
	if _require(panel.water_spray._apply_wave(),"ordinary Wave Apply queued"):
		await _until(func() -> bool: return _generation()>before and _ordinary_wave_applied(),"ordinary Wave retires high-capacity World")
		_retained_quantity("Fast Lip → Gameplay")
	before = _generation()
	_require(panel.water_spray.stage_water_profile(11),"stage Raw Wave reference")
	_require(_generation() == before,"raw selection remains staged")
	if _require(panel.water_spray._apply_wave(),"Raw Wave Apply queued"):
		await _until(func() -> bool: return _generation()>before and _raw_wave_applied(),"actual Raw Wave with spill and allocated parcel pool disabled")
		_retained_quantity("Gameplay → Raw")
		print("WAVE_FAST_LIP_RAW ",JSON.stringify({"rounds":_wave().get("substeps"),"coast":_wave().get("parameters",{}).get("coast"),"capacity":_wave().get("spill",{}).get("parcels_capacity"),"construction":_wave().get("construction_options",{})}))
	before = _generation()
	panel.water_spray.stage_fast_lip_drain()
	if _require(panel.water_spray._apply_wave(),"Fast Lip run Apply queued"):
		await _until(func() -> bool: return _generation()>before and _fast_lip_applied(),"Fast Lip restored before native ticks")
		_retained_quantity("Raw → Fast Lip")
	main.paused = false
	var first: int = int(main.latest_snapshot.tick_index)
	await _until(func() -> bool: return main.latest_snapshot != null and int(main.latest_snapshot.tick_index)>=first+120,"Fast Lip advances120 native ticks")
	_require(str(main.microscenario_error).is_empty() and bool(_wave().get("healthy",false)),"running Fast Lip healthy")
	_require(panel._performance.is_visible_in_tree(),"ordinary Workbench performance visible")
	_require(panel._performance.text.contains("FPS") and panel._performance.text.contains("frame") and panel._performance.text.contains("native-phased") and panel._performance.text.contains("workers"),"performance reports existing counters and backend")
	_require(float(panel._performance_tick_hz)>0.0,"visible rate measures advancing native ticks")
	print("WAVE_FAST_LIP_PERFORMANCE ",panel._performance.text.replace("\n"," | "))
	main.paused = true
	await _until(func() -> bool: return main.latest_snapshot != null and main.latest_snapshot.paused,"native pause acknowledged before negative conversion")
	# Preserve the first009 observation: evolved Wave may exceed PF cell
	# capacity. Refusal must keep that World, its cellular revision and inventory.
	before = _generation()
	var revision: int = main.latest_snapshot.simulation_world_revision
	var tick: int = main.latest_snapshot.tick_index
	quantity = str(_wave().get("water_quantity","0"))
	_stage_pf_reference()
	if _require(panel.water_spray._apply_wave(),"overfilled PF request queued for native admission"):
		await _until(func() -> bool: return _installed() and not str(main.microscenario_error).is_empty(),"expected overfilled Wave refusal",true)
		_require(str(main.microscenario_error).contains("Retained Wave Water overfill exceeds"),"native refuses unrepresentable retained Water explicitly")
		_require(_generation() == before and main.latest_snapshot.simulation_world_revision == revision and main.latest_snapshot.tick_index == tick,"refusal retains original World, cell revision and tick")
		_require(_fast_lip_applied() and str(_wave().get("water_quantity","")) == quantity,"refusal retains native configuration and Water inventory")
		print("WAVE_FAST_LIP_RETAINED_REFUSAL ",JSON.stringify({"generation":_generation(),"revision":main.latest_snapshot.simulation_world_revision,"tick":main.latest_snapshot.tick_index,"quantity":_wave().get("water_quantity"),"reason":str(main.microscenario_error)}))
	panel.water_spray.stage_fast_lip_drain()
	_performance_lifecycle_controls()
	main.queue_free()
	await process_frame
	await process_frame
	if failures.is_empty(): print("WAVE_FAST_LIP: 0 failures")
	else: print("WAVE_FAST_LIP_FAILURES ",JSON.stringify(failures))
	quit(0 if failures.is_empty() else 1)
