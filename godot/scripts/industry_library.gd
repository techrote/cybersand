extends RefCounted

# A private shelf of immutable copies. Import always goes through the same
# numeric and family checks as a map. No file paths or script resources.
const Heads = preload("res://scripts/industry_heads.gd")
const SHELF := "user://industry-heads-v1.json"
const LIMIT := 64
const BYTES := 4096
var rows: Array[Dictionary] = []
var path := SHELF


static func pack(base: String, values: Dictionary) -> String:
	return JSON.stringify({"version":1,"base":base,"values":values},"",true,true)


static func parse(source: String) -> Dictionary:
	if source.length()>BYTES or source.to_utf8_buffer().size()>BYTES: return {}
	var parser := JSON.new()
	if parser.parse(source)!=OK: return {}
	var data: Variant = parser.data
	if not data is Dictionary or data.size()!=3 or not data.has_all(["version","base","values"]) \
			or not Heads.Stock.number(data.version,1,1) or not data.base is String or not data.values is Dictionary:
		return {}
	var tools := Heads.defaults()
	tools.heads[data.base] = data.values
	if not Heads.problem(tools).is_empty(): return {}
	return {"base":data.base,"values":Heads.canonical(tools).heads[data.base],"version":1}


func read() -> bool:
	rows.clear()
	if not FileAccess.file_exists(path): return true
	var file := FileAccess.open(path,FileAccess.READ)
	if not file or file.get_length() > (BYTES+1)*LIMIT: return false
	while file.get_position()<file.get_length():
		var row := parse(file.get_line())
		if row.is_empty() or rows.size()>=LIMIT:
			rows.clear()
			return false
		rows.append(row)
	return true


func store(base: String, values: Dictionary, remove := -1) -> String:
	var row := parse(pack(base,values))
	if row.is_empty(): return "Invalid fields. Check the selected head."
	if not read(): return "Personal shelf cannot be read. The file was preserved."
	var next := rows.duplicate()
	if remove>=0:
		if remove>=next.size() or next[remove]!=row: return "Selection changed. Reopen the Lab."
		next.remove_at(remove)
	else:
		if row in next: return "This copy is already stored."
		if next.size()>=LIMIT: return "Personal shelf full. Remove a copy first."
		next.append(row)
	var file := FileAccess.open(path+".tmp",FileAccess.WRITE)
	if not file: return "Cannot write the personal shelf."
	for entry: Dictionary in next:
		if not file.store_line(pack(entry.base,entry.values)): return "Could not finish saving."
	file.close()
	if DirAccess.rename_absolute(path+".tmp",path)!=OK: return "Could not replace the personal shelf."
	rows = next
	return ""

