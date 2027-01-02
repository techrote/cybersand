extends RefCounted

## Pieces on this computer, and the ones that came with the program. One JSON file each, written
## whole or not at all, with a picture beside it. Older shelves (lifted art, cast kits) are shown
## here too but stay in their own formats and folders: nothing is converted behind anyone's back.
const Assembly = preload("res://scripts/worldsmith/assembly.gd")
const Mechanisms = preload("res://scripts/worldsmith/mechanisms.gd")
const Files = preload("res://scripts/workbench_file_transaction.gd")
const CastKit = preload("res://scripts/workbench_cast_kit.gd")
const FOLDER := "user://workbench-assemblies"
const BUNDLED := "res://data/assemblies"
const EXTENSION := ".assembly.json"
const PICTURE_BYTES := 2*1024*1024
const MOST := 512
const KEPT := "user://workbench-assemblies/forms"      # every form a piece has had, by what is in it
const MOST_FORMS := 40
const INDEX := "user://workbench-assemblies/shelf.cfg"

var entries: Array[Dictionary] = []
var _marks := ConfigFile.new()
var _read := {}              # path -> [stamp, entry]: a shelf is opened far more often than it changes


func _init() -> void: _marks.load(INDEX)


static func slug(title: String) -> String:
	var out := ""
	for c: String in title.to_lower(): out += c if c in "abcdefghijklmnopqrstuvwxyz0123456789" else "-"
	while "--" in out: out = out.replace("--","-")
	return out.trim_prefix("-").trim_suffix("-").left(48)


func path_of(title: String) -> String: return FOLDER.path_join(slug(title)+EXTENSION)


## Everything on the shelf, sound or not. A file that cannot be used is listed with its reason.
func refresh() -> Array[Dictionary]:
	entries.clear()
	for root: String in [FOLDER,BUNDLED]:
		if not DirAccess.dir_exists_absolute(root): continue
		for name: String in DirAccess.get_files_at(root):
			if name.ends_with(EXTENSION) and entries.size() < MOST: entries.append(_entry(root.path_join(name),root == BUNDLED))
	for id: String in Mechanisms.KINDS:
		var key := "mechanism:"+id
		entries.append({"kind":"mechanism","mechanism":id,"title":Mechanisms.KINDS[id][0],"path":"","category":"Mechanisms","tags":["mechanism",id,"made to measure"],"bundled":true,"error":"","line":Mechanisms.KINDS[id][1],"size":Vector2i.ZERO,"owners":["play","structures"],"favourite":favourite(key),"key":key})
	for name: String in CastKit.names():
		entries.append({"kind":"cast","title":name,"path":"","category":"Cast kits","tags":["machines"],"bundled":false,"error":"","line":"Machines · placed from Kits","size":Vector2i.ZERO,"owners":["cast"],"favourite":favourite("cast:"+name),"key":"cast:"+name})
	var donors := "user://workbench/art-donors-v1"
	if DirAccess.dir_exists_absolute(donors):
		for name: String in DirAccess.get_files_at(donors):
			if not name.ends_with(".part") or entries.size() >= MOST: continue
			var file := FileAccess.open(donors.path_join(name),FileAccess.READ)
			var caption: Variant = JSON.parse_string(file.get_line()) if file != null else null
			if caption is String: entries.append({"kind":"art","title":caption.get_slice(" · ",0),"path":donors.path_join(name),"category":"Lifted art","tags":["art"],"bundled":false,"error":"","line":caption,"size":Vector2i.ZERO,"owners":[],"favourite":favourite("art:"+name),"key":"art:"+name})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.favourite != b.favourite: return a.favourite
		var by: int = a.title.naturalnocasecmp_to(b.title)
		return by < 0 or (by == 0 and not a.get("bundled",false) and b.get("bundled",false)))      # your own first
	return entries


func _entry(path: String, bundled: bool) -> Dictionary:
	var stamp := FileAccess.get_modified_time(path)
	var key := "piece:"+path
	if _read.has(path) and _read[path][0] == stamp:
		_read[path][1].favourite = favourite(key)
		return _read[path][1]
	var got := read(path)
	var entry := {"kind":"piece","title":path.get_file().trim_suffix(EXTENSION),"path":path,"category":"Needs attention","tags":[],"bundled":bundled,"error":str(got.get("error","")),
		"line":"","size":Vector2i.ZERO,"owners":[],"favourite":favourite(key),"key":key}
	if got.has("asset"):
		var asset: Dictionary = got.asset
		entry.merge({"title":asset.title,"category":asset.category,"tags":asset.tags,"size":Assembly.size_of(asset),"owners":Assembly.owners(asset),"sockets":asset.sockets.map(func(s: Dictionary) -> String: return s.kind+" "+str(s.get("family",""))),"families":_families(asset),"joins":asset.sockets.filter(func(s: Dictionary) -> bool: return not s.has("join")),"facts":Assembly.facts(asset),
			"line":"%d × %d · %s" % [asset.size[0],asset.size[1],", ".join(Assembly.owners(asset).map(func(o: String) -> String: return Assembly.OWNER_NAMES[o].to_lower()))],"fits":asset.has("fit")},true)
	_read[path] = [stamp,entry]
	return entry


