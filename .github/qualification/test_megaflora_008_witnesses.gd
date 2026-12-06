extends SceneTree

const Witnesses = preload("res://megaflora_008_witnesses.gd")
var failures: Array[String] = []
var checks := 0

func check(value: bool, label: String) -> void:
	checks += 1
	if not value: failures.append(label)

func _initialize() -> void:
	# Reproduce the actual mixed witness-array layout: the gallery scene is
	# followed by capture() rows, with 007's cut receipt on the final capture.
	var scene := {"scene":"retained-scene", "seed_edits":7, "world_generation":5}
	var cut := {"coordinate":[12,24], "before_material":167, "after_material":0, "undo_restored_material":true}
	var capture := {"region":[12,24,1,1], "ordinary_eraser_cut":cut,
		"authored_save_reopen":true, "exact_live_state_continuation_claimed":false}
	var rows: Array = [{"region":[0,0,1,1]}, scene, {"region":[0,0,32,32]}, capture]
	var index := Witnesses.bind_capture_receipt(rows, "retained-scene")
	check(index == 1, "capture rows do not displace the scene identity")
	# Additional census captures must not change which row receives evolution.
	rows.append({"region":[0,0,512,512]})
	rows[index]["post_reopen_evolution"] = {"first_tick":0,"last_tick":128,"world_generation":6}
	var exported: Array = rows.filter(func(row: Dictionary) -> bool: return row.has("scene"))
	var serialized: Array = JSON.parse_string(JSON.stringify(exported))
	check(serialized.size() == 1, "exactly the actual scene survives export filtering")
	# Godot's JSON reader returns numeric Variants as floats. Verify the actual
	# integer cell geometry and materials, rather than Variant storage types.
	var retained: Dictionary = serialized[0].ordinary_eraser_cut
	check(retained.coordinate.size() == 2 and int(retained.coordinate[0]) == 12 and int(retained.coordinate[1]) == 24
		and int(retained.before_material) == 167 and int(retained.after_material) == 0 and bool(retained.undo_restored_material),
		"actual cut geometry and Undo receipt survive JSON")
	check(bool(serialized[0].authored_save_reopen), "authored reopen survives JSON")
	check(int(serialized[0].post_reopen_evolution.last_tick) == 128, "later evolution remains on its original scene")
	check(not rows.back().has("post_reopen_evolution"), "capture row is not mislabelled as evolution")
	var duplicate: Array = [scene.duplicate(true),scene.duplicate(true),capture]
	check(Witnesses.bind_capture_receipt(duplicate, "retained-scene") == -1, "ambiguous repeated scene is refused")
	check(Witnesses.bind_capture_receipt([scene,{"region":[0,0,1,1]}], "retained-scene") == -1, "missing actual receipt is refused")
	check(Witnesses.bind_capture_receipt(rows, "absent-scene") == -1, "foreign scene is refused")
	print("MEGAFLORA_008_SERIALIZATION_RESULT ", JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures,"scope":"witness serialization only; no native or graphical admission"}))
	quit(0 if failures.is_empty() else 1)
