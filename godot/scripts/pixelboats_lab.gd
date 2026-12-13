extends RefCounted

# A bounded recorder and physics-tick input scheduler. Every experiment uses
# ordinary runtime input and parameter commands; this class owns no physics.
const HISTORY_LIMIT := 900
const BUTTONS := ["pump","unweight","brace","anchor","ballast","kick","drop","drogue","bilge","recover","tow"]
const PRESETS := [
	{"id":"static_equilibrium","label":"Static Equilibrium","help":"Reset first. Measure draft and buoyancy at fixed ballast for 900 physics ticks."},
	{"id":"pump_oscillation","label":"Pump Oscillation","help":"Repeated normal Ctrl Pump holds excite the actual vessel and Water."},
	{"id":"unweight_reentry","label":"Unweight Re-entry","help":"Reduce effective weight, then increase it during re-entry."},
	{"id":"anchored_thrust","label":"Anchored Thrust","help":"Reset with anchor retracted. Deploy and load the tether with normal propulsion."},
	{"id":"constraint_overload","label":"Constraint Overload","help":"A bounded break threshold and normal Kick exercise actual tether failure."},
	{"id":"ballast_redistribution","label":"Ballast Redistribution","help":"Move real ballast fore and aft and measure changing equilibrium."},
	{"id":"payload_release","label":"Payload Release","help":"Reset with both payloads attached. Two normal Drop actions release physical bodies."},
	{"id":"drogue_stability","label":"Drogue Stability","help":"Reset with drogue stowed. Compare forward and reverse motion before and after deployment."},
	{"id":"progressive_flooding","label":"Progressive Flooding","help":"Set 0.5 ballast, open one valve then both. Select Flooding Test Vessel for sinking; only real external Water enters."},
	{"id":"flooding_recovery","label":"Flooding Recovery","help":"Select Flooding Test Vessel for sinking. Set 0.5 ballast, flood actual compartments, close valves and bilge Water back to the world."},
	{"id":"compound_excitation","label":"Compound Excitation","help":"Reset equipment. Combine normal thrust, weight changes, Brace, tether, payload and flooding."},
	{"id":"neutral_flotation","label":"Neutral Flotation","help":"Restore world start first. Observe 1200 physical ticks with neutral weight, no added ballast, no motor or assistance. Keep the chosen Water law visible when comparing boats and Amphibian."},
]
const CSV_FIELDS := ["physics_tick","native_tick","elapsed_seconds","x","y","vx","vy","angular_velocity","attitude","mass","inertia","effective_weight","buoyancy_force_estimate","anchor_load","drogue_load","water_quantity","water_mass","render_fps","simulation_ms"]
const MARINE_CSV_FIELDS := ["vessel_model","water_solver","hydro_model","depth","attached_mass","solid_ballast","solid_trim",
	"immersion","wet_area","froude_number","planing_force_estimate","drag_force_estimate","entry_force_estimate","restoring_torque_estimate",
	"water_a","water_b","tank_actual_fill","tank_target_fill","tank_trim","breach_a","breach_b","water_ingress_total","water_discharge_total",
	"tow_load","tow_length","winch_work","brake_work","propulsor_speed","propulsive_power","shaft_power_limit","propulsion_power_scale",
	"external_water_quantity","owned_water_quantity","combined_water_quantity",
	"coupled_delta","gravity_multiplier","assembly_com_x","assembly_com_y","displaced_mass","full_displacement_mass",
	"assembly_buoyancy_force_x","assembly_buoyancy_force_y","assembly_resistance_force_x","assembly_resistance_force_y",
	"full_buoyancy_reserve","required_submerged_fraction","water_relative_vx","water_relative_vy",
	"hull_mean_draft","hull_length","hull_depth"]

var _running := false
var _preset := ""
var _origin := 0
var _last_tick := -1
var _end := 0
var _event_index := 0
var _events: Array[Dictionary] = []
var _held: Dictionary = {}
var _move := Vector2.ZERO
var _trim := 0.0
var _history: Array[Dictionary] = []
var _cursor := 0
var _observations := 0
var _last_observe_tick := -1
var _wall_origin := 0
var _missed_ticks := 0
var _status := "Idle"
var _pending_release := false

