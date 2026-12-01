
# Post-observation diagnostic only. No server call or world mutation occurs here.
func forensic_bits_bundle(value: Variant) -> Dictionary:
	var fields: Array = []
	forensic_collect_bits(value, "$", fields)
	var constants: Array = []
	for word: int in [0x443bd54a, 0x45008e91, 0x450ad569, 0x451a2555, 0x45297541, 0x4537bfd9, 0x456e8519, 0x00000000, 0x80000000]:
		var encoded := PackedByteArray()
		encoded.resize(4)
		encoded.encode_u32(0, word)
		var number: float = encoded.decode_float(0)
		var row := forensic_number_bits(number)
		row["input_u32"] = word
		row["default_json"] = JSON.stringify(number)
		row["full_precision_json"] = JSON.stringify(number, "", true, true)
		constants.append(row)
	return {"schema": "godot-numeric-bit-export/v1", "fields": fields,
		"known_f32_constants": constants, "precision_double": OS.has_feature("double"),
		"byte_order": "little-endian PackedByteArray encode_float/encode_double"}

func forensic_number_bits(number: float) -> Dictionary:
	var binary32 := PackedByteArray()
	binary32.resize(4)
	binary32.encode_float(0, number)
	var binary64 := PackedByteArray()
	binary64.resize(8)
	binary64.encode_double(0, number)
	return {"f32_le_hex": binary32.hex_encode(), "f64_le_hex": binary64.hex_encode()}

func forensic_collect_bits(value: Variant, path: String, output: Array) -> void:
	match typeof(value):
		TYPE_FLOAT:
			var row := forensic_number_bits(float(value))
			row["path"] = path
			output.append(row)
		TYPE_DICTIONARY:
			var keys: Array = value.keys()
			keys.sort()
			for key: Variant in keys:
				if path == "$" and str(key) in ["godot", "thread_environment", "thread_name_counts"]:
					continue
				forensic_collect_bits(value[key], path + "." + str(key), output)
		TYPE_ARRAY:
			for index: int in range(value.size()):
				forensic_collect_bits(value[index], path + "[" + str(index) + "]", output)
