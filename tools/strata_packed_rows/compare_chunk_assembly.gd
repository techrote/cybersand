extends SceneTree

# Same-process phase comparison. This measures detached byte assembly only.
# Run with the repository's pinned engine and --path godot --script followed
# by this file's absolute path. Native generation, rendering and gameplay are
# outside the timed interval.
const Districts = preload("res://scripts/depth/strata_native_districts.gd")
const PAIRS := 32

# Preserved scalar loop from main 521cf16d94e16e49811fd4707556b96fcc642c36.
static func _reference(chunks: Array[PackedByteArray], side: int) -> PackedByteArray:
	var cells := PackedByteArray()
	cells.resize(side*side)
	var count: int = side/128
	for cy: int in count:
		for cx: int in count:
			var chunk: PackedByteArray = chunks[cy*count+cx]
			for yy: int in 128:
				for xx: int in 128: cells[(cy*128+yy)*side+cx*128+xx] = chunk[yy*128+xx]
	return cells

static func _median(values: Array[float]) -> float:
	var ordered := values.duplicate()
	ordered.sort()
	var middle: int = ordered.size()/2
	return (ordered[middle-1]+ordered[middle])*0.5

func _initialize() -> void:
	var cases: Array = []
	var failures: Array[String] = []
	var comparisons := 0
	for side: int in [128,256,384,512]:
		var count: int = side/128
		var chunks: Array[PackedByteArray] = []
		for index: int in count*count:
			var chunk := PackedByteArray()
			chunk.resize(16384)
			for byte: int in 16384: chunk[byte] = (index*97+byte*11+byte/128)%256
			chunks.append(chunk)
		var expected := _reference(chunks,side)
		for warmup: int in 4:
			_reference(chunks,side)
			Districts._stitch_chunks(chunks,side)
		var scalar_us: Array[float] = []
		var packed_us: Array[float] = []
		var ratios: Array[float] = []
		for pair: int in PAIRS:
			var elapsed := [0.0,0.0]
			var order: Array[int] = [0,1]
			if pair%2!=0: order.reverse()
			for mode: int in order:
				var started := Time.get_ticks_usec()
				var actual := _reference(chunks,side) if mode==0 else Districts._stitch_chunks(chunks,side)
				elapsed[mode] = float(Time.get_ticks_usec()-started)
				comparisons += 1
				if actual != expected: failures.append("byte mismatch "+str([side,pair,mode]))
			scalar_us.append(elapsed[0])
			packed_us.append(elapsed[1])
			ratios.append(elapsed[0]/maxf(1.0,elapsed[1]))
		var digest := HashingContext.new()
		digest.start(HashingContext.HASH_SHA256)
		digest.update(expected)
		cases.append({"side":side,"bytes":side*side,"pairs":PAIRS,
			"scalar_us":scalar_us,"packed_us":packed_us,
			"scalar_median_us":_median(scalar_us),"packed_median_us":_median(packed_us),
			"median_paired_speedup":_median(ratios),"output_sha256":digest.finish().hex_encode()})
	print("STRATA_CHUNK_ASSEMBLY_COMPARISON ",JSON.stringify({"schema":1,
		"scope":"same-process detached byte assembly; not native generation, rendering or gameplay",
		"engine":Engine.get_version_info(),"comparisons":comparisons,"failures":failures,"cases":cases}))
	quit(0 if failures.is_empty() else 1)
