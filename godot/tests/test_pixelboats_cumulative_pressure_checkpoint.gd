extends "res://tests/test_pixelboats_pressure_checkpoint.gd"

# Keep the original donor fixture unchanged. Reuse every original mechanical,
# custody, paused-byte and future-evolution assertion; qualify the explicitly
# different cumulative native format/hash contract in this named adaptation.
var _identity_source: Variant
var cumulative_identities: Array[Dictionary] = []

func prepare(world: Variant, setup: Dictionary) -> int:
	var token := super.prepare(world,setup)
	if token>0 and not setup.has("workbench_checkpoint"):
		_identity_source=world
	return token

func check(ok: bool, label: String) -> bool:
	if label=="explicit capsule and native pressure law versions":
		var capture: Dictionary = _identity_source.capture_pixelboats_checkpoint()
		var capsule: Dictionary = capture.get("capsule",{})
		var actual_format := int(_identity_source.get_physical_state_format_version())
		var actual_hash := int(_identity_source.get_physical_state_hash_version())
		cumulative_identities.append({"bulk":bulk,"original_donor_version_predicate":ok,
			"native_format":actual_format,"native_hash_version":actual_hash,
			"capsule_format":capsule.get("physical_format_version",-1),
			"capsule_hash_version":capsule.get("physical_hash_version",-1)})
		return super.check(capture.get("ok",false) and capsule.get("schema",0)==2 \
			and actual_format==4 and actual_hash==4 \
			and capsule.get("physical_format_version",-1)==actual_format \
			and capsule.get("physical_hash_version",-1)==actual_hash,
			"cumulative pressure capsule uses its actual separate native format/hash identities")
	return super.check(ok,label)

func run() -> void:
	if not check(ClassDB.class_exists(&"CyberNativeCellWorld"),"source-matched cumulative runtime available"):
		quit(1); return
	bridge=ClassDB.instantiate(&"CyberDemoBridge")
	checked=Contract.validate(Contract.parse(FileAccess.get_file_as_string(DAM)).definition)
	for law: bool in [false,true]:
		bulk=law
		pressure_case()
	print("PIXELBOATS_CUMULATIVE_PRESSURE_CHECKPOINT_RESULT ",JSON.stringify({
		"suite":"pixelboats_cumulative_pressure_checkpoint","checks":checks,
		"passed":failures.is_empty(),"failures":failures,"identities":cumulative_identities,
		"source_revision":OS.get_environment("CYBERSAND_SOURCE_REVISION")}))
	quit(0 if failures.is_empty() else 1)
