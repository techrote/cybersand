extends SceneTree

# Input fidelity only. Native behavior is checked by the actual Workbench
# comparator; this test independently checks the complete authored raster.
const Original = preload("res://scripts/workbench_water_original_fixture.gd")
const EXPECTED_MATERIAL_SHA := "d67d9d716671f9ebaf3b5eb354caba4df226434915fabc6d6f66da91add5e1da"

func _initialize() -> void:
	var failures: Array[String] = []
	var checks := 1
	var start := Original.read_start()
	if start.is_empty() or start.extent != Vector2i(1280,1024) or start.edits.size() != 1530:
		failures.append("Original source dimensions/stamp population differ")
	else:
		var cells := PackedByteArray()
		cells.resize(1280*1024)
		cells.fill(0)
		for stamp: Array in start.edits:
			for y: int in range(stamp[1],stamp[1]+stamp[3]):
				for x: int in range(stamp[0],stamp[0]+stamp[2]):
					cells[y*1280+x] = stamp[4]
		var hash := HashingContext.new()
		hash.start(HashingContext.HASH_SHA256)
		hash.update(cells)
		checks += 1
		if hash.finish().hex_encode() != EXPECTED_MATERIAL_SHA: failures.append("Original ordered material raster differs")
		checks += 1
		if cells.count(3)*255 != 29325255: failures.append("Original Water inventory differs")
	for error: String in failures: push_error(error)
	print("WATER_ORIGINAL_FIXTURE "+JSON.stringify({"checks":checks,"failures":failures,"source":Original.SOURCE,"source_sha256":Original.SHA256}))
	quit(0 if failures.is_empty() else 1)
