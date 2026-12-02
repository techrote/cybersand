extends RefCounted

# Reproducible inputs and bounded observations for the actual PixelFlyers runtime.
# Owns no integrator, body, World or material. Pose/velocity are reset conditions,
# never tick-time locomotion. Presets are apparatus, not qualification results.
const VERSION := 1
const Timing = preload("res://scripts/pixelflyers/timing_observation.gd")
const MAX_SAMPLES := 1024
const MAX_EXPORT_BYTES := 4194304
const IDS := ["thrust_response","unpowered_glide","lift_drag_comparison","stall_recovery",
	"crosswind_traverse","thermal_ascent","turbulence_encounter","pump_unweight","dynamic_ballast",
	"material_release","structural_geometry","fragmentation","water_landing","ground_landing",
	"high_speed_traverse","compound_flight","lab_wind_damage"]
const TITLES := ["Thrust response","Unpowered glide","Lift and drag comparison","Stall and recovery",
	"Crosswind traverse","Thermal ascent","Turbulence encounter","Pump and Unweight","Dynamic ballast",
	"Material release","Structural geometry change","Fragmentation witness","Water landing","Ground landing",
	"High-speed traverse","Compound environmental flight","Wind Lab / material wing damage"]
const AIRCRAFT := ["wisp","zephyr","albatross","albatross","albatross","zephyr","stratus","wisp","wisp",
	"nimbus","icarus","icarus","pelican","wisp","kestrel","nimbus","icarus"]
var experiment := ""
var metadata := {}
var _samples: Array = []
var _cursor := 0
var _count := 0
var _first_tick := -1
var _last_tick := -1
var _first_usec := 0
var _last_usec := 0
var _previous_velocity := Vector2.ZERO
var _previous_tick := -1
var _refused := 0
var _extrema := {}

static func catalog() -> Array:
	var entries: Array = []
	for index: int in IDS.size(): entries.append({"id":IDS[index],"title":TITLES[index]})
	return entries

static func definition(id: String, extent: Vector2i = Vector2i(2048,1024)) -> Dictionary:
	if not id in IDS or extent.x<512 or extent.y<512 or extent.x>8192 or extent.y>2048: return {}
	var index: int = IDS.find(id)
	var result := {"version":VERSION,"id":id,"title":TITLES[index],"aircraft":AIRCRAFT[index],
		"environment":"aerolab","weather":"clear","duration_ticks":600,
		"initial_position":Vector2(extent.x*0.12,extent.y*0.35),"initial_velocity":Vector2.ZERO,
		"initial_angle":0.0,"events":[],"qualification":"Input apparatus; actual runtime evidence determines outcome."}
	if id in ["unpowered_glide","lift_drag_comparison","stall_recovery","crosswind_traverse","turbulence_encounter","structural_geometry","fragmentation"]:
		result.initial_velocity = Vector2(120,0)
	match id:
		"unpowered_glide": result.duration_ticks = 1200
		"crosswind_traverse": result.weather = "crosswind"
		"thermal_ascent":
			result.weather = "thermals"
			result.initial_position = Vector2(extent.x*0.45,extent.y*0.55)
			result.initial_velocity = Vector2(45,0)
		"turbulence_encounter": result.weather = "storm"
		"dynamic_ballast":
			result.events = [{"tick":120,"operation":"ballast","delta":1.0},
				{"tick":240,"operation":"trim_mass","delta":0.5},{"tick":360,"operation":"drop_weight"}]
		"material_release":
			for tick: int in [120,180,240,300]: result.events.append({"tick":tick,"operation":"dispense","count":8})
		"structural_geometry": result.events = [{"tick":180,"operation":"remove_region","region":"main_wing"}]
		"lab_wind_damage":
			result.weather = "lab_gust_damage"
			result.initial_velocity = Vector2(120,0)
			result.events = [{"tick":180,"operation":"remove_region","region":"main_wing"}]
		"fragmentation": result.events = [{"tick":180,"operation":"sever_tail"}]
		"water_landing":
			result.environment = "archipelago"
			result.initial_position = Vector2(extent.x*0.25,extent.y*0.65)
			result.initial_velocity = Vector2(35,20)
		"ground_landing":
			result.initial_position = Vector2(extent.x*0.11,extent.y*0.58)
			result.initial_velocity = Vector2(0,12)
		"high_speed_traverse":
			result.environment = "velocity_range"
			result.initial_position = Vector2(extent.x*0.06,extent.y*0.40)
			result.initial_velocity = Vector2(180,0)
			result.duration_ticks = 3600
		"compound_flight":
			result.environment = "relay"
			result.weather = "storm"
			result.initial_velocity = Vector2(70,0)
			result.events = [{"tick":180,"operation":"dispense","count":8},{"tick":240,"operation":"dispense","count":8}]
	return result

