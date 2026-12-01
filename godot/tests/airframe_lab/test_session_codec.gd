extends SceneTree

const Codec = preload("res://scripts/airframe_lab/session_codec.gd")
var _assertions: int = 0
var _failures: Array[String] = []
var _valid_cases: Array[String] = []
var _refusals: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _expect(ok: bool, message: String) -> void:
	_assertions += 1
	if not ok:
		_failures.append(message)
		push_error("AIRFRAME_SESSION_CODEC: " + message)


func _run() -> void:
	_motion_values()
	_expect(ClassDB.class_exists(&"CyberAirframeLab"), "actual source-matched native owner exists")
	if ClassDB.class_exists(&"CyberAirframeLab"):
		_pristine_and_rejections()
		_fragment_and_parcel_rosters()
		_no_parent_and_demoted_fragment()
		_gear_values()
	print("AIRFRAME_SESSION_CODEC_RESULT=" + JSON.stringify({"schema": "cybersand-airframe-session-codec-test-v1",
		"engine": Engine.get_version_info(), "passed": _failures.is_empty(), "assertions": _assertions,
		"failures": _failures, "valid_cases": _valid_cases, "refusals": _refusals,
		"scope": "native value reconstruction and exact motion/parcel rosters; no physics stepping or solver-state serialization",
		"physical_flight_acceptance": false}))
	quit(0 if _failures.is_empty() else 1)


func _motion_values() -> void:
	var original: Dictionary = {"position": Vector2(100.25, 55.5), "angle": 0.125,
		"velocity": Vector2(12.5, -4.25), "angular_velocity": 0.5, "com": Vector2(-4.0, 2.0)}
	var encoded: Array = Codec.encode_motion(original)
	_expect(encoded.size() == 6, "motion contains exactly six application scalars")
	var decoded: Dictionary = Codec.decode_motion(encoded, Vector2(3.0, -1.0))
	_expect(not decoded.is_empty(), "valid motion decodes")
	if not decoded.is_empty():
		_expect(decoded.position == original.position and decoded.velocity == original.velocity, "position/velocity survive value encoding")
		_expect(decoded.angle == original.angle and decoded.angular_velocity == original.angular_velocity, "angle/omega survive value encoding")
		_expect(decoded.com == Vector2(3.0, -1.0), "native COM overrides any old caller COM")
	for values: Variant in [[], [1, 2, 3, 4, 5], [1, 2, 3, 4, 5, 6, 7], "motion", ["1", 2, 3, 4, 5, 6], [true, 2, 3, 4, 5, 6]]:
		_expect(Codec.decode_motion(values, Vector2.ZERO).is_empty(), "malformed motion refuses: " + str(values))
	for index: int in range(6):
		var values: Array = encoded.duplicate()
		values[index] = INF
		_expect(Codec.decode_motion(values, Vector2.ZERO).is_empty(), "nonfinite motion scalar %d refuses" % index)
		values[index] = 1000001.0
		_expect(Codec.decode_motion(values, Vector2.ZERO).is_empty(), "motion scalar %d outside envelope refuses" % index)
	_expect(Codec.decode_motion(encoded, Vector2(INF, 0)).is_empty(), "nonfinite authoritative COM refuses")
	original.velocity = Vector2(NAN, 1)
	_expect(Codec.encode_motion(original).is_empty(), "invalid live motion cannot be silently serialized")
	_valid_cases.append("six_value_motion_with_native_COM")


func _new_native(fixture: int = 0) -> RefCounted:
	var owner: RefCounted = ClassDB.instantiate(&"CyberAirframeLab")
	var result: Dictionary = owner.configure(fixture)
	_expect(bool(result.get("accepted", false)), "native fixture configures")
	return owner


func _session(owner: RefCounted) -> Dictionary:
	var structure: Dictionary = owner.snapshot()
	var fragment_rows: Array = []
	for fragment: Dictionary in structure.fragments:
		var id: int = int(fragment.id)
		fragment_rows.append({"id": id, "motion": [140.0 + float(id % 23), 60.0, 0.25, 7.0, -3.0, -0.5]})
	var parcel_rows: Array = []
	for parcel: Dictionary in structure.pending_debris:
		var serial: int = int(parcel.serial)
		parcel_rows.append({"serial": serial, "position": [170.0 + float(serial % 64) * 0.5, 65.0 + float(serial % 11)],
			"velocity": [float(serial % 17) - 8.0, -2.25]})
	return {"schema": Codec.SCHEMA, "native": owner.save_state(),
		"parent_motion": [100.25, 55.5, 0.125, 12.5, -4.25, 0.5] if int(structure.properties.cells) > 0 else [],
		"fragment_motions": fragment_rows, "parcels": parcel_rows, "gear": {}, "pressure": 1.5,
		"control": -0.25, "trim_thrust": 3.0, "trim_torque": -4.0, "forces_enabled": true, "water_enabled": false}


