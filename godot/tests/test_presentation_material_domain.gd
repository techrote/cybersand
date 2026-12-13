extends SceneTree

# Value-only binding control. No World, render submission or GPU timing credit.
var checks := 0
var failures := 0

func _init() -> void:
	call_deferred("_run")

func _expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func _has(domain: PackedByteArray, id: int) -> bool:
	return domain.size() == 32 and (domain[id / 8] & (1 << (id % 8))) != 0

func _run() -> void:
	_expect(ClassDB.class_has_method("CyberNativeCellWorld", "presentation_material_domain"),
		"source-matched static presentation domain API required")
	if failures:
		quit(1)
		return
	for channels: int in [1, 2]:
		var source := PackedByteArray()
		for id: int in range(256):
			source.append(id)
			if channels == 2: source.append(255 - id)
		var domain: PackedByteArray = CyberNativeCellWorld.presentation_material_domain(source, Vector2i(16, 16), channels)
		_expect(domain.size() == 32 and domain.count(255) == 32, "all 256 byte IDs retained")
		var original: PackedByteArray = source.duplicate()
		domain.fill(0)
		_expect(source == original, "returned mask cannot mutate source bytes")
		domain = CyberNativeCellWorld.presentation_material_domain(source, Vector2i(16, 16), channels)
		source.fill(0)
		_expect(domain.count(255) == 32, "source mutation cannot mutate returned mask")
	var pixels := PackedByteArray([0, 22, 198, 4, 255, 197, 7, 166, 7, 149])
	var mask: PackedByteArray = CyberNativeCellWorld.presentation_material_domain(pixels, Vector2i(5, 1), 2)
	_expect(_has(mask, 0) and _has(mask, 198) and _has(mask, 255) and _has(mask, 7), "R8 identities include Empty and unknowns")
	_expect(not _has(mask, 22) and not _has(mask, 4) and not _has(mask, 197) and not _has(mask, 166) and not _has(mask, 149),
		"RG8 condition bytes do not become material IDs")
	for dimensions: Vector2i in [Vector2i.ZERO, Vector2i(-1, 5), Vector2i(5, -1), Vector2i(2147483647, 2147483647), Vector2i(2048, 2049)]:
		_expect(CyberNativeCellWorld.presentation_material_domain(pixels, dimensions, 2).is_empty(), "invalid or over-budget extent refused")
	for channels: int in [-1, 0, 3, 9223372036854775807]:
		_expect(CyberNativeCellWorld.presentation_material_domain(pixels, Vector2i(5, 1), channels).is_empty(), "invalid channel count refused")
	_expect(CyberNativeCellWorld.presentation_material_domain(pixels, Vector2i(4, 1), 2).is_empty(), "trailing bytes refused")
	_expect(CyberNativeCellWorld.presentation_material_domain(pixels, Vector2i(6, 1), 2).is_empty(), "truncated bytes refused")
	print("MATERIAL_DOMAIN_BINDING checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
