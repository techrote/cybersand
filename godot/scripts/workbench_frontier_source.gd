extends RefCounted
# This object owns no scene or World reference. It is usable on a producer
# thread or in the offline packer. Page payloads are just int32 rectangle runs.
const Landscape = preload("res://scripts/workbench_frontier_landscape.gd")
const Format = preload("res://scripts/workbench_frontier_format.gd")
const WIDTH := Format.WIDTH
const COUNT := Format.COUNT
const SEED := Format.SEED
const LIMIT := Format.LIMIT
const PATH := "res://frontier/"

static func generate(index: int) -> PackedInt32Array:
	var values := PackedInt32Array()
	for run: Array in Landscape.tile(index,SEED): values.append_array(PackedInt32Array(run))
	return values

static func write_page(file: FileAccess,index: int,values: PackedInt32Array) -> void:
	file.store_buffer(Format.encode(index,values))

static func read_page(mode: String, index: int) -> PackedInt32Array:
	var atlas := mode in ["canvas","whole"]
	var file := FileAccess.open(PATH+("ridge.csf" if atlas else "ridge-%02d.csf" % index),FileAccess.READ)
	return Format.read_one(file,index,atlas)

static func produce(mode: String,index: int) -> Dictionary:
	var start := Time.get_ticks_usec()
	if index < 0 or index >= COUNT or mode not in ["procedural","canvas","tiles","whole"]: return {}
	var data := generate(index) if mode=="procedural" else read_page(mode,index)
	if data.is_empty() or data.size()%5 != 0 or data.size()>5*LIMIT: return {}
	var runs: Array = []
	for i: int in range(0,data.size(),5):
		runs.append([data[i],data[i+1],data[i+2],data[i+3],data[i+4]])
	return {"index":index,"runs":runs,"sha256":Format.digest(data.to_byte_array()).hex_encode(),"bytes":data.size()*4,"producer_usec":Time.get_ticks_usec()-start}