func _accepted(saved: Dictionary, label: String) -> Dictionary:
	var root_children: int = root.get_child_count()
	var result: Dictionary = Codec.validate_session(saved)
	_expect(bool(result.get("accepted", false)), label + " accepts: " + str(result.get("reason", "")))
	_expect(root.get_child_count() == root_children, label + " does not create physics/scene owners")
	if bool(result.get("accepted", false)):
		_valid_cases.append(label)
	return result


func _refused(saved: Dictionary, label: String) -> void:
	var result: Dictionary = Codec.validate_session(saved)
	_expect(result.get("accepted") is bool and not bool(result.accepted), label + " refuses")
	_expect(result.get("reason") is String and not str(result.reason).is_empty(), label + " explains refusal")
	_expect(not result.has("native") and not result.has("structure"), label + " publishes no partial replacement")
	_refusals.append({"case": label, "reason": result.get("reason", "")})


func _pristine_and_rejections() -> void:
	for fixture: int in range(4):
		var owner: RefCounted = _new_native(fixture)
		var original: Dictionary = owner.save_state()
		var saved: Dictionary = _session(owner)
		var parsed: Variant = JSON.parse_string(JSON.stringify(saved))
		_expect(parsed is Dictionary, "actual JSON roundtrip yields a dictionary")
		if not parsed is Dictionary:
			continue
		var result: Dictionary = _accepted(parsed, "fixture_%d_JSON_roundtrip" % fixture)
		if bool(result.get("accepted", false)):
			_expect(result.native != owner, "decoder creates an independent native owner")
			var reconstructed: Dictionary = result.native.save_state()
			_expect(JSON.stringify(reconstructed) == JSON.stringify(original), "native material values reconstruct exactly")
			_expect(result.parent_motion.com == result.structure.properties.center_of_mass, "parent motion COM comes from restored matter")
			_expect(result.pressure == saved.pressure and result.control == saved.control, "neutral force controls reconstruct")
		_expect(JSON.stringify(owner.save_state()) == JSON.stringify(original), "validation preserves source owner")
	var owner: RefCounted = _new_native()
	var pristine: Dictionary = _session(owner)
	var original_signature: String = str(owner.snapshot().signature)
	for key: String in Codec.SESSION_FIELDS:
		var missing: Dictionary = pristine.duplicate(true)
		missing.erase(key)
		_refused(missing, "missing_" + key)
	var extra: Dictionary = pristine.duplicate(true)
	extra["solver_state"] = RID()
	_refused(extra, "opaque_extra_solver_field")
	for witness: Dictionary in [
		{"key": "schema", "value": "cybersand-airframe-session-v2", "label": "unknown_schema"},
		{"key": "pressure", "value": -0.1, "label": "negative_pressure"},
		{"key": "pressure", "value": 1000001.0, "label": "pressure_capacity"},
		{"key": "pressure", "value": NAN, "label": "nonfinite_pressure"},
		{"key": "control", "value": 1.01, "label": "control_capacity"},
		{"key": "trim_thrust", "value": INF, "label": "nonfinite_trim_force"},
		{"key": "trim_torque", "value": 1000000000001.0, "label": "trim_capacity"},
		{"key": "forces_enabled", "value": 1, "label": "boolean_not_numeric"},
		{"key": "water_enabled", "value": "true", "label": "boolean_not_string"},
		{"key": "parent_motion", "value": [], "label": "missing_live_parent_motion"},
		{"key": "fragment_motions", "value": {}, "label": "fragment_roster_type"},
		{"key": "parcels", "value": {}, "label": "parcel_roster_type"},
		{"key": "gear", "value": [], "label": "gear_type"}]:
		var damaged: Dictionary = pristine.duplicate(true)
		damaged[witness.key] = witness.value
		_refused(damaged, witness.label)
	var opaque_native: Dictionary = pristine.duplicate(true)
	opaque_native.native.mass_scale = RefCounted.new()
	_refused(opaque_native, "non_value_inside_native_state")
	var invalid_native: Dictionary = pristine.duplicate(true)
	invalid_native.native.revision = 0
	_refused(invalid_native, "native_authority_rejects_invalid_revision")
	var native_extra: Dictionary = pristine.duplicate(true)
	native_extra.native["body_rid"] = 123
	_refused(native_extra, "unknown_native_solver_field")
	var bad_motion: Dictionary = pristine.duplicate(true)
	bad_motion.parent_motion[3] = "12"
	_refused(bad_motion, "motion_numeric_string")
	var excessive: Dictionary = pristine.duplicate(true)
	excessive.parcels.resize(Codec.MAX_CELLS + 1)
	_refused(excessive, "parcel_roster_over_capacity")
	_expect(str(owner.snapshot().signature) == original_signature, "all refusals leave original native owner unchanged")


