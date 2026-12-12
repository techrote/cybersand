extends SceneTree

# Diagnostic observer: exact genuine-native metadata, no replacement packets.
var records: Array[Dictionary] = []
var failures := 0

func _init() -> void:
	_run.call_deferred()

func _record(world: Object, extent: Vector2i, label: String) -> void:
	var packet: Dictionary = world.take_render_snapshot(false)
	var rectangles: PackedInt32Array = packet.get("rectangles", PackedInt32Array())
	var cells: PackedByteArray = packet.get("cells", PackedByteArray())
	var patches: Array[Dictionary] = []
	var padded := 0
	for index in range(0, rectangles.size(), 6):
		var width: int = rectangles[index + 2]
		var height: int = rectangles[index + 3]
		var offset: int = rectangles[index + 4]
		var stride: int = rectangles[index + 5]
		if stride != width * 2:
			padded += 1
		patches.append({"x": rectangles[index], "y": rectangles[index + 1],
			"width": width, "height": height, "offset": offset,
			"stride": stride, "row_bytes": width * 2,
			"required_end": offset + (height - 1) * stride + width * 2})
	records.append({"extent": [extent.x, extent.y], "label": label,
		"full_refresh": packet.get("full_refresh", false),
		"serial": packet.get("serial", -1), "status": packet.get("status", -1),
		"patch_count": patches.size(), "padded_patch_count": padded,
		"payload_bytes": cells.size(), "payload_sha256": cells.hex_encode().sha256_text(),
		"patches": patches, "physical_hash": world.get_physical_state_hash()})

func _run() -> void:
	for extent: Vector2i in [Vector2i(317, 259), Vector2i(513, 259), Vector2i(575, 259), Vector2i(640, 384)]:
		var world: Object = ClassDB.instantiate("CyberNativeCellWorld")
		if not world.diagnostic_reset({"extent": extent, "workbench": true,
				"workers": 1, "telemetry": false}):
			failures += 1
			continue
		_record(world, extent, "initial_full")
		if not world.diagnostic_fill_rect(Vector2i(extent.x - 65, 40), Vector2i(65, 160), 2, 0):
			failures += 1
		_record(world, extent, "right_edge_authoring")
		for tick in 8:
			world.simulation_tick()
			_record(world, extent, "active_water_tick_%d" % (tick + 1))
		world = null
	var report := {"schema": "CYBERSAND-007-NATIVE-PATCH-SHAPES-V1", "godot": Engine.get_version_info(),
		"native_sha256": FileAccess.get_sha256("res://addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so"),
		"probe_sha256": FileAccess.get_sha256("res://tests/probe_native_patch_shapes_007.gd"),
		"native_compiled_source": "5feaf97c9bde0525b360bbb3f25a978d75aaddc6",
		"scope": "Diagnostic Workbench native packets; no frame-time or representative-incidence claim.",
		"failures": failures, "records": records}
	var path := OS.get_environment("CYBERSAND_007_PATCH_SHAPES_OUTPUT")
	var output := FileAccess.open(path, FileAccess.WRITE)
	if output == null:
		failures += 1
	else:
		output.store_string(JSON.stringify(report, "\t"))
		output.close()
	print("NATIVE_PATCH_SHAPES: records=%d failures=%d" % [records.size(), failures])
	quit(failures)
