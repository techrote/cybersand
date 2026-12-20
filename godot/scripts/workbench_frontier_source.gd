extends RefCounted
# This object owns no scene or World reference. It is usable on a producer
# thread or in the offline packer. Page payloads are just int32 rectangle runs.
const Landscape = preload("res://scripts/workbench_frontier_landscape.gd")
const WIDTH := 128
const COUNT := 32
const SEED := 4721
const PATH := "res://frontier/"
const TAG := 0x31465343 # CSF1
const LIMIT := 192

static func generate(index: int) -> PackedInt32Array:
	var values := PackedInt32Array()
	for run: Array in Landscape.tile(index,SEED): values.append_array(PackedInt32Array(run))
	return values

static func write_page(file: FileAccess,index: int,values: PackedInt32Array) -> void:
	file.store_32(TAG)
	file.store_32(SEED)
	file.store_32(index)
	file.store_32(values.size())
	file.store_buffer(values.to_byte_array())

static func read_page(mode: String, index: int) -> PackedInt32Array:
	var atlas := mode in ["canvas","whole"]
	var file := FileAccess.open(PATH+("ridge.csf" if atlas else "ridge-%02d.csf" % index),FileAccess.READ)
	if file == null: return PackedInt32Array()
	if atlas:
		file.seek(index*4)
		var offset := file.get_32()
		if offset < COUNT*4 or offset+16>file.get_length(): return PackedInt32Array()
		file.seek(offset)
	if file.get_32()!=TAG or file.get_32()!=SEED or file.get_32()!=index: return PackedInt32Array()
	var size := file.get_32()
	if size<5 or size%5!=0 or size>5*LIMIT or file.get_position()+4*size>file.get_length(): return PackedInt32Array()
	return file.get_buffer(size*4).to_int32_array()

static func produce(mode: String,index: int) -> Dictionary:
	var start := Time.get_ticks_usec()
	if index < 0 or index >= COUNT or mode not in ["procedural","canvas","tiles","whole"]: return {}
	var data := generate(index) if mode=="procedural" else read_page(mode,index)
	if data.is_empty() or data.size()%5 != 0 or data.size()>5*LIMIT: return {}
	var runs: Array = []
	for i: int in range(0,data.size(),5):
		runs.append([data[i],data[i+1],data[i+2],data[i+3],data[i+4]])
	return {"index":index,"runs":runs,"hash":hash(data),"bytes":data.size()*4,"producer_usec":Time.get_ticks_usec()-start}
