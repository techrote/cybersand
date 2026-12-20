extends RefCounted

## Immutable page contract. Neither the offline packer nor a producer
## needs a live World, renderer, or a private simulation clock.
const WIDTH := 128
const HEIGHT := 512
const COUNT := 32
const EXTENT := Vector2i(COUNT*WIDTH,HEIGHT)
const TILE := Vector2i(WIDTH,HEIGHT)
const SEED := 4721
const CONTENT_VERSION := 1
const TAG := 0x32465343 # CSF2
const HEADER := 32
const TRAILER := 32
const LIMIT := 192
const MAX_CELLS := 8192
const MAX_PAGE := HEADER + LIMIT*20 + TRAILER

static func digest(bytes: PackedByteArray) -> PackedByteArray:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(bytes)
	return context.finish()

static func encode(index: int, rows: PackedInt32Array) -> PackedByteArray:
	if index<0 or index>=COUNT or rows.is_empty() or rows.size()>LIMIT*5 or rows.size()%5!=0: return PackedByteArray()
	var data := PackedInt32Array([TAG,CONTENT_VERSION,SEED,index,WIDTH,HEIGHT,COUNT,rows.size()]).to_byte_array()
	data.append_array(rows.to_byte_array())
	data.append_array(digest(data))
	return data

static func decode(index: int, data: PackedByteArray) -> PackedInt32Array:
	if index<0 or index>=COUNT or data.size()<HEADER+TRAILER+20 or data.size()>MAX_PAGE: return PackedInt32Array()
	var fields := data.slice(0,HEADER).to_int32_array()
	if fields!=PackedInt32Array([TAG,CONTENT_VERSION,SEED,index,WIDTH,HEIGHT,COUNT,fields[7]]): return PackedInt32Array()
	if fields[7]%5!=0 or fields[7]*4!=data.size()-HEADER-TRAILER: return PackedInt32Array()
	if data.slice(-TRAILER)!=digest(data.slice(0,-TRAILER)): return PackedInt32Array()
	return data.slice(HEADER,-TRAILER).to_int32_array()

static func read_one(file: FileAccess,index: int, atlas: bool) -> PackedInt32Array:
	if file==null or index<0 or index>=COUNT: return PackedInt32Array()
	var first := 0
	var end := file.get_length()
	if atlas:
		if end<COUNT*4 or end>COUNT*(4+MAX_PAGE): return PackedInt32Array()
		file.seek(index*4)
		first = file.get_32()
		if index+1<COUNT: end = file.get_32()
		if first<COUNT*4 or (index==0 and first!=COUNT*4) or end>file.get_length(): return PackedInt32Array()
	if end<=first or end-first>MAX_PAGE: return PackedInt32Array()
	file.seek(first)
	return decode(index,file.get_buffer(end-first))
