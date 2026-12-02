extends SceneTree

# Actual FileAccess/PNG retention only, not a graphical application witness.
const Fixture = preload("res://tests/support/object_shard_m4_workbench_fixture.gd")
var checks: int = 0
var failures: Array[String] = []

func _check(value: bool, label: String) -> void:
	checks += 1
	if not value: failures.append(label)
	print("ARTIFACT_CONTROL ","PASS " if value else "FAIL ",label)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var directory: String = OS.get_environment("CYBERSAND_TEST_ARTIFACT_DIR")
	var negative: String = OS.get_environment("CYBERSAND_ARTIFACT_NEGATIVE_DIR")
	if directory.is_empty() or negative.is_empty():
		quit(2)
		return
	var first: RefCounted = Fixture.new(self)
	var second: RefCounted = Fixture.new(self)
	var third: RefCounted = Fixture.new(self)
	var one := PackedByteArray([1,2,3])
	var two := PackedByteArray([4,5,6])
	var three := PackedByteArray([7,8,9])
	var receipts: Array[Dictionary] = []
	receipts.append(first._retain_inventory_bytes("stored-materials.bin",one))
	receipts.append(second._retain_inventory_bytes("stored-materials.bin",two))
	receipts.append(third._retain_inventory_bytes("stored-materials.bin",three))
	_check(receipts[0].get("retained",false) and receipts[1].get("retained",false)
		and receipts[2].get("retained",false),"three real Fixture instances retain their own bytes")
	_check(receipts[0].path!=receipts[1].path and receipts[0].path!=receipts[2].path
		and receipts[1].path!=receipts[2].path,"fresh fixture instances cannot share a retained path")
	for index: int in range(3):
		var wanted: PackedByteArray = [one,two,three][index]
		_check(FileAccess.get_file_as_bytes(receipts[index].path)==wanted
			and FileAccess.get_sha256(receipts[index].path)==receipts[index].sha256,
			"later specimens preserve original retained witness %d"%index)
	var image: Image = Image.create(2,2,false,Image.FORMAT_RGBA8)
	image.fill(Color(0.2,0.4,0.6,1.0))
	var png: PackedByteArray = image.save_png_to_buffer()
	receipts.append(first._retain_inventory_bytes("capture-control.png",png))
	_check(receipts.back().get("retained",false) and receipts.back().bytes==png.size()
		and FileAccess.get_file_as_bytes(receipts.back().path)==png,
		"encoded PNG uses the same strict retained byte identity")
	var serial: int = int(str(receipts.back().path).get_file().get_slice("-",1))+1
	OS.set_environment("CYBERSAND_TEST_ARTIFACT_DIR",negative)
	DirAccess.make_dir_recursive_absolute(negative)
	var preserved := PackedByteArray([31,41,59])
	var collision: String = negative.path_join("inventory-%03d-collision.bin"%serial)
	var file := FileAccess.open(collision,FileAccess.WRITE)
	file.store_buffer(preserved)
	file.close()
	# Also reserve the observed predecessor's fixture-local zero index, so
	# its write is challenged against a real existing file on the same replay.
	var prior_collision: String = negative.path_join("inventory-000-collision.bin")
	file = FileAccess.open(prior_collision,FileAccess.WRITE)
	file.store_buffer(preserved)
	file.close()
	var refused: Dictionary = first._retain_inventory_bytes("collision.bin",PackedByteArray([0]))
	_check(not refused.get("retained",false) and refused.get("reason")=="existing artifact preserved"
		and FileAccess.get_file_as_bytes(collision)==preserved
		and FileAccess.get_file_as_bytes(prior_collision)==preserved,
		"preexisting witness is refused and preserved byte-exact")
	var blocked: String = negative.path_join("inventory-%03d-directory.bin"%(serial+1))
	DirAccess.make_dir_absolute(blocked)
	DirAccess.make_dir_absolute(negative.path_join("inventory-000-directory.bin"))
	var refused_directory: Dictionary = second._retain_inventory_bytes("directory.bin",PackedByteArray([0]))
	_check(not refused_directory.get("retained",false) and DirAccess.dir_exists_absolute(blocked),
		"preexisting directory is refused without replacement")
	_check(first.failures.size()==1 and second.failures.size()==1 and third.failures.is_empty(),
		"exactly two deliberate refusal failures reach the real fixture")
	OS.set_environment("CYBERSAND_TEST_ARTIFACT_DIR",directory)
	print(JSON.stringify({"schema":"objectshard-artifact-writer-control-v1","checks":checks,
		"failures":failures,"receipts":receipts,"expected_refusal_failures":2,
		"refused":refused,"refused_directory":refused_directory,
		"scope":"actual Godot byte writer with separate Fixtures and no-overwrite controls; synthetic PNG encoding, no graphical application qualification"}))
	quit(0 if failures.is_empty() else 1)