static func read(path: String) -> Dictionary:
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null: return {"error":"The file cannot be opened."}
	if file.get_length() > Assembly.BYTES: return {"error":"The assembly is larger than 4 MiB."}
	return Assembly.decode(file.get_as_text())


# ---- the forms a piece has had ---------------------------------------------------------------

## A piece keeps its identity when it is changed or renamed. What came with the program goes by
## its file; your own have a name of their own, kept beside the shelf and not in the piece.
func id_of(entry: Dictionary) -> String:
	if entry.get("kind","") != "piece" or str(entry.path).is_empty(): return ""
	var key: String = entry.path.get_file().trim_suffix(EXTENSION)
	if entry.bundled: return "bundled:"+key
	var id: String = _marks.get_value("ids",key,"")
	if id.is_empty():
		id = "p"+Crypto.new().generate_random_bytes(10).hex_encode()
		_marks.set_value("ids",key,id)
		_store()
	return id


## The piece a copy came from: by its identity, and by its title only for copies from before there was one.
func source_of(link: Dictionary) -> Dictionary:
	var all: Array = entries if not entries.is_empty() else refresh()
	var id: String = link.get("source","")
	if not id.is_empty():
		for entry: Dictionary in all: if entry.kind == "piece" and entry.error.is_empty() and id_of(entry) == id: return entry
		return {}
	for entry: Dictionary in all: if entry.kind == "piece" and entry.title == link.get("title","") and entry.error.is_empty(): return entry
	return {}


## Its forms, oldest first: [{"n","digest","time","note","used"}].
func forms(id: String) -> Array: return _marks.get_value("forms",id,[]).duplicate(true)


## Keeps a form, whole, for as long as anything may ask for it. The same form is kept once.
func keep(asset: Dictionary, id: String, note := "", used := false) -> String:
	var digest := Assembly.digest(asset)
	var path := KEPT.path_join(digest+EXTENSION)
	if not FileAccess.file_exists(path):
		DirAccess.make_dir_recursive_absolute(KEPT)
		if not Files.write_text(path,Assembly.text(asset),Assembly.BYTES).ok: return ""
	var rows := forms(id)
	var row: Dictionary = {}
	for r: Dictionary in rows: if r.digest == digest: row = r
	if not row.is_empty() and (row == rows[-1] or used):
		if row.used == (row.used or used): return digest
		row.used = true
	else:
		rows.append({"n":int(rows[-1].n)+1 if not rows.is_empty() else 1,"digest":digest,"time":Time.get_datetime_string_from_system(false,true).left(16),"note":note.left(80),"used":used})
		# The oldest that no map was given is the first to be forgotten.
		for r: Dictionary in rows.slice(0,-1): if rows.size() > MOST_FORMS and not r.used: rows.erase(r)
	_marks.set_value("forms",id,rows)
	_store()
	return digest


## A kept form, just as it was. {} when this computer does not have it.
func form(digest: String) -> Dictionary:
	if digest.length() != 64 or not digest.is_valid_hex_number(): return {}
	for entry: Dictionary in entries: if entry.kind == "piece" and entry.error.is_empty() and entry.get("digest","") == digest:
		var now := read(entry.path)
		if now.has("asset") and Assembly.digest(now.asset) == digest: return now.asset
	if not FileAccess.file_exists(KEPT.path_join(digest+EXTENSION)): return {}
	var got := read(KEPT.path_join(digest+EXTENSION))
	# Named by what is in it, so a file that was changed is not taken for it.
	return got.asset if got.has("asset") and Assembly.digest(got.asset) == digest else {}


## "form 3", or "a form not kept here".
func form_name(id: String, digest: String) -> String:
	var found := forms(id).filter(func(r: Dictionary) -> bool: return r.digest == digest) as Array
	return "form %d" % found[-1].n if not found.is_empty() else "an earlier form"


