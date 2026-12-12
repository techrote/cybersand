extends SceneTree
## CPU-only comparison of the original byte loop and native row operations.
## Input construction, verification and output serialization are outside timing.

func _init() -> void: call_deferred("run")

func literal(source: PackedByteArray, offset: int, stride: int, row_bytes: int, height: int) -> PackedByteArray:
	var destination := PackedByteArray()
	destination.resize(row_bytes * height)
	for row: int in range(height):
		var from := offset + row * stride
		var to := row * row_bytes
		for byte: int in range(row_bytes): destination[to + byte] = source[from + byte]
	return destination

func bulk(source: PackedByteArray, offset: int, stride: int, row_bytes: int, height: int) -> PackedByteArray:
	var destination := PackedByteArray()
	for row: int in range(height):
		var from := offset + row * stride
		destination.append_array(source.slice(from, from + row_bytes))
	return destination

func run() -> void:
	var results: Array = []
	var failures := 0
	for dimensions: Vector2i in [Vector2i(1,4096),Vector2i(2,4096),Vector2i(4,4096),
		Vector2i(8,1024),Vector2i(16,1024),Vector2i(32,128),Vector2i(64,128),
		Vector2i(170,128),Vector2i(256,128),Vector2i(1024,128),Vector2i(4096,128)]:
		var row_bytes := dimensions.x
		var height := dimensions.y
		var stride := row_bytes + 7
		var offset := 13
		var source := PackedByteArray()
		source.resize(offset + stride * height + 5)
		for byte: int in range(source.size()): source[byte] = (byte * 29 + 17) % 256
		# Independent oracle: native Image region extraction in single-byte format.
		var source_image := Image.create_from_data(stride,height,false,Image.FORMAT_R8,
			source.slice(offset,offset + stride * height))
		var expected := source_image.get_region(Rect2i(0,0,row_bytes,height)).get_data()
		var original := source.duplicate()
		for method: String in ["literal","bulk"]:
			if call(method,source,offset,stride,row_bytes,height) != expected: failures += 1
			# Last-row trailing padding is not part of the required payload.
			var minimal := source.slice(0, offset + (height - 1) * stride + row_bytes)
			if call(method,minimal,offset,stride,row_bytes,height) != expected: failures += 1
		for warmup: int in range(4):
			literal(source,offset,stride,row_bytes,height)
			bulk(source,offset,stride,row_bytes,height)
		var rows: Array = []
		for repetition: int in range(24):
			var methods := ["literal","bulk"] if repetition % 2 == 0 else ["bulk","literal"]
			for method: String in methods:
				var began := Time.get_ticks_usec()
				var destination: PackedByteArray = call(method,source,offset,stride,row_bytes,height)
				var elapsed := Time.get_ticks_usec() - began
				if destination != expected: failures += 1
				rows.append({"method":method,"repetition":repetition,"usec":elapsed})
		if source != original: failures += 1
		results.append({"row_bytes":row_bytes,"height":height,"stride":stride,"offset":offset,
			"output_bytes":expected.size(),"rows":rows})
		print("PADDED_COPY_CASE ",JSON.stringify({"row_bytes":row_bytes,"height":height,"failures":failures}))
	var output := OS.get_environment("CYBERSAND_007_PADDED_OUTPUT")
	var file := FileAccess.open(output,FileAccess.WRITE)
	if file == null: quit(2);return
	file.store_string(JSON.stringify({"schema":"cybersand.007.padded-copy.v1","engine":Engine.get_version_info(),
		"probe_sha256":FileAccess.get_sha256(get_script().resource_path),"failures":failures,
		"physical_gpu":false,"scope":"CPU-only detached PackedByteArray compaction; no game/render/native simulation","cases":results},"  ")+"\n")
	file.close()
	quit(1 if failures else 0)