func is_running() -> bool:
	return _running

func _neutral() -> Dictionary:
	var value: Dictionary = {}
	for key: String in BUTTONS: value[key] = false
	return value

func _event(tick: int, value: Dictionary) -> void:
	_events.append({"tick":tick,"command":value})

func _parameters(tick: int, values: Dictionary) -> void:
	_event(tick,{"parameters":values})

func _hold(tick: int, key: String, pressed: bool) -> void:
	_event(tick,{"buttons":{key:pressed}})

func _pulse(tick: int, key: String) -> void:
	_hold(tick,key,true)
	_hold(tick+1,key,false)

func _movement(tick: int, value: Vector2) -> void:
	_event(tick,{"move":value})

func start(id: String, physics_tick: int) -> bool:
	var found := false
	for preset: Dictionary in PRESETS:
		if str(preset.id) == id: found = true
	if not found or physics_tick < 0: return false
	_running = true
	_preset = id
	_origin = physics_tick
	_last_tick = physics_tick-1
	_event_index = 0
	_events.clear()
	_held = _neutral()
	_move = Vector2.ZERO
	_trim = 0.0
	_pending_release = false
	_history.clear()
	_cursor = 0
	_observations = 0
	_last_observe_tick = -1
	_wall_origin = Time.get_ticks_usec()
	_missed_ticks = 0
	_status = "Running: reset before each preset for comparable initial conditions."
	_parameters(0,{"valve_mask":0,"bilge":false,"trim":0.0})
	match id:
		"neutral_flotation":
			_end = 1200
			_parameters(0,{"ballast":0.0,"base_gravity_multiplier":1.0})
		"static_equilibrium":
			_end = 900
			_parameters(0,{"ballast":0.75})
		"pump_oscillation":
			_end = 1200
			for tick: int in [120,360,600,840]:
				_hold(tick,"pump",true)
				_hold(tick+90,"pump",false)
		"unweight_reentry":
			_end = 720
			_hold(120,"unweight",true)
			_hold(300,"unweight",false)
			_hold(310,"pump",true)
			_hold(390,"pump",false)
		"anchored_thrust":
			_end = 720
			_parameters(0,{"anchor_mode":"laboratory"})
			_pulse(120,"anchor")
			_movement(180,Vector2(0,-1))
			_movement(600,Vector2.ZERO)
		"constraint_overload":
			_end = 480
			_parameters(0,{"anchor_mode":"laboratory","break_threshold":90.0,"tether_max_force":400.0})
			_pulse(60,"anchor")
			_movement(90,Vector2(0,-1))
			_pulse(150,"kick")
			_movement(360,Vector2.ZERO)
		"ballast_redistribution":
			_end = 1020
			_parameters(0,{"ballast":1.5})
			_parameters(240,{"trim":-0.9})
			_parameters(540,{"trim":0.9})
			_parameters(840,{"trim":0.0})
		"payload_release":
			_end = 600
			_pulse(180,"drop")
			_pulse(360,"drop")
		"drogue_stability":
			_end = 900
			_movement(60,Vector2(0,-0.7))
			_pulse(300,"drogue")
			_movement(540,Vector2(0,0.6))
			_movement(780,Vector2.ZERO)
		"progressive_flooding":
			_end = 1800
			_parameters(0,{"ballast":0.5})
			_parameters(120,{"valve_mask":1,"ingress_per_second":12.0})
			_parameters(780,{"valve_mask":3})
			_parameters(1620,{"valve_mask":0})
		"flooding_recovery":
			_end = 1560
			_parameters(0,{"ballast":0.5})
			_parameters(60,{"valve_mask":3,"ingress_per_second":16.0,"bilge_per_second":24.0})
			_parameters(720,{"valve_mask":0,"bilge":true})
			_parameters(1440,{"bilge":false})
		"compound_excitation":
			_end = 1080
			_parameters(0,{"ballast":0.8,"ingress_per_second":8.0,"anchor_mode":"laboratory"})
			_movement(60,Vector2(0,-0.6))
			_pulse(120,"anchor")
			_hold(180,"pump",true)
			_hold(260,"pump",false)
			_hold(300,"unweight",true)
			_hold(390,"unweight",false)
			_pulse(420,"kick")
			_hold(450,"brace",true)
			_parameters(480,{"valve_mask":1,"trim":0.65})
			_pulse(540,"drop")
			_pulse(600,"drogue")
			_hold(690,"brace",false)
			_parameters(720,{"valve_mask":0,"bilge":true})
			_movement(900,Vector2.ZERO)
	_events.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return int(a.tick)<int(b.tick))
	return true

