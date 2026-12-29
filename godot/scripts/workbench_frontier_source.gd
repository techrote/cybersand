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

# One catalogue for CLI admission, presentation, scheduling and I/O.
# "whole" changes demand, never the byte format or the cellular tick policy.
enum Provider { GENERATE, ATLAS, TILE }
const PROFILES := {
	"procedural":{"title":"Generate ahead","provider":Provider.GENERATE,"all_pages":false},
	"canvas":{"title":"Read canvas","provider":Provider.ATLAS,"all_pages":false},
	"tiles":{"title":"Read tiles","provider":Provider.TILE,"all_pages":false},
	"whole":{"title":"Install all","provider":Provider.ATLAS,"all_pages":true},
}


static func generate(index: int) -> PackedInt32Array:
	var values := PackedInt32Array()
	for run: Array in Landscape.tile(index,SEED): values.append_array(PackedInt32Array(run))
	return values

static func write_page(file: FileAccess,index: int,values: PackedInt32Array) -> void:
	file.store_buffer(Format.encode(index,values))

static func read_page(mode: String, index: int) -> PackedInt32Array:
	if mode not in PROFILES or index<0 or index>=COUNT: return PackedInt32Array()
	var provider: int = PROFILES[mode].provider
	if provider not in [Provider.ATLAS,Provider.TILE]: return PackedInt32Array()
	var atlas := provider==Provider.ATLAS
	var file := FileAccess.open(PATH+("ridge.csf" if atlas else "ridge-%02d.csf" % index),FileAccess.READ)
	return Format.read_one(file,index,atlas)

static func produce(mode: String,index: int) -> Dictionary:
	var start := Time.get_ticks_usec()
	if index < 0 or index >= COUNT or mode not in PROFILES: return {}
	var data := generate(index) if PROFILES[mode].provider==Provider.GENERATE else read_page(mode,index)
	if data.is_empty() or data.size()%5 != 0 or data.size()>5*LIMIT: return {}
	var runs: Array = []
	for i: int in range(0,data.size(),5):
		runs.append([data[i],data[i+1],data[i+2],data[i+3],data[i+4]])
	return {"index":index,"runs":runs,"sha256":Format.digest(data.to_byte_array()).hex_encode(),"bytes":data.size()*4,"producer_usec":Time.get_ticks_usec()-start}
