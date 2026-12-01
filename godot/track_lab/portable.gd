extends RefCounted

static func value(input: Variant) -> Variant:
	if input is Vector2: return [input.x,input.y]
	if input is Transform2D: return {"origin":value(input.origin),"rotation":input.get_rotation()}
	if input is Dictionary:
		var result: Dictionary = {}
		for key: Variant in input: result[str(key)] = value(input[key])
		return result
	if input is Array or input is PackedVector2Array or input is PackedFloat32Array or input is PackedFloat64Array:
		var result: Array = []
		for entry: Variant in input: result.append(value(entry))
		return result
	if input is float and not is_finite(input): return null
	return input

static func write_json(path: String, input: Variant) -> Error:
	var file: FileAccess = FileAccess.open(path,FileAccess.WRITE)
	if file == null: return FileAccess.get_open_error()
	file.store_string(JSON.stringify(value(input),"\t")+"\n")
	file.close()
	return OK
