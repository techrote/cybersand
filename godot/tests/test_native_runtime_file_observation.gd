extends SceneTree

# WB800-06B: the fresh runtime-file observation streams the API-reported library
# bytes through the native SHA-256. It must equal Godot's own independent
# FileAccess.get_sha256 and file length, keep its schema, and refuse every
# input it cannot read completely. Also reports isolated throughput against
# the previous FileAccess.get_sha256 observation (diagnostic only).

const SCHEMA_KEYS: Array[String] = ["schema_version","observation_source","api_reported_library_path",
	"mapped_module_binding","status","current_file_sha256","current_file_size","detail"]
const EMPTY_SHA256: String = "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
const FIXTURE_DIR: String = "user://wb800_06b_runtime_observation"

var assertions: int = 0
var failures: int = 0

func _initialize() -> void:
	run.call_deferred()

func expect(value: bool, message: String) -> void:
	assertions += 1
	if not value:
		failures += 1
		push_error("NATIVE_RUNTIME_FILE_OBSERVATION: " + message)

func write_fixture(name: String, length: int, random: RandomNumberGenerator) -> String:
	var path := FIXTURE_DIR.path_join(name)
	var bytes := PackedByteArray()
	bytes.resize(length)
	for index: int in range(length):
		bytes[index] = random.randi() & 0xff
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()
	return ProjectSettings.globalize_path(path)

func godot_sha256_of_file(path: String) -> String:
	# Independent reference: Godot HashingContext over FileAccess.get_file_as_bytes.
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	var bytes := FileAccess.get_file_as_bytes(path)
	if not bytes.is_empty(): context.update(bytes)
	return context.finish().hex_encode()

func median_usec(callable: Callable, repeats: int) -> int:
	var samples: Array[int] = []
	for _i: int in range(repeats):
		var started := Time.get_ticks_usec()
		callable.call()
		samples.append(Time.get_ticks_usec() - started)
	samples.sort()
	return samples[samples.size() / 2]

