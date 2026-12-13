extends SceneTree

# Native continuation custody for the source-frozen material laboratory v3.
# The existing CYPS6 bridge owns serialization and restoration. No material-ID
# repainting, generated mature silhouettes or altered native law is used.
#
# Generate four actual tick-8192 states:
# MIG001_LIVING_STATE_OUTPUT=/tmp/living-states
# MIG001_SOURCE_REVISION=<actual-checkout> Godot --headless --path godot \
#   --script res://tests/preserve_material_gameplay_living.gd
#
# After extracting one retained ZIP, reopen its native bytes and compare the
# saved endpoint and 256 further ticks with its recorded uninterrupted witness:
# MIG001_LIVING_RESTORE_FILE=/path/to/extracted/state.cyps
# MIG001_LIVING_STATE_OUTPUT=/tmp/living-reopen Godot ... --script ...

const PROVIDER_PATH := "res://scripts/material_gameplay_living_scenes.gd"
const EXPECTED_PROVIDER_SHA256 := "91db5db4e035d04f52494c7f04850d5bf52030167e2eab006e59874fda9c6f8a"
const SIZE := Vector2i(1024, 512)
const SAVE_TICK := 8192
const CONTINUATION_TICKS := [8256, 8320, 8384, 8448]
const SCENES := ["mig001_living_ruin", "mig001_fungal_hollow"]
const COMPARED_FIELDS := ["completed_tick", "attempted_tick", "counts", "megaflora_cells",
	"water_state_a_sum", "material_planes_sha256", "native_state_hash", "physical_state_hash"]

var bridge: Variant
var provider: Variant
var policy := PackedInt32Array()
var output := ""
var receipt: Dictionary = {}
var runs: Array = []

func _initialize() -> void:
	run.call_deferred()

func write_json(path: String, value: Dictionary) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Cannot write continuation receipt: " + path)
		return false
	file.store_string(JSON.stringify(value, "\t"))
	return true

func save_receipt() -> void:
	receipt.runs = runs
	write_json(output.path_join("results.json"), receipt)

func digest(bytes: PackedByteArray) -> String:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	return hash.finish().hex_encode()

func fresh_world() -> Variant:
	var world: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
	if not world.diagnostic_reset({"workers":1, "extent":SIZE, "liquid_policy":policy, "wave_flow":true}):
		push_error("Fresh continuation receiver refused: " + str(world.get_last_tick_error()))
		return null
	world.set_simulation_window_enabled(true)
	world.set_simulation_window(Vector2i.ZERO, SIZE, 0, 0)
	return world

func census(world: Variant) -> Dictionary:
	var counts: Array = []
	counts.resize(198)
	counts.fill(0)
	var water := 0
	var planes := HashingContext.new()
	planes.start(HashingContext.HASH_SHA256)
	var status: Dictionary = {}
	for x: int in [0, 512]:
		status = world.diagnostic_snapshot(Vector2i(x, 0), Vector2i(512, 512))
		if not status.has("cells"):
			return {"error":"native snapshot unavailable", "detail":world.get_last_tick_error()}
		planes.update(status.cells)
		water += int(status.water_mass)
		for id: int in range(198):
			counts[id] = int(counts[id]) + int(status.counts[id])
	var nonzero: Dictionary = {}
	var living := 0
	for id: int in range(198):
		if counts[id] != 0:
			nonzero[str(id)] = counts[id]
		if id >= 167:
			living += int(counts[id])
	return {"completed_tick":int(status.completed_ticks), "attempted_tick":int(status.attempted_ticks),
		"failed":status.failed, "counts":nonzero, "megaflora_cells":living,
		"water_state_a_sum":water, "material_planes_sha256":planes.finish().hex_encode(),
		"native_state_hash":status.hash, "physical_state_hash":world.get_physical_state_hash(),
		"physical_hash_version":world.get_physical_state_hash_version(),
		"physical_format_version":world.get_physical_state_format_version()}

func compare(a: Dictionary, b: Dictionary) -> Dictionary:
	var differences: Array = []
	for field: String in COMPARED_FIELDS:
		if not a.has(field) or not b.has(field):
			differences.append(field)
		elif field == "counts":
			# JSON numbers reopen as floats. Dictionary equality is type-sensitive
			# for nested numeric values; scalar equality compares their exact
			# numeric values. Do not round or tolerate different cell counts.
			var equal_counts: bool = a.counts.size() == b.counts.size()
			for id: String in a.counts:
				if not b.counts.has(id) or a.counts[id] != b.counts[id]:
					equal_counts = false
			if not equal_counts:
				differences.append(field)
		elif a[field] != b[field]:
			differences.append(field)
	return {"equal":differences.is_empty(), "differing_fields":differences}

