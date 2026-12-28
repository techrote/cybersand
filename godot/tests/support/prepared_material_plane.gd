extends RefCounted

# The generator hashes compact source IDs. The prepared-World receipt hashes
# the complete row-major map after edits, including an independent finish byte.
# Build the expectation from the fixture, never from the receipt itself.
static func encode(values: Variant) -> PackedByteArray:
	assert(values is PackedByteArray or values is PackedInt32Array)
	var plane := PackedByteArray()
	plane.resize(values.size() * 3)
	for i: int in values.size():
		var paint: int = values[i]
		assert(paint >= 0 and paint <= 0xffffff)
		plane.encode_u16(i * 3, paint & 0xffff)
		plane[i * 3 + 2] = paint >> 16
	return plane