func _store() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	_marks.save(INDEX)


func digest_of(entry: Dictionary) -> String:
	if not entry.has("digest"):
		var got := read(entry.path)
		entry.digest = Assembly.digest(got.asset) if got.has("asset") else ""
	return entry.digest


## {"path"} or {"error"}. An existing piece is replaced only when that is what was asked for.
func save(asset: Dictionary, picture: Image, replace := false, note := "") -> Dictionary:
	var why := Assembly.problem(asset)
	if not why.is_empty(): return {"error":why}
	if slug(asset.title).is_empty(): return {"error":"Use letters or digits in the title."}
	var path := path_of(asset.title)
	if FileAccess.file_exists(path) and not replace: return {"error":"A piece with this name is on the shelf. Choose another name, or replace it."}
	if DirAccess.make_dir_recursive_absolute(FOLDER) != OK: return {"error":"The shelf folder cannot be made."}
	if not replace and DirAccess.get_files_at(FOLDER).size() >= MOST*2: return {"error":"The shelf is full."}
	var id := id_of({"kind":"piece","path":path,"bundled":false})
	# What is about to be replaced is kept first. If that fails nothing is replaced.
	if FileAccess.file_exists(path):
		var was := read(path)
		if was.has("asset") and keep(was.asset,id).is_empty(): return {"error":"The form it has now could not be kept, so it was not replaced."}
	var done := Files.write_text(path,Assembly.text(Assembly.canonical(asset)),Assembly.BYTES)
	if not done.ok: return {"error":done.error}
	keep(Assembly.canonical(asset),id,note)
	_read.erase(path)
	var shown := picture if picture != null and not picture.is_empty() else Assembly.picture(asset)
	# The picture is a convenience. Losing it costs nothing that matters.
	Files.write_bytes(picture_path(path),shown.save_png_to_buffer(),PICTURE_BYTES)
	return {"path":path}


static func _families(asset: Dictionary) -> Array:
	var out := {}
	for socket: Dictionary in asset.sockets: if not str(socket.get("family","")).is_empty(): out[socket.family] = true
	return out.keys()


static func picture_path(path: String) -> String: return path.trim_suffix(EXTENSION)+".png"


static func picture(entry: Dictionary) -> Image:
	if entry.kind == "mechanism": return Assembly.picture(Mechanisms.make(Mechanisms.fresh(entry.mechanism)).asset)
	if entry.kind != "piece" or not entry.error.is_empty(): return null
	var path := picture_path(entry.path)
	if FileAccess.file_exists(path):
		var image := Image.new()
		if image.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK: return image
	var got := read(entry.path)
	return Assembly.picture(got.asset) if got.has("asset") else null


func rename(entry: Dictionary, title: String) -> Dictionary:
	if entry.bundled or entry.kind != "piece": return {"error":"Make a copy to rename it."}
	var got := read(entry.path)
	if got.has("error"): return got
	got.asset.title = title
	var image := picture(entry)
	if path_of(title) == entry.path: return save(got.asset,image,true)
	var id := id_of(entry)
	_marks.set_value("ids",slug(title),id)
	var done := save(got.asset,image,false,"Renamed from "+entry.title)
	if done.has("error"):
		_marks.erase_section_key("ids",slug(title))
		return done
	remove(entry)
	# It is the same piece under another name, and its copies still know it.
	_marks.erase_section_key("ids",entry.path.get_file().trim_suffix(EXTENSION))
	_store()
	return done


## Moves the file to the system's trash, so a slip can be taken back.
func remove(entry: Dictionary) -> String:
	if entry.bundled or entry.kind != "piece": return "This one is not yours to remove from here."
	for path: String in [entry.path,picture_path(entry.path)]:
		if FileAccess.file_exists(path) and OS.move_to_trash(ProjectSettings.globalize_path(path)) != OK: return "The file could not be moved to the trash."
	_read.erase(entry.path)
	return ""


func favourite(key: String) -> bool: return bool(_marks.get_value("favourites",key,false))


func mark(entry: Dictionary, on: bool) -> void:
	if on: _marks.set_value("favourites",entry.key,true)
	elif _marks.has_section_key("favourites",entry.key): _marks.erase_section_key("favourites",entry.key)
	entry.favourite = on
	DirAccess.make_dir_recursive_absolute(FOLDER)
	_marks.save(INDEX)


func choice(name_: String, otherwise: Variant) -> Variant: return _marks.get_value("choices",name_,otherwise)


