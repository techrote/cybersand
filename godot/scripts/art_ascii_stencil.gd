extends RefCounted
## Literal ASCII stencil, not a terminal or a command language.
const SIZE := Vector2i(160,80)
const MAX_BYTES := 65536
const RUN_PREFIX := "direct-json/ascii-v1/"
const Record = preload("res://scripts/workbench_art_record.gd")
static func instructions() -> String:
	return "Return ONLY a literal printable ASCII drawing, up to 160 columns and 80 rows. Each character is one cell. Space is transparent: keep empty cells as spaces. Every printable non-space character paints the selected material. Preserve leading spaces. Short rows are padded with spaces, and short drawings are padded below. No JSON, coordinates, prose, tabs, Unicode or terminal escapes. Do not exceed 160 columns or 80 rows. A single outer ASCII code fence is optional."

static func parse(raw: String, material: int, area: Rect2i, guard: Rect2i) -> Dictionary:
	if raw.to_utf8_buffer().size() > MAX_BYTES: return {"error":"ASCII input exceeds 64 KiB."}
	if not Record.paint_ok(material): return {"error":"Select one non-erasing drawing material."}
	if area.size != SIZE: return {"error":"Set Focus to 160 x 80 cells."}
	var lines := raw.replace("\r\n","\n").split("\n",true)
	if lines[0] in ["```","```ascii"]:
		if lines[-1].is_empty(): lines.remove_at(lines.size()-1)
		if lines.size() < 2 or lines[-1] != "```": return {"error":"Incomplete outer ASCII fence."}
		lines.remove_at(lines.size()-1)
		lines.remove_at(0)
	var runs: Array = []
	for y: int in lines.size():
		var line := lines[y]
		var start := -1
		for x: int in line.length()+1:
			var filled := false
			if x < line.length():
				var c := line.unicode_at(x)
				if c < 32 or c > 126: return {"error":"ASCII accepts only printable ASCII and line breaks (row %d)." % (y+1)}
				filled = c != 32
				if filled and (x >= SIZE.x or y >= SIZE.y): return {"error":"Non-space outside 160 x 80 (row %d, column %d)." % [y+1,x+1]}
				if filled and guard.has_point(area.position+Vector2i(x,y)): filled = false
			if filled and start < 0: start = x
			elif not filled and start >= 0:
				runs.append([start,y,x-start,1,material])
				start = -1
	if runs.is_empty(): return {"error":"No artwork remains after transparency and protection."}
	var cut := area.intersection(guard)
	var locks: Array = []
	var protect: Array = []
	if cut.has_area():
		locks.append([cut.position.x,cut.position.y,cut.size.x,cut.size.y])
		protect.append([cut.position.x-area.position.x,cut.position.y-area.position.y,cut.size.x,cut.size.y])
	var digest := JSON.stringify([raw,material,[area.position.x,area.position.y],locks]).sha256_text()
	var asset := {"id":"ascii-"+digest.left(16),"parent":"","run":RUN_PREFIX+digest,
		"model":"ASCII stencil","settings":JSON.stringify({"raw_sha256":raw.sha256_text(),"material":material}),
		"brief":{"role":"ASCII stencil","size":[160,80],"plane":"play","orientation":"Canvas axes",
		"sockets":[],"clearance":"Space preserves native source.","protect":protect,"vary":"Review before adoption."},
		"parts":{"Stencil":runs}}
	if not Record.asset_ok(asset): return {"error":"Invalid ASCII material plane."}
	return {"error":"","asset":asset,"locks":locks}
