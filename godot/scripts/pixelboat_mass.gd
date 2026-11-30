extends RefCounted

# Aggregate about the hull geometric origin. A water receipt replaces loading.
const MAX_MASS: float=100.0
const MAX_INERTIA: float=1000000.0

static func properties(base_mass: float,base_inertia: float,ballast: float,ballast_position: Vector2,flood: Dictionary={}) -> Dictionary:
	var water_mass: float=float(flood.get("mass",0.0))
	var water_center: Vector2=flood.get("center_of_mass_local",Vector2.ZERO)
	var water_inertia: float=float(flood.get("inertia",0.0))
	if not is_finite(base_mass) or not is_finite(base_inertia) or not is_finite(ballast) \
		or not is_finite(water_mass) or not is_finite(water_inertia) or not ballast_position.is_finite() or not water_center.is_finite() \
		or base_mass<=0.0 or base_inertia<=0.0 or ballast<0.0 or water_mass<0.0 or water_inertia<0.0 \
		or base_mass+ballast+water_mass>MAX_MASS: return {}
	var mass: float=base_mass+ballast+water_mass
	var center: Vector2=(ballast*ballast_position+water_mass*water_center)/mass
	var inertia: float=base_inertia+base_mass*center.length_squared()
	inertia+=ballast*(20.0/12.0+ballast_position.distance_squared_to(center))
	inertia+=water_inertia+water_mass*water_center.distance_squared_to(center)
	if not is_finite(inertia) or inertia<0.01 or inertia>MAX_INERTIA: return {}
	return {"mass":mass,"center_of_mass_local":center,"inertia":inertia,
		"base_mass":base_mass,"ballast_mass":ballast,"water_mass":water_mass}

static func transition(previous: Dictionary,next: Dictionary,velocity: Vector2,angular_velocity: float,
		rotation: float,added_mass: float=0.0,removed_mass: float=0.0,incoming_velocity: Vector2=Vector2.ZERO,
		incoming_center_local: Vector2=Vector2.ZERO,outgoing_center_local: Vector2=Vector2.INF) -> Dictionary:
	if previous.is_empty() or next.is_empty() or added_mass<0.0 or removed_mass<0.0: return {}
	var old_mass: float=previous.mass
	var new_mass: float=next.mass
	var new_center: Vector2=Vector2(next.center_of_mass_local).rotated(rotation)
	var source: Vector2=incoming_center_local.rotated(rotation)
	var outlet: Vector2=(incoming_center_local if not outgoing_center_local.is_finite() else outgoing_center_local).rotated(rotation)
	# Solve in the old COM's translating frame. Internal redistribution preserves
	# spin angular momentum I*omega independently of translational velocity.
	# A fixed-origin update would invent spin when COM shifts while coasting.
	# The collider origin is unchanged: this is instantaneous mass-map transfer,
	# not a resolved internal actuator trajectory or world-position rebase.
	var relative_incoming: Vector2=incoming_velocity-velocity
	var target_p: Vector2=added_mass*relative_incoming
	var target_l: float=float(previous.inertia)*angular_velocity+source.cross(target_p)
	var arm: Vector2=outlet-new_center
	var denominator: float=new_mass+removed_mass
	var rotational_denominator: float=float(next.inertia)+removed_mass*new_mass/denominator*arm.length_squared()
	var new_angular: float=(target_l-new_center.cross(target_p)-removed_mass/denominator*arm.cross(target_p))/rotational_denominator
	var new_velocity: Vector2=velocity+(target_p-removed_mass*new_angular*Vector2(-arm.y,arm.x))/denominator
	if not new_velocity.is_finite() or not is_finite(new_angular): return {}
	var outgoing: Vector2=new_velocity+new_angular*Vector2(-arm.y,arm.x)
	return {"linear_velocity":new_velocity,"angular_velocity":new_angular,
		"linear_momentum":new_mass*new_velocity,"outgoing_velocity":outgoing,
		"spin_angular_momentum":float(next.inertia)*new_angular,
		"angular_momentum_about_hull_origin":float(next.inertia)*new_angular+new_center.cross(new_mass*new_velocity),
		"momentum_residual":old_mass*velocity+added_mass*incoming_velocity-removed_mass*outgoing-new_mass*new_velocity}