func advance(world: Variant, target: int) -> bool:
	while int(world.get_tick_index()) < target:
		if not world.simulation_tick():
			push_error("Native continuation tick refused: " + str(world.get_last_tick_error()))
			return false
	return int(world.get_tick_index()) == target

func preserve(id: String, intervention: bool) -> bool:
	var name := id + ("_intervention" if intervention else "_unassisted") + "_tick8192"
	var directory := output.path_join(name)
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		return false
	var row := {"id":name, "scenario_id":id, "intervention_enabled":intervention,
		"status":"running", "configuration":{"extent":[SIZE.x, SIZE.y], "workers":1,
			"wave_flow":true, "liquid_policy":Array(policy), "full_simulation_window":[0, 0, SIZE.x, SIZE.y]},
		"scenario_metadata":provider.metadata(id), "applied_interventions":[], "continuation":[]}
	runs.append(row)
	var world: Variant = fresh_world()
	if world == null:
		row.status = "construction_refused"
		save_receipt()
		return false
	var setup: Dictionary = provider.create(id, policy)
	for edit: Array in setup.edits:
		if not world.diagnostic_fill_rect(Vector2i(edit[0], edit[1]), Vector2i(edit[2], edit[3]), edit[4]):
			row.status = "installation_refused"
			row.error = world.get_last_tick_error()
			save_receipt()
			return false
	for target: int in [1024, 4096, 8192]:
		if not advance(world, target):
			row.status = "growth_execution_failed"
			row.actual = census(world)
			save_receipt()
			return false
		if intervention and target == 4096:
			for edit_definition: Dictionary in provider.interventions(id):
				var applied := true
				for edit: Array in edit_definition.edits:
					applied = bool(world.diagnostic_fill_rect(Vector2i(edit[0], edit[1]), Vector2i(edit[2], edit[3]), edit[4])) and applied
				row.applied_interventions.append({"actual_tick":world.get_tick_index(), "definition":edit_definition, "applied":applied})
				if not applied:
					row.status = "intervention_refused"
					save_receipt()
					return false
		print("MIG001_PRESERVE ", name, " tick=", world.get_tick_index())
	row.original_at_save = census(world)
	# Observe the genuine narrow-format refusal before selecting the supported
	# format. CYSD1 refuses Wave before it clears masks or changes native cells.
	var narrow: PackedByteArray = bridge.export_level(world)
	row.cysd1 = {"accepted":not narrow.is_empty(), "error":bridge.get_last_error(),
		"original_unchanged":compare(row.original_at_save, census(world)).equal}
	var bytes: PackedByteArray = bridge.export_physical_state(world)
	if bytes.is_empty():
		row.status = "cyps_export_refused"
		row.error = bridge.get_last_error()
		save_receipt()
		write_json(directory.path_join("custody.json"), {"execution":receipt, "state":row})
		return false
	row.native_payload_bytes = bytes.size()
	row.native_payload_sha256 = digest(bytes)
	row.native_magic = bytes.slice(0, 4).get_string_from_ascii()
	row.native_format_version = bytes.decode_u32(4)
	row.export_preserved_original = compare(row.original_at_save, census(world))
	var state_path := directory.path_join("state.cyps")
	var file := FileAccess.open(state_path, FileAccess.WRITE)
	if file == null:
		row.status = "file_write_failed"
		save_receipt()
		return false
	file.store_buffer(bytes)
	file.close()
	var retained := FileAccess.get_file_as_bytes(state_path)
	row.disk_payload_exact = retained == bytes
	var restored: Variant = fresh_world()
	if restored == null or not bridge.import_physical_state(restored, retained):
		row.status = "cyps_import_refused"
		row.error = bridge.get_last_error()
		save_receipt()
		write_json(directory.path_join("custody.json"), {"execution":receipt, "state":row})
		return false
	row.restored_at_save = census(restored)
	row.restore_comparison = compare(row.original_at_save, row.restored_at_save)
	row.restored_reserialized_exact = bridge.export_physical_state(restored) == retained
	var all_equal: bool = row.disk_payload_exact and row.restore_comparison.equal and row.restored_reserialized_exact and row.export_preserved_original.equal
	for target: int in CONTINUATION_TICKS:
		if not advance(world, target) or not advance(restored, target):
			row.status = "continuation_failed"
			save_receipt()
			return false
		var original_state := census(world)
		var restored_state := census(restored)
		var compared := compare(original_state, restored_state)
		var exact_bytes: bool = bridge.export_physical_state(world) == bridge.export_physical_state(restored)
		row.continuation.append({"completed_tick":target, "original":original_state,
			"restored":restored_state, "comparison":compared, "reserialized_bytes_equal":exact_bytes})
		all_equal = all_equal and compared.equal and exact_bytes
	row.status = "verified" if all_equal else "state_mismatch"
	var identity := receipt.duplicate(false)
	identity.erase("runs")
	write_json(directory.path_join("custody.json"), {"execution":identity, "state":row})
	save_receipt()
	print("MIG001_PRESERVED ", name, " status=", row.status, " bytes=", retained.size())
	return all_equal