func run() -> void:
	var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
	expect(bridge != null and bridge.has_method(&"loaded_native_runtime_values"),"runtime provides the path observation")
	# 1. The actual loaded runtime library.
	var observed: Dictionary = bridge.loaded_native_runtime_values()
	var keys: Array[String] = []
	for key: Variant in observed: keys.append(str(key))
	keys.sort()
	var expected_keys := SCHEMA_KEYS.duplicate()
	expected_keys.sort()
	expect(keys == expected_keys,"observation schema keys are unchanged: %s" % [keys])
	var path: String = str(observed.get("api_reported_library_path",""))
	expect(observed.get("status") == "path_file_observed" and observed.get("schema_version") == 1
		and observed.get("observation_source") == "godot_library_path_current_file_v1"
		and observed.get("mapped_module_binding") == "unverified","actual runtime is observed with the same qualifications")
	var godot_digest := FileAccess.get_sha256(path)
	var length := FileAccess.open(path,FileAccess.READ).get_length()
	expect(godot_digest.length() == 64 and observed.get("current_file_sha256") == godot_digest,
		"runtime digest equals Godot FileAccess.get_sha256 of the reported path")
	expect(observed.get("current_file_sha256") == godot_sha256_of_file(path),"runtime digest equals Godot HashingContext")
	expect(observed.get("current_file_size") is int and int(observed.get("current_file_size")) == length,
		"observed size equals the current file length")
	var digest := str(observed.get("current_file_sha256",""))
	expect(digest == digest.to_lower() and digest.is_valid_hex_number(),"digest is lowercase hexadecimal")
	for portable: bool in [false,true]:
		for chunk: int in [1 << 20, 4096, 65536 + 7]:
			var direct: Dictionary = CyberDemoBridge.observe_file_sha256(path,chunk,portable)
			expect(direct.status == "observed" and direct.sha256 == godot_digest and direct.size == length,
				"runtime library chunk %d portable=%s equals Godot" % [chunk,portable])
	# A second observation re-reads the file (no cached value is required for equality).
	expect(bridge.loaded_native_runtime_values() == observed,"repeated fresh observation is stable for unchanged bytes")
	# 2. Fixture files across empty, block and chunk boundaries.
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FIXTURE_DIR))
	var random := RandomNumberGenerator.new()
	random.seed = 2026113006
	var lengths: Array[int] = [0,1,55,56,63,64,65,127,128,4095,4096,4097,65535,65536,65537,
		(1 << 20) - 1,1 << 20,(1 << 20) + 1,3 * (1 << 20) + 7]
	var chunks: Array[int] = [1,7,64,4096,1 << 20]
	for length_index: int in range(lengths.size()):
		var size: int = lengths[length_index]
		var fixture := write_fixture("fixture_%d.bin" % length_index,size,random)
		var reference := FileAccess.get_sha256(fixture)
		if size == 0:
			expect(godot_sha256_of_file(fixture) == EMPTY_SHA256,"Godot reference for the empty file is the SHA-256 of no bytes")
			if reference.is_empty(): reference = EMPTY_SHA256
		expect(reference == godot_sha256_of_file(fixture),"Godot references agree for %d bytes" % size)
		for chunk: int in chunks:
			if chunk < 64 and size > 70000: continue # bounded test time; small chunks are covered on smaller files
			for portable: bool in [false,true]:
				var result: Dictionary = CyberDemoBridge.observe_file_sha256(fixture,chunk,portable)
				expect(result.status == "observed" and result.sha256 == reference and result.size == size,
					"%d bytes, chunk %d, portable=%s equals Godot" % [size,chunk,portable])
		# The same fixture changed on disk is observed freshly.
		if size == 4097:
			var file := FileAccess.open(fixture,FileAccess.READ_WRITE)
			file.seek(4000)
			file.store_8(file.get_8() ^ 0xff)
			file.close()
			var changed: Dictionary = CyberDemoBridge.observe_file_sha256(fixture,4096,false)
			expect(changed.status == "observed" and changed.sha256 == FileAccess.get_sha256(fixture)
				and changed.sha256 != reference,"a changed file is observed freshly, never from a cached digest")
	# 3. Unavailable and invalid inputs return no digest or size.
	var refusals: Array = [
		["", 4096, "unavailable"],
		[ProjectSettings.globalize_path(FIXTURE_DIR.path_join("missing.bin")), 4096, "unavailable"],
		[ProjectSettings.globalize_path(FIXTURE_DIR), 4096, "unavailable|open_failed"],
		[path, 0, "invalid_request"],
		[path, -1, "invalid_request"],
		[path, (1 << 26) + 1, "invalid_request"],
	]
	for refusal: Array in refusals:
		var result: Dictionary = CyberDemoBridge.observe_file_sha256(str(refusal[0]),int(refusal[1]),false)
		expect(str(result.status) in str(refusal[2]).split("|") and result.sha256 == null and result.size == null,
			"refusal %s/%d is %s without digest or size" % [refusal[0],refusal[1],refusal[2]])
	# Incomplete reads and on-disk growth during a read are not deterministically
	# producible from a single-threaded script; their refusal paths are reviewed in source.
	# 4. Isolated throughput on the actual runtime library (diagnostic only).
	var previous := median_usec(func() -> void: FileAccess.get_sha256(path),9)
	var current := median_usec(func() -> void: bridge.loaded_native_runtime_values(),9)
	var portable_only := median_usec(func() -> void: CyberDemoBridge.observe_file_sha256(path,1 << 20,true),9)
	print("NATIVE_RUNTIME_FILE_OBSERVATION_THROUGHPUT bytes=%d godot_get_sha256_usec=%d loaded_native_runtime_values_usec=%d portable_stream_usec=%d compression=%s"
		% [length,previous,current,portable_only,CyberDemoBridge.get_sha256_compression()])
	for index: int in range(lengths.size()):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(FIXTURE_DIR.path_join("fixture_%d.bin" % index)))
	print("NATIVE_RUNTIME_FILE_OBSERVATION: %d assertions; %d failures" % [assertions,failures])
	quit(1 if failures > 0 else 0)