static func controls_at(id: String, tick: int) -> Dictionary:
	if not id in IDS or tick<0 or tick>360000: return {}
	match id:
		"thrust_response": return {"thrust":1.0 if tick<240 else 0.0,"torque":0.25 if tick>=300 and tick<360 else 0.0}
		"unpowered_glide", "thermal_ascent": return {"glide":true,"thrust":0.0,"torque":0.0}
		"lift_drag_comparison": return {"glide":true,"airbrake":tick>=300,"torque":0.0}
		"stall_recovery":
			return {"thrust":0.0 if tick<180 else 0.7,"torque":-0.22 if tick>=60 and tick<120 else 0.12 if tick>=180 and tick<210 else 0.0,"brace":tick>=210}
		"crosswind_traverse", "turbulence_encounter": return {"thrust":0.65,"torque":0.0,"assistance":"attitude"}
		"pump_unweight": return {"thrust":0.5,"pump":(tick>=150 and tick<300) or tick>=450,"unweight":tick>=300,"torque":0.0}
		"dynamic_ballast", "material_release": return {"thrust":0.6,"torque":0.0,"brace":true}
		"structural_geometry", "fragmentation", "lab_wind_damage": return {"thrust":0.45,"torque":0.0}
		"water_landing", "ground_landing": return {"thrust":0.0,"glide":true,"brace":true}
		"high_speed_traverse": return {"thrust":1.0,"torque":0.0,"boost":tick%120==0,"assistance":"attitude"}
		"compound_flight": return {"thrust":0.7,"torque":0.0,"brace":tick>=300,"airbrake":tick>=450}
	return {}

static func events_at(id: String, tick: int) -> Array:
	var definition_value := definition(id)
	var events: Array = []
	for event: Dictionary in definition_value.get("events",[]):
		if int(event.tick)==tick: events.append(event.duplicate(true))
	return events

func begin(id: String, provenance: Dictionary = {}) -> bool:
	if not id in IDS or JSON.stringify(provenance).to_utf8_buffer().size()>16384: return false
	experiment = id
	metadata = provenance.duplicate(true)
	_samples.clear()
	_samples.resize(MAX_SAMPLES)
	_cursor = 0
	_count = 0
	_first_tick = -1
	_last_tick = -1
	_previous_tick = -1
	_first_usec = 0
	_last_usec = 0
	_refused = 0
	_extrema.clear()
	return true