func _fragmented_fixture(all_matter: bool = false) -> RefCounted:
	var owner: RefCounted = _new_native()
	if not all_matter:
		var cut: Dictionary = owner.damage_scenario("wing_root")
		_expect(bool(cut.get("accepted", false)), "native wing root damage fixture")
	var observed: Dictionary = owner.snapshot()
	var selected: int = -1
	for component: Dictionary in observed.components:
		if all_matter or not bool(component.primary):
			selected = int(component.id)
			break
	_expect(selected >= 0, "persisted fragment specimen has a real material component")
	# Deliberately authored persistence specimen, rather than a claim that this
	# value-only test reserved or admitted Rapier bodies. Native restore rechecks
	# the complete custody graph and material ledger independently.
	var saved: Dictionary = owner.save_state()
	for cell: Dictionary in observed.cells:
		if int(cell.custody) == 1 and (all_matter or int(cell.component) == selected):
			saved.cells[int(cell.index)][1] = 2
			saved.cells[int(cell.index)][2] = 1
	saved.next_fragment_id = 2
	saved.revision = int(saved.revision) + 1
	var restored: Dictionary = owner.restore_state(saved)
	_expect(bool(restored.get("accepted", false)), "native validates persisted fragment fixture")
	return owner


func _fragment_and_parcel_rosters() -> void:
	var owner: RefCounted = _fragmented_fixture()
	var saved: Dictionary = _session(owner)
	_expect(saved.fragment_motions.size() == 1 and not saved.parcels.is_empty(), "fixture contains fragment plus pending material")
	if saved.fragment_motions.is_empty() or saved.parcels.is_empty():
		return
	var decoded: Dictionary = _accepted(saved, "damaged_parent_fragment_and_individual_parcels")
	if bool(decoded.get("accepted", false)):
		_expect(decoded.fragment_motions.size() == saved.fragment_motions.size(), "fragment motion identity completeness")
		for row: Dictionary in saved.parcels:
			var placement: Dictionary = decoded.parcel_placements[int(row.serial)]
			_expect(placement.position == Vector2(float(row.position[0]), float(row.position[1])) \
				and placement.velocity == Vector2(float(row.velocity[0]), float(row.velocity[1])), "per-parcel release state survives exactly")
	var missing_fragment: Dictionary = saved.duplicate(true)
	missing_fragment.fragment_motions.clear()
	_refused(missing_fragment, "missing_fragment_motion")
	var duplicated_fragment: Dictionary = saved.duplicate(true)
	duplicated_fragment.fragment_motions.append(duplicated_fragment.fragment_motions[0].duplicate(true))
	_refused(duplicated_fragment, "duplicate_fragment_motion")
	var unknown_fragment: Dictionary = saved.duplicate(true)
	unknown_fragment.fragment_motions[0].id = 123456
	_refused(unknown_fragment, "foreign_fragment_motion")
	var fractional_fragment: Dictionary = saved.duplicate(true)
	fractional_fragment.fragment_motions[0].id = 1.5
	_refused(fractional_fragment, "fractional_fragment_identity")
	var invalid_fragment: Dictionary = saved.duplicate(true)
	invalid_fragment.fragment_motions[0].motion[5] = INF
	_refused(invalid_fragment, "nonfinite_fragment_omega")
	var missing_parcel: Dictionary = saved.duplicate(true)
	missing_parcel.parcels.pop_back()
	_refused(missing_parcel, "missing_parcel_placement")
	var duplicate_parcel: Dictionary = saved.duplicate(true)
	duplicate_parcel.parcels[1] = duplicate_parcel.parcels[0].duplicate(true)
	_refused(duplicate_parcel, "duplicate_parcel_serial_at_equal_count")
	var unknown_parcel: Dictionary = saved.duplicate(true)
	unknown_parcel.parcels[0].serial = 7654321
	_refused(unknown_parcel, "foreign_parcel_serial")
	var invalid_parcel: Dictionary = saved.duplicate(true)
	invalid_parcel.parcels[0].velocity[1] = NAN
	_refused(invalid_parcel, "nonfinite_parcel_velocity")
	var omitted_velocity: Dictionary = saved.duplicate(true)
	omitted_velocity.parcels[0].erase("velocity")
	_refused(omitted_velocity, "parcel_velocity_is_mandatory")
	var rewritten_source: Dictionary = saved.duplicate(true)
	rewritten_source.parcels[0]["source_fragment_id"] = 99
	_refused(rewritten_source, "parcel_custody_cannot_be_overridden_by_host")

	var near_limit: Dictionary = owner.save_state()
	var next_serial: int = Codec.MAX_SERIAL - saved.parcels.size() - 1
	for row: Array in near_limit.cells:
		if int(row[1]) == 2:
			row[2] = Codec.MAX_SERIAL - 1
		elif int(row[1]) == 3:
			row[3] = next_serial
			next_serial += 1
	near_limit.next_fragment_id = Codec.MAX_SERIAL
	near_limit.next_parcel_serial = Codec.MAX_SERIAL
	var restored: Dictionary = owner.restore_state(near_limit)
	_expect(bool(restored.get("accepted", false)), "native accepts exact safe-integer boundary identities")
	var near_limit_session: Dictionary = _session(owner)
	var parsed: Variant = JSON.parse_string(JSON.stringify(near_limit_session))
	if parsed is Dictionary:
		var limit_decoded: Dictionary = _accepted(parsed, "JSON_safe_integer_fragment_and_parcel_identity")
		if bool(limit_decoded.get("accepted", false)):
			_expect(limit_decoded.fragment_motions.has(Codec.MAX_SERIAL - 1), "large fragment ID cannot truncate or round")