func stop() -> void:
	_running = false
	_held = _neutral()
	_move = Vector2.ZERO
	_trim = 0.0
	_pending_release = true
	_status = "Stopped; held experiment inputs released."

func advance(physics_tick: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if _pending_release:
		_pending_release = false
		result.append({"input":_neutral(),"move":Vector2.ZERO,"trim":0.0})
	if not _running: return result
	if physics_tick < _last_tick:
		stop()
		_status = "Stopped: physics tick moved backwards."
		result.append({"input":_neutral(),"move":Vector2.ZERO,"trim":0.0})
		return result
	if physics_tick == _last_tick: return result
	if _last_tick >= _origin: _missed_ticks += maxi(0,physics_tick-_last_tick-1)
	_last_tick = physics_tick
	var elapsed := physics_tick-_origin
	while _event_index < _events.size() and int(_events[_event_index].tick) <= elapsed:
		var command: Dictionary = _events[_event_index].command
		if command.has("parameters"): result.append({"parameters":command.parameters.duplicate(true)})
		if command.has("buttons"):
			for key: String in command.buttons: _held[key] = bool(command.buttons[key])
		if command.has("move"): _move = command.move
		_event_index += 1
	if elapsed >= _end:
		stop()
		_pending_release = false
		_status = "Complete. Results depend on recorded initial state and accepted runtime commands."
	result.append({"input":_held.duplicate(),"move":_move,"trim":_trim})
	return result

func _finite_number(row: Dictionary, name: String, value: Variant) -> void:
	if (value is int or value is float) and is_finite(float(value)): row[name] = value

func observe(telemetry: Dictionary, context: Dictionary) -> void:
	var tick := int(context.get("physics_tick",-1))
	if tick < 0 or tick == _last_observe_tick: return
	_last_observe_tick = tick
	if _wall_origin == 0: _wall_origin = Time.get_ticks_usec()
	var row: Dictionary = {"physics_tick":tick,"elapsed_seconds":float(Time.get_ticks_usec()-_wall_origin)/1000000.0}
	for key: String in ["native_tick","render_fps","simulation_ms"]: _finite_number(row,key,context.get(key))
	for key: String in ["inertia","effective_weight","anchor_load","drogue_load","water_mass","angular_velocity"]:
		_finite_number(row,key,telemetry.get(key))
	for key: String in ["depth","attached_mass","tow_load","propulsor_speed","propulsive_power","shaft_power_limit","propulsion_power_scale",
			"external_water_quantity","owned_water_quantity","combined_water_quantity"]:
		_finite_number(row,key,telemetry.get(key))
	_finite_number(row,"solid_ballast",telemetry.get("ballast"))
	_finite_number(row,"solid_trim",telemetry.get("trim"))
	if telemetry.get("vessel_model") is String: row.vessel_model=telemetry.vessel_model
	_finite_number(row,"mass",telemetry.get("hull_mass",telemetry.get("mass")))
	_finite_number(row,"attitude",telemetry.get("attitude",telemetry.get("rotation")))
	var position: Variant = telemetry.get("position")
	if position is Vector2 and position.is_finite():
		row.x = position.x
		row.y = position.y
	var velocity: Variant = telemetry.get("velocity",telemetry.get("linear_velocity"))
	if velocity is Vector2 and velocity.is_finite():
		row.vx = velocity.x
		row.vy = velocity.y
	_finite_number(row,"coupled_delta",context.get("physics_delta"))
	_finite_number(row,"gravity_multiplier",telemetry.get("gravity_multiplier"))
	var assembly_com: Variant = telemetry.get("assembly_center_of_mass")
	if assembly_com is Vector2 and assembly_com.is_finite():
		row.assembly_com_x = assembly_com.x
		row.assembly_com_y = assembly_com.y
	var flotation: Dictionary = telemetry.get("flotation",{})
	if bool(flotation.get("available",false)):
		for key: String in ["displaced_mass","full_displacement_mass","full_buoyancy_reserve","required_submerged_fraction","hull_mean_draft","hull_length","hull_depth"]:
			_finite_number(row,key,flotation.get(key))
		for item: Array in [["buoyancy_force","assembly_buoyancy_force_x","assembly_buoyancy_force_y"],["resistance_force","assembly_resistance_force_x","assembly_resistance_force_y"],["hull_water_relative_velocity","water_relative_vx","water_relative_vy"]]:
			var vector: Variant = flotation.get(item[0])
			if vector is Vector2 and vector.is_finite():
				row[str(item[1])] = vector.x
				row[str(item[2])] = vector.y
	var flooding: Dictionary = telemetry.get("flooding",{})
	_finite_number(row,"water_quantity",flooding.get("quantity"))
	for key: String in ["tank_actual_fill","tank_trim","breach_a","breach_b"]:
		_finite_number(row,key,flooding.get(key))
	_finite_number(row,"tank_target_fill",flooding.get("tank_fill"))
	_finite_number(row,"water_ingress_total",flooding.get("cumulative_ingress"))
	_finite_number(row,"water_discharge_total",flooding.get("cumulative_discharge"))
	var amounts: Variant=flooding.get("compartment_quantities")
	if amounts is PackedInt32Array and amounts.size()==2:
		row.water_a=amounts[0]
		row.water_b=amounts[1]
	var tow: Dictionary=telemetry.get("tow",{})
	_finite_number(row,"tow_length",tow.get("length"))
	for key: String in ["winch_work","brake_work"]: _finite_number(row,key,tow.get(key))
	var hydro: Dictionary = telemetry.get("hydromechanics",telemetry.get("hydro",{}))
	for key: String in ["immersion","wet_area","froude_number"]: _finite_number(row,key,hydro.get(key))
	if hydro.get("water_solver") is String: row.water_solver=hydro.water_solver
	if hydro.get("model") is String: row.hydro_model=hydro.model
	var impulse: Variant = hydro.get("buoyancy_impulse")
	var delta: float = float(context.get("physics_delta",0.0))
	if impulse is Vector2 and impulse.is_finite() and delta > 0:
		row.buoyancy_force_estimate = -impulse.y/delta
	if delta>0:
		for pair: Array in [["planing_impulse","planing_force_estimate"],["resistance_impulse","drag_force_estimate"],["entry_impulse","entry_force_estimate"]]:
			var measured: Variant=hydro.get(pair[0])
			if measured is Vector2 and measured.is_finite(): row[pair[1]]=measured.length()/delta
		var restoring: Variant=hydro.get("buoyancy_torque")
		if (restoring is float or restoring is int) and is_finite(float(restoring)): row.restoring_torque_estimate=float(restoring)/delta
	if _history.size() < HISTORY_LIMIT: _history.append(row)
	else:
		_history[_cursor] = row
		_cursor = (_cursor+1)%HISTORY_LIMIT
	_observations += 1

func snapshot() -> Dictionary:
	var history: Array[Dictionary] = []
	for i: int in _history.size():
		var index := (_cursor+i)%_history.size() if _history.size() == HISTORY_LIMIT else i
		history.append(_history[index].duplicate())
	return {"running":_running,"preset":_preset,"status":_status,"history":history,
		"observations":_observations,"missed_ticks":_missed_ticks,"history_limit":HISTORY_LIMIT}

func export_csv(path: String) -> bool:
	if path.is_empty(): return false
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file == null: return false
	var columns: Array=CSV_FIELDS+MARINE_CSV_FIELDS
	file.store_csv_line(PackedStringArray(columns))
	var state := snapshot()
	for row: Dictionary in state.history:
		var values := PackedStringArray()
		for field: String in columns: values.append(str(row[field]) if row.has(field) else "")
		file.store_csv_line(values)
	file.close()
	return true
