extends RefCounted

# The generator hashes compact source IDs. The prepared-World receipt hashes
# the complete row-major map after edits, including an independent finish byte.
# Build the expectation from the fixture, never from the receipt itself.
const STRIDE := 3


static func write(plane: PackedByteArray, index: int, paint: int) -> void:
	assert(paint >= 0 and paint <= 0xffffff)
	plane.encode_u16(index * STRIDE, paint & 0xffff)
	plane[index * STRIDE + 2] = paint >> 16


static func encode(values: Variant) -> PackedByteArray:
	assert(values is PackedByteArray or values is PackedInt32Array)
	var plane := PackedByteArray()
	plane.resize(values.size() * STRIDE)
	for i: int in values.size():
		write(plane, i, values[i])
	return plane