func reopen(path: String) -> bool:
	var value: Variant = JSON.parse_string(FileAccess.get_file_as_string(path.get_base_dir().path_join("custody.json")))
	if not value is Dictionary or not value.has("state"):
		push_error("The extracted native state requires its custody.json beside it.")
		return false
	var custody: Dictionary = value.state
	var bytes := FileAccess.get_file_as_bytes(path)
	var row := {"id":custody.id, "mode":"reopen_extracted_native_asset", "state_path":path,
		"native_payload_sha256":digest(bytes), "status":"running", "continuation":[]}
	runs.append(row)
	if row.native_payload_sha256 != custody.native_payload_sha256:
		row.status = "payload_digest_mismatch"
		save_receipt()
		return false
	var restored: Variant = fresh_world()
	if restored == null or not bridge.import_physical_state(restored, bytes):
		row.status = "cyps_import_refused"
		row.error = bridge.get_last_error()
		save_receipt()
		return false
	row.restored_at_save = census(restored)
	row.restore_comparison = compare(custody.original_at_save, row.restored_at_save)
	row.restored_reserialized_exact = bridge.export_physical_state(restored) == bytes
	var all_equal: bool = row.restore_comparison.equal and row.restored_reserialized_exact
	for expected: Dictionary in custody.continuation:
		if not advance(restored, int(expected.completed_tick)):
			row.status = "continuation_failed"
			save_receipt()
			return false
		var actual := census(restored)
		var compared := compare(expected.original, actual)
		row.continuation.append({"completed_tick":expected.completed_tick, "actual":actual, "comparison":compared})
		all_equal = all_equal and compared.equal
	row.status = "verified" if all_equal else "state_mismatch"
	save_receipt()
	print("MIG001_REOPENED ", path, " status=", row.status)
	return all_equal

func run() -> void:
	output = OS.get_environment("MIG001_LIVING_STATE_OUTPUT")
	if output.is_empty():
		output = ProjectSettings.globalize_path("user://material-gameplay-living-states")
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		quit(2)
		return
	if not ClassDB.class_exists(&"CyberNativeCellWorld") or not ClassDB.class_exists(&"CyberDemoBridge"):
		push_error("The admitted native runtime is required; there is no replacement serializer.")
		quit(2)
		return
	bridge = ClassDB.instantiate(&"CyberDemoBridge")
	policy = bridge.default_liquid_policy()
	var path := OS.get_environment("MIG001_LIVING_PROVIDER")
	if path.is_empty():
		path = PROVIDER_PATH
	var native_path := "res://addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll" if OS.get_name() == "Windows" else "res://addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so"
	receipt = {"scope":"Actual native CYPS6 continuation assets and original-versus-restored execution; no application framebuffer claim.",
		"source_revision_label":OS.get_environment("MIG001_SOURCE_REVISION"),
		"provider_path":path, "provider_sha256":FileAccess.get_sha256(path),
		"preserver_path":get_script().resource_path, "preserver_sha256":FileAccess.get_sha256(get_script().resource_path),
		"native_library_path":native_path, "native_sha256":FileAccess.get_sha256(native_path),
		"godot":Engine.get_version_info(), "platform":OS.get_name(), "runs":runs}
	var restore_file := OS.get_environment("MIG001_LIVING_RESTORE_FILE")
	if not restore_file.is_empty():
		quit(0 if reopen(restore_file) else 1)
		return
	if receipt.provider_sha256 != EXPECTED_PROVIDER_SHA256:
		push_error("State generation requires the frozen laboratory-v3 provider.")
		quit(2)
		return
	provider = load(path)
	var okay := true
	for id: String in SCENES:
		for intervention: bool in [false, true]:
			okay = preserve(id, intervention) and okay
	quit(0 if okay else 1)