func record(tick: int, dt: float, motion: Dictionary, forces: Dictionary = {}, structure: Dictionary = {},
		payload: Dictionary = {}, performance: Dictionary = {}, hydromechanics: Dictionary = {}) -> bool:
	if experiment.is_empty() or tick<0 or tick<=_last_tick or not is_finite(dt) or dt<=0.0 or dt>1.0 \
			or not motion.get("position") is Vector2 or not motion.get("velocity") is Vector2 \
			or not Vector2(motion.position).is_finite() or not Vector2(motion.velocity).is_finite():
		_refused += 1
		return false
	var now := Time.get_ticks_usec()
	if _first_tick<0:
		_first_tick = tick
		_first_usec = now
	_last_tick = tick
	_last_usec = now
	var row := {"tick":tick,"dt":dt,"position":[motion.position.x,motion.position.y],
		"velocity":[motion.velocity.x,motion.velocity.y],"speed":_length(motion.velocity)}
	for key: String in ["angle","angular_velocity","mass","inertia","altitude","terrain_altitude"]:
		_copy_scalar(row,motion,key,key)
	if _previous_tick>=0 and tick-_previous_tick==1:
		var ax := (float(motion.velocity.x)-float(_previous_velocity.x))/dt
		var ay := (float(motion.velocity.y)-float(_previous_velocity.y))/dt
		var magnitude := sqrt(ax*ax+ay*ay)
		if is_finite(ax) and is_finite(ay) and is_finite(magnitude):
			row["acceleration"] = [ax,ay]
			row["acceleration_magnitude"] = magnitude
	_previous_velocity = motion.velocity
	_previous_tick = tick
	for key: String in ["lift","drag","thrust","effective_weight","assistance_force","relative_velocity","wind"]:
		if forces.get(key) is Vector2 and Vector2(forces[key]).is_finite():
			var value: Vector2 = forces[key]
			row[key] = [value.x,value.y]
			row[key+"_magnitude"] = _length(value)
	for key: String in ["aerodynamic_usec","aerodynamic_torque","stabilisation_torque","gravity_multiplier","airspeed","density","control_authority"]:
		_copy_scalar(row,forces,key,key)
	for key: String in ["occupied_cells","mass","material_mass","detached_material_mass","pending_material_cells","pending_material_mass","component_count","collider_count","revision","geometry_update_us","mass_balance_error","cell_balance_error","propulsion_fraction","control_authority"]:
		_copy_scalar(row,structure,key,"structure_"+key)
	for key: String in ["mass","stock","released","collected"]:
		_copy_scalar(row,payload,key,"payload_"+key)
	for key: String in ["step_usec","flush_usec","collider_update_usec","native_usec","worker_step_usec","snapshot_copy_usec",
			"render_exchange_usec","hard_surface_packet_usec","snapshot_publication_usec",
			"render_fps","body_count","body_collider_count","terrain_collider_count","collider_count","active_blocks","scanned_cells",
			"godot_tracked_static_bytes","active_regions","dirty_regions","memory_bytes"]:
		_copy_scalar(row,performance,key,key)
	var timing: Dictionary = Timing.copied_identity(performance.get("timing",{}))
	if not timing.is_empty(): row["timing"] = timing
	for key: String in ["sample","snapshot","age","response_scale","fixed_delta"]:
		_copy_scalar(row,hydromechanics,key,"hydro_"+key)
	var native_hydro: Dictionary = hydromechanics.get("native",{})
	for key: String in ["impulse","buoyancy_impulse","resistance_impulse","mean_flow"]:
		if native_hydro.get(key) is Vector2 and Vector2(native_hydro[key]).is_finite():
			var vector: Vector2 = native_hydro[key]
			row["hydro_"+key] = [vector.x,vector.y]
			row["hydro_"+key+"_magnitude"] = _length(vector)
	for key: String in ["torque","buoyancy_torque","resistance_torque","wet_area","area","wetted_surface","propulsor_wetness",
			"resistance_scale","capacity_scale","volume_samples","surface_samples","sample_rows"]:
		_copy_scalar(row,native_hydro,key,"hydro_"+key)
	for key: String in row:
		if row[key] is float or row[key] is int:
			var value := float(row[key])
			var range_value: Array = _extrema.get(key,[value,value])
			range_value[0] = minf(float(range_value[0]),value)
			range_value[1] = maxf(float(range_value[1]),value)
			_extrema[key] = range_value
	_samples[_cursor] = row
	_cursor = (_cursor+1)%MAX_SAMPLES
	_count += 1
	return true

static func _copy_scalar(target: Dictionary, source: Dictionary, key: String, output: String) -> void:
	var value: Variant = source.get(key)
	if (value is int or value is float) and is_finite(float(value)): target[output] = value

static func _length(value: Vector2) -> float:
	# Vector2 may use float32: squaring a finite large component in that type
	# overflows before sqrt. GDScript floats keep this derived metric finite.
	var x := float(value.x)
	var y := float(value.y)
	return sqrt(x*x+y*y)

func samples() -> Array:
	var result: Array = []
	var count := mini(_count,MAX_SAMPLES)
	var first := 0 if _count<MAX_SAMPLES else _cursor
	for index: int in count: result.append(_samples[(first+index)%MAX_SAMPLES].duplicate(true))
	return result

func summary() -> Dictionary:
	var wall := float(_last_usec-_first_usec)/1000000.0 if _first_tick>=0 else 0.0
	var result := {"version":VERSION,"experiment":experiment,"metadata":metadata.duplicate(true),
		"samples_recorded":_count,"samples_retained":mini(_count,MAX_SAMPLES),"sample_capacity":MAX_SAMPLES,
		"first_tick":_first_tick,"last_tick":_last_tick,"wall_seconds":wall,"refused_samples":_refused,
		"extrema":_extrema.duplicate(true),"telemetry_scope":"Only supplied finite runtime observations; absent fields are unavailable."}
	if wall>0.0: result["semantic_steps_per_wall_second"] = float(_last_tick-_first_tick)/wall
	return result

func export_json(path: String) -> String:
	if experiment.is_empty(): return "No experiment has been recorded."
	var result := summary()
	result["samples"] = samples()
	var encoded := JSON.stringify(result,"\t")
	if encoded.to_utf8_buffer().size()>MAX_EXPORT_BYTES: return "Experiment export exceeds its bounded budget."
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file==null: return "Could not create the experiment log."
	file.store_string(encoded)
	file.flush()
	var error := file.get_error()
	file.close()
	return "" if error==OK else "Could not finish the experiment log."