func _no_parent_and_demoted_fragment() -> void:
	var owner: RefCounted = _fragmented_fixture(true)
	var saved: Dictionary = _session(owner)
	_expect(saved.parent_motion.is_empty(), "all matter in fragment means no parent motion")
	_accepted(saved, "fragment_only_native_custody")
	var ghost_parent: Dictionary = saved.duplicate(true)
	ghost_parent.parent_motion = [100, 50, 0, 0, 0, 0]
	_refused(ghost_parent, "parent_motion_without_native_parent")
	var demoted: Dictionary = owner.demote_fragment(1)
	_expect(bool(demoted.get("accepted", false)), "native demotes entire fragment to pending material")
	var debris_only: Dictionary = _session(owner)
	var decoded: Dictionary = _accepted(debris_only, "demoted_fragment_parcels_without_live_source_body")
	if bool(decoded.get("accepted", false)):
		_expect(decoded.fragment_motions.is_empty() and decoded.parent_motion.is_empty(), "demotion creates no phantom rigid owner")
		_expect(decoded.parcel_placements.size() == int(decoded.structure.ledger.initial_cells), "all demoted material retains individual placement")
	var ghost_gear: Dictionary = debris_only.duplicate(true)
	ghost_gear.gear = _valid_gear()
	_refused(ghost_gear, "gear_cannot_attach_to_absent_parent")


func _valid_gear() -> Dictionary:
	return {"schema": Codec.GEAR_SCHEMA, "extension": 0.75, "collapse_impulse": 80.0, "wheels": [
		{"position": [82.0, 79.0], "angle": 0.1, "velocity": [11.0, -2.0], "angular_velocity": 0.2, "collapsed": true},
		{"position": [118.0, 79.0], "angle": 0.2, "velocity": [11.0, -3.0], "angular_velocity": -0.2, "collapsed": false}]}


func _gear_values() -> void:
	var owner: RefCounted = _new_native()
	var saved: Dictionary = _session(owner)
	saved.gear = _valid_gear()
	var decoded: Dictionary = _accepted(saved, "asymmetric_gear_application_values")
	if bool(decoded.get("accepted", false)):
		_expect(decoded.gear_state.wheels[0].collapsed and not decoded.gear_state.wheels[1].collapsed, "asymmetric collapse state retained")
		decoded.gear_state.wheels[0].position[0] = 999
		_expect(saved.gear.wheels[0].position[0] == 82.0, "decoded gear values do not alias caller save")
	for witness: Dictionary in [
		{"key": "extension", "value": 1.01, "label": "gear_extension_capacity"},
		{"key": "collapse_impulse", "value": 0, "label": "gear_threshold_must_be_positive"},
		{"key": "collapse_impulse", "value": INF, "label": "gear_threshold_finite"},
		{"key": "schema", "value": "other", "label": "gear_schema"},
		{"key": "wheels", "value": [], "label": "gear_exact_two_wheels"}]:
		var changed: Dictionary = saved.duplicate(true)
		changed.gear[witness.key] = witness.value
		_refused(changed, witness.label)
	var numeric_collapse: Dictionary = saved.duplicate(true)
	numeric_collapse.gear.wheels[0].collapsed = 1
	_refused(numeric_collapse, "gear_collapse_is_boolean")
	var wheel_handle: Dictionary = saved.duplicate(true)
	wheel_handle.gear.wheels[0]["rid"] = 1
	_refused(wheel_handle, "gear_solver_handle_field_refused")
	var invalid_wheel: Dictionary = saved.duplicate(true)
	invalid_wheel.gear.wheels[0].velocity[0] = INF
	_refused(invalid_wheel, "gear_nonfinite_wheel_velocity")