func keep_choice(name_: String, value: Variant) -> void:
	_marks.set_value("choices",name_,value)
	DirAccess.make_dir_recursive_absolute(FOLDER)
	_marks.save(INDEX)


## Brush numbers, by name.
func recipes() -> Dictionary: return _marks.get_value("recipes","kept",{}).duplicate(true)


func keep_recipe(name_: String, recipe: Dictionary) -> void:
	var all := recipes()
	# The one it takes the place of stays at hand, to compare with or go back to.
	if all.has(name_.left(40)) and all[name_.left(40)] != recipe: all[name_.left(31)+" · before"] = all[name_.left(40)]
	if all.size() < 64 or all.has(name_.left(40)): all[name_.left(40)] = recipe
	_marks.set_value("recipes","kept",all)
	DirAccess.make_dir_recursive_absolute(FOLDER)
	_marks.save(INDEX)


## Rules for filling an area, by name.
func regions() -> Dictionary: return _marks.get_value("regions","kept",{}).duplicate(true)


func keep_region(name_: String, rules: Array) -> void:
	var all := regions()
	if all.has(name_.left(40)) and all[name_.left(40)] != rules: all[name_.left(31)+" · before"] = all[name_.left(40)]
	if all.size() < 64 or all.has(name_.left(40)): all[name_.left(40)] = rules.duplicate(true)
	_marks.set_value("regions","kept",all)
	DirAccess.make_dir_recursive_absolute(FOLDER)
	_marks.save(INDEX)


## Plans for a try, by name, each with the map it was made on.
func experiments() -> Dictionary: return _marks.get_value("experiments","kept",{}).duplicate(true)


func keep_experiment(name_: String, row: Dictionary) -> void:
	var all := experiments()
	if all.size() < 64 or all.has(name_.left(40)): all[name_.left(40)] = row
	_marks.set_value("experiments","kept",all)
	DirAccess.make_dir_recursive_absolute(FOLDER)
	_marks.save(INDEX)


## Palettes of one's own, by name.
func palettes() -> Dictionary: return _marks.get_value("palettes","kept",{}).duplicate(true)


func keep_palette(name_: String, palette: Dictionary) -> void:
	var all := palettes()
	if all.size() < 64 or all.has(name_.left(40)): all[name_.left(40)] = palette
	_marks.set_value("palettes","kept",all)
	DirAccess.make_dir_recursive_absolute(FOLDER)
	_marks.save(INDEX)


## Ways to place, by name. An empty name forgets them.
func ways() -> Dictionary: return _marks.get_value("ways","kept",{}).duplicate(true)


func keep_way(name_: String, way: Dictionary) -> void:
	var all := ways() if not name_.is_empty() else {}
	if not name_.is_empty() and all.size() < 32: all[name_.left(40)] = way
	_marks.set_value("ways","kept",all)
	DirAccess.make_dir_recursive_absolute(FOLDER)
	_marks.save(INDEX)


## The same document, to a file of the author's choosing. See docs/systems/worldsmith.md.
static func export_to(asset: Dictionary, path: String) -> String:
	var why := Assembly.problem(asset)
	return why if not why.is_empty() else str(Files.write_text(path,Assembly.text(Assembly.canonical(asset)),Assembly.BYTES).error)


## `facets`: {"made","does","fits"}. `fits`: open sockets, any one of which it could join turned.
static func suits(entry: Dictionary, facets: Dictionary) -> bool:
	var facts: Dictionary = entry.get("facts",{})
	if not str(facets.get("made","")).is_empty() and facets.made not in facts.get("made",[]): return false
	if not str(facets.get("does","")).is_empty() and facets.does not in facts.get("does",[]): return false
	if facets.get("fits",[]).is_empty(): return true
	return entry.get("joins",[]).any(func(a: Dictionary) -> bool: return a.kind != "mount" and facets.fits.any(func(b: Dictionary) -> bool: return Assembly.misfit(a,b).is_empty() and (a.get("family","") == b.get("family",""))))


static func matches(entry: Dictionary, query: String, category: String) -> bool:
	if category == "★" and not entry.favourite: return false
	if category not in ["","★"] and entry.category != category: return false
	var facts: Dictionary = entry.get("facts",{"made":[],"does":[],"scale":""})
	var hay: String = "%s %s %s %s %s %s %s %s" % [entry.title,entry.category," ".join(entry.tags),entry.line," ".join(entry.get("sockets",[]))," ".join(facts.made)," ".join(facts.does),facts.scale]
	for word: String in query.to_lower().split(" ",false): if not hay.to_lower().contains(word): return false
	return true
