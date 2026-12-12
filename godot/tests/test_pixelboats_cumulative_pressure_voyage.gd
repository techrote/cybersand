extends "res://tests/test_pixelboats_pressure_voyage.gd"

# The original donor fixture remains unchanged, including its CYPS8 predicate.
# This explicitly named cumulative adaptation changes only that wire-identity
# assertion. Authoring, ballast, real towing, exact custody and the independent
# original reopener retain their original physical assertions and thresholds.
var cumulative_identity: Dictionary = {}

func check(ok: bool, label: String) -> bool:
	if label=="selected law owns its native format and capsule":
		var file := FileAccess.open(path,FileAccess.READ)
		if file==null: return super.check(false,"cumulative saved voyage file exists")
		var decoded := Voyage.decode(file.get_buffer(file.get_length()))
		file.close()
		var packet: Dictionary = decoded.get("packet",{})
		var capsule: Dictionary = packet.get("capsule",{})
		cumulative_identity={"original_donor_version_predicate":ok,
			"native_format":capsule.get("physical_format_version",-1),
			"native_hash_version":capsule.get("physical_hash_version",-1),
			"law":capsule.get("pressure_law","")}
		var valid: bool = bool(decoded.get("ok",false)) and capsule.get("schema",0)==2 \
			and capsule.get("physical_format_version",0)==4 and capsule.get("physical_hash_version",0)==4
		if valid and solver=="pressure_bulk":
			var wrong := packet.duplicate(true)
			wrong.capsule.physical_format_version=8
			wrong.capsule.physical_hash_version=8
			var refused := Voyage.decode(Voyage.encode(wrong))
			super.check(not bool(refused.get("ok",false)) and str(refused.get("error","")).contains("cannot be reinterpreted"),
				"donor B2 wire identity is explicitly refused without relabelling native bytes")
		return super.check(valid,"cumulative voyage preserves its actual CYPS4/hash4 identity")
	return super.check(ok,label)

func run() -> void:
	solver="pressure_bulk"
	var arguments := OS.get_cmdline_user_args()
	var index := arguments.find("--pressure-solver")
	if index>=0 and index+1<arguments.size(): solver=arguments[index+1]
	if not check(solver in ["pressure","pressure_bulk"],"explicit cumulative pressure law selected"):
		await finish(); return
	if not await make_host():
		await finish(); return
	if child_mode: await reopen()
	else: await author_and_save()
	await finish()

func finish() -> void:
	check(marine_completed,"complete independent marine witness reached its final boundary")
	var result: Dictionary={"suite":"pixelboats_cumulative_pressure_voyage","solver":solver,
		"passed":failures.is_empty(),"checks":checks,"failures":failures,
		"identity":cumulative_identity,"fresh_process":fresh_process,"child_mode":child_mode,
		"pid":OS.get_process_id(),"path":path,"native_sha256":native_sha256,
		"source_revision":source_revision,"completed":marine_completed,
		"comparison":comparison,"child":child_result,"elapsed_usec":Time.get_ticks_usec()-started,
		"phases":phases,"headless":DisplayServer.get_name()=="headless"}
	print("PIXELBOATS_CUMULATIVE_PRESSURE_VOYAGE_RESULT ",JSON.stringify(Catalog._json_value(result)))
	await release_host()
	quit(0 if failures.is_empty() else 1)
