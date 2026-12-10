extends SceneTree

# Discriminating component observation. This adds no World work and is not an
# original application performance gate. Literal image conversion is the oracle.
const Proof = preload("res://scripts/vapour_source_certificate.gd")
var failures: Array[String] = []
var assertions := 0
var rows: Array[Dictionary] = []

func _init() -> void:
	call_deferred("run")

func check(value: bool, message: String) -> void:
	assertions += 1
	if not value: failures.append(message)

func literal(plane: Image) -> bool:
	var ids := plane
	if plane.get_format() == Image.FORMAT_RG8:
		ids = plane.duplicate()
		ids.convert(Image.FORMAT_R8)
	var bytes := ids.get_data()
	return bytes.count(4) == 0 and bytes.count(22) == 0

func native(plane: Image) -> bool:
	var channels := 1 if plane.get_format() == Image.FORMAT_R8 else 2
	var domain: Variant = ClassDB.class_call_static("CyberNativeCellWorld", "presentation_material_domain", plane.get_data(), plane.get_size(), channels)
	return domain is PackedByteArray and domain.size() == 32 and (domain[0] & 16) == 0 and (domain[2] & 64) == 0

func distribution(values: Array[float]) -> Dictionary:
	var sorted := values.duplicate()
	sorted.sort()
	var total := 0.0
	for value: float in values: total += value
	return {"count":values.size(),"mean_usec":total/values.size(),"p50_usec":sorted[ceili(values.size()*.5)-1],
		"p95_usec":sorted[ceili(values.size()*.95)-1],"p99_usec":sorted[ceili(values.size()*.99)-1],"worst_usec":sorted.back()}

func run() -> void:
	check(ClassDB.class_exists("CyberNativeCellWorld"), "native class exists")
	check(ClassDB.class_has_method("CyberNativeCellWorld","presentation_material_domain"),"published exact domain helper exists")
	var proof := Proof.new()
	for channels: int in [1,2]:
		for id: int in range(256):
			var bytes := PackedByteArray()
			bytes.resize(4097*channels)
			for i: int in range(4097):
				bytes[i*channels] = 1
				if channels==2:bytes[i*channels+1] = i%256
			for offset: int in [0,2048,4096]:
				bytes[offset*channels] = id
				var plane := Image.create_from_data(4097,1,false,Image.FORMAT_R8 if channels==1 else Image.FORMAT_RG8,bytes)
				var original := plane.get_data()
				check(literal(plane)==native(plane),"all ID/condition/edge oracle channels=%d id=%d offset=%d"%[channels,id,offset])
				check(proof._no_seed(plane)==literal(plane),"production predicate matches literal")
				check(plane.get_data()==original,"predicate cannot mutate source")
				bytes[offset*channels] = 1
	for size: Vector2i in [Vector2i(8,4),Vector2i(64,64),Vector2i(512,512),Vector2i(2048,1024)]:
		for channels: int in [1,2]:
			for population: String in ["empty","botanical","gas_first","gas_last"]:
				var bytes := PackedByteArray()
				bytes.resize(size.x*size.y*channels)
				bytes.fill(0)
				if population!="empty":
					for i: int in range(size.x*size.y):
						bytes[i*channels]=167+(i%31)
						if channels==2:bytes[i*channels+1]=i%256
				if population=="gas_first":bytes[0]=4
				if population=="gas_last":bytes[(size.x*size.y-1)*channels]=22
				var plane := Image.create_from_data(size.x,size.y,false,Image.FORMAT_R8 if channels==1 else Image.FORMAT_RG8,bytes)
				var expected := literal(plane)
				for warm: int in range(4):
					check(native(plane)==expected,"warm native parity")
				var arms: Array[Dictionary]=[]
				for implementation: String in ["literal","native","native","literal"]:
					var times: Array[float]=[]
					for repeat: int in range(32):
						var began:=Time.get_ticks_usec()
						var result:=literal(plane) if implementation=="literal" else native(plane)
						times.append(float(Time.get_ticks_usec()-began))
						check(result==expected,"timed predicate parity")
						check(proof._no_seed(plane)==expected,"production dispatch parity")
					arms.append({"implementation":implementation,"times_usec":times,"distribution":distribution(times)})
				rows.append({"size":[size.x,size.y],"channels":channels,"population":population,"bytes":bytes.size(),"expected_absent":expected,"arms":arms})
	var report:={"schema":"cybersand.006c.vapour-scan-discriminator.v1","engine":Engine.get_version_info(),
		"platform":OS.get_name(),"assertions":assertions,"failures":failures,"rows":rows,
		"scope":"same-process ABBA CPU predicate only; no application speed or GPU timing claim"}
	var path:=OS.get_environment("CYBERSAND_006C_SCAN_OUTPUT")
	if not path.is_empty():
		var file:=FileAccess.open(path,FileAccess.WRITE)
		file.store_string(JSON.stringify(report,"\t")+"\n")
	print("VAPOUR_SCAN_006C ",JSON.stringify({"assertions":assertions,"failures":failures,"rows":rows.size()}))
	quit(0 if failures.is_empty() else 1)
