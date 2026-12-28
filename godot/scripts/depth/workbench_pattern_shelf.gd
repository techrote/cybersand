extends RefCounted

# Offline material motifs. The same versioned text represents a single
# pattern, a pack or the personal book. Empty is always a transparent cell.
const Paint = preload("res://scripts/workbench_paint_editor_executor.gd")
const Module = preload("res://scripts/depth/strata_native_module.gd")
const Transaction = preload("res://scripts/workbench_file_transaction.gd")
const PATH := "user://workbench-patterns-v1.json"
const FORMAT := "cybersand-patterns-v1"
const MAX_ASSETS := 48
const MAX_TITLE := 48
const MAX_SIDE := 128
const MAX_BYTES := 4 * 1024 * 1024

static var _invalid_title := RegEx.create_from_string("[\\p{C}\\p{Zl}\\p{Zp}]|\\A\\p{Zs}|\\p{Zs}\\z")
static var _quoted := RegEx.create_from_string('"(?:[^"\\\\\\x00-\\x1f]++|\\\\.)*+"')
static var _invalid_token := RegEx.create_from_string("[^0-9\\[\\]{},:\\r\\n\\t ]|,\\s*[\\]}]|\\b0[0-9]")

var _assets := {}
var _allowed := PackedByteArray()
var _loaded := false
var _original := PackedByteArray()


static func _error(reason: String) -> Dictionary:
	return {"ok":false,"error":reason}


static func _copy(asset: Dictionary) -> Dictionary:
	return {"id":asset.id,"title":asset.title,"size":asset.size,"ids":asset.ids.duplicate()}


static func _ordered(book: Dictionary) -> Array:
	var rows := book.values()
	rows.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.title.to_lower() < b.title.to_lower())
	return rows


func list_assets() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for asset: Dictionary in _ordered(_assets): result.append(_copy(asset))
	return result


func get_asset(id: String) -> Dictionary:
	return _copy(_assets[id]) if _assets.has(id) else {}


func _asset(title: Variant, dimensions: Variant, cells: Variant) -> Dictionary:
	if not title is String or title.is_empty() or title.length() > MAX_TITLE or _invalid_title.search(title) != null:
		return _error("Use 1–48 printable characters without leading or trailing spaces.")
	if not Module.pair(dimensions,1,MAX_SIDE):
		return _error("Pattern width and height must each be 1–128 cells.")
	var size := Vector2i(int(dimensions[0]),int(dimensions[1]))
	var count := size.x * size.y
	if not (cells is Array or cells is PackedInt32Array) or cells.size() != count:
		return _error("“%s” needs exactly %d row-major material IDs." % [title,count])
	if _allowed.is_empty():
		# Match WorkbenchLayerOwner's compiled catalogue. No colour table or
		# numeric range alone grants permission to paint a material.
		var native := Paint.native_materials()
		if native.is_empty(): return _error("The native material catalogue is unavailable.")
		_allowed.resize(preload("res://scripts/microscenario_contract.gd").MATERIAL_COUNT)
		_allowed.fill(0)
		for material: int in native:
			if material < 0 or material >= _allowed.size():
				_allowed.clear()
				return _error("The native material catalogue does not match this Workbench.")
			_allowed[material] = 1
		_allowed[0] = 1
	var ids := PackedInt32Array()
	ids.resize(count)
	for i: int in count:
		var value: Variant = cells[i]
		if not Module.integer(value,0,_allowed.size()-1) or _allowed[int(value)] == 0:
			return _error("“%s” has an unknown material at cell %d, %d." % [title,i % size.x,i / size.x])
		ids[i] = int(value)
	# Titles are data, never paths. Fold case for identity and preserve
	# the original display spelling, including non-ASCII characters.
	var id := "user-" + str(title).to_lower().sha256_text().left(24)
	return {"ok":true,"error":"","asset":{"id":id,"title":title,"size":size,"ids":ids}}


static func _wire(book: Dictionary) -> String:
	# Serialize one row at a time to bound temporary boxed material arrays.
	var rows := PackedStringArray()
	for asset: Dictionary in _ordered(book):
		rows.append(JSON.stringify({"title":asset.title,"size":[asset.size.x,asset.size.y],
			"ids":Array(asset.ids)},"",false))
	return '{"format":"%s","patterns":[%s]}' % [FORMAT,",".join(rows)]


