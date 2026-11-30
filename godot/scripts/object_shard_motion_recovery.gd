extends RefCounted

# A failed displacement plan grants no successful motion receipt. This narrow
# value contract permits the existing physical owner to apply a real, bounded
# contact constraint and submit a new RID readback under the same interval.
# It never authorizes replay of Rapier, GCR preparation, actor work or a tick.
const MAX_CONSTRAINTS_PER_SEGMENT: int = 16
const POSE_EPSILON: float = 0.00001
const MAX_UPWARD_CONSTRAINT: float = 4.0
const CONSTRAINT_POLICIES: Array[String] = ["previous_native_pose", "static_terrain_monotone_upward"]
const IDENTITY_KEYS: Array[String] = ["session", "id", "generation", "body_generation", "geometry_revision"]
const MOTION_KEYS: Array[String] = ["x", "y", "rotation", "vx", "vy", "angular_velocity"]

static func reversible_displacement(receipt: Dictionary) -> bool:
	if receipt.get("ok") != false or receipt.get("applied") != false \
		or str(receipt.get("outcome", "")) not in ["DestinationUnavailable", "Capacity"]:
		return false
	var proof: Variant = receipt.get("motion_diagnostic")
	if not proof is Dictionary or proof.get("schema") != "objectshard-motion-rejection-v1" \
		or proof.get("stage") != "displacement_plan" \
		or str(proof.get("predicate", "")) not in ["no_destination_within_radius", "relocation_probe_budget"]:
		return false
	for key: String in ["valid", "recoverable", "precommit_refusal", "contact_rolled_back", "poses_restored", "occupancy_unchanged"]:
		if proof.get(key) != true: return false
	for key: String in ["material_committed", "occupancy_committed", "composition_attempted"]:
		if proof.get(key) != false: return false
	if proof.get("contact_history_pending") != true or proof.get("contact_history_blocked") != false:
		return false
	for key: String in ["contact_history_exposures","contact_history_fences","contact_history_segments","contact_history_origin_pose_serial"]:
		if not proof.get(key) is int or int(proof[key]) < 0: return false
	if int(proof.contact_history_segments) < 1 or int(proof.contact_history_segments) > MAX_CONSTRAINTS_PER_SEGMENT+1:
		return false
	for stem: String in ["material_revision", "semantic_tick"]:
		if not proof.get(stem+"_before") is int or proof.get(stem+"_before") != proof.get(stem+"_after"):
			return false
	if proof.get("semantic_tick_before") != receipt.get("semantic_tick"): return false
	var before: Variant = proof.get("before")
	var attempted: Variant = proof.get("attempted")
	if not before is Dictionary or not attempted is Dictionary: return false
	for key: String in IDENTITY_KEYS:
		if not before.get(key) is int or int(before[key]) <= 0 or before.get(key) != attempted.get(key): return false
	if not before.get("pose_serial") is int or not attempted.get("pose_serial") is int \
		or int(attempted.pose_serial) <= int(before.pose_serial): return false
	if int(proof.contact_history_origin_pose_serial) <= int(before.pose_serial) \
		or int(proof.contact_history_origin_pose_serial) > int(attempted.pose_serial): return false
	for pose: Dictionary in [before, attempted]:
		for key: String in MOTION_KEYS:
			if not (pose.get(key) is float or pose.get(key) is int) or not is_finite(float(pose[key])): return false
	return true

static func constrained_poses(original: Array, corrected: Array, proof: Dictionary, policy: String = "previous_native_pose") -> bool:
	if policy not in CONSTRAINT_POLICIES: return false
	if original.is_empty() or original.size() > MAX_CONSTRAINTS_PER_SEGMENT or corrected.size() != original.size(): return false
	var before: Dictionary = proof.get("before", {})
	var attempted: Dictionary = proof.get("attempted", {})
	var responsible: int = int(before.get("id", 0))
	var seen: Dictionary = {}
	var serial: int = -1
	var changed: bool = false
	for index: int in range(original.size()):
		if not original[index] is Dictionary or not corrected[index] is Dictionary: return false
		var prior: Dictionary = original[index]
		var actual: Dictionary = corrected[index]
		var id: int = int(actual.get("id", 0))
		if id <= 0 or seen.has(id): return false
		seen[id] = true
		for key: String in IDENTITY_KEYS:
			if actual.get(key) != prior.get(key): return false
		if actual.get("geometry_digest") != prior.get("geometry_digest"): return false
		if not actual.get("pose_serial") is int or not prior.get("pose_serial") is int \
			or int(actual.pose_serial) <= int(prior.pose_serial): return false
		if serial == -1: serial = int(actual.pose_serial)
		if serial != int(actual.pose_serial): return false
		for key: String in MOTION_KEYS:
			if not (actual.get(key) is float or actual.get(key) is int) or not is_finite(float(actual[key])): return false
		if not actual.get("sleeping") is bool: return false
		if id == responsible:
			for key: String in IDENTITY_KEYS:
				if prior.get(key) != attempted.get(key): return false
			if prior.get("pose_serial") != attempted.get("pose_serial"): return false
			for key: String in MOTION_KEYS:
				if prior.get(key) != attempted.get(key): return false
			for key: String in ["x", "rotation"]:
				if absf(float(actual[key])-float(before.get(key, INF))) > POSE_EPSILON: return false
			var upward: float = float(before.get("y",INF))-float(actual.y)
			if not is_finite(upward): return false
			if policy == "previous_native_pose":
				if absf(upward) > POSE_EPSILON: return false
			elif upward < 0.0 or upward > MAX_UPWARD_CONSTRAINT:
				return false
			for key: String in ["vx", "vy", "angular_velocity"]:
				if float(actual[key]) != 0.0: return false
			# A stopped body is still dynamic and awake; future physical steps
			# may move it as soon as the ordinary material can be displaced.
			if actual.sleeping: return false
			changed = true
		else:
			for key: String in MOTION_KEYS:
				if actual.get(key) != prior.get(key): return false
			if actual.get("sleeping") != prior.get("sleeping"): return false
	return changed
