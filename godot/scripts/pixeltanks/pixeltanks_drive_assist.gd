extends RefCounted
# Optional speed-demand governor, never an additional force or terrain law.
const MIN_SCALE: float = 0.40
const MIN_MOTION: float = 2.0

static func demand_scale(drive: float,brake: bool,mass: float,dry_mass: float,
		previous_valid: bool,rows: Array[Dictionary],travel_speed: float) -> float:
	if brake or absf(drive)<0.001: return 1.0
	if not is_finite(mass) or not is_finite(dry_mass) or dry_mass<=0.0: return 1.0
	# Retain full rated effort at reduced target speed with heavier equipment.
	var load_scale: float=clampf(sqrt(dry_mass/maxf(dry_mass,mass)),0.55,1.0)
	var slip_scale: float=1.0
	# Only completed loaded support is eligible; no startup/airborne penalty.
	if previous_valid and absf(travel_speed)>=MIN_MOTION:
		var sum_load: float=0.0
		var weighted_slip: float=0.0
		for row: Dictionary in rows:
			if not bool(row.get("contact",false)): continue
			var load: float=float(row.get("normal_load",0.0))
			var slip: float=absf(float(row.get("slip_ratio",0.0)))
			if not is_finite(load) or not is_finite(slip) or load<=0.0: continue
			sum_load+=load
			weighted_slip+=load*clampf(slip,0.0,1.0)
		if sum_load>0.001:
			slip_scale=1.0-0.45*smoothstep(0.28,0.85,weighted_slip/sum_load)
	return clampf(load_scale*slip_scale,MIN_SCALE,1.0)
