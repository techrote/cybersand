extends SceneTree

# Native parser controls independent of bridge packing and torque calculation.
# Authored COM is not required to equal the occupancy rectangle area centroid.
var checks: int = 0
var failures: Array[String] = []
var records: Array[Dictionary] = []

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error("NATIVE_GEOMETRY: " + label)

func world() -> Object:
	var native: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	check(native.diagnostic_reset({"workbench":true, "extent":Vector2i(256, 256), "workers":1,
		"displacement":0.0, "boundary":0.19, "contact":0.0, "cap":3.0}), "native World admitted")
	return native

func admit(native: Object, sample: Dictionary) -> bool:
	return native.prepare_workbench_coupling(sample.states, sample.geometry, sample.bodies,
		sample.session, sample.epoch, true)

func sample_for(angle: float, local_com: Vector2, count: int, topology: int) -> Dictionary:
	var sample := {"session":91, "epoch":11, "states":PackedFloat64Array(),
		"geometry":PackedFloat64Array(), "bodies":[]}
	var proxy: int = 1
	for slot: int in count:
		var centers: Array[Vector2] = [Vector2.ZERO]
		if topology > 1: centers.append(Vector2(12, 0))
		if topology > 2: centers.append(Vector2(-12, 0))
		var rotation: float = angle - 0.3 * slot
		var origin := Vector2(50.5, 50.5) + Vector2(60, 60) * slot
		var offset: Vector2 = local_com if slot == 0 else Vector2(-local_com.y, local_com.x)
		var com: Vector2 = origin + offset.rotated(rotation)
		sample.bodies.append({"id":slot + 1, "instance_id":73 + slot, "generation":11,
			"first_proxy":proxy, "count":centers.size(), "budget":20.0, "gravity":0.0, "external_drive":false,"local_com":offset})
		for center: Vector2 in centers:
			var size := Vector2(9, 9) if center == Vector2.ZERO else Vector2(3, 3)
			var point: Vector2 = origin + center.rotated(rotation)
			var relative: Vector2 = center - offset
			sample.geometry.append_array(PackedFloat64Array([relative.x, relative.y, size.x, size.y]))
			sample.states.append_array(PackedFloat64Array([proxy, point.x, point.y, rotation, size.x, size.y,
				0, 0, 0, 2 + slot, 1, 27 + slot, com.x, com.y, 0.4, 1.0 / 60.0, 91]))
			proxy += 1
	return sample

func relocate_proxy(sample: Dictionary, proxy: int, relative: Vector2) -> void:
	var index: int = proxy * 17
	var point := Vector2(sample.states[index + 12], sample.states[index + 13]) + relative.rotated(sample.states[index + 3])
	sample.geometry[proxy * 4] = relative.x
	sample.geometry[proxy * 4 + 1] = relative.y
	sample.states[index + 1] = point.x
	sample.states[index + 2] = point.y

func invalid_controls() -> void:
	for treatment: String in ["overlap", "envelope", "local_bound", "size", "point", "owner", "duplicate_proxy", "motion", "sample", "epoch", "com_type", "com_bound", "com_nonfinite"]:
		var sample: Dictionary = sample_for(0.7, Vector2(1.25, -0.75), 1, 3)
		match treatment:
			"overlap": relocate_proxy(sample, 1, Vector2(sample.geometry[0], sample.geometry[1]))
			"envelope":
				relocate_proxy(sample, 0, Vector2(-64, 0))
				relocate_proxy(sample, 1, Vector2(64, 0))
				relocate_proxy(sample, 2, Vector2.ZERO)
			"local_bound": relocate_proxy(sample, 0, Vector2(129, 0))
			"size":
				sample.geometry[2] = 0.5
				sample.states[4] = 0.5
			"point": sample.states[1] += 0.25
			"owner": sample.bodies[0].count = 8
			"duplicate_proxy": sample.states[17] = sample.states[0]
			"motion": sample.states[23] += 1.0
			"sample": sample.states[27] += 1.0
			"epoch": sample.epoch = 0
			"com_type": sample.bodies[0].local_com = [1.25,-0.75]
			"com_bound": sample.bodies[0].local_com = Vector2(129,0)
			"com_nonfinite": sample.bodies[0].local_com = Vector2(INF,0)
		var native: Object = world()
		var before: String = native.get_physical_state_hash()
		check(not admit(native, sample), treatment + ": malformed sample refuses")
		check(native.get_tick_index() == 0 and native.get_physical_state_hash() == before, treatment + ": cells unchanged")
		check(not native.has_failed(), treatment + ": refusal preserves usable World")

func run() -> void:
	for angle: float in [0.0, 0.7, PI * 0.5]:
		for com: Vector2 in [Vector2.ZERO, Vector2(1.25, -0.75), Vector2(-1.25, 0.75)]:
			for count: int in [1, 2]:
				for topology: int in [1, 2, 3]:
					var label := "angle%.3f/com%s/owners%d/proxies%d" % [angle, com, count, topology]
					var sample: Dictionary = sample_for(angle, com, count, topology)
					var native: Object = world()
					var accepted: bool = admit(native, sample)
					check(accepted, label + ": authored COM and geometry admitted")
					if accepted:
						var result: Dictionary = native.workbench_coupling_results()
						check(result.valid and result.rows.size() == count and result.active_proxies == count * topology,
							label + ": exact owner/proxy response accounting")
						var before: String = native.get_physical_state_hash()
						var changed: Dictionary = sample.duplicate(true)
						for index: int in range(0, changed.states.size(), 17): changed.states[index + 10] += 1
						relocate_proxy(changed, 0, Vector2(changed.geometry[0] + 0.125, changed.geometry[1]))
						check(not admit(native, changed), label + ": admitted geometry remains immutable")
						check(native.get_physical_state_hash() == before, label + ": refused mutation preserves cells")
						changed = sample.duplicate(true)
						for index: int in range(0, changed.states.size(), 17): changed.states[index + 10] += 1
						changed.bodies[0].local_com += Vector2(0.125,0)
						check(not admit(native,changed) and native.get_physical_state_hash() == before,
							label + ": local COM revision requires new native admission")
						for index: int in range(0, sample.states.size(), 17): sample.states[index + 10] += 1
						check(admit(native, sample), label + ": valid original topology recovers")
					check(native.get_tick_index() == 0 and not native.has_failed(), label + ": no hidden native integration")
					records.append({"case":label, "accepted":accepted})
	invalid_controls()
	var legacy: Dictionary = sample_for(0.7,Vector2.ZERO,1,3)
	legacy.bodies[0].erase("local_com")
	check(admit(world(),legacy), "legacy zero-COM omission remains admitted")
	print("RAPIER_NATIVE_GEOMETRY_ADMISSION ", JSON.stringify({"ok":failures.is_empty(),"checks":checks, "failures":failures, "records":records}))
	quit(0 if failures.is_empty() else 1)
