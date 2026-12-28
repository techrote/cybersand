extends RefCounted

# Reusable material stamps and tiles: one small file each, shared by every canvas.
# A stamp is only authored paint values (material and look). It holds no live state, and it
# reaches a World through the ordinary Paste or Repeat Stamp, with preview, admission and Undo.
const FORMAT := "cybersand-material-stamp"
const VERSION := 2
const KIT := "res://data/material_kit"
const MINE := "user://workbench/stamps"
const MAX_SIDE := 512
const MAX_RECTS := 16384
const MAX_BYTES := 1048576
const KEYS := ["format","version","looks","name","use","tile","size","rects"]
const Setup = preload("res://scripts/workbench_setup.gd")


static func _whole(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and float(value) == floorf(float(value)) and int(value) >= low and int(value) <= high


static func validate(entry: Variant) -> String:
	if not entry is Dictionary or entry.get("format","") != FORMAT: return "Not a material stamp."
	if not _whole(entry.get("version"),VERSION,VERSION): return "This stamp was made by a newer version."
	for key: Variant in entry:
		if key not in KEYS: return "Unknown stamp field."
	if not entry.has_all(["looks","name","use","tile","size","rects"]): return "Incomplete stamp."
	# 0 means every cell has its default look. A newer look catalogue is refused, never guessed.
	if not _whole(entry.looks,0,CyberMaterialFinish.VERSION): return "This stamp uses a newer material look catalogue."
	if not entry.name is String or entry.name.is_empty() or entry.name.length() > 48 or not entry.use is String or entry.use.length() > 240 or not entry.tile is bool:
		return "Invalid stamp name or notes."
	if not entry.size is Array or entry.size.size() != 2 or not _whole(entry.size[0],1,MAX_SIDE) or not _whole(entry.size[1],1,MAX_SIDE): return "Invalid stamp size."
	if not entry.rects is Array or entry.rects.is_empty() or entry.rects.size() > MAX_RECTS: return "Invalid stamp cells."
	for r: Variant in entry.rects:
		if not r is Array or r.size() != 5 or not _whole(r[0],0,int(entry.size[0])-1) or not _whole(r[1],0,int(entry.size[1])-1) \
				or not _whole(r[2],1,int(entry.size[0])-int(r[0])) or not _whole(r[3],1,int(entry.size[1])-int(r[1])) \
				or not _whole(r[4],1,0xffffff) or not Setup._stamp_material(int(r[4])): return "Invalid stamp cells."
		if CyberMaterialFinish.finish_of(int(r[4])) != 0 and int(entry.looks) == 0: return "Stamp carries looks but names no look catalogue."
	return ""


static func pack(clip: Dictionary, title: String, use: String = "", tile: bool = false) -> Dictionary:
	var size: Vector2i = clip.size
	var left: PackedInt32Array = clip.materials.duplicate()
	var rects: Array = []
	var looks := 0
	for y: int in size.y:
		var x := 0
		while x < size.x:
			var value := left[y*size.x+x]
			if value == 0:
				x += 1
				continue
			var w := 1
			while x+w < size.x and left[y*size.x+x+w] == value: w += 1
			var h := 1
			while y+h < size.y:
				var same := true
				for k: int in w:
					if left[(y+h)*size.x+x+k] != value: same = false; break
				if not same: break
				h += 1
			for dy: int in h:
				for dx: int in w: left[(y+dy)*size.x+x+dx] = 0
			rects.append([x,y,w,h,value])
			if CyberMaterialFinish.finish_of(value) != 0: looks = CyberMaterialFinish.VERSION
			x += w
	return {"format":FORMAT,"version":VERSION,"looks":looks,"name":title,"use":use,"tile":tile,"size":[size.x,size.y],"rects":rects}


static func unpack(entry: Dictionary) -> Dictionary:
	var size := Vector2i(int(entry.size[0]),int(entry.size[1]))
	var cells := PackedInt32Array()
	cells.resize(size.x*size.y)
	for r: Array in entry.rects:
		for y: int in int(r[3]):
			for x: int in int(r[2]): cells[(int(r[1])+y)*size.x+int(r[0])+x] = int(r[4])
	return {"size":size,"materials":cells}


static func read(path: String) -> Dictionary:
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null or file.get_length() > MAX_BYTES: return {"error":"Cannot open that stamp."}
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK: return {"error":"Stamp file is not valid JSON."}
	if parser.data is Dictionary and _whole(parser.data.get("version"),1,1):
		if not Setup.upgrade_stamps(parser.data.get("rects")): return {"error":"Invalid legacy stamp cells."}
		parser.data.version = VERSION
	var error := validate(parser.data)
	return {"error":error} if not error.is_empty() else parser.data


# Shipped kit first, then the author's own. Unreadable files are listed with their reason.
static func library() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for folder: String in [KIT,MINE]:
		if not DirAccess.dir_exists_absolute(folder): continue
		for file: String in DirAccess.get_files_at(folder):
			if file.get_extension() != "json": continue
			var path := folder.path_join(file)
			var entry := read(path)
			result.append({"path":path,"name":str(entry.get("name",file.get_basename())),"use":str(entry.get("use",entry.get("error",""))),
				"tile":bool(entry.get("tile",false)),"mine":folder == MINE,"error":str(entry.get("error",""))})
	return result


static func save_mine(entry: Dictionary) -> String:
	var error := validate(entry)
	if not error.is_empty(): return error
	var file_name := str(entry.name).to_lower().replace(" ","-").validate_filename()
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MINE)) != OK: return "Cannot create the stamp folder."
	var path := MINE.path_join(file_name+".json")
	if FileAccess.file_exists(path): return "You already have a stamp called %s. Choose another name." % entry.name
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file == null: return "Cannot write that stamp."
	file.store_string(JSON.stringify(entry))
	return ""
