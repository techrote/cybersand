extends RefCounted

# A long case made of independent items may run as several cases, "--case-part=2/4".
# Items are dealt by position, so a new item always belongs to exactly one part.

static func selection() -> Vector2i:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--case-part="):
			var fields := argument.trim_prefix("--case-part=").split("/")
			if fields.size()==2 and fields[0].is_valid_int() and fields[1].is_valid_int():
				var part := Vector2i(int(fields[0]),int(fields[1]))
				if part.y>=1 and part.x>=1 and part.x<=part.y: return part
			push_error("Invalid case part: "+argument)
			return Vector2i.ZERO
	return Vector2i.ONE

static func of(items: Array) -> Array:
	var part := selection()
	var chosen: Array = []
	for index: int in items.size():
		if part!=Vector2i.ZERO and index%part.y==part.x-1: chosen.append(items[index])
	print("CASE_PART ",part.x,"/",part.y," items ",chosen.size()," of ",items.size())
	return chosen

# The one item asked for with "--part=name", or the first of this case's share. A name that is not
# there comes back as it is, and is an error: falling through to another item would pass for it.
static func named(items: Array, arguments := OS.get_cmdline_user_args()) -> String:
	for argument: String in arguments:
		if not argument.begins_with("--part="): continue
		var wanted := argument.trim_prefix("--part=")
		if wanted not in items: print("CASE_PART no item “",wanted,"”, only ",", ".join(items))
		return wanted
	return (of(items)+[""])[0]
