extends SceneTree

# Actual atomic binary writer/readback and native material-plane validation.
# These independent file roundtrips do not claim a running World reconstruction.
const Setup = preload("res://scripts/workbench_setup.gd")
const Baseline = preload("res://scripts/workbench_material_baseline.gd")
const Generated = preload("res://scripts/workbench_generated_map.gd")
var checks := 0
var failures: Array[String] = []
var cases: Array = []
var bridge: Object
var labels: Array[String] = []

func _initialize() -> void: run.call_deferred()

func check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		failures.append(label)
		push_error("PIXELFLYERS_WORLD_PERSISTENCE: "+label)
	return value

func roundtrip(extent: Vector2i) -> void:
	var started := Time.get_ticks_usec()
	var cells := PackedByteArray()
	if not check(cells.resize(extent.x*extent.y*3)==OK,"allocate exact principal material plane "+str(extent)): return
	cells.fill(0)
	# Supported native IDs at both row boundaries and every remote corner.
	for material: int in 132:
		if material!=10: cells.encode_u16(material*3,material)
	cells.encode_u16((extent.x-1)*3,107)
	cells.encode_u16(extent.x*3,13)
	cells.encode_u16((extent.x*int(extent.y/2)+int(extent.x/2))*3,3)
	cells.encode_u16(((extent.y-1)*extent.x)*3,58)
	cells.encode_u16((extent.x*extent.y-1)*3,131)
	var digest := Generated.digest(cells)
	var capture := {"ok":true,"schema":Baseline.VERSION,"extent":extent,"cells":cells,"sha256":digest}
	var staged: Dictionary = Baseline.stage(capture,extent)
	if not check(staged.has("baseline"),"native validator admits principal canonical plane "+str(extent)): return
	var setup := Setup.fresh(bridge.default_liquid_policy(),extent)
	# Keep ordered later edits, including explicit erasure, independent of bytes.
	setup.edits = [[extent.x-4,extent.y-4,2,2,58],[extent.x-3,extent.y-3,1,1,0]]
	var label := "pxf-persist-"+str(extent.x)+"-"+str(extent.y)+"-"+str(Time.get_ticks_usec())
	labels.append(label)
	var write_start := Time.get_ticks_usec()
	var error: String = Baseline.write_named(label,setup,staged.baseline)
	var write_usec := Time.get_ticks_usec()-write_start
	if not check(error.is_empty(),"actual principal binary write "+str(extent)+" / "+error): return
	var file := FileAccess.open(Setup._path(label),FileAccess.READ)
	if not check(file!=null,"independent file handle reopens principal container"): return
	var file_bytes := file.get_length()
	var header := file.get_buffer(52)
	var manifest_bytes := int(header.decode_u32(12))
	check(header.slice(0,8)==PackedByteArray([67,89,83,70,76,65,84,0]) and header.decode_u32(8)==Baseline.VERSION,
		"principal container has unchanged versioned binary header")
	check(int(header.decode_u32(16))==25165824 and file_bytes==52+manifest_bytes+25165824,
		"eight-million-cell principal payload is exactly twenty-four MiB plus bounded manifest")
	file.seek(file_bytes-3)
	check(file.get_buffer(2).decode_u16(0)==131,"far final material cell is present in actual little-endian file")
	file.close()
	var file_sha := FileAccess.get_sha256(Setup._path(label))
	var read_start := Time.get_ticks_usec()
	var loaded: Dictionary = Baseline.read_named(label)
	var read_usec := Time.get_ticks_usec()-read_start
	if not check(loaded.get("flattened",false),"actual principal binary reader accepts saved extent / "+str(loaded.get("error",""))): return
	check(loaded.baseline.extent==extent and Setup.extent_of(loaded.setup)==extent,"saved canvas dimensions reopen unchanged")
	check(loaded.baseline.cells==cells and loaded.baseline.sha256==digest,"all principal material identities and checksum survive binary roundtrip")
	check(loaded.setup==setup,"ordered authoring overlays and erasure survive the large baseline")
	check(loaded.baseline.cells.decode_u16((extent.x-1)*3)==107 and loaded.baseline.cells.decode_u16(extent.x*3)==13 \
		and loaded.baseline.cells.decode_u16((extent.x*extent.y-1)*3)==131,
		"principal row boundaries and distant final cell retain exact identities")
	var invalid := setup.duplicate(true)
	invalid.extent = [8192,8192]
	check(not Baseline.write_named(label,invalid,staged.baseline).is_empty() and FileAccess.get_sha256(Setup._path(label))==file_sha,
		"area-overflow write refuses without replacing a valid principal save")
	cases.append({"extent":[extent.x,extent.y],"cells":extent.x*extent.y,"payload_bytes":cells.size(),
		"file_bytes":file_bytes,"plane_sha256":digest,"file_sha256":file_sha,"write_usec":write_usec,
		"read_usec":read_usec,"wall_usec":Time.get_ticks_usec()-started,"roundtrip":true})

func run() -> void:
	bridge = ClassDB.instantiate(&"CyberDemoBridge")
	if check(bridge!=null and bridge.has_method(&"validate_material_baseline") and bridge.has_method(&"replace_material_baseline_file"),
			"actual native validation and atomic replacement are installed"):
		check(Baseline._extent_error(Vector2i(8192,1024)).is_empty() and Baseline._extent_error(Vector2i(4096,2048)).is_empty(),
			"both principal canvas shapes share the admitted capacity")
		for extent: Vector2i in [Vector2i(8193,1024),Vector2i(513,512),Vector2i(8192,4096),Vector2i(511,512)]:
			check(not Baseline._extent_error(extent).is_empty(),"side, multiple and total-area guards remain bounded "+str(extent))
		roundtrip(Vector2i(8192,1024))
		roundtrip(Vector2i(4096,2048))
	for label: String in labels:
		var path := Setup._path(label)
		if FileAccess.file_exists(path): check(DirAccess.remove_absolute(path)==OK,"remove only this test's completed save "+label)
	var native_name := "cybersand_native.windows.x86_64.dll" if OS.get_name()=="Windows" else "libcybersand_native.linux.x86_64.so"
	print("PIXELFLYERS_WORLD_PERSISTENCE_RESULT "+JSON.stringify({"schema":"pixelflyers-principal-binary-persistence-v1",
		"checks":checks,"failures":failures,"cases":cases,"source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"native_sha256":FileAccess.get_sha256("res://addons/cybersand_native/bin/"+native_name),
		"scope":"Actual atomic file write/read and native validation at both 8,388,608-cell extents. This file-format witness does not substitute for a running World save/reopen witness."}))
	quit(0 if failures.is_empty() and cases.size()==2 else 1)
