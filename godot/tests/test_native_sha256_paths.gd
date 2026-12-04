extends SceneTree

# Qualifies the native SHA-256 compression this runtime actually executes
# against its portable compression and Godot's independent implementation.

var assertions: int = 0
var failures: int = 0

func _initialize() -> void:
	run.call_deferred()

func expect(value: bool, message: String) -> void:
	assertions += 1
	if not value:
		failures += 1
		push_error("NATIVE_SHA256_PATHS: " + message)

func godot_sha256(bytes: PackedByteArray) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	if not bytes.is_empty(): context.update(bytes)
	return context.finish().hex_encode()

func run() -> void:
	var compression: String = CyberDemoBridge.get_sha256_compression()
	expect(compression in ["x86_sha_extensions","portable"],"runtime reports a known SHA-256 compression")
	var random := RandomNumberGenerator.new()
	random.seed = 20261129
	var lengths: Array[int] = [0,1,55,56,63,64,65,127,128,1000,65536,65537]
	for _trial: int in range(24): lengths.append(random.randi_range(0,300000))
	lengths.append(4 * 1024 * 1024 + 13)
	for length: int in lengths:
		var bytes := PackedByteArray()
		bytes.resize(length)
		for index: int in range(0,length,4):
			var word: int = random.randi()
			for offset: int in range(mini(4,length-index)):
				bytes[index+offset] = (word >> (8*offset)) & 0xff
		var independent: String = godot_sha256(bytes)
		expect(CyberDemoBridge.sha256_hex(bytes,false) == independent,"runtime SHA-256 matches Godot for %d bytes" % length)
		expect(CyberDemoBridge.sha256_hex(bytes,true) == independent,"portable SHA-256 matches Godot for %d bytes" % length)
	print("NATIVE_SHA256_PATHS: compression=%s qualification=%s lengths=%d" % [compression,
		"accelerated_and_portable" if compression == "x86_sha_extensions" else "portable_fallback_only",lengths.size()])
	print("NATIVE_SHA256_PATHS: %d assertions; %d failures" % [assertions,failures])
	quit(1 if failures > 0 else 0)
