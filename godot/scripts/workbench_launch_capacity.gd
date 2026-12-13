extends RefCounted

# An explicit launch profile selects an existing native construction contract.
# Absence leaves the ordinary default alone; this does not mutate a live World.
static func parse(arguments: PackedStringArray) -> Dictionary:
	const PREFIX := "--workbench-pressure-gas-capacity="
	var capacity := 0
	for argument: String in arguments:
		if not argument.begins_with(PREFIX): continue
		var value := argument.trim_prefix(PREFIX)
		if value != "1024" and value != "2048":
			return {"accepted":false,"error":"Workbench PressureFlow gas capacity must be exactly 1024 or 2048."}
		var requested := int(value)
		if capacity != 0 and capacity != requested:
			return {"accepted":false,"error":"Conflicting Workbench PressureFlow gas capacity arguments."}
		capacity = requested
	return {"accepted":true,"explicit":capacity != 0,"capacity":capacity}
