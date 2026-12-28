extends SceneTree
const Canvas = preload("res://scripts/pixelboats_canvas.gd")
const Limits = preload("res://scripts/workbench_canvas_limits.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Contract = preload("res://scripts/microscenario_contract.gd")
var failures: Array[String] = []
var assertions := 0

func check(value: bool, reason: String) -> void:
	assertions += 1
	if not value: failures.append(reason)

func _initialize() -> void:
	var presets: Array[Dictionary] = Canvas.presets()
	check(presets.size() == 7,"seven required presets")
	for row: Dictionary in presets:
		check(Limits.valid(row.extent),"preset admission "+str(row.id))
		check(Canvas.extent(row.id) == row.extent,"extent lookup "+str(row.id))
		check(Canvas.id_for(row.extent) == row.id,"identity "+str(row.id))
		check(Limits.label(row.extent) == row.label,"height by width "+str(row.id))
		check(Contract.validate(workbench_definition(row.extent)).get("ok",false),
			"prepared scenario admission "+str(row.id)+" / "+str(Contract.validate(workbench_definition(row.extent))))
	check(Contract.validate(workbench_definition(Vector2i(256,256))).get("ok",false),
		"historical 256 native fixture remains admitted")
	check(not Contract.validate(workbench_definition(Vector2i(8192,1088))).get("ok",false),
		"scenario area overflow refused")
	check(Canvas.extent(Canvas.PRINCIPAL) == Vector2i(8192,1024),"principal world dimensions")
	var info := Canvas.describe(Vector2i(8192,1024))
	check(info.cell_count == 8388608,"principal cellular positions")
	check(info.rgba8_bytes == 33554432,"RGBA8 requires 32 MiB")
	check(info.material_plane_bytes == 25165824,"LE16 IDs and finish bytes require 24 MiB")
	for extent: Vector2i in [Vector2i.ZERO,Vector2i(511,512),Vector2i(513,512),Vector2i(8256,512),Vector2i(8192,1088),Vector2i(4096,4096)]:
		check(not Limits.valid(extent),"out-of-contract extent refused")
	check(Limits.valid(Vector2i(1024,8192)),"custom orientation admitted")
	check(Canvas.id_for(Vector2i(1024,8192)) == "custom","custom identity")
	presets[0].label = "mutated"
	check(Canvas.presets()[0].label == "512 × 512","catalogue copies cannot mutate defaults")
	check(not Limits.error(Vector2i(8192,1088)).is_empty(),"area refusal explained")
	check(Limits.error(Vector2i(8192,1024)).is_empty(),"principal admission has no error")
	if failures.is_empty():
		print("PIXELBOATS_CANVAS PASS assertions=",assertions)
	else:
		for failure: String in failures: push_error(failure)
	quit(0 if failures.is_empty() else 1)

func workbench_definition(extent: Vector2i) -> Dictionary:
	var definition:=Contract.base(Contract.WORKBENCH_ID)
	definition.schema_version=2
	definition["extent"]=[extent.x,extent.y]
	definition["presentation"]={"title":"Canvas contract","instructions":"Finite authoring canvas",
		"duration_ticks":600,"baseline":"workbench","profile":"canvas contract",
		"regions":[{"id":"far_corner","label":"Far corner","region":[extent.x-16,extent.y-16,16,16]}]}
	definition.interest={"policy":"fixed","region":[0,0,extent.x,extent.y]}
	definition.execution.policy="fixed"
	definition.execution.cadence_lod_enabled=false
	return definition