func _decode(text: String, allow_empty: bool) -> Dictionary:
	if text.is_empty() or text.length() > MAX_BYTES or text.to_utf8_buffer().size() > MAX_BYTES:
		return _error("Pattern JSON must contain at most 4 MiB of text.")
	var parser := JSON.new()
	if parser.parse(text) != OK:
		return _error("Invalid pattern JSON near line %d." % parser.get_error_line())
	var data: Variant = parser.data
	if not Module.keys(data,["format","patterns"]) or not data.format is String \
			or data.format != FORMAT or not data.patterns is Array:
		return _error("Expected %s JSON with a patterns array." % FORMAT)
	if data.patterns.size() > MAX_ASSETS or (data.patterns.is_empty() and not allow_empty):
		return _error("Supply 1–48 patterns per pack.")
	var book := {}
	for row: Variant in data.patterns:
		if not Module.keys(row,["title","size","ids"]):
			return _error("Each pattern needs only title, size and ids.")
		var checked := _asset(row.title,row.size,row.ids)
		if not checked.ok: return checked
		var asset: Dictionary = checked.asset
		if book.has(asset.id): return _error("Repeated pattern title · "+asset.title)
		book[asset.id] = asset
	# Godot accepts trailing commas and keeps the last repeated object key.
	# This closed schema has exactly two root fields and three per pattern.
	# Strip quoted strings before counting separators or checking integers.
	var structure := _quoted.sub(text," ",true)
	if structure.count(":") != 2 + 3 * book.size() or _invalid_token.search(structure) != null:
		return _error("Use JSON with unique fields, whole-number IDs and no trailing commas.")
	return {"ok":true,"error":"","book":book}


static func _disk() -> Dictionary:
	var root := DirAccess.open("user://")
	if root == null or root.is_link(PATH.get_file()) or root.dir_exists(PATH.get_file()):
		return _error("The pattern shelf location is unavailable.")
	if not root.file_exists(PATH.get_file()):
		return {"ok":true,"error":"","bytes":PackedByteArray()}
	var file := FileAccess.open(PATH,FileAccess.READ)
	if file == null: return _error("Cannot open the saved pattern shelf.")
	var length := file.get_length()
	if length <= 0 or length > MAX_BYTES:
		file.close()
		return _error("The saved pattern shelf is empty or exceeds 4 MiB.")
	var bytes := file.get_buffer(length)
	var state := file.get_error()
	file.close()
	if bytes.size() != length or state not in [OK,ERR_FILE_EOF]:
		return _error("Could not read the complete pattern shelf.")
	return {"ok":true,"error":"","bytes":bytes}


func load_book() -> Dictionary:
	_loaded = false
	_assets.clear()
	var disk := _disk()
	if not disk.ok: return disk
	var bytes: PackedByteArray = disk.bytes
	if not bytes.is_empty():
		var text := bytes.get_string_from_utf8()
		if text.to_utf8_buffer() != bytes: return _error("Invalid UTF-8 in the pattern shelf.")
		var decoded := _decode(text,true)
		if not decoded.ok: return decoded
		_assets = decoded.book
	_original = bytes
	_loaded = true
	return {"ok":true,"error":"","count":_assets.size()}


func _commit(book: Dictionary) -> Dictionary:
	if book.size() > MAX_ASSETS: return _error("The shelf holds up to 48 patterns.")
	var bytes := _wire(book).to_utf8_buffer()
	# Refuse stale edits, including an externally truncated or removed book.
	# The shared writer verifies closed staging bytes and replaces once.
	var disk := _disk()
	if not disk.ok: return disk
	if disk.bytes != _original: return _error("The pattern shelf changed on disk. Reload it first.")
	var saved := Transaction.write_bytes(PATH,bytes,MAX_BYTES)
	if not saved.ok: return _error(saved.error)
	_original = bytes
	_assets = book
	return {"ok":true,"error":"","count":book.size()}


func _insert(incoming: Dictionary) -> Dictionary:
	if not _loaded:
		var loaded := load_book()
		if not loaded.ok: return loaded
	var next := _assets.duplicate()
	var ids: Array[String] = []
	for id: String in incoming:
		if next.has(id): return _error("A pattern named “%s” already exists." % incoming[id].title)
		next[id] = incoming[id]
		ids.append(id)
	var saved := _commit(next)
	if not saved.ok: return saved
	return {"ok":true,"error":"","id":ids[0],"ids":ids,"count":ids.size()}


func add(title: String, size: Vector2i, ids: PackedInt32Array) -> Dictionary:
	var checked := _asset(title,[size.x,size.y],ids)
	if not checked.ok: return checked
	return _insert({checked.asset.id:checked.asset})


func ingest(text: String) -> Dictionary:
	var decoded := _decode(text,false)
	return _insert(decoded.book) if decoded.ok else decoded


func remove(id: String) -> Dictionary:
	if not _loaded:
		var loaded := load_book()
		if not loaded.ok: return loaded
	if not _assets.has(id): return _error("Choose a personal pattern first.")
	var next := _assets.duplicate()
	next.erase(id)
	return _commit(next)


func encode(id: String = "") -> Dictionary:
	if not _loaded:
		var loaded := load_book()
		if not loaded.ok: return loaded
	if _assets.is_empty(): return _error("There are no personal patterns to export.")
	if not id.is_empty() and not _assets.has(id): return _error("Choose a personal pattern first.")
	var book := _assets if id.is_empty() else {id:_assets[id]}
	return {"ok":true,"error":"","text":_wire(book),"count":book.size()}
